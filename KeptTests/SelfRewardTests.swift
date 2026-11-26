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
