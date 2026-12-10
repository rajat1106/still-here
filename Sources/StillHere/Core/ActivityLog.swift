import Foundation
import Combine

/// A rolling 30-day tally of how long Still Here held the dot green.
///
/// Stored locally in `UserDefaults` and never transmitted anywhere — there is
/// this log never leaves the Mac.
final class ActivityLog: ObservableObject {
    private static let storageKey = "dailyHeldSeconds"
    private static let retainedDays = 30

    @Published fileprivate(set) var todaySeconds: Int = 0
    @Published fileprivate(set) var recent: [(day: Date, seconds: Int)] = []

    private var table: [String: Int] = [:]
    private let defaults: UserDefaults
    private var unsavedSeconds = 0

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        table = defaults.dictionary(forKey: Self.storageKey) as? [String: Int] ?? [:]
        prune()
        republish()
    }

    /// Called once a second while a session is actively holding presence.
    func addHeldSecond() {
        unsavedSeconds += 1
        todaySeconds += 1
        // Batch writes so we are not hitting `UserDefaults` every second.
        if unsavedSeconds >= 15 { flush() }
    }

    func flush() {
        guard unsavedSeconds > 0 else { return }
        let key = Self.keyFormatter.string(from: Date())
        table[key, default: 0] += unsavedSeconds
        unsavedSeconds = 0
        defaults.set(table, forKey: Self.storageKey)
        republish()
    }

    func clear() {
        table = [:]
        unsavedSeconds = 0
        defaults.removeObject(forKey: Self.storageKey)
        republish()
    }

    private func prune() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -Self.retainedDays, to: Date()) ?? Date()
        table = table.filter { key, _ in
            guard let date = Self.keyFormatter.date(from: key) else { return false }
            return date >= cutoff
        }
        defaults.set(table, forKey: Self.storageKey)
    }

    private func republish() {
        let todayKey = Self.keyFormatter.string(from: Date())
        todaySeconds = (table[todayKey] ?? 0) + unsavedSeconds

        let calendar = Calendar.current
        recent = (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            let key = Self.keyFormatter.string(from: day)
            var seconds = table[key] ?? 0
            if offset == 0 { seconds += unsavedSeconds }
            return (day, seconds)
        }
    }

    var weekSeconds: Int { recent.reduce(0) { $0 + $1.seconds } }
}

#if STILLHERE_SHOTS
extension ActivityLog {
    /// Fills the week bars with a believable shape for screenshots.
    func seedForPreview(_ dailySeconds: [Int], today: Int) {
        let calendar = Calendar.current
        recent = (0..<7).reversed().enumerated().compactMap { index, offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
            return (day, dailySeconds[index])
        }
        todaySeconds = today
    }
}
#endif
