import Foundation
import SwiftData
import Testing
@testable import Kept

@MainActor
struct SelfRewardTests {
    /// Four of five promises kept is 80 %: enough for an 80 % bet, not for a 90 % one, and only once the week is over.
    @Test func theRewardIsEarnedAtTheThresholdOnceTheWeekIsOver() throws {
        let context = try Fixture.context()
        let plan = WeeklyPlan(weekStart: Fixture.now.weekStart)
        context.insert(plan)
        let tasks = (1...4).map { Fixture.task(day: $0) } + [Fixture.task(day: 4)]
        for task in tasks {
            task.plan = plan
            context.insert(task)
        }
        PlanService.commit(plan, at: Fixture.now)
        plan.rewardText = "Večer v kině"
        plan.rewardThreshold = 80

        #expect(SelfReward.state(plan, now: Fixture.now) == .running(kept: nil))
        for task in tasks.prefix(4) { task.markDone(at: task.scheduledDate.startOfDay.addingTimeInterval(10 * 3600)) }

        let afterWeek = plan.weekEnd.addingTimeInterval(3600)
        #expect(SelfReward.state(plan, now: afterWeek) == .earned(kept: 0.8))
        plan.rewardThreshold = 90
        #expect(SelfReward.state(plan, now: afterWeek) == .missed(kept: 0.8))
    }

    /// No reward named, or a plan never sealed, is no bet at all.
    @Test func noRewardOrNoSealMeansNoBet() throws {
        let context = try Fixture.context()
        let plan = WeeklyPlan(weekStart: Fixture.now.weekStart)
        context.insert(plan)
        plan.rewardText = "   "
        #expect(SelfReward.state(plan, now: Fixture.now) == nil)
        plan.rewardText = "Nové boty"
        #expect(SelfReward.state(plan, now: Fixture.now) == nil)
        #expect(SelfReward.reaches(0.796, 80))
        #expect(!SelfReward.reaches(0.794, 80))
    }
}

struct PointsCapTests {
    /// Points beyond the cap are not kept, but they are counted, so the app can say how many were lost.
    @Test func pointsOverTheCapAreCountedAsLost() {
        let tasks = (0..<50).map { offset -> TaskItem in
            let task = Fixture.task(day: -offset, done: true)
            task.isCommitted = true
            return task
        }
        let ledger = PointsService.ledger(tasks, purchases: [], diary: [], now: Fixture.now)
        #expect(PointsService.cap == 5000)
        #expect(ledger.balance == PointsService.cap)
        // Fifty days in a row also reach streak milestones, which pay too.
        let milestones = StreakService.milestones(tasks, now: Fixture.now).filter { $0.reachedOn != nil }.reduce(0) { $0 + $1.bonus }
        #expect(ledger.lostToCap == PointsService.startingBalance + 50 * PointsService.perCommitment + milestones - PointsService.cap)
    }
}

@MainActor
@Suite(.serialized)
struct BreakModeTests {
    /// Days of a holiday or illness break neither break nor extend the streak, and open tasks in them stop counting.
    @Test func aBreakKeepsTheStreakAndExcusesItsTasks() throws {
        BreakMode.clearAll()
        defer { BreakMode.clearAll() }
        // Kept days before, an empty miss during the break, and today kept.
        let before = Fixture.days(-6 ... -4)
        let missed = Fixture.task(day: -2)
        let today = Fixture.task(day: 0, done: true)
        let all = before + [missed, today]
        #expect(ScoreEngine.dayStreak(all, now: Fixture.now) == 1)

        // A break can only start today, so set the history by hand as if it had been started three days ago.
        let start = Fixture.now.startOfDay.addingDays(-3)
        let period = BreakMode.Period(start: start, end: start.addingDays(2), reason: .illness)
        UserDefaults.standard.set(try JSONEncoder().encode([period]), forKey: BreakMode.storageKey)
        #expect(BreakMode.contains(Fixture.now.addingDays(-2)))
        #expect(ScoreEngine.dayStreak(all, now: Fixture.now) == 4)

        // Starting a new break excuses open tasks in its days, ending it gives them back.
        let tomorrow = Fixture.task(day: 1)
        BreakMode.begin(from: Fixture.now, to: Fixture.now.addingDays(3), reason: .holiday, tasks: [tomorrow], now: Fixture.now)
        #expect(tomorrow.status == .excused && tomorrow.excusedForBreak)
        BreakMode.endNow(tasks: [tomorrow], now: Fixture.now)
        #expect(tomorrow.status == .pending && !tomorrow.excusedForBreak)
    }
}

@MainActor
struct GymUndoTests {
    /// A deleted set comes back into its exercise, and a deleted exercise comes back with all its sets and ticks.
    @Test func deletedSetsAndExercisesComeBack() throws {
        let context = try Fixture.context()
        let task = Fixture.task(category: .gym)
        context.insert(task)
        let log = ExerciseLog(name: "Dřep", weight: 0, reps: 0, sets: 0)
        log.task = task
        context.insert(log)
        for order in 0..<3 {
            let set = SetLog(order: order, weight: 80, reps: 8, isWarmup: false)
            set.isDone = order == 0
            set.log = log
            context.insert(set)
        }
        let undo = GymUndo()

        let second = log.orderedSets[1]
        undo.rememberSet(second)
        context.delete(second)
        try context.save()
        #expect(log.setLogs.count == 2)
        undo.restore(into: task, context: context)
        #expect(log.setLogs.count == 3)
        #expect(undo.pending == nil)

        undo.rememberExercises([log])
        context.delete(log)
        try context.save()
        #expect(task.exercises.isEmpty)
        undo.restore(into: task, context: context)
        #expect(task.exercises.count == 1)
        #expect(task.exercises.first?.setLogs.count == 3)
        #expect(task.exercises.first?.setLogs.filter(\.isDone).count == 1)
    }
}
