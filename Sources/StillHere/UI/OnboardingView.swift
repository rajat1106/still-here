import SwiftUI

/// Three screens: what this is, the one permission, and you're set.
struct OnboardingView: View {
    @ObservedObject var engine: PresenceEngine
    let onFinish: () -> Void

    @State private var page = 0
    private let pageCount = 3

    private var prefs: Preferences { engine.preferences }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch page {
                case 0: welcome
                case 1: permission
                default: ready
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 44)
            .transition(.opacity)

            footer
        }
        .frame(width: 560, height: 520)
        .animation(.easeInOut(duration: 0.22), value: page)
    }

    // MARK: Pages

    private var welcome: some View {
        VStack(spacing: 20) {
            Spacer()
            StatusDot(verdict: .active, progress: 0.28, isHolding: true, diameter: 118)

            VStack(spacing: 10) {
                Text("Your status light, on your terms.")
                    .font(Theme.rounded(25, weight: .bold))
                    .multilineTextAlignment(.center)

                Text("Reading a long document. Thinking. Two minutes away from the desk. None of that is being *away* — but the little green dot next to your name does not know the difference, and everyone watching it assumes the worst.\n\nStill Here keeps that dot honest.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 420)
            }
            Spacer()
        }
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            VStack(alignment: .leading, spacing: 8) {
                Text("Pick how it holds")
                    .font(Theme.rounded(23, weight: .bold))
                Text("Every option below uses documented macOS APIs. Nothing is hidden from you or from the system.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 0) {
                ForEach(NudgeStyle.allCases) { style in
                    Button {
                        prefs.style = style
                    } label: {
                        HStack(alignment: .top, spacing: 11) {
                            Image(systemName: prefs.style == style ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(prefs.style == style ? Theme.live : Color.secondary)
                                .padding(.top, 1)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(style.title).font(Theme.rounded(13.5, weight: .semibold))
                                    if !style.requiresAccessibility {
                                        Tag(text: "No permission", tint: Theme.live)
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
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    if style != NudgeStyle.allCases.last { Divider().overlay(Theme.hairline) }
                }
            }
            .padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Theme.cardStroke, lineWidth: 1))

            if prefs.style.requiresAccessibility {
                HStack(spacing: 12) {
                    Image(systemName: engine.permissions.isTrusted ? "checkmark.circle.fill" : "lock.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(engine.permissions.isTrusted ? Theme.live : Theme.slipping)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(engine.permissions.isTrusted ? "Accessibility granted" : "Accessibility needed")
                            .font(Theme.rounded(12.5, weight: .semibold))
                        Text(engine.permissions.isTrusted
                             ? "You're all set."
                             : "This is the permission macOS requires to register activity.")
                            .font(.system(size: 11.5)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !engine.permissions.isTrusted {
                        Button {
                            engine.permissions.requestAccess()
                        } label: {
                            Text("Grant…")
                                .font(Theme.rounded(12.5, weight: .semibold))
                                .frame(width: 88, height: 30)
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: Theme.live))
                    }
                }
                .padding(13)
                .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill((engine.permissions.isTrusted ? Theme.live : Theme.slipping).opacity(0.10)))
            }
            Spacer()
        }
    }

    private var ready: some View {
        VStack(spacing: 20) {
            Spacer()
            StatusDot(verdict: .active, progress: 0.15, isHolding: true, diameter: 96)

            VStack(spacing: 9) {
                Text("You're set.")
                    .font(Theme.rounded(25, weight: .bold))
                Text("Still Here lives in your menu bar. Click the dot to start a session, right-click it for the quick menu.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
            }

            VStack(spacing: 0) {
                ToggleRow("Launch at login",
                          detail: "So it is there before your first meeting.",
                          isOn: Binding(get: { prefs.launchAtLogin },
                                        set: { prefs.launchAtLogin = LoginItem.set($0) }))
                Divider().overlay(Theme.hairline)
                ToggleRow("Start holding right away",
                          detail: "Begin a session as soon as Still Here launches.",
                          isOn: Binding(get: { prefs.startOnLaunch },
                                        set: { prefs.startOnLaunch = $0 }))
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: 400)
            .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Theme.cardStroke, lineWidth: 1))

            Spacer()
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? Theme.live : Theme.dormant.opacity(0.35))
                        .frame(width: index == page ? 18 : 6, height: 6)
                        .animation(.easeInOut(duration: 0.2), value: page)
                }
            }

            Spacer()

            if page > 0 {
                Button {
                    page -= 1
                } label: {
                    Text("Back")
                        .font(Theme.rounded(12.5, weight: .medium))
                        .frame(width: 76, height: 32)
                }
                .buttonStyle(ChipButtonStyle(selected: false))
            }

            Button {
                if page == pageCount - 1 { onFinish() } else { page += 1 }
            } label: {
                Text(page == pageCount - 1 ? "Start using Still Here" : "Continue")
                    .font(Theme.rounded(12.5, weight: .semibold))
                    .frame(width: page == pageCount - 1 ? 182 : 108, height: 32)
            }
            .buttonStyle(PrimaryButtonStyle(tint: Theme.live))
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .background(.ultraThinMaterial)
        .overlay(Divider().overlay(Theme.hairline), alignment: .top)
    }
}
