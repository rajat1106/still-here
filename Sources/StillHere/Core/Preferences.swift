import Foundation
import Combine

/// How Still Here keeps the idle timer at zero.
enum NudgeStyle: String, CaseIterable, Codable, Identifiable {
    /// A one-pixel cursor nudge that returns to the exact starting point.
    case ghostMouse
    /// A press of F15 — a key macOS reports but almost no software listens for.
    case phantomKey
    /// No synthetic input at all. Power assertions only.
    case awakeOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ghostMouse: return "Ghost Cursor"
        case .phantomKey: return "Phantom Key"
        case .awakeOnly: return "Awake Only"
        }
    }

    var blurb: String {
        switch self {
        case .ghostMouse:
            return "Moves the cursor one pixel and puts it straight back. Invisible in practice, and the most reliable way to reset the idle clock."
        case .phantomKey:
            return "Taps F15 — a key macOS still recognises but Apple stopped putting on keyboards decades ago. Nothing can press it by accident and almost nothing listens for it. Best if you use a drawing tablet or a precision pointer."
        case .awakeOnly:
            return "No synthetic input. Keeps the display and Mac awake, but your chat status will still flip to away."
        }
    }

    var requiresAccessibility: Bool { self != .awakeOnly }
}

/// What ends the current session.
enum SessionDuration: Hashable, Codable {
    case indefinite
    case minutes(Int)

    var label: String {
        switch self {
        case .indefinite: return "Until I stop it"
        case .minutes(let m):
            if m % 60 == 0 { return "\(m / 60) hour\(m == 60 ? "" : "s")" }
            return "\(m) minutes"
        }
    }

    var shortLabel: String {
        switch self {
        case .indefinite: return "∞"
        case .minutes(let m): return m % 60 == 0 ? "\(m / 60)h" : "\(m)m"
        }
    }

    static let presets: [SessionDuration] = [
        .minutes(15), .minutes(30), .minutes(60), .minutes(120), .minutes(240), .indefinite
    ]
}

/// Days of the week, Sunday = 1 to match `Calendar.component(.weekday:)`.
struct Weekdays: OptionSet, Codable, Hashable {
    let rawValue: Int
    static let sun = Weekdays(rawValue: 1 << 0)
    static let mon = Weekdays(rawValue: 1 << 1)
    static let tue = Weekdays(rawValue: 1 << 2)
    static let wed = Weekdays(rawValue: 1 << 3)
    static let thu = Weekdays(rawValue: 1 << 4)
    static let fri = Weekdays(rawValue: 1 << 5)
    static let sat = Weekdays(rawValue: 1 << 6)

    static let workweek: Weekdays = [.mon, .tue, .wed, .thu, .fri]
    static let all: Weekdays = [.sun, .mon, .tue, .wed, .thu, .fri, .sat]

    static let ordered: [(Weekdays, String)] = [
        (.mon, "M"), (.tue, "T"), (.wed, "W"), (.thu, "T"),
        (.fri, "F"), (.sat, "S"), (.sun, "S")
    ]

    func contains(weekdayComponent: Int) -> Bool {
        contains(Weekdays(rawValue: 1 << (weekdayComponent - 1)))
    }
}

