import Foundation
import ServiceManagement

/// Wraps `SMAppService` so the settings toggle can stay a plain `Bool`.
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// - Returns: the state the system actually ended up in, which may differ
    ///   from what was asked for if the user has denied it in Login Items.
    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            NSLog("Still Here: could not update login item — \(error.localizedDescription)")
        }
        return isEnabled
    }
}
