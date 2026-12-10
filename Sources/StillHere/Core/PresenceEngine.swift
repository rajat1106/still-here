import Foundation
import Combine
import AppKit

/// Why an otherwise-running session is not currently holding presence.
enum PauseReason: Equatable {
    case screenLocked
    case onBattery
    case batteryLow(percent: Int)
    case outsideSchedule
    case noPermission

    var headline: String {
        switch self {
        case .screenLocked: return "Paused — screen locked"
        case .onBattery: return "Paused — on battery"
        case .batteryLow(let p): return "Paused — battery at \(p)%"
        case .outsideSchedule: return "Off the clock"
        case .noPermission: return "Needs Accessibility"
        }
    }

    var detail: String {
        switch self {
        case .screenLocked: return "Nothing to hold up while you are locked out. Resumes the moment you log back in."
        case .onBattery: return "You asked Still Here to sit out whenever this Mac is unplugged."
        case .batteryLow(let p): return "Battery dropped to \(p)%. Still Here stepped back so you keep the charge."
        case .outsideSchedule: return "Outside your working hours. It will start itself again on schedule."
        case .noPermission: return "macOS will not let Still Here register activity until Accessibility is granted."
        }
    }
}

/// The brain. Owns the run loop, decides when to act, and publishes everything
/// the interface needs to describe the truth about your status.
@MainActor
final class PresenceEngine: ObservableObject {

    // MARK: Published state

    @Published private(set) var isRunning = false
    @Published private(set) var pauseReason: PauseReason?
    @Published private(set) var idleSeconds: TimeInterval = 0
    @Published private(set) var verdict: PresenceVerdict = .away
    @Published private(set) var sessionStartedAt: Date?
    @Published private(set) var sessionEndsAt: Date?
    @Published private(set) var nudgeCount: Int = 0
    @Published private(set) var lastNudgeAt: Date?

    /// True while a session is running and nothing is holding it back.
    var isHolding: Bool { isRunning && pauseReason == nil }

    // MARK: Collaborators

    let preferences: Preferences
    let permissions: PermissionManager
    let conditions: SystemConditions
    let log: ActivityLog
    let license: LicenseManager

    private let assertions = PowerAssertions()
    private var ticker: Timer?
    private var bag = Set<AnyCancellable>()

    /// Set when the user manually stops during a scheduled window, so the
    /// schedule does not immediately switch it back on underneath them.
    private var suppressScheduleUntilWindowEnds = false
    private var lastScheduleWindowState = false

    /// Tracks a nudge we posted but have not yet confirmed landed.
    private var idleAtLastNudge: TimeInterval?

    /// Set by the app delegate. Checked on every path that could start a
    /// session — the button, the schedule, and start-on-launch — so there is
    /// no route that bypasses it.
    var isLicensed: () -> Bool = { true }

    init(preferences: Preferences = .shared,
         permissions: PermissionManager = PermissionManager(),
         conditions: SystemConditions = SystemConditions(),
         log: ActivityLog = ActivityLog(),
         license: LicenseManager? = nil) {
        self.preferences = preferences
        self.permissions = permissions
        self.conditions = conditions
        self.log = log
        self.license = license ?? LicenseManager()

        // Re-publish so SwiftUI views observing the engine also update when a
        // nested model changes.
        for object in [preferences.objectWillChange.eraseToAnyPublisher(),
                       permissions.objectWillChange.eraseToAnyPublisher(),
                       conditions.objectWillChange.eraseToAnyPublisher(),
                       log.objectWillChange.eraseToAnyPublisher(),
                       self.license.objectWillChange.eraseToAnyPublisher()] {
            object.receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.objectWillChange.send() }
                .store(in: &bag)
        }

