import Foundation
import UserNotifications

/// The one notification this app ever sends: your timed session ran out.
enum Notifier {
    private static var isAuthorized = false

    static func prepare() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { granted, _ in
                isAuthorized = granted
            }
    }

    static func sessionFinished() {
        guard isAuthorized else { return }
        let content = UNMutableNotificationContent()
        content.title = "Session over"
        content.body = "Still Here has stopped. Your status is on its own again."
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
