import Foundation

/// Bought-back streak days that had no tasks at all, so there is no task to carry the mark.
/// A day with tasks is marked on its tasks (`TaskItem.streakRepairDay`); this holds only the empty ones.
enum EmptyDayRepairs {
    static let storageKey = "emptyDayRepairs"

    struct Entry: Codable, Equatable {
        let day: Date
        /// When it was bought back for points; nil when a streak insurance covered it.
        let repairedAt: Date?
    }

    nonisolated(unsafe) private static var cachedData: Data?
    nonisolated(unsafe) private static var cachedEntries: [Entry] = []

    static var all: [Entry] {
        let data = UserDefaults.standard.data(forKey: storageKey) ?? Data()
        if data != cachedData {
            cachedData = data
            cachedEntries = (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
        }
        return cachedEntries
    }

    static var days: Set<Date> { Set(all.map { $0.day.startOfDay }) }

    static func add(_ day: Date, repairedAt: Date?) {
        var entries = all.filter { $0.day.startOfDay != day.startOfDay }
        entries.append(Entry(day: day.startOfDay, repairedAt: repairedAt))
        UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: storageKey)
    }

    static func clearAll() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