        startTicking()
        observeSleepWake()
    }

    // MARK: Session control

    func start(duration: SessionDuration? = nil) {
        guard isLicensed() else {
            NotificationCenter.default.post(name: .stillHereNeedsLicense, object: nil)
            return
        }
        let chosen = duration ?? preferences.defaultDuration
        isRunning = true
        suppressScheduleUntilWindowEnds = false
        sessionStartedAt = Date()
        switch chosen {
        case .indefinite: sessionEndsAt = nil
        case .minutes(let m): sessionEndsAt = Date().addingTimeInterval(TimeInterval(m * 60))
        }
        if preferences.style.requiresAccessibility && !permissions.isTrusted {
            permissions.requestAccess()
        }
        tick()
    }

    func stop() {
        isRunning = false
        sessionStartedAt = nil
        sessionEndsAt = nil
        pauseReason = nil
        idleAtLastNudge = nil
        assertions.releaseAll()
        log.flush()
        // If the user stops inside a scheduled window, respect that until the
        // window rolls over rather than restarting a second later.
        if isInsideScheduleWindow() { suppressScheduleUntilWindowEnds = true }
    }

    func toggle() { isRunning ? stop() : start() }

    /// Adds time to a running session, or starts one of that length.
    func extend(byMinutes minutes: Int) {
        guard isRunning else { return start(duration: .minutes(minutes)) }
        let base = sessionEndsAt ?? Date()
        sessionEndsAt = max(base, Date()).addingTimeInterval(TimeInterval(minutes * 60))
    }

    func makeIndefinite() {
        guard isRunning else { return start(duration: .indefinite) }
        sessionEndsAt = nil
    }

    var timeRemaining: TimeInterval? {
        guard let end = sessionEndsAt else { return nil }
        return max(0, end.timeIntervalSinceNow)
    }

    var sessionElapsed: TimeInterval {
        guard let start = sessionStartedAt else { return 0 }
        return Date().timeIntervalSince(start)
    }

    // MARK: Run loop

    private func startTicking() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        // Common mode so the readout keeps updating while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        tick()
    }

    private func tick() {
        // macOS sends no notification when Accessibility is granted or revoked,
        // and the user can change it at any moment in System Settings. This is
        // a cheap cached lookup, so just ask on every tick rather than trusting
        // a state captured at launch.
        permissions.refresh()
        conditionallyFollowSchedule()

        let idle = IdleMonitor.idleSeconds
        confirmPreviousNudge(currentIdle: idle)
        idleSeconds = idle
        verdict = .evaluate(idle: idle, threshold: TimeInterval(preferences.awayThresholdSeconds))

        guard isRunning else {
            pauseReason = nil
            assertions.releaseAll()
            return
        }

        if let end = sessionEndsAt, Date() >= end {
            stop()
            Notifier.sessionFinished()
            return
        }

        pauseReason = currentPauseReason()

        guard pauseReason == nil else {
            assertions.releaseAll()
            return
        }

        assertions.apply(display: preferences.keepDisplayAwake,
                         system: preferences.keepSystemAwake)
        assertions.declareUserActivity()
        log.addHeldSecond()

        if idle >= TimeInterval(preferences.nudgeAfterSeconds) {
            performNudge(idleBefore: idle)
        }
    }

    private func currentPauseReason() -> PauseReason? {
        if preferences.pauseWhenLocked && conditions.isScreenLocked { return .screenLocked }
        if preferences.useBatteryFloor,
           conditions.isOnBattery,
           let percent = conditions.batteryPercent,
           percent <= preferences.stopBelowBatteryPercent {
            return .batteryLow(percent: percent)
        }
        if preferences.pauseOnBattery && conditions.isOnBattery { return .onBattery }
        if preferences.style.requiresAccessibility && !permissions.isTrusted { return .noPermission }
        return nil
    }

    // MARK: Nudging

    private func performNudge(idleBefore: TimeInterval) {
        let posted = InputNudger.nudge(style: preferences.style)
        guard posted else {
            permissions.recordNudgeOutcome(idleDidReset: false)
            return
        }
        nudgeCount += 1
        lastNudgeAt = Date()
        idleAtLastNudge = idleBefore
    }

    /// A nudge either reset the system idle clock or it did not. Rather than
    /// trusting the permission flag — which macOS leaves stale after an app is
    /// replaced — we check the number that actually matters.
    private func confirmPreviousNudge(currentIdle: TimeInterval) {
        guard let before = idleAtLastNudge else { return }
        idleAtLastNudge = nil
        guard preferences.style.requiresAccessibility else { return }
        permissions.recordNudgeOutcome(idleDidReset: currentIdle < before)
    }

    // MARK: Schedule

    private func isInsideScheduleWindow() -> Bool {
        guard preferences.scheduleEnabled else { return false }
        return ScheduleEvaluator.isActive(at: Date(),
                                          days: preferences.scheduleDays,
                                          startMinutes: preferences.scheduleStartMinutes,
                                          endMinutes: preferences.scheduleEndMinutes)
    }

    private func conditionallyFollowSchedule() {
        guard preferences.scheduleEnabled else {
            suppressScheduleUntilWindowEnds = false
            lastScheduleWindowState = false
            return
        }

        let inside = isInsideScheduleWindow()
        defer { lastScheduleWindowState = inside }

        if inside != lastScheduleWindowState { suppressScheduleUntilWindowEnds = false }

        if inside {
            if !isRunning && !suppressScheduleUntilWindowEnds {
                start(duration: .indefinite)
            }
        } else if isRunning && lastScheduleWindowState {
            stop()
            suppressScheduleUntilWindowEnds = false
        } else if !isRunning {
            pauseReason = .outsideSchedule
        }
    }

    // MARK: Sleep / wake

    private func observeSleepWake() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.log.flush() }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.conditions.refresh()
                self?.permissions.refresh()
                self?.tick()
                await self?.license.refreshIfDue()
            }
        }
    }

#if STILLHERE_SHOTS
    /// Screenshot support: stop the run loop so a frozen state stays frozen.
    func stopTickingForPreview() {
        ticker?.invalidate()
        ticker = nil
    }
#endif

    func prepareForTermination() {
        assertions.releaseAll()
        log.flush()
    }
}

#if STILLHERE_SHOTS
extension PresenceEngine {
    /// Freezes the engine in a chosen state so the screenshot renderer produces
    /// the same image every run. Debug builds only.
    func applyPreviewState(running: Bool,
                           idle: TimeInterval,
                           nudges: Int,
                           elapsed: TimeInterval,
                           remaining: TimeInterval?,
                           pause: PauseReason? = nil) {
        stopTickingForPreview()
        isRunning = running
        idleSeconds = idle
        nudgeCount = nudges
        pauseReason = pause
        sessionStartedAt = running ? Date().addingTimeInterval(-elapsed) : nil
        sessionEndsAt = remaining.map { Date().addingTimeInterval($0) }
        verdict = .evaluate(idle: idle, threshold: TimeInterval(preferences.awayThresholdSeconds))
    }
}
#endif

extension Notification.Name {
    /// Posted when something tried to start a session without a licence.
    static let stillHereNeedsLicense = Notification.Name("StillHereNeedsLicense")
}
