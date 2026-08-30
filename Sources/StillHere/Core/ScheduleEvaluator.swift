import Foundation

/// Decides whether "right now" falls inside the user's working hours.
enum ScheduleEvaluator {
    /// - Note: handles windows that wrap past midnight, e.g. a 22:00–06:00 shift.
    static func isActive(at date: Date,
                         days: Weekdays,
                         startMinutes: Int,
                         endMinutes: Int,
                         calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = components.weekday,
              let hour = components.hour,
              let minute = components.minute else { return false }
        let nowMinutes = hour * 60 + minute

        if startMinutes == endMinutes { return false }

        if startMinutes < endMinutes {
            guard days.contains(weekdayComponent: weekday) else { return false }
            return nowMinutes >= startMinutes && nowMinutes < endMinutes
        }

        // Overnight window. The shift belongs to the day it started on, so an
        // early-morning slice counts against yesterday's checkbox.
        if nowMinutes >= startMinutes {
            return days.contains(weekdayComponent: weekday)
        }
        if nowMinutes < endMinutes {
            let yesterday = weekday == 1 ? 7 : weekday - 1
            return days.contains(weekdayComponent: yesterday)
        }
        return false
    }

    static func timeString(fromMinutes minutes: Int) -> String {
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let date = Calendar.current.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
