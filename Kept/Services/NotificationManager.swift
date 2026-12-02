import Foundation
import SwiftData
import UserNotifications
import os

enum AppRoute: String {
    case today, planning, realityCheck, inbox
}

/// Receives notification taps and tells the UI where to go.
final class NotificationRouter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()
    static let routeKey = "route"

    @Published var route: AppRoute?

    /// When a notification last opened a particular screen; overviews then do not open by themselves on top of it.
    private(set) var specificRouteAt: Date?

    // The completion-handler forms on purpose: with the `async` forms the system's completion runs on a
    // background thread when the method returns, and UIKit aborts the app on every tapped notification.

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo[Self.routeKey] as? String
        let route = raw.flatMap(AppRoute.init(rawValue:)) ?? .today
        DispatchQueue.main.async {
            if route != .today { self.specificRouteAt = .now }
            self.route = route
            completionHandler()
        }
    }
}

/// iOS gives an app no background time to decide what to send, so nothing here is "live":
/// every call wipes the pending notifications and schedules the whole upcoming series again
/// from the current data. Completing a task therefore cancels the rest of its escalation.
@MainActor
enum NotificationManager {
    /// iOS keeps at most 64 pending local notifications per app.
    private static let maxPending = 60
    private static let prepLead: TimeInterval = 30 * 60
    private static let directDelay: TimeInterval = 15 * 60
    private static let overdueRepeats = 2
    /// Reminders about tasks without a deadline never come closer together than this, and never right next to a task's own reminder.
    private static let minimumNudgeGap = 90
    private static let nudgeClearance: TimeInterval = 40 * 60
    static let maxNudgesPerDay = 5
    private static let daysAhead = 2
    private static let briefDaysAhead = 3
    private static let failureWindowDays = 30
    private static let repeatedFailureCount = 3
    private static let weakPromisesKept = 0.6
    private static let focusEndID = "focus.end"
    private static let restEndID = "gym.rest"
    private static let reflectionHour = 18
    /// Saturday afternoon: late enough to know where the bet stands, early enough to still turn it around.
    private static let rewardNudgeMinutes = 16 * 60
    private static let savageHeadlineLevel = 3
    /// About what a banner shows in its two lines before cutting the text off.
    nonisolated static let bannerLength = 80
    private static let streakAtRiskHour = 20
    private static let sealWarningLead: TimeInterval = 10 * 60
    /// Days after the break and the hour at which the streak is brought up again. The last one is the goodbye.
    private static let streakFollowUps = [(day: 1, hour: 9), (day: 2, hour: 18), (day: 3, hour: 12), (day: 5, hour: 18), (day: 7, hour: 10)]

    private struct Planned {
        let id: String
        let date: Date
        let title: String
        let body: String
        let route: AppRoute
    }

    private static let logger = Logger(subsystem: "cz.philipstryka.kept", category: "notifications")

    private static var center: UNUserNotificationCenter { .current() }

    @discardableResult
    static func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Before the week ends: where the bet on yourself stands and what it needs, while there is still time.
    private static func rewardNudge(plans: [WeeklyPlan], now: Date) -> Planned? {
        guard let plan = plans.first(where: { $0.weekStart == now.weekStart }),
              case .running(let kept)? = SelfReward.state(plan, now: now) else { return nil }
        let date = time(rewardNudgeMinutes, on: plan.weekStart.addingDays(5))
        guard date > now else { return nil }
        let reward = plan.rewardText.trimmingCharacters(in: .whitespacesAndNewlines)
        let threshold = plan.rewardThreshold
        let percent = kept.map(SelfReward.percent)
        let onTrack = kept.map { SelfReward.reaches($0, threshold) } == true
        return Planned(
            id: "reward.\(plan.weekStart.weekNumber)", date: date,
            title: onTrack ? String(localized: "Odměna na dosah", bundle: .kept, locale: .kept)
                           : String(localized: "Odměna ještě není jistá", bundle: .kept, locale: .kept),
            body: onTrack
                ? String(localized: "\(reward): teď \(percent ?? 0) %, potřebuješ \(threshold) %. Udrž to do neděle.", bundle: .kept, locale: .kept)
                : String(localized: "\(reward): teď \(percent ?? 0) %, potřebuješ \(threshold) %. Víkend to ještě otočí.", bundle: .kept, locale: .kept),
            route: .planning)
    }

