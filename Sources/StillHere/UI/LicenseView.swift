import SwiftUI

/// The activation window. Shown at launch when there is no licence, and from
/// Settings when someone wants to move their licence to another Mac.
struct LicenseView: View {
    @ObservedObject var license: LicenseManager
    var onActivated: () -> Void

    @State private var key = ""
    @State private var busy = false

    private var isChecking: Bool {
        if case .checking = license.state { return true }
        return busy
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if license.isActive { activated } else { entry }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 44)
        }
        .frame(width: 520, height: 460)
    }

    // MARK: Not yet activated

    private var entry: some View {
        VStack(spacing: 18) {
            Spacer()
            StatusDot(verdict: .active, progress: 0.3, isHolding: true, diameter: 78)

            VStack(spacing: 8) {
                Text("Activate Still Here")
                    .font(Theme.rounded(23, weight: .bold))
                Text("Your licence key is in the email from checkout. Paste it below — this is the only time Still Here needs the internet.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextField("STILL-XXXX-XXXX-XXXX-XXXX", text: $key)
                .textFieldStyle(.plain)
                .font(Theme.numerals(14, weight: .medium))
                .multilineTextAlignment(.center)
                .padding(.vertical, 11)
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Theme.cardStroke, lineWidth: 1))
                .disabled(isChecking)
                .onSubmit(activate)

            if let error = license.lastError {
                Text(error)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.alert)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: activate) {
                Text(isChecking ? "Checking…" : "Activate")
                    .font(Theme.rounded(13.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
            }
            .buttonStyle(PrimaryButtonStyle(tint: Theme.live))
            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isChecking)

            Text("One licence covers one Mac. Moving to a new one takes two clicks in Settings.")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Spacer()
        }
    }

    // MARK: Already activated

    private var activated: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundStyle(Theme.live)

            VStack(spacing: 6) {
                Text("You're all set")
                    .font(Theme.rounded(22, weight: .bold))
                if case .licensed(let email) = license.state {
                    Text("Licensed to \(email)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                if case .grace(let email, let daysLeft) = license.state {
                    Text("Licensed to \(email)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Text("Still Here hasn't been able to reach the licence server. It keeps working for another \(daysLeft) days.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.slipping)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: onActivated) {
                Text("Start using Still Here")
                    .font(Theme.rounded(13.5, weight: .semibold))
                    .frame(width: 200, height: 36)
            }
            .buttonStyle(PrimaryButtonStyle(tint: Theme.live))
            .keyboardShortcut(.defaultAction)

            Spacer()
        }
    }

    private func activate() {
        busy = true
        Task {
            await license.activate(key: key)
            busy = false
            if license.isActive { key = "" }
        }
    }
}

/// The row in Settings that shows licence status and frees the Mac.
struct LicenseSettingsRow: View {
    @ObservedObject var license: LicenseManager
    @State private var confirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 12.5, weight: .medium))
                    Text(detail)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
            }

            if license.isActive {
                Button(confirming ? "Really deactivate?" : "Deactivate this Mac") {
                    if confirming {
                        Task { await license.deactivate() }
                        confirming = false
                    } else {
                        confirming = true
                    }
                }
                .buttonStyle(ChipButtonStyle(selected: false))
                .font(Theme.rounded(12, weight: .medium))
                .frame(height: 28)
            }
        }
        .padding(.vertical, 9)
    }

    private var title: String {
        switch license.state {
        case .licensed(let email), .grace(let email, _): return "Licensed to \(email)"
        case .lapsed: return "Licence needs attention"
        default: return "Not activated"
        }
    }

    private var detail: String {
        switch license.state {
        case .licensed:
            return "Activated on \(LicenseManager.deviceName). Deactivate here before moving to another Mac."
        case .grace(_, let days):
            return "Can't reach the licence server. Still Here keeps working for another \(days) days."
        case .lapsed(let reason):
            return reason
        default:
            return "Paste the key from your purchase email to activate."
        }
    }
}
