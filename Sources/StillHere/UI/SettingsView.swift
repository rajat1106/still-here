import SwiftUI

struct SettingsView: View {
    enum Tab: Hashable { case presence, guardrails, schedule, about }

    @ObservedObject var engine: PresenceEngine
    @State private var tab: Tab

    init(engine: PresenceEngine, initialTab: Tab = .presence) {
        self.engine = engine
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        TabView(selection: $tab) {
            PresenceSettings(engine: engine)
                .tabItem { Label("Presence", systemImage: "circle.circle") }
                .tag(Tab.presence)
            GuardrailSettings(engine: engine)
                .tabItem { Label("Guardrails", systemImage: "shield") }
                .tag(Tab.guardrails)
            ScheduleSettings(engine: engine)
                .tabItem { Label("Schedule", systemImage: "calendar") }
                .tag(Tab.schedule)
            AboutPane()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(Tab.about)
        }
        .padding(18)
        .frame(width: 520, height: 560)
    }
}

// MARK: - Presence

private struct PresenceSettings: View {
    @ObservedObject var engine: PresenceEngine
    private var prefs: Preferences { engine.preferences }

    var body: some View {
        SettingsScroll {
            SettingsSection("How to stay visible") {
                ForEach(NudgeStyle.allCases) { style in
                    StyleRow(style: style,
                             selected: prefs.style == style,
                             action: { prefs.style = style })
                    if style != NudgeStyle.allCases.last { Divider().overlay(Theme.hairline) }
                }
            }

            SettingsSection("Timing") {
                SliderRow(
                    title: "Step in after",
                    detail: "How long you can sit genuinely still before Still Here acts. Higher values mean it interferes less.",
                    value: Binding(get: { Double(prefs.nudgeAfterSeconds) },
                                   set: { prefs.nudgeAfterSeconds = Int($0) }),
                    range: 5...120,
                    step: 5,
                    format: { "\(Int($0))s" }
                )
                Divider().overlay(Theme.hairline)
                SliderRow(
                    title: "Away threshold",
                    detail: "Where you believe your chat app draws the line. Only affects the dial and the countdown.",
                    value: Binding(get: { Double(prefs.awayThresholdSeconds) },
                                   set: { prefs.awayThresholdSeconds = Int($0) }),
                    range: 60...1800,
                    step: 30,
                    format: { Format.duration(Int($0)) }
                )
            }

            SettingsSection("While a session runs") {
                ToggleRow("Keep the display awake",
                          detail: "No screensaver, no dimming.",
                          isOn: Binding(get: { prefs.keepDisplayAwake },
                                        set: { prefs.keepDisplayAwake = $0 }))
                Divider().overlay(Theme.hairline)
                ToggleRow("Keep the Mac awake",
                          detail: "Stops idle sleep even with the display off. Does nothing when the lid is shut.",
                          isOn: Binding(get: { prefs.keepSystemAwake },
                                        set: { prefs.keepSystemAwake = $0 }))
            }
        }
    }
}

private struct StyleRow: View {
    let style: NudgeStyle
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Theme.live : Color.secondary)
                    .font(.system(size: 14))
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(style.title).font(Theme.rounded(13, weight: .semibold))
                        if !style.requiresAccessibility {
                            Tag(text: "No permission needed", tint: Theme.live)
                        }
                    }
                    Text(style.blurb)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 9)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Guardrails

private struct GuardrailSettings: View {
    @ObservedObject var engine: PresenceEngine
    private var prefs: Preferences { engine.preferences }

