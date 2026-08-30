import SwiftUI

/// The main face of the app: the popover that drops out of the menu bar.
struct PresenceView: View {
    @ObservedObject var engine: PresenceEngine
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    private var prefs: Preferences { engine.preferences }

    private var progress: Double {
        let threshold = max(1, Double(prefs.awayThresholdSeconds))
        return min(1, engine.idleSeconds / threshold)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)

            // No scroll view. The popover sizes itself to whatever this stack
            // needs (see `sizingOptions` on the hosting controller), so the
            // header and the dot can never open already scrolled off the top.
            VStack(spacing: 14) {
                hero
                permissionBanner
                controls
                readouts
                footer
            }
            .padding(16)
        }
        .frame(width: 340)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                Text("Still Here")
                    .font(Theme.rounded(15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(".")
                    .font(Theme.rounded(15, weight: .heavy))
                    .foregroundStyle(engine.isHolding ? Theme.live : Theme.dormant)
            }

            Spacer()

            Button(action: onOpenSettings) {
                Image(systemName: "slider.horizontal.3")
            }
            .buttonStyle(.plain)
            .help("Settings")

            Menu {
                Button("Settings…", action: onOpenSettings)
                Divider()
                Button("Quit Still Here", action: onQuit)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 11) {
            StatusDot(verdict: engine.verdict,
                      progress: progress,
                      isHolding: engine.isHolding,
                      attention: engine.pauseReason != nil,
                      diameter: 116)
                .padding(.top, 4)

            VStack(spacing: 5) {
                Text(headline)
                    .font(Theme.rounded(19, weight: .semibold))
                    .multilineTextAlignment(.center)
                Text(subhead)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 30, alignment: .top)
            }
        }
    }

    private var headline: String {
        if let reason = engine.pauseReason { return reason.headline }
        if engine.isHolding { return "You're showing as active" }
        switch engine.verdict {
        case .active, .slipping: return "Active — for now"
        case .away: return "You're showing as away"
        }
    }

    private var subhead: String {
        if let reason = engine.pauseReason { return reason.detail }
        if engine.isHolding {
            let held = Format.compactDuration(engine.sessionElapsed)
            if let left = engine.timeRemaining {
                return "Holding for \(held) · \(Format.clock(left)) left"
            }
            return "Holding for \(held). Nothing is going to flip your dot."
        }
        switch engine.verdict {
        case .away:
            return "Your team sees you as away. Start a session to take that back."
        default:
            let left = max(0, Double(prefs.awayThresholdSeconds) - engine.idleSeconds)
            return "You'll flip to away in \(Format.clock(left)) unless you move."
        }
    }

    // MARK: Permission

    @ViewBuilder
    private var permissionBanner: some View {
        if prefs.style.requiresAccessibility, engine.permissions.state != .granted {
            let stale = engine.permissions.state == .grantedButIneffective
            Panel(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 7) {
                        Image(systemName: stale ? "exclamationmark.triangle.fill" : "lock.fill")
                            .foregroundStyle(Theme.slipping)
                            .font(.system(size: 12))
                        Text(stale ? "Permission looks stale" : "One permission to go")
                            .font(Theme.rounded(13, weight: .semibold))
                    }
                    Text(stale
                         ? "Accessibility is switched on, but nudges are not registering. Remove Still Here from the list with the minus button, then add it again."
                         : "macOS needs to let Still Here register activity. Nothing is recorded, watched, or sent anywhere.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !stale {
                        // macOS keeps an app's old entry after the app itself
                        // changes, and the switch looks on while the permission
                        // no longer applies. This is the fix for that.
                        Text("Already see Still Here switched on in the list? Switch it off and on again — macOS keeps stale entries after an app updates.")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        engine.permissions.openSettingsPane()
                    } label: {
                        Text("Open Privacy & Security")
                            .font(Theme.rounded(12, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                    }
                    .buttonStyle(ChipButtonStyle(selected: false))
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(Theme.slipping.opacity(0.45), lineWidth: 1)
            )
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 10) {
            if engine.isRunning {
                extendRow
            } else {
                durationRow
            }

            Button(action: { engine.toggle() }) {
                HStack(spacing: 7) {
                    Image(systemName: engine.isRunning ? "stop.fill" : "circle.fill")
                        .font(.system(size: engine.isRunning ? 11 : 9))
                    Text(engine.isRunning ? "Stop holding" : "Stay present")
                        .font(Theme.rounded(14, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 38)
            }
            .buttonStyle(PrimaryButtonStyle(tint: engine.isRunning ? Theme.dormant : Theme.live,
                                            filled: !engine.isRunning))
            .keyboardShortcut(.space, modifiers: [])
        }
    }

    private var durationRow: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("FOR HOW LONG")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)

            HStack(spacing: 6) {
                ForEach([SessionDuration.minutes(30),
                         .minutes(60),
                         .minutes(120),
                         .indefinite], id: \.self) { option in
                    Button {
                        prefs.defaultDurationMinutes = {
                            if case .minutes(let m) = option { return m }
                            return 0
                        }()
                    } label: {
                        Text(option.shortLabel)
                            .font(Theme.numerals(13, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                    }
                    .buttonStyle(ChipButtonStyle(selected: prefs.defaultDuration == option))
                }
            }
        }
    }

    private var extendRow: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(engine.sessionEndsAt == nil ? "RUNNING UNTIL YOU STOP IT" : "ADD MORE TIME")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)

            HStack(spacing: 6) {
                ForEach([15, 30, 60], id: \.self) { minutes in
                    Button {
                        engine.extend(byMinutes: minutes)
                    } label: {
                        Text("+\(minutes)m")
                            .font(Theme.numerals(12.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .frame(height: 30)
                    }
                    .buttonStyle(ChipButtonStyle(selected: false))
                }
                Button {
                    engine.makeIndefinite()
                } label: {
                    Text("No limit")
                        .font(Theme.rounded(12.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                }
                .buttonStyle(ChipButtonStyle(selected: engine.sessionEndsAt == nil))
            }
        }
    }

    // MARK: Readouts

    private var readouts: some View {
        Panel(padding: 0) {
            VStack(spacing: 0) {
                readoutRow(label: "Idle right now",
                           value: Format.clock(engine.idleSeconds),
                           tint: engine.verdict.color)
                Divider().overlay(Theme.hairline).padding(.leading, 14)
                readoutRow(label: "Away threshold",
                           value: Format.clock(Double(prefs.awayThresholdSeconds)),
                           tint: .secondary)
                if engine.isRunning {
                    Divider().overlay(Theme.hairline).padding(.leading, 14)
                    readoutRow(label: "Nudges this session",
                               value: "\(engine.nudgeCount)",
                               tint: .secondary)
                }
            }
        }
    }

    private func readoutRow(label: String, value: String, tint: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(Theme.numerals(13, weight: .semibold))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Held today")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(Format.duration(engine.log.todaySeconds))
                    .font(Theme.numerals(12, weight: .semibold))
            }
            WeekBars(days: engine.log.recent)
        }
    }
}

/// Seven slim bars: the last week of held time, tallest day normalised to full.
struct WeekBars: View {
    let days: [(day: Date, seconds: Int)]

    private var peak: Int { max(1, days.map(\.seconds).max() ?? 1) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, entry in
                VStack(spacing: 5) {
                    GeometryReader { geo in
                        let fraction = Double(entry.seconds) / Double(peak)
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(index == days.count - 1 ? Theme.live : Theme.dormant.opacity(0.45))
                                .frame(height: max(2, geo.size.height * fraction))
                        }
                    }
                    .frame(height: 30)
                    Text(Format.weekdayInitial.string(from: entry.day))
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Button styles

struct PrimaryButtonStyle: ButtonStyle {
    let tint: Color
    var filled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(filled ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(filled ? tint : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(filled ? Color.clear : Theme.cardStroke, lineWidth: 1)
            )
            .shadow(color: filled ? tint.opacity(0.32) : .clear, radius: 8, y: 3)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct ChipButtonStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.85))
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Theme.live : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(selected ? Color.clear : Theme.cardStroke, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
