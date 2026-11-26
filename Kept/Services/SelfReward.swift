import Foundation

/// A bet on yourself made while planning: keep at least a chosen share of the week's promises and you have earned
/// the reward you named. Measured exactly like "Dodržené sliby" on the week, so the two never disagree.
enum SelfReward {
    static let thresholds = [60, 70, 80, 90, 100]
    static let maxLength = 60

    enum State: Equatable {
        /// The week is still running; `kept` is the share kept so far, nil while nothing is closed.
        case running(kept: Double?)
        case earned(kept: Double)
        case missed(kept: Double?)
    }

    static func hasReward(_ plan: WeeklyPlan) -> Bool {
        !plan.rewardText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Nil when the week has no bet or was never sealed: an unsealed plan holds no promises to measure.
    static func state(_ plan: WeeklyPlan, now: Date = .now) -> State? {
        guard hasReward(plan), plan.isCommitted else { return nil }
        let kept = ScoreEngine.promisesKept(plan.tasks, now: now)
        guard now >= plan.weekEnd else { return .running(kept: kept) }
        if let kept, reaches(kept, plan.rewardThreshold) { return .earned(kept: kept) }
        return .missed(kept: kept)
    }

    /// Compared in whole percent, as shown, so 79.6 % counts as the 80 % on the screen.
    static func reaches(_ kept: Double, _ threshold: Int) -> Bool {
        percent(kept) >= threshold
    }

    static func percent(_ share: Double) -> Int { Int((share * 100).rounded()) }

    /// How much of their promises the user kept in the last few sealed weeks before `weekStart`, in whole percent,
    /// so the threshold can be picked against reality. Nil without such weeks.
    static func recentAverage(plans: [WeeklyPlan], before weekStart: Date, weeks: Int = 4, now: Date = .now) -> Int? {
        // Only weeks that are over: a running week would pull the average down for nothing.
        let shares = plans.filter { $0.isCommitted && $0.weekStart < weekStart && $0.weekEnd <= now }
            .sorted { $0.weekStart > $1.weekStart }
            .compactMap { ScoreEngine.promisesKept($0.tasks, now: now) }
            .prefix(weeks)
        guard !shares.isEmpty else { return nil }
        return percent(shares.reduce(0, +) / Double(shares.count))
    }
}