    var body: some View {
        SettingsScroll {
            SettingsSection("Stand down when…") {
                ToggleRow("The screen is locked",
                          detail: "There is nothing to protect once you have locked up.",
                          isOn: Binding(get: { prefs.pauseWhenLocked },
                                        set: { prefs.pauseWhenLocked = $0 }))
                Divider().overlay(Theme.hairline)
                ToggleRow("This Mac is on battery",
                          detail: "Sits out entirely while unplugged.",
                          isOn: Binding(get: { prefs.pauseOnBattery },
                                        set: { prefs.pauseOnBattery = $0 }))
                Divider().overlay(Theme.hairline)
                ToggleRow("Battery drops below a floor",
                          detail: "A safety net even when you are happy to run on battery.",
                          isOn: Binding(get: { prefs.useBatteryFloor },
                                        set: { prefs.useBatteryFloor = $0 }))
                if prefs.useBatteryFloor {
                    SliderRow(
                        title: "Floor",
                        detail: nil,
                        value: Binding(get: { Double(prefs.stopBelowBatteryPercent) },
                                       set: { prefs.stopBelowBatteryPercent = Int($0) }),
                        range: 5...50,
                        step: 5,
                        format: { "\(Int($0))%" }
                    )
                }
            }

            SettingsSection("Licence") {
                LicenseSettingsRow(license: engine.license)
            }

            SettingsSection("Startup") {
                ToggleRow("Launch Still Here at login",
                          detail: "Adds it to Login Items. You can revoke this in System Settings at any time.",
                          isOn: Binding(get: { prefs.launchAtLogin },
                                        set: { newValue in
                                            prefs.launchAtLogin = LoginItem.set(newValue)
                                        }))
                Divider().overlay(Theme.hairline)
                ToggleRow("Start a session as soon as it launches",
                          detail: "Skips the button. Pairs well with launching at login.",
                          isOn: Binding(get: { prefs.startOnLaunch },
                                        set: { prefs.startOnLaunch = $0 }))
            }

            SettingsSection("Menu bar") {
                ToggleRow("Show the idle clock next to the dot",
                          detail: "A live count of how long you have been still.",
                          isOn: Binding(get: { prefs.showIdleClockInMenuBar },
                                        set: { prefs.showIdleClockInMenuBar = $0 }))
                Divider().overlay(Theme.hairline)
                ToggleRow("Discreet icon",
                          detail: "Drops the colour and uses a plain monochrome dot that matches the rest of your menu bar.",
                          isOn: Binding(get: { prefs.discreetIcon },
                                        set: { prefs.discreetIcon = $0 }))
            }
        }
    }
}

// MARK: - Schedule

private struct ScheduleSettings: View {
    @ObservedObject var engine: PresenceEngine
    private var prefs: Preferences { engine.preferences }

