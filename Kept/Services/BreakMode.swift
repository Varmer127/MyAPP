import Foundation

/// A break for a holiday or an illness. Its days neither extend nor break the streak, open tasks in them stop
/// counting, and Kept stays quiet until it ends. Every break is kept, so the streak stays protected afterwards too.
enum BreakMode {
    static let storageKey = "breakPeriods"
    /// A break is for a holiday or an illness, not a way out of a whole season.
    static let maxDays = 30

    enum Reason: String, Codable, CaseIterable, Identifiable {
        case holiday, illness, other
        var id: String { rawValue }
        var title: String {
            switch self {
            case .holiday: String(localized: "Dovolená", bundle: .kept, locale: .kept)
            case .illness: String(localized: "Nemoc", bundle: .kept, locale: .kept)
            case .other: String(localized: "Jiný důvod", bundle: .kept, locale: .kept)
            }
        }
        var symbol: String {
            switch self {
            case .holiday: "beach.umbrella"
            case .illness: "cross.case"
            case .other: "pause.circle"
            }
        }
    }

    struct Period: Codable, Equatable {
        /// First and last day of the break, both start-of-day.
        var start: Date
        var end: Date
        var reason: Reason

        func contains(_ day: Date) -> Bool { (start...end).contains(day.startOfDay) }
        var days: [Date] {
            stride(from: 0, through: Calendar.app.dateComponents([.day], from: start, to: end).day ?? 0, by: 1)
                .map { start.addingDays($0) }
        }
    }

    nonisolated(unsafe) private static var cachedRaw: Data?
    nonisolated(unsafe) private static var cachedPeriods: [Period] = []
    nonisolated(unsafe) private static var cachedDays: Set<Date> = []

    static var all: [Period] {
        let raw = UserDefaults.standard.data(forKey: storageKey) ?? Data()
        if raw != cachedRaw {
            cachedRaw = raw
            cachedPeriods = (try? JSONDecoder().decode([Period].self, from: raw)) ?? []
            cachedDays = Set(cachedPeriods.flatMap(\.days))
        }
        return cachedPeriods
    }

    /// Every day of every break, for the streak.
    static var days: Set<Date> {
        _ = all
        return cachedDays
    }

    static func contains(_ day: Date) -> Bool { days.contains(day.startOfDay) }

    /// The break running today, or the next one already set.
    static func current(now: Date = .now) -> Period? {
        all.filter { $0.end >= now.startOfDay }.min { $0.start < $1.start }
    }

    static func isOnBreak(now: Date = .now) -> Bool {
        all.contains { $0.contains(now) }
    }

    /// Open tasks a break from `start` to `end` would stop counting.
    static func affected(_ tasks: [TaskItem], from start: Date, to end: Date) -> [TaskItem] {
        tasks.filter { task in
            task.status == .pending && !task.isRemoved
                && task.scheduledDate.startOfDay >= start.startOfDay && task.scheduledDate.startOfDay <= end.startOfDay
        }
    }

    /// Starts a break. A break cannot begin in the past, so it never rewrites a day that is already over.
    static func begin(from start: Date, to end: Date, reason: Reason, tasks: [TaskItem], now: Date = .now) {
        let start = max(start.startOfDay, now.startOfDay)
        let end = min(max(end.startOfDay, start), start.addingDays(maxDays - 1))
        for task in affected(tasks, from: start, to: end) {
            task.finishFocusSessions(at: now)
            task.status = .excused
            task.excusedForBreak = true
        }
        // A new break replaces one that has not started yet; breaks that ran stay as history.
        var periods = all.filter { $0.start < now.startOfDay }
        periods.append(Period(start: start, end: end, reason: reason))
        save(periods)
    }

    /// Ends the break today: today and the days after count again, and their tasks are open again.
    static func endNow(tasks: [TaskItem], now: Date = .now) {
        let today = now.startOfDay
        var periods = all
        for index in periods.indices where periods[index].end >= today {
            periods[index].end = today.addingDays(-1)
        }
        periods.removeAll { $0.end < $0.start }
        save(periods)
        for task in tasks where task.excusedForBreak && task.scheduledDate.startOfDay >= today {
            task.status = .pending
            task.excusedForBreak = false
        }
    }

    private static func save(_ periods: [Period]) {
        UserDefaults.standard.set((try? JSONEncoder().encode(periods)) ?? Data(), forKey: storageKey)
    }

    /// Only for tests and the developer reset.
    static func clearAll() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
