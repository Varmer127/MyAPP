import Foundation
import SwiftData

/// Points earned by keeping commitments, spent on a pass that cancels one commitment without penalty
/// or on buying back a broken streak.
/// The balance is derived from history every time, so undoing a completion also takes its points back.
enum PointsService {
    /// A fully kept weekly commitment; partial or late completion earns its share.
    static let perCommitment = 100
    /// A completed task that was added from one of the app's own suggestions.
    static let perSuggestion = 50
    static let passCost = 1000
    /// Buying back a broken streak, for every day that broke it.
    static let streakRepairCost = 500

    /// Everyone starts with this much, so the first pass is within reach.
    static let startingBalance = 750

    /// The most points that can be held. What is earned beyond it is lost, and the user is told every time.
    static let cap = 5000
    /// An earned bet on yourself: the week kept as promised also pays.
    static let rewardBonus = 100

    /// The balance and how many points the cap has swallowed so far, replayed from the same history.
    struct Ledger: Equatable {
        var balance: Int
        var lostToCap: Int
    }

    /// Points a task has earned so far.
    static func earned(by task: TaskItem) -> Int {
        guard task.isDone else { return 0 }
        if task.isCommitted {
            return Int((Double(perCommitment) * task.completionFactor).rounded())
        }
        return task.fromSuggestion ? perSuggestion : 0
    }

    /// Current balance: earnings, milestone bonuses, diary entries, shop purchases, spent passes and streak repairs replayed in time order, with the cap applied along the way.
    static func balance(_ tasks: [TaskItem], purchases: [PointsPurchase], diary: [DiaryEntry], now: Date = .now) -> Int {
        ledger(tasks, purchases: purchases, diary: diary, now: now).balance
    }

    static func ledger(_ tasks: [TaskItem], purchases: [PointsPurchase], diary: [DiaryEntry], now: Date = .now) -> Ledger {
        var events: [(date: Date, change: Int)] = purchases.map { ($0.date, -$0.cost) }
        events += DiaryService.pointEvents(diary)
        // Stakes held in bets and what came back from them.
        events += BetLedger.allEvents()
        for milestone in StreakService.milestones(tasks, now: now) {
            if let reachedOn = milestone.reachedOn {
                events.append((reachedOn, milestone.bonus))
            }
        }
        for task in tasks {
            let points = earned(by: task)
            if points > 0 {
                events.append((task.completedAt ?? task.scheduledDate, points))
            }
            if let redeemedAt = task.redeemedAt {
                events.append((redeemedAt, -passCost))
            }
        }
        // One charge per repaired day, however many tasks that day had.
        for day in Dictionary(grouping: tasks.filter { $0.streakRepairDay != nil }, by: \.streakRepairDay).values {
            if let repairedAt = day.compactMap(\.streakRepairedAt).min() {
                events.append((repairedAt, -streakRepairCost))
            }
        }
        for entry in EmptyDayRepairs.all {
            if let repairedAt = entry.repairedAt {
                events.append((repairedAt, -streakRepairCost))
            }
        }
        // Every earned bet on yourself pays once, when its week ends.
        var seenPlans = Set<PersistentIdentifier>()
        for plan in tasks.compactMap(\.plan) where seenPlans.insert(plan.persistentModelID).inserted {
            if case .earned = SelfReward.state(plan, now: now) {
                events.append((plan.weekEnd, rewardBonus))
            }
        }
        var ledger = Ledger(balance: startingBalance, lostToCap: 0)
        for event in events.sorted(by: { $0.date < $1.date }) {
            if event.change > 0 {
                let room = max(0, cap - ledger.balance)
                ledger.lostToCap += max(0, event.change - room)
                ledger.balance += min(event.change, room)
            } else {
                ledger.balance = max(0, ledger.balance + event.change)
            }
        }
        return ledger
    }

    static func unused(_ item: ShopItem, in purchases: [PointsPurchase]) -> Int {
        purchases.filter { $0.kind == item && $0.usedOn == nil }.count
    }

    /// Extra postponements bought for the current month.
    static func extraPostponements(_ purchases: [PointsPurchase], now: Date = .now) -> Int {
        purchases.filter { $0.kind == .extraPostpone && Calendar.app.isDate($0.date, equalTo: now, toGranularity: .month) }.count
    }

    static func canBuy(_ item: ShopItem, balance: Int, purchases: [PointsPurchase]) -> Bool {
        balance >= item.cost && item.maxStored.map { unused(item, in: purchases) < $0 } ?? true
    }

    /// Only a real weekly commitment that is still open can be cancelled with a pass.
    static func canRedeem(_ task: TaskItem, balance: Int, now: Date = .now) -> Bool {
        balance >= passCost && task.isCommitted && task.status == .pending && !task.isRemoved && !task.isMissed(now)
    }

    /// Cancels the commitment without penalty. It stays in the history as cancelled for points.
    static func redeem(_ task: TaskItem, now: Date = .now) {
        task.finishFocusSessions(at: now)
        task.redeemedAt = now
        task.status = .excused
    }
}