    var body: some View {
        SettingsScroll {
            SettingsSection("Working hours") {
                ToggleRow("Run on a schedule",
                          detail: "Still Here starts and stops itself. Stopping it by hand inside a window stays stopped until the next one.",
                          isOn: Binding(get: { prefs.scheduleEnabled },
                                        set: { prefs.scheduleEnabled = $0 }))

                if prefs.scheduleEnabled {
                    Divider().overlay(Theme.hairline)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Days").font(.system(size: 12, weight: .medium))
                        HStack(spacing: 6) {
                            ForEach(Array(Weekdays.ordered.enumerated()), id: \.offset) { _, entry in
                                let (day, label) = entry
                                Button {
                                    if prefs.scheduleDays.contains(day) {
                                        prefs.scheduleDays.remove(day)
                                    } else {
                                        prefs.scheduleDays.insert(day)
                                    }
                                } label: {
                                    Text(label)
                                        .font(Theme.rounded(12.5, weight: .semibold))
                                        .frame(width: 36, height: 30)
                                }
                                .buttonStyle(ChipButtonStyle(selected: prefs.scheduleDays.contains(day)))
                            }
                        }

                        HStack(spacing: 20) {
                            TimeField(title: "From", minutes: Binding(
                                get: { prefs.scheduleStartMinutes },
                                set: { prefs.scheduleStartMinutes = $0 }))
                            TimeField(title: "Until", minutes: Binding(
                                get: { prefs.scheduleEndMinutes },
                                set: { prefs.scheduleEndMinutes = $0 }))
                        }

                        Text(summary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                }
            }

            if prefs.scheduleEnabled {
                SettingsSection("Right now") {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(insideWindow ? Theme.live : Theme.dormant)
                            .frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(insideWindow ? "Inside your working hours" : "Outside your working hours")
                                .font(.system(size: 12.5, weight: .medium))
                            Text(nextChange)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private var insideWindow: Bool {
        ScheduleEvaluator.isActive(at: Date(),
                                   days: prefs.scheduleDays,
                                   startMinutes: prefs.scheduleStartMinutes,
                                   endMinutes: prefs.scheduleEndMinutes)
    }

    private var nextChange: String {
        if prefs.scheduleDays.isEmpty { return "Nothing scheduled — no days are selected." }
        return insideWindow
            ? "Still Here holds your status until \(ScheduleEvaluator.timeString(fromMinutes: prefs.scheduleEndMinutes))."
            : "It starts itself again at \(ScheduleEvaluator.timeString(fromMinutes: prefs.scheduleStartMinutes)) on your selected days."
    }

    private var summary: String {
        if prefs.scheduleDays.isEmpty { return "No days selected — the schedule will never run." }
        let from = ScheduleEvaluator.timeString(fromMinutes: prefs.scheduleStartMinutes)
        let to = ScheduleEvaluator.timeString(fromMinutes: prefs.scheduleEndMinutes)
        let overnight = prefs.scheduleStartMinutes > prefs.scheduleEndMinutes
        return overnight
            ? "Runs \(from) through \(to) the next morning."
            : "Runs \(from) to \(to) on the selected days."
    }
}

private struct TimeField: View {
    let title: String
    @Binding var minutes: Int

    private var date: Binding<Date> {
        Binding(
            get: {
                var c = DateComponents()
                c.hour = minutes / 60
                c.minute = minutes % 60
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            DatePicker("", selection: date, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
        }
    }
}

// MARK: - About

private struct AboutPane: View {
    var body: some View {
        SettingsScroll {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    StatusDot(verdict: .active, progress: 0.35, isHolding: true, diameter: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Still Here").font(Theme.rounded(20, weight: .bold))
                        Text("Version \(AppInfo.version) (\(AppInfo.build))")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }

                Text("Still Here keeps your Mac reading as active so a status light does not tell your team something untrue about you. It watches one number — the system idle clock — and keeps it near zero while a session is running.")
                    .font(.system(size: 12.5))
                    .fixedSize(horizontal: false, vertical: true)

                SettingsSection("What leaves this Mac") {
                    VStack(alignment: .leading, spacing: 8) {
                        BulletRow("Your licence key, when you activate and about once a week after that. Nothing else is ever sent.")
                        BulletRow("No analytics, no crash reporting, no account, no advertising SDKs.")
                        BulletRow("It does not read your keystrokes, your screen, or which apps you use.")
                        BulletRow("The only thing it reads is how many seconds ago the last input happened.")
                        BulletRow("Your session history is a per-day second count stored on this Mac.")
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }
}

private struct BulletRow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Theme.live).frame(width: 5, height: 5).padding(.top, 6)
            Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
}

// MARK: - Shared settings chrome

struct SettingsScroll<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) { content }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.7)
                .foregroundStyle(.tertiary)
            Panel(padding: 14) {
                VStack(alignment: .leading, spacing: 0) { content }
            }
        }
    }
}

struct ToggleRow: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        self._isOn = isOn
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 12.5, weight: .medium))
                if let detail {
                    Text(detail).font(.system(size: 11.5)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                // Brand green rather than the system accent, so the switches
                // match the dot the whole app is about.
                .tint(Theme.live)
        }
        .padding(.vertical, 9)
    }
}

struct SliderRow: View {
    let title: String
    let detail: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text(format(value))
                    .font(Theme.numerals(12, weight: .semibold))
                    .foregroundStyle(Theme.live)
            }
            Slider(value: $value, in: range, step: step)
                .controlSize(.small)
                .tint(Theme.live)
            if let detail {
                Text(detail).font(.system(size: 11.5)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 9)
    }
}

struct Tag: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(tint.opacity(0.14)))
    }
}
