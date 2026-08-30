import Foundation

enum Format {
    /// `0:07`, `4:32`, `1:02:11`
    static func clock(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }

    /// `3h 14m`, `47m`, `0m` — for totals rather than countdowns.
    static func duration(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60
        if h > 0 { return m > 0 ? "\(h)h \(m)m" : "\(h)h" }
        if m > 0 { return "\(m)m" }
        return seconds > 0 ? "<1m" : "0m"
    }

    static func compactDuration(_ interval: TimeInterval) -> String {
        duration(max(0, Int(interval)))
    }

    static let weekdayInitial: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEEE"
        return f
    }()
}