/// Everything the user can change, persisted to `UserDefaults`.
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private let defaults: UserDefaults
    private var isLoading = false

    // MARK: Core behaviour

    /// Seconds of genuine stillness before Still Here steps in. Keeping this
    /// above zero means we never fight the cursor while you are actually working.
    @Published var nudgeAfterSeconds: Int = 30 { didSet { write(nudgeAfterSeconds, "nudgeAfterSeconds") } }
    @Published var style: NudgeStyle = .ghostMouse { didSet { write(style.rawValue, "style") } }
    /// Seconds of stillness after which a chat app is assumed to flip to away.
    /// Used only to colour the dial and label the countdown — it never changes
    /// what the app does, so a wrong guess here is cosmetic.
    @Published var awayThresholdSeconds: Int = 300 { didSet { write(awayThresholdSeconds, "awayThresholdSeconds") } }
    @Published var keepDisplayAwake: Bool = true { didSet { write(keepDisplayAwake, "keepDisplayAwake") } }
    @Published var keepSystemAwake: Bool = false { didSet { write(keepSystemAwake, "keepSystemAwake") } }

    // MARK: Guardrails

    @Published var pauseWhenLocked: Bool = true { didSet { write(pauseWhenLocked, "pauseWhenLocked") } }
    @Published var pauseOnBattery: Bool = false { didSet { write(pauseOnBattery, "pauseOnBattery") } }
    @Published var stopBelowBatteryPercent: Int = 20 { didSet { write(stopBelowBatteryPercent, "stopBelowBatteryPercent") } }
    @Published var useBatteryFloor: Bool = true { didSet { write(useBatteryFloor, "useBatteryFloor") } }

    // MARK: Schedule

    @Published var scheduleEnabled: Bool = false { didSet { write(scheduleEnabled, "scheduleEnabled") } }
    @Published var scheduleDays: Weekdays = .workweek { didSet { write(scheduleDays.rawValue, "scheduleDays") } }
    @Published var scheduleStartMinutes: Int = 9 * 60 { didSet { write(scheduleStartMinutes, "scheduleStartMinutes") } }
    @Published var scheduleEndMinutes: Int = 17 * 60 { didSet { write(scheduleEndMinutes, "scheduleEndMinutes") } }

    // MARK: Session

    @Published var defaultDurationMinutes: Int = 0 { didSet { write(defaultDurationMinutes, "defaultDurationMinutes") } }
    @Published var startOnLaunch: Bool = false { didSet { write(startOnLaunch, "startOnLaunch") } }
    @Published var launchAtLogin: Bool = false { didSet { write(launchAtLogin, "launchAtLogin") } }

    // MARK: Presentation

    @Published var showIdleClockInMenuBar: Bool = false { didSet { write(showIdleClockInMenuBar, "showIdleClockInMenuBar") } }
    @Published var discreetIcon: Bool = false { didSet { write(discreetIcon, "discreetIcon") } }
    @Published var hasCompletedOnboarding: Bool = false { didSet { write(hasCompletedOnboarding, "hasCompletedOnboarding") } }

    var defaultDuration: SessionDuration {
        defaultDurationMinutes <= 0 ? .indefinite : .minutes(defaultDurationMinutes)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    private func write(_ value: Any, _ key: String) {
        guard !isLoading else { return }
        defaults.set(value, forKey: key)
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        func int(_ key: String, _ fallback: Int) -> Int {
            defaults.object(forKey: key) as? Int ?? fallback
        }
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) as? Bool ?? fallback
        }

        nudgeAfterSeconds = int("nudgeAfterSeconds", 30)
        style = NudgeStyle(rawValue: defaults.string(forKey: "style") ?? "") ?? .ghostMouse
        awayThresholdSeconds = int("awayThresholdSeconds", 300)
        keepDisplayAwake = bool("keepDisplayAwake", true)
        keepSystemAwake = bool("keepSystemAwake", false)
        pauseWhenLocked = bool("pauseWhenLocked", true)
        pauseOnBattery = bool("pauseOnBattery", false)
        stopBelowBatteryPercent = int("stopBelowBatteryPercent", 20)
        useBatteryFloor = bool("useBatteryFloor", true)
        scheduleEnabled = bool("scheduleEnabled", false)
        scheduleDays = Weekdays(rawValue: int("scheduleDays", Weekdays.workweek.rawValue))
        scheduleStartMinutes = int("scheduleStartMinutes", 9 * 60)
        scheduleEndMinutes = int("scheduleEndMinutes", 17 * 60)
        defaultDurationMinutes = int("defaultDurationMinutes", 0)
        startOnLaunch = bool("startOnLaunch", false)
        launchAtLogin = bool("launchAtLogin", false)
        showIdleClockInMenuBar = bool("showIdleClockInMenuBar", false)
        discreetIcon = bool("discreetIcon", false)
        hasCompletedOnboarding = bool("hasCompletedOnboarding", false)
    }

    func resetToDefaults() {
        for key in ["nudgeAfterSeconds", "style", "awayThresholdSeconds", "keepDisplayAwake", "keepSystemAwake",
                    "pauseWhenLocked", "pauseOnBattery", "stopBelowBatteryPercent", "useBatteryFloor",
                    "scheduleEnabled", "scheduleDays", "scheduleStartMinutes", "scheduleEndMinutes",
                    "defaultDurationMinutes", "startOnLaunch", "showIdleClockInMenuBar", "discreetIcon"] {
            defaults.removeObject(forKey: key)
        }
        load()
    }
}
