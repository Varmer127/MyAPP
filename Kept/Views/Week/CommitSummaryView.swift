import SwiftUI
import SwiftData

struct CommitSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [UserSettings]
    @Query private var allTasks: [TaskItem]
    let plan: WeeklyPlan

    private var minimum: Int {
        settingsList.first?.minimumWeeklyTasks(forWeekStarting: plan.weekStart) ?? UserSettings.defaultMinimumWeeklyTasks
    }
    /// A first week started mid-week has a smaller minimum, and says so.
    private var isShortFirstWeek: Bool {
        FirstWeek.daysCounted(weekStart: plan.weekStart, onboardedAt: settingsList.first?.onboardedAt) != nil
    }
    private var missingActivities: Int { max(0, minimum - tasks.count) }

    /// The minimum is a hard rule for a week planned ahead (up to the end of its Monday).
    /// A week that is already running can still be committed, with a warning.
    private var minimumBlocksCommit: Bool { PlanService.missesMinimum(plan, minimum: minimum) }

    /// Weekly targets the plan does not cover.
    private var shortfalls: [(category: TaskCategory, planned: Int, target: Int)] {
        let settings = settingsList.first
        return TaskCategory.allCases.compactMap { category in
            let target = settings?.weeklyTarget(for: category) ?? category.defaultWeeklyTarget
            let planned = tasks.filter { $0.category == category }.count
            return planned < target ? (category, planned, target) : nil
        }
    }

    /// Only what is still open becomes a commitment.
    private var tasks: [TaskItem] { plan.pledgeableTasks() }

    /// One line per activity, grouped by name like the table below, so an own activity is never lumped into "Ostatní".
    private var activityCounts: [(id: String, title: String, icon: String, count: Int)] {
        Dictionary(grouping: tasks) { $0.title.activityKey }.values.compactMap { group in
            group.first.map { (id: $0.title.activityKey, title: $0.title, icon: $0.icon, count: group.count) }
        }
        .sorted { lhs, rhs in
            let left = categoryOrder(lhs.id), right = categoryOrder(rhs.id)
            return left == right ? lhs.title.localizedCompare(rhs.title) == .orderedAscending : left < right
        }
    }

    private func categoryOrder(_ key: String) -> Int {
        let category = tasks.first { $0.title.activityKey == key }?.category ?? .other
        return TaskCategory.allCases.firstIndex(of: category) ?? 0
    }

    private var plannedText: String {
        let minutes = tasks.reduce(0) { $0 + $1.plannedMinutes }
        let rest = String(format: "%02d", minutes % 60)
        return String(localized: "Naplánováno \(minutes / 60) h \(rest) min", bundle: .kept, locale: .kept)
    }

    /// Days of this week with nothing at all on them: sealing makes them days off.
    private var freeDays: [Date] {
        let scheduled = Set(allTasks.map { $0.scheduledDate.startOfDay })
        return (0..<7).map { plan.weekStart.addingDays($0).startOfDay }.filter { !scheduled.contains($0) }
    }

    private var criticalCount: Int { tasks.filter { $0.priority == .critical }.count }
    /// Handing in has two steps: the plan, then the optional bet on yourself on its own screen.
    @State private var asksForBet = false

    var body: some View {
        ZStack {
            summary
            if asksForBet {
                SelfRewardStep(plan: plan,
                               onBack: { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { asksForBet = false } },
                               onSubmit: {
                                   PlanService.submit(plan)
                                   dismiss()
                               })
                    .transition(.move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .appAppearance()
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("TÝDEN \(plan.weekStart.weekNumber)").labelStyle()
                        Text("TENTO TÝDEN SE ZAVAZUJI K:")
                            .scaledFont(.title, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(activityCounts, id: \.id) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text("\(item.count)×")
                                    .scaledFont(.title, weight: .bold)
                                    .foregroundStyle(Theme.textPrimary)
                                    .frame(width: 48, alignment: .leading)
                                Label(item.title, systemImage: item.icon)
                                    .scaledFont(.heading)
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("PŘEHLED PO DNECH").labelStyle()
                        WeekPlanTable(tasks: tasks, weekStart: plan.weekStart)
                        if !freeDays.isEmpty {
                            Label {
                                Text("Volno: \(freeDays.map { $0.weekdayShortText.capitalizedFirst }.joined(separator: ", ")). Dny bez úkolů se po zapečetění označí jako volno a sérii nepřeruší.")
                                    .fixedSize(horizontal: false, vertical: true)
                            } icon: {
                                Image(systemName: "moon.zzz.fill")
                            }
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(tasks.count)")
                            .scaledFont(64, weight: .heavy)
                            .foregroundStyle(Theme.textPrimary)
                        Text("ZÁVAZKŮ CELKEM").labelStyle()
                        Text("\(plannedText) · kritické: \(criticalCount)")
                            .scaledFont(.body)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.top, 4)
                    }
                    if plan.committableTasks.count > tasks.count {
                        Text("Už uzavřené úkoly tohoto týdne: \(plan.committableTasks.count - tasks.count). Do závazku se nepočítají, jen do produktivity.")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if missingActivities > 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("POD MINIMEM").labelStyle(minimumBlocksCommit ? Theme.red : Theme.orange)
                            Text(isShortFirstWeek
                                 ? "Minimum pro tvůj zkrácený první týden: \(minimum). V plánu máš \(tasks.count), chybí \(missingActivities)."
                                 : "Minimum je \(minimum) aktivit týdně, v plánu máš \(tasks.count). Chybí \(missingActivities).")
                                .scaledFont(.body)
                                .foregroundStyle(Theme.textPrimary)
                            Text(minimumBlocksCommit
                                 ? "Dokud je nedoplníš, plánovač odeslat nejde."
                                 : "Týden už běží, takže plánovač odeslat můžeš i tak.")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    if !shortfalls.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("POD TÝDENNÍM CÍLEM").labelStyle(Theme.orange)
                            ForEach(shortfalls, id: \.category) { item in
                                Text("\(item.category.title): v plánu \(item.planned), cíl \(item.target)")
                                    .scaledFont(.body)
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                    }
                    let advice = PatternDetectionService.planningAdvice(planned: tasks, history: allTasks,
                                                                        weekStart: plan.weekStart)
                    if !advice.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("NEŽ SE ZAVÁŽEŠ").labelStyle(Theme.orange)
                            ForEach(advice, id: \.self) { line in
                                Text(line)
                                    .scaledFont(.body)
                                    .foregroundStyle(Theme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Label("ZAPEČETÍ SE ZA 60 MINUT", systemImage: "calendar.badge.clock").labelStyle(Theme.textPrimary)
                        Text("Plán odešleš do plánovače. Hodinu ho ještě můžeš měnit bez postihu, třeba když si vzpomeneš, co jsi zapomněl. Pak se zapečetí sám. Když máš jasno dřív, můžeš ho zapečetit i hned.")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Po zapečetění se každé odstranění, přesun nebo snížení úkolu zaznamená. Odstraněný úkol se dál počítá jako porušený slib.")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Theme.screenPadding)
                .padding(.top, 16)
            }
            VStack(spacing: 10) {
                Button("ODESLAT PLÁNOVAČ") {
                    Haptics.medium()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { asksForBet = true }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(minimumBlocksCommit)
                Button("JEŠTĚ NE") { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding(Theme.screenPadding)
        }
        .screenBackground()
    }
}
