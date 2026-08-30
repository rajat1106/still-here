import Foundation
import ApplicationServices
import AppKit
import Combine

/// Tracks whether macOS will let us post synthetic input.
///
/// Posting a `CGEvent` into the HID tap requires the Accessibility permission.
/// `AXIsProcessTrusted()` is the documented way to ask, and we re-check it on
/// every activation because the user can revoke it at any moment in Settings.
final class PermissionManager: ObservableObject {
    enum State: Equatable {
        /// macOS has granted Accessibility and a nudge measurably reset the clock.
        case granted
        /// Never asked, or explicitly denied.
        case notGranted
        /// Granted on paper, but a nudge did not move the idle clock. Almost
        /// always means the permission entry is stale after an app update.
        case grantedButIneffective
    }

    @Published fileprivate(set) var state: State = .notGranted

    private var pollTimer: Timer?

    init() { refresh() }

    var isTrusted: Bool { AXIsProcessTrusted() }

    func refresh() {
        if isTrusted {
            if state != .grantedButIneffective { state = .granted }
        } else {
            state = .notGranted
        }
    }

    /// Records what actually happened after a nudge, so the UI can tell the
    /// truth instead of trusting a flag macOS sometimes leaves stale.
    func recordNudgeOutcome(idleDidReset: Bool) {
        guard isTrusted else {
            state = .notGranted
            return
        }
        state = idleDidReset ? .granted : .grantedButIneffective
    }

    /// Shows the standard macOS prompt with the "Open System Settings" button.
    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
        beginPollingForGrant()
    }

    func openSettingsPane() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
        beginPollingForGrant()
    }

    /// macOS sends no notification when Accessibility is granted, so poll
    /// briefly after we send the user to Settings and stop once it lands.
    private func beginPollingForGrant() {
        pollTimer?.invalidate()
        var elapsed = 0
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            elapsed += 1
            if self.isTrusted {
                self.state = .granted
                timer.invalidate()
            } else if elapsed > 180 {
                timer.invalidate()
            }
        }
    }
}

#if STILLHERE_SHOTS
extension PermissionManager {
    /// Screenshot support: pin the reported state regardless of real TCC.
    func forcePreviewState(_ newState: State) { state = newState }
}
#endif
