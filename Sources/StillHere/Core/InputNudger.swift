import Foundation
import CoreGraphics
import AppKit

/// Synthesises the smallest possible piece of "activity".
///
/// Every path here posts a public `CGEvent`. Nothing is hidden from the user or
/// from macOS: the events show up in the system event stream exactly like real
/// ones, which is the whole point — that is the stream chat apps sample.
enum InputNudger {
    /// `kVK_F15`. macOS reserves keycodes for F13–F20 — leftovers from the
    /// Apple Extended Keyboard II — but no shipping keyboard has had an F15 key
    /// in decades. That is the point: the event is posted straight into the HID
    /// stream, so no physical key is involved, nothing can send it by accident,
    /// and essentially no software binds a shortcut to it.
    private static let phantomKeyCode: CGKeyCode = 113

    @discardableResult
    static func nudge(style: NudgeStyle) -> Bool {
        switch style {
        case .awakeOnly: return true
        case .ghostMouse: return ghostCursor()
        case .phantomKey: return phantomKey()
        }
    }

    /// Moves the cursor one point and immediately returns it to where it was.
    ///
    /// The round trip happens inside a single run-loop pass, so the cursor never
    /// visibly leaves its position — but the HID layer records two moves.
    private static func ghostCursor() -> Bool {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return false }
        let origin = currentCursorPosition()
        // Nudge toward the screen's interior so we never shove the cursor into
        // a hot corner or off the edge of the display.
        let dx: CGFloat = origin.x > 1 ? -1 : 1
        let stepped = CGPoint(x: origin.x + dx, y: origin.y)

        guard post(mouseMovedTo: stepped, source: source),
              post(mouseMovedTo: origin, source: source) else { return false }
        return true
    }

    private static func post(mouseMovedTo point: CGPoint, source: CGEventSource) -> Bool {
        guard let event = CGEvent(mouseEventSource: source,
                                  mouseType: .mouseMoved,
                                  mouseCursorPosition: point,
                                  mouseButton: .left) else { return false }
        event.post(tap: .cghidEventTap)
        return true
    }

    private static func phantomKey() -> Bool {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: phantomKeyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: phantomKeyCode, keyDown: false)
        else { return false }
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    /// `CGEvent` reports the cursor in the flipped, top-left-origin space that
    /// `CGEvent(mouseEventSource:)` expects, so prefer it. `NSEvent` is the
    /// fallback, converted against the primary screen — the one that defines
    /// the origin of the global coordinate space.
    private static func currentCursorPosition() -> CGPoint {
        if let location = CGEvent(source: nil)?.location { return location }
        let location = NSEvent.mouseLocation
        guard let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) else {
            return location
        }
        return CGPoint(x: location.x, y: primary.frame.maxY - location.y)
    }
}
