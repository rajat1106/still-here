import Foundation
import CoreGraphics

/// Reads the same number chat apps read.
///
/// Slack, Teams, Discord and friends all decide you are "away" from the system
/// HID idle timer — the seconds since the last real keyboard, mouse or trackpad
/// event. `kCGAnyInputEventType` is that timer. Everything else in this app
/// exists to keep this number small; this type is how we prove it worked.
enum IdleMonitor {
    private static let anyInput = CGEventType(rawValue: ~0)!

    /// Seconds since the last input event anywhere in the login session.
    static var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// The same reading restricted to real hardware, ignoring synthetic events.
    ///
    /// Comparing this against ``idleSeconds`` is how the dashboard can say
    /// "you have actually been away for 20 minutes" while still showing green.
    static var hardwareIdleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: anyInput)
    }
}

/// How a chat app would read you right now.
enum PresenceVerdict {
    case active
    case slipping(secondsLeft: TimeInterval)
    case away

    var isGreen: Bool {
        if case .away = self { return false }
        return true
    }
}

extension PresenceVerdict {
    /// - Parameters:
    ///   - idle: seconds since the last input event.
    ///   - threshold: seconds of stillness a chat app waits before flipping to away.
    static func evaluate(idle: TimeInterval, threshold: TimeInterval) -> PresenceVerdict {
        guard idle < threshold else { return .away }
        let warnAt = threshold * 0.6
        if idle >= warnAt { return .slipping(secondsLeft: threshold - idle) }
        return .active
    }
}
