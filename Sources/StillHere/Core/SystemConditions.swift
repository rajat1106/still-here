import Foundation
import IOKit.ps
import AppKit
import Combine

/// The environmental facts that can pause a session: is the screen locked, are
/// we on battery, and how much of it is left.
final class SystemConditions: ObservableObject {
    @Published private(set) var isScreenLocked = false
    @Published private(set) var isOnBattery = false
    @Published private(set) var batteryPercent: Int? = nil

    private var timer: Timer?

    init() {
        refresh()
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(screenLocked),
                           name: NSNotification.Name("com.apple.screenIsLocked"), object: nil)
        center.addObserver(self, selector: #selector(screenUnlocked),
                           name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)

        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        timer?.invalidate()
        DistributedNotificationCenter.default().removeObserver(self)
    }

    @objc private func screenLocked() { isScreenLocked = true }
    @objc private func screenUnlocked() { isScreenLocked = false }

    func refresh() {
        refreshLockState()
        refreshPower()
    }

    private func refreshLockState() {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return }
        // `kCGSSessionOnConsoleKey` goes false at the login window and when the
        // screen is locked by another user session taking the console.
        if let onConsole = session["kCGSSessionOnConsoleKey"] as? Bool {
            let locked = session["CGSSessionScreenIsLocked"] as? Bool ?? false
            isScreenLocked = locked || !onConsole
        }
    }

    private func refreshPower() {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else {
            isOnBattery = false
            batteryPercent = nil
            return
        }

        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue()
                    as? [String: Any] else { continue }
            guard (info[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }

            let state = info[kIOPSPowerSourceStateKey] as? String
            isOnBattery = (state == kIOPSBatteryPowerValue)

            if let current = info[kIOPSCurrentCapacityKey] as? Int,
               let max = info[kIOPSMaxCapacityKey] as? Int, max > 0 {
                batteryPercent = Int((Double(current) / Double(max) * 100).rounded())
            }
            return
        }

        // No internal battery: a desktop Mac. Never treat that as "on battery".
        isOnBattery = false
        batteryPercent = nil
    }
}