    static func reschedule(context: ModelContext, now: Date = .now) async {
        let planned = plan(context: context, now: now)
        // Only what is no longer planned is removed, then the plan is added (a request with the same identifier
        // replaces the old one). What stays planned is never absent in between, so being stopped half way costs
        // little, and removing first keeps the total under the system limit of pending notifications.
        // The running focus timer's end notification is never touched.
        let keep = Set(planned.map(\.id))
        let existing = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: existing.filter {
            !keep.contains($0) && $0 != focusEndID && $0 != restEndID
        })
        for item in planned {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            content.userInfo = [NotificationRouter.routeKey: item.route.rawValue]
            let parts = Calendar.app.dateComponents([.year, .month, .day, .hour, .minute, .second], from: item.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
        }
        // Only when and which kind: the texts hold task titles and the user's own reasons, so they never go to the log.
        let summary = planned.map { "\($0.date.stampText) [\($0.id.prefix(12))]" }.joined(separator: "\n")
        logger.info("Scheduled \(planned.count) notifications:\n\(summary, privacy: .private)")
    }

    static func scheduleFocusEnd(title: String, in seconds: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = String(localized: "Plánovaný čas je za tebou. Dokonči to, nebo si přidej pár minut.", bundle: .kept, locale: .kept)
        content.sound = .default
        content.userInfo = [NotificationRouter.routeKey: AppRoute.today.rawValue]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: focusEndID, content: content, trigger: trigger))
    }

    /// Tells the user the rest between sets is over, also with the screen locked.
    static func scheduleRestEnd(in seconds: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Pauza je u konce", bundle: .kept, locale: .kept)
        content.body = String(localized: "Další série čeká. Do toho!", bundle: .kept, locale: .kept)
        content.sound = .default
        content.userInfo = [NotificationRouter.routeKey: AppRoute.today.rawValue]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: restEndID, content: content, trigger: trigger))
    }

    /// Health recorded a gym workout that is not logged in the app yet.
    static func notifyWorkoutDetected(minutes: Int) async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Trénink ve Zdraví: \(minutes) min", bundle: .kept, locale: .kept)
        content.body = String(localized: "Zapiš si cviky a série, ať příště víš, co překonávat.", bundle: .kept, locale: .kept)
        content.sound = .default
        content.userInfo = [NotificationRouter.routeKey: AppRoute.today.rawValue]
        try? await center.add(UNNotificationRequest(identifier: "health.workout", content: content, trigger: nil))
    }

    static func cancelRestEnd() {
        center.removePendingNotificationRequests(withIdentifiers: [restEndID])
    }

    static func cancelFocusEnd() {
        center.removePendingNotificationRequests(withIdentifiers: [focusEndID])
    }

    /// Fires one sample of the chosen tone a few seconds from now.
    static func sendPreview(tone: NotificationTone) async {
        let content = UNMutableNotificationContent()
        // A made-up task shows how the tone sounds at its sharpest.
        let sample = String(localized: "Angličtina", bundle: .kept, locale: .kept)
        content.title = tone == .savage
            ? NotificationTemplates.pick(NotificationTemplates.punchlines, seed: Int.random(in: 0..<1000))
            : sample
        content.body = NotificationTemplates.taskMessage(
            level: tone.maxLevel, title: sample, time: Date.now.timeText, why: "",
            failures: 0, seed: Int.random(in: 0..<1000), namesTask: tone == .savage)
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "preview", content: content, trigger: trigger))
    }

    // MARK: Planning

    private static func plan(context: ModelContext, now: Date) -> [Planned] {
        let settings = UserSettings.current(in: context)
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let plans = (try? context.fetch(FetchDescriptor<WeeklyPlan>())) ?? []
        let failures = (try? context.fetch(FetchDescriptor<FailureRecord>())) ?? []

        var planned: [Planned] = []
        if settings.sundayRemindersEnabled {
            planned += sundayReminders(settings: settings, plans: plans, now: now)
        }
        let reflections = (try? context.fetch(FetchDescriptor<WeekReflection>())) ?? []
        let weekHasTasks = tasks.contains { $0.scheduledDate.weekStart == now.weekStart && !$0.isRemoved }
        if weekHasTasks, !reflections.contains(where: { $0.weekStart == now.weekStart }) {
            planned.append(Planned(
                id: "reflection", date: time(reflectionHour * 60, on: now.weekStart.addingDays(6)),
                title: String(localized: "Týden končí", bundle: .kept, locale: .kept), body: String(localized: "Jak se ti dařilo? Pár řádků do deníčku a týden je uzavřený.", bundle: .kept, locale: .kept),
                route: .today))
        }
        if let bet = rewardNudge(plans: plans, now: now) {
            planned.append(bet)
        }
        for sealing in plans {
            guard let sealDate = sealing.sealDate else { continue }
            let week = sealing.weekStart.weekNumber
            planned.append(Planned(id: "seal.warning.\(week)", date: sealDate.addingTimeInterval(-sealWarningLead),
                                   title: String(localized: "Za 10 minut se plán zapečetí", bundle: .kept, locale: .kept),
                                   body: String(localized: "Týden \(week): poslední chvíle na změny bez postihu.", bundle: .kept, locale: .kept), route: .planning))
            // What is announced has to be what will really happen at that moment.
            let seals = PlanService.willSeal(sealing, minimum: settings.minimumWeeklyTasks)
            planned.append(Planned(
                id: "seal.\(week)", date: sealDate, title: seals ? String(localized: "Plán je zapečetěný", bundle: .kept, locale: .kept) : String(localized: "Plán se nezapečetil", bundle: .kept, locale: .kept),
                body: seals
                    ? String(localized: "Týden \(week) platí. Závazky: \(sealing.pledgeableTasks(sealDate).count). Teď už jen držet slovo.", bundle: .kept, locale: .kept)
                    : String(localized: "Týden \(week) nemá dost úkolů na minimum, vrátil se jako návrh. Doplň ho a odešli znovu.", bundle: .kept, locale: .kept),
                route: .planning))
        }
        if settings.morningBriefEnabled {
            planned += morningBriefs(settings: settings, tasks: tasks, now: now)
        }
        if settings.realityCheckEnabled {
            planned += realityChecks(settings: settings, tasks: tasks, now: now)
        }
        if settings.taskRemindersEnabled {
            planned += taskReminders(settings: settings, tasks: tasks, failures: failures, now: now)
            planned += dayNudges(settings: settings, tasks: tasks, now: now)
        }
        // The streak series reaches a week ahead and is what still speaks up when the app stays closed,
        // so it is never the part that gets cut by the pending limit.
        let streak = settings.streakRemindersEnabled
            ? streakReminders(settings: settings, tasks: tasks,
                              purchases: (try? context.fetch(FetchDescriptor<PointsPurchase>())) ?? [],
                              diary: (try? context.fetch(FetchDescriptor<DiaryEntry>())) ?? [], now: now)
                .filter { $0.date > now && !BreakMode.contains($0.date) } : []
        // During a holiday or illness break Kept stays quiet, streak reminders included.
        var upcoming = planned.filter { $0.date > now && !BreakMode.contains($0.date) }
        // A day reminder that would land next to a task's own reminder is dropped: one of them is enough.
        let taskTimes = upcoming.filter { !$0.id.hasPrefix("nudge.") }.map(\.date)
        upcoming.removeAll { item in
            item.id.hasPrefix("nudge.") && taskTimes.contains { abs($0.timeIntervalSince(item.date)) < nudgeClearance }
        }
        let rest = upcoming.sorted { $0.date < $1.date }.prefix(maxPending - streak.count)
        return (rest + streak).sorted { $0.date < $1.date }
    }

    /// A warning on the evening the streak is about to break, then a thinning series of reminders after it did.
    /// Everything is planned as if nothing more got done; finishing the day reschedules and removes it.
    private static func streakReminders(settings: UserSettings, tasks: [TaskItem], purchases: [PointsPurchase],
                                        diary: [DiaryEntry], now: Date) -> [Planned] {
        let current = ScoreEngine.dayStreak(tasks, now: now)
        // A waiting insurance will catch the next bad day, so there is nothing to warn about yet.
        if current > 0, PointsService.unused(.streakInsurance, in: purchases) > 0 { return [] }
        let broken = StreakService.broken(tasks, now: now)
        let upcoming = StreakService.nextBreak(tasks, now: now)
        // A living streak breaks on the next unfinished day; a dead one is counted from the day it broke.
        let length = current > 0 ? current : (broken?.length ?? 0)
        guard let anchor = current > 0 ? upcoming : (broken?.brokenOn ?? upcoming) else { return [] }

        let tone = settings.tone
        let days = String.days(length)
        let seed = anchor.daySeed
        var planned: [Planned] = []
        if current > 0 {
            let body = NotificationTemplates.pick(NotificationTemplates.streakAtRisk[tone] ?? [], seed: seed)
            planned.append(Planned(id: "streak.risk", date: time(streakAtRiskHour * 60, on: anchor),
                                   title: String(localized: "Série v ohrožení", bundle: .kept, locale: .kept), body: body.replacingOccurrences(of: "{days}", with: days),
                                   route: .today))
        }
        // Buying back is only mentioned while it is really on offer: not turned down and affordable.
        let declined = UserDefaults.standard.double(forKey: StreakService.offerDismissedKey) == anchor.timeIntervalSince1970
        let canRepair = length >= StreakService.minimumRepairableStreak && !declined
            && PointsService.balance(tasks, purchases: purchases, diary: diary, now: now) >= PointsService.streakRepairCost
        for (index, step) in streakFollowUps.enumerated() {
            let title: String
            var body: String
            if index == 0 {
                // "Your streak of N days ended" only makes sense when there was one.
                guard length > 0 else { continue }
                title = String(localized: "Série skončila", bundle: .kept, locale: .kept)
                body = NotificationTemplates.pick(NotificationTemplates.streakLost[tone] ?? [], seed: seed)
                    .replacingOccurrences(of: "{days}", with: days)
            } else if index == streakFollowUps.count - 1 {
                title = String(localized: "Poslední připomínka", bundle: .kept, locale: .kept)
                body = NotificationTemplates.streakFinal[tone] ?? ""
            } else {
                let pool = NotificationTemplates.streakFollowUp[tone] ?? []
                title = String(localized: "Plamínek nehoří", bundle: .kept, locale: .kept)
                body = (pool.isEmpty ? "" : pool[min(index - 1, pool.count - 1)])
                    .replacingOccurrences(of: "{n}", with: "\(step.day)")
            }
            if canRepair, step.day <= StreakService.repairWindowDays {
                body += " " + (step.day == StreakService.repairWindowDays
                               ? NotificationTemplates.streakRepairLastDay : NotificationTemplates.streakRepairHint)
            }
            planned.append(Planned(id: "streak.\(step.day)", date: time(step.hour * 60, on: anchor.addingDays(step.day)),
                                   title: title, body: body, route: .today))
        }
        return planned
    }

    private static func time(_ minutes: Int, on day: Date) -> Date {
        day.startOfDay.addingTimeInterval(TimeInterval(minutes * 60))
    }

    private static func openTasks(_ tasks: [TaskItem], on day: Date) -> [TaskItem] {
        tasks.filter { $0.status == .pending && !$0.isRemoved && $0.scheduledDate.isSameDay(as: day) }
    }

    /// Hourly on the coming Sunday until next week's plan is committed.
    private static func sundayReminders(settings: UserSettings, plans: [WeeklyPlan], now: Date) -> [Planned] {
        let sunday = now.weekStart.addingDays(6)
        let nextWeek = now.weekStart.addingDays(7)
        let next = plans.first { $0.weekStart == nextWeek }
        guard next?.isCommitted != true, next?.isSealing != true,
              settings.sundayStartHour <= settings.sundayEndHour else { return [] }

        return (settings.sundayStartHour...settings.sundayEndHour).enumerated().map { index, hour in
            Planned(id: "sunday.\(hour)", date: time(hour * 60, on: sunday), title: String(localized: "Plán na příští týden", bundle: .kept, locale: .kept),
                    body: NotificationTemplates.sunday(tone: settings.tone, index: index), route: .planning)
        }
    }

    private static func morningBriefs(settings: UserSettings, tasks: [TaskItem], now: Date) -> [Planned] {
        (0..<briefDaysAhead).compactMap { offset in
            let day = now.startOfDay.addingDays(offset)
            let open = openTasks(tasks, on: day)
            guard !open.isEmpty else { return nil }

            // What the day holds, by name, the most important first: a count with zeros in it says nothing.
            let ordered = open.sorted { a, b in
                if (a.priority == .critical) != (b.priority == .critical) { return a.priority == .critical }
                return (a.deadline ?? .distantFuture) < (b.deadline ?? .distantFuture)
            }
            let shown = ordered.prefix(2).map(\.title)
            let more = ordered.count - shown.count
            var lines: [String]
            if more > 0 {
                lines = [String(localized: "Na dnes: \(shown.joined(separator: ", ")) a další \(more).", bundle: .kept, locale: .kept)]
            } else if shown.count == 2 {
                lines = [String(localized: "Na dnes: \(shown[0]) a \(shown[1]).", bundle: .kept, locale: .kept)]
            } else {
                lines = [String(localized: "Na dnes: \(shown[0]).", bundle: .kept, locale: .kept)]
            }
            if let first = ordered.compactMap({ task in task.deadline.map { (task, $0) } }).min(by: { $0.1 < $1.1 }) {
                lines.append(shown.contains(first.0.title)
                             ? String(localized: "První termín v \(first.1.timeText).", bundle: .kept, locale: .kept)
                             : String(localized: "První termín v \(first.1.timeText): \(first.0.title).", bundle: .kept, locale: .kept))
            }
            // Only today's brief can honestly refer to how yesterday went. Its number goes to the title,
            // and the sentence only when it still fits the two lines a banner shows.
            var title = String(localized: "Dobré ráno", bundle: .kept, locale: .kept)
            if offset == 0 {
                let yesterday = tasks.filter { $0.scheduledDate.isSameDay(as: day.addingDays(-1)) }
                let morning = NotificationTemplates.morning(
                    yesterday: ScoreEngine.productivity(yesterday, now: now), seed: day.daySeed)
                if let percent = morning.percent {
                    title = String(localized: "Dobré ráno · včera \(percent) %", bundle: .kept, locale: .kept)
                }
                if (lines + [morning.sentence]).joined(separator: " ").count <= bannerLength {
                    lines.append(morning.sentence)
                }
            }
            return Planned(id: "brief.\(offset)", date: time(settings.morningBriefMinutes, on: day),
                           title: title, body: lines.joined(separator: " "), route: .today)
        }
    }

    private static func realityChecks(settings: UserSettings, tasks: [TaskItem], now: Date) -> [Planned] {
        (0..<daysAhead).compactMap { offset in
            let day = now.startOfDay.addingDays(offset)
            let all = tasks.filter { !$0.isRemoved && $0.scheduledDate.isSameDay(as: day) }
            guard !all.isEmpty else { return nil }

            let done = all.filter(\.isDone).count
            let open = all.filter { $0.status == .pending }.count
            let body: String
            if offset == 0, done == all.count {
                body = String(localized: "Všechno hotovo, \(done) z \(all.count). Slovo platí.", bundle: .kept, locale: .kept)
            } else if offset == 0 {
                body = String(localized: "Hotovo \(done) z \(all.count), zbývá \(open). Ještě je čas to uzavřít.", bundle: .kept, locale: .kept)
            } else {
                body = NotificationTemplates.pick(NotificationTemplates.realityCheck[settings.tone] ?? [], seed: day.daySeed)
                    .replacingOccurrences(of: "{n}", with: "\(all.count)")
            }
            return Planned(id: "reality.\(offset)", date: time(settings.realityCheckMinutes, on: day),
                           title: String(localized: "Večerní bilance", bundle: .kept, locale: .kept), body: body, route: .realityCheck)
        }
    }

    /// Reminders about the tasks that have no deadline, spread evenly over the day within the user's limits.
    /// A task with a deadline has its own reminders; one added by quick plan has none, so these are its only voice.
    private static func dayNudges(settings: UserSettings, tasks: [TaskItem], now: Date) -> [Planned] {
        let span = settings.nudgeToMinutes - settings.nudgeFromMinutes
        guard settings.nudgesPerDay > 0, span >= minimumNudgeGap else { return [] }
        let count = min(settings.nudgesPerDay, maxNudgesPerDay, max(1, span / minimumNudgeGap - 1))
        let pool = NotificationTemplates.dayNudge[settings.tone] ?? []
        let minutes = (1...count).map { settings.nudgeFromMinutes + (span * $0 / (count + 1)) / 5 * 5 }

        return (0..<daysAhead).flatMap { offset -> [Planned] in
            let day = now.startOfDay.addingDays(offset)
            let open = openTasks(tasks, on: day).filter { $0.deadline == nil }.count
            guard open > 0 else { return [] }
            return minutes.map { minute in
                // The wording follows the time of day, not the position in the series.
                let level = minute < 13 * 60 ? 0 : (minute < 17 * 60 ? 1 : 2)
                let body = pool.isEmpty ? "" : pool[min(level, pool.count - 1)]
                let title = settings.tone == .savage
                    ? NotificationTemplates.pick(NotificationTemplates.punchlines, seed: day.daySeed &+ minute)
                    : [String(localized: "Dnešní plán", bundle: .kept, locale: .kept), String(localized: "Odpolední kontrola", bundle: .kept, locale: .kept), String(localized: "Večer se blíží", bundle: .kept, locale: .kept)][level]
                return Planned(id: "nudge.\(offset).\(minute)", date: time(minute, on: day), title: title,
                               body: body.replacingOccurrences(of: "{n}", with: "\(open)"), route: .today)
            }
        }
    }

    /// Per-task escalation series for today and tomorrow.
    private static func taskReminders(settings: UserSettings, tasks: [TaskItem],
                                      failures: [FailureRecord], now: Date) -> [Planned] {
        let since = now.startOfDay.addingDays(-failureWindowDays)
        let recentFailures = Dictionary(grouping: failures.filter { $0.date >= since }, by: \.titleKey)
        let weekTasks = tasks.filter { $0.scheduledDate.weekStart == now.weekStart }
        let promisesAreWeak = (ScoreEngine.promisesKept(weekTasks, now: now) ?? 1) < weakPromisesKept

        return (0..<daysAhead).flatMap { offset -> [Planned] in
            openTasks(tasks, on: now.startOfDay.addingDays(offset)).flatMap { task -> [Planned] in
                let failureCount = recentFailures[FailureRecord.key(for: task.title)]?.count ?? 0
                var boost = 0
                if task.scoringPriority == .critical { boost += 1 }
                if failureCount >= repeatedFailureCount { boost += 1 }
                if promisesAreWeak { boost += 1 }

                return steps(for: task, settings: settings).map { step in
                    // Preparation and start stay factual; later steps sharpen with the boosts, capped by the tone.
                    let level = step.level <= 1 ? step.level : min(settings.tone.maxLevel, step.level + boost)
                    // The first two steps use the user's own plan for starting, when there is one.
                    // The task's name is the title. In the savage tone the escalated steps lead with a punchline
                    // instead, and the task is named in the body.
                    let headline = settings.tone == .savage && level >= savageHeadlineLevel
                    let body = !task.cue.isEmpty && level <= 1
                        ? NotificationTemplates.cueMessage(level: level, cue: task.cue)
                        : NotificationTemplates.taskMessage(
                            level: level, title: task.title, time: step.date.timeText, why: task.why,
                            failures: failureCount, seed: task.uid.hashValue &+ step.index, namesTask: headline)
                    let title = headline
                        ? NotificationTemplates.pick(NotificationTemplates.punchlines, seed: task.uid.hashValue &+ step.index &* 7)
                        : task.title
                    return Planned(id: "task.\(task.uid.uuidString).\(step.index)", date: step.date,
                                   title: title, body: body, route: .today)
                }
            }
        }
    }

    /// Base timeline of one task. A task without a deadline has no timeline of its own.
    private static func steps(for task: TaskItem, settings: UserSettings) -> [(index: Int, date: Date, level: Int)] {
        let duration = TimeInterval(task.plannedMinutes * 60)
        // Without a deadline there is no start time to remind about: the day's reminders speak for all such tasks at once,
        // so a plan of ten quick tasks cannot send ten notifications in the same minute.
        guard let deadline = task.deadline else { return [] }

        let start = deadline.addingTimeInterval(-duration)
        var steps: [(Int, Date, Int)] = [
            (0, start.addingTimeInterval(-prepLead), 0),
            (1, start, 1),
        ]
        if start.addingTimeInterval(directDelay) < deadline {
            steps.append((2, start.addingTimeInterval(directDelay), 2))
        }
        steps.append((3, deadline, 3))
        let gap = TimeInterval(settings.overdueRepeatMinutes * 60)
        for repeatIndex in 1...overdueRepeats {
            steps.append((3 + repeatIndex, deadline.addingTimeInterval(gap * Double(repeatIndex)), 4))
        }
        return steps
    }
}
