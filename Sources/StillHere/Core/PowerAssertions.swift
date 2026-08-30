import Foundation
import IOKit.pwr_mgt

/// Holds the IOKit power assertions that stop the screen and the Mac from
/// dozing off. These need no permission of any kind — they are the same public
/// API `caffeinate(8)` uses.
final class PowerAssertions {
    private var displayAssertion: IOPMAssertionID = IOPMAssertionID(0)
    private var systemAssertion: IOPMAssertionID = IOPMAssertionID(0)
    private var userActivityAssertion: IOPMAssertionID = IOPMAssertionID(0)

    private var holdsDisplay = false
    private var holdsSystem = false

    deinit { releaseAll() }

    func apply(display: Bool, system: Bool) {
        if display != holdsDisplay {
            display ? acquire(&displayAssertion,
                              type: kIOPMAssertionTypePreventUserIdleDisplaySleep,
                              reason: "Still Here is keeping the display awake")
                    : release(&displayAssertion)
            holdsDisplay = display
        }
        if system != holdsSystem {
            system ? acquire(&systemAssertion,
                             type: kIOPMAssertionTypePreventUserIdleSystemSleep,
                             reason: "Still Here is keeping this Mac awake")
                   : release(&systemAssertion)
            holdsSystem = system
        }
    }

    /// Tells power management a human is at the keyboard. This resets the
    /// display idle timer without synthesising an input event, so it works even
    /// when Accessibility has not been granted.
    func declareUserActivity() {
        IOPMAssertionDeclareUserActivity("Still Here" as CFString,
                                         kIOPMUserActiveLocal,
                                         &userActivityAssertion)
    }

    func releaseAll() {
        release(&displayAssertion)
        release(&systemAssertion)
        holdsDisplay = false
        holdsSystem = false
    }

    private func acquire(_ id: inout IOPMAssertionID, type: String, reason: String) {
        var newID = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(type as CFString,
                                                 IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                 reason as CFString,
                                                 &newID)
        if result == kIOReturnSuccess { id = newID }
    }

    private func release(_ id: inout IOPMAssertionID) {
        guard id != IOPMAssertionID(0) else { return }
        IOPMAssertionRelease(id)
        id = IOPMAssertionID(0)
    }
}
