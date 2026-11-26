import SwiftUI
import SwiftData
import Charts

/// Personal performance report for one week. Computed from history every time, never stored.
struct WeeklyReviewView: View {
    @Query private var tasks: [TaskItem]
    @Query private var plans: [WeeklyPlan]
    @Query private var failures: [FailureRecord]
    @Query private var settingsList: [UserSettings]
    /// Rings start empty and fill when the card appears.
    @State private var ringsShown = false
    let weekStart: Date
    /// Drives the bars growing in when the report opens.
    @State private var chartProgress = 0.0
    @State private var reflection: ReflectionRequest?

    private static let daysInWeek = 7
    private static let truthGood = 0.8
    private static let truthPoor = 0.5

    private var now: Date { .now }
    private func closedTasks(in week: Date) -> [TaskItem] {
        tasks.filter { $0.scheduledDate.weekStart == week && $0.isClosed(now) && !$0.isRecovery && $0.countsInScores }
    }
    private var closed: [TaskItem] { closedTasks(in: weekStart) }
    private var weekFailures: [FailureRecord] { failures.filter { $0.taskDate.weekStart == weekStart } }
    private var weekPlans: [WeeklyPlan] { plans.filter { $0.weekStart == weekStart } }
    private var promisesKept: Double? { ScoreEngine.promisesKept(closed, now: now) }
    private var productivity: Double? { ScoreEngine.productivity(closed, now: now) }
    private var plannedCount: Int {
        tasks.filter { !$0.isRemoved && $0.scheduledDate >= weekStart && $0.scheduledDate < weekStart.addingDays(7) }.count
    }
    private var dayScores: [StatisticsService.DayScore] {
        StatisticsService.dailyScores(tasks: tasks, from: weekStart, days: Self.daysInWeek, now: now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                header
                if let plan = weekPlans.first {
                    SelfRewardResult(plan: plan)
                }
                if closed.isEmpty {
                    weekAhead
                    goalsCountdown
                } else {
                    counts
                    dayChart
                    highlights
                    excuses
                    patterns
                    selfCritique
                    truth
                    Button("SEBEREFLEXE A DENÍČEK") { reflection = ReflectionRequest(weekStart: weekStart) }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding(.horizontal, Theme.screenPadding)
            .padding(.bottom, 32)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .fullScreenCover(item: $reflection) { ReflectionView(weekStart: $0.weekStart) }
    }

    // MARK: Before anything is closed

    private var weekTasks: [TaskItem] {
        tasks.filter { !$0.isRemoved && $0.scheduledDate >= weekStart && $0.scheduledDate < weekStart.addingDays(7) }
    }

    /// The week ahead day by day: what is planned where, so gaps and crowded days show at a glance.
    private var weekAhead: some View {
        let days = (0..<Self.daysInWeek).map { weekStart.addingDays($0) }
        let byDay = Dictionary(grouping: weekTasks) { $0.scheduledDate.startOfDay }
        let busiest = max(days.map { byDay[$0]?.count ?? 0 }.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text("TVŮJ TÝDEN").labelStyle()
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days, id: \.self) { day in
                    let items = byDay[day.startOfDay] ?? []
                    let isToday = day.isSameDay(as: now)
                    let isPast = day.endOfDay <= now
                    VStack(spacing: 6) {
                        VStack(spacing: 4) {
                            ForEach(items.prefix(4)) { task in
                                Image(systemName: task.icon)
                                    .scaledFont(.caption)
                                    .foregroundStyle(task.isDone ? Theme.green : Theme.textPrimary)
                                    .frame(width: 30, height: 30)
                                    .background(Theme.cardRaised)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            if items.count > 4 {
                                Text("+\(items.count - 4)")
                                    .scaledFont(.caption, weight: .bold)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                            if items.isEmpty {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Theme.textTertiary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                    .frame(width: 30, height: 30)
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        Text(day.weekdayShortText.uppercased())
                            .scaledFont(.caption, weight: isToday ? .heavy : .semibold)
                            .foregroundStyle(isToday ? Theme.textPrimary : Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(isPast && items.isEmpty ? 0.5 : 1)
                }
            }
            .frame(height: CGFloat(min(busiest, 4)) * 34 + 30)
            Text(weekAheadNote(byDay: byDay, days: days))
                .scaledFont(.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    /// One observation about the plan: empty days ahead, or the busiest day.
    private func weekAheadNote(byDay: [Date: [TaskItem]], days: [Date]) -> String {
        if weekTasks.isEmpty {
            return String(localized: "Zatím je týden prázdný. Naplánuj si ho na obrazovce Týden a tady uvidíš, jak se plní.", bundle: .kept, locale: .kept)
        }
        let emptyAhead = days.filter { $0.endOfDay > now && (byDay[$0.startOfDay] ?? []).isEmpty }
        if !emptyAhead.isEmpty {
            let names = emptyAhead.map(\.weekdayShortText).joined(separator: ", ")
            return String(localized: "Volné dny: \(names). Klidně je nech na odpočinek, nebo tam něco doplň.", bundle: .kept, locale: .kept)
        }
        if let busiest = days.max(by: { (byDay[$0.startOfDay]?.count ?? 0) < (byDay[$1.startOfDay]?.count ?? 0) }) {
            return String(localized: "Nejnabitější den je \(busiest.weekdayText). Každý den něco, tak to má být.", bundle: .kept, locale: .kept)
        }
        return ""
    }

    /// Each weekly target as a ring that closes during the week, with the days left.
    @ViewBuilder
    private var goalsCountdown: some View {
        let settings = settingsList.first
        let goals = SuggestionService.goals(tasks: tasks, weekStart: weekStart, now: now) {
            settings?.weeklyTarget(for: $0) ?? $0.defaultWeeklyTarget
        }
        let minimum = settings?.minimumWeeklyTasks ?? UserSettings.defaultMinimumWeeklyTasks
        let doneCount = weekTasks.filter(\.isDone).count
        let daysLeft = max(0, Calendar.app.dateComponents([.day], from: now.startOfDay, to: weekStart.addingDays(7)).day ?? 0)
        if !goals.isEmpty || minimum > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("CÍLE TÝDNE").labelStyle()
                    Spacer()
                    Text(daysLeft == 1 ? "zbývá 1 den" : (2...4).contains(daysLeft) ? "zbývají \(daysLeft) dny" : "zbývá \(daysLeft) dní")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 14) {
                    if minimum > 0 {
                        ring(title: String(localized: "Aktivity", bundle: .kept, locale: .kept), symbol: "target", done: doneCount, target: minimum)
                    }
                    ForEach(goals) { goal in
                        ring(title: goal.category.title, symbol: goal.category.icon, done: goal.done, target: goal.target)
                    }
                }
            }
            .card()
            .onAppear { ringsShown = true }
        }
    }

    private func ring(title: String, symbol: String, done: Int, target: Int) -> some View {
        let value = target > 0 ? min(Double(done) / Double(target), 1) : 0
        let met = done >= target
        return VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Theme.cardRaised, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: ringsShown ? value : 0)
                    .stroke(met ? Theme.green : Theme.textPrimary, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.9).delay(0.15), value: ringsShown)
                Image(systemName: met ? "checkmark" : symbol)
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(met ? Theme.green : Theme.textPrimary)
            }
            .frame(width: 56, height: 56)
            Text("\(done) / \(target)")
                .scaledFont(.body, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
            Text(title)
                .scaledFont(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("TÝDEN \(weekStart.weekNumber) · \(weekStart.dayMonthText) – \(weekStart.addingDays(6).dayMonthText)")
                .labelStyle()
            // Nothing measured yet is said in words, never as a dash.
            if closed.isEmpty {
                Text("Týden teprve začíná.")
                    .scaledFont(.title, weight: .heavy)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.top, 8)
                Text(plannedCount > 0
                     ? String(localized: "V plánu máš \(plannedCount) úkolů. Přehled se naplní, jak je budeš plnit.", bundle: .kept, locale: .kept, comment: "Planned task count, with plural forms")
                     : String(localized: "Zatím tu nic není. Naplánuj si týden a přehled se začne plnit.", bundle: .kept, locale: .kept))
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let kept = promisesKept {
                Text(kept.percentText)
                    .scaledFont(72, weight: .heavy)
                    .foregroundStyle(Theme.textPrimary)
                Text("DODRŽENÉ SLIBY").labelStyle()
            } else {
                Text(productivity.percentText)
                    .scaledFont(72, weight: .heavy)
                    .foregroundStyle(Theme.textPrimary)
                Text("PRODUKTIVITA").labelStyle()
                Text("Dodržené sliby se počítají, až plán týdne odešleš.")
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 2)
            }
            if let current = promisesKept,
               let previous = ScoreEngine.promisesKept(closedTasks(in: weekStart.addingDays(-7)), now: now) {
                let delta = Int(((current - previous) * 100).rounded())
                Text("\(delta >= 0 ? "+" : "−")\(abs(delta)) % oproti minulému týdnu")
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(delta >= 0 ? Theme.green : Theme.red)
                    .padding(.top, 4)
            }
            // Only what has a value; an empty tile reads like an error.
            let integrity = weekPlans.first.flatMap(ScoreEngine.commitmentIntegrity)
            let showsProductivity = promisesKept != nil && productivity != nil
            if !closed.isEmpty, showsProductivity || integrity != nil {
                HStack(spacing: 10) {
                    if showsProductivity {
                        MetricTile(value: productivity.percentText, label: String(localized: "Produktivita", bundle: .kept, locale: .kept))
                    }
                    if let integrity {
                        MetricTile(value: integrity.percentText, label: String(localized: "Věrnost plánu", bundle: .kept, locale: .kept))
                    }
                }
                .padding(.top, 12)
            }
        }
    }

    private var counts: some View {
        let done = closed.filter(\.isDone)
        let late = done.filter { $0.status == .completedLate }.count
        let missed = closed.count - done.count
        return VStack(spacing: 10) {
            TileRow {
                MetricTile(value: "\(closed.count)", label: String(localized: "Celkem", bundle: .kept, locale: .kept))
                MetricTile(value: "\(done.count)", label: String(localized: "Splněno", bundle: .kept, locale: .kept))
                MetricTile(value: "\(missed)", label: String(localized: "Nesplněno", bundle: .kept, locale: .kept), color: missed > 0 ? Theme.red : Theme.textPrimary)
            }
            TileRow {
                MetricTile(value: "\(done.count - late)", label: String(localized: "Včas", bundle: .kept, locale: .kept))
                MetricTile(value: "\(late)", label: String(localized: "Pozdě", bundle: .kept, locale: .kept), color: late > 0 ? Theme.orange : Theme.textPrimary)
            }
        }
    }

    private var dayChart: some View {
        VStack(spacing: 10) {
            SectionLabel(text: String(localized: "Produktivita po dnech", bundle: .kept, locale: .kept))
            Chart(dayScores) { score in
                BarMark(x: .value("Den", score.day.weekdayShortText.uppercased()),
                        y: .value("Produktivita", (score.productivity ?? 0) * 100 * chartProgress))
                    .foregroundStyle(Theme.performanceColor(score.productivity))
                    .cornerRadius(3)
                    .annotation(position: .top) {
                        if let value = score.productivity {
                            Text("\(Int((value * 100).rounded()))")
                                .scaledFont(.caption, weight: .semibold)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
            }
            .chartYScale(domain: 0...110)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks { AxisValueLabel().foregroundStyle(Theme.textSecondary) }
            }
            .frame(height: 180)
            .card()
            .onAppear {
                withAnimation(.easeOut(duration: 0.7)) { chartProgress = 1 }
            }
        }
    }

    @ViewBuilder
    private var highlights: some View {
        let scored = dayScores.compactMap { score in score.productivity.map { (day: score.day, value: $0) } }
        let categories = StatisticsService.categoryPerformance(closed)
        let lost = Dictionary(grouping: closed.filter { $0.isLost(now) }) { FailureRecord.key(for: $0.title) }
        let mostFailed = lost.max { $0.value.count < $1.value.count }

        VStack(spacing: 10) {
            if scored.count >= 2, let best = scored.max(by: { $0.value < $1.value }),
               let worst = scored.min(by: { $0.value < $1.value }) {
                HStack(spacing: 10) {
                    highlight(String(localized: "Nejlepší den", bundle: .kept, locale: .kept), best.day.weekdayText.capitalizedFirst, best.value.percentText)
                    highlight(String(localized: "Nejhorší den", bundle: .kept, locale: .kept), worst.day.weekdayText.capitalizedFirst, worst.value.percentText)
                }
            }
            if categories.count >= 2, let best = categories.max(by: { $0.rate < $1.rate }),
               let worst = categories.min(by: { $0.rate < $1.rate }), best.category != worst.category {
                HStack(spacing: 10) {
                    highlight(String(localized: "Nejlepší kategorie", bundle: .kept, locale: .kept), best.category.title, best.rate.percentText)
                    highlight(String(localized: "Nejhorší kategorie", bundle: .kept, locale: .kept), worst.category.title, worst.rate.percentText)
                }
            }
            if let mostFailed, let title = mostFailed.value.first?.title {
                highlight(String(localized: "Nejčastěji nesplněný úkol", bundle: .kept, locale: .kept), title, String(localized: "\(mostFailed.value.count)× nesplněno", bundle: .kept, locale: .kept))
            }
        }
    }

    private func highlight(_ label: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .scaledFont(.caption, weight: .semibold)
                .tracking(0.4)
                .foregroundStyle(Theme.textSecondary)
            Text(value)
                .scaledFont(.heading, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .scaledFont(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .card(padding: 14)
    }

    @ViewBuilder
    private var excuses: some View {
        let counts = StatisticsService.excuseCounts(weekFailures)
        if !counts.isEmpty {
            VStack(spacing: 10) {
                SectionLabel(text: String(localized: "Tvoje výmluvy", bundle: .kept, locale: .kept))
                ExcuseList(counts: counts)
            }
        }
    }

    @ViewBuilder
    private var patterns: some View {
        let insights = PatternDetectionService.insights(tasks: closed, failures: weekFailures, plans: weekPlans, now: now)
        if !insights.isEmpty {
            VStack(spacing: 10) {
                SectionLabel(text: String(localized: "Zjištěné vzorce", bundle: .kept, locale: .kept))
                InsightList(insights: insights)
            }
        }
    }

    @ViewBuilder
    private var selfCritique: some View {
        let records = weekFailures.sorted { $0.date < $1.date }
        if !records.isEmpty {
            let repeated = StatisticsService.excuseCounts(weekFailures).first { $0.count >= 2 }
            VStack(spacing: 10) {
                SectionLabel(text: String(localized: "Tvoje vlastní slova", bundle: .kept, locale: .kept))
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(records) { record in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(record.taskDate.weekdayText.capitalizedFirst) · \(record.taskTitle)")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textSecondary)
                            Text("„\(record.critique)“")
                                .scaledFont(.body)
                                .foregroundStyle(Theme.textPrimary)
                        }
                    }
                    if let repeated {
                        Text("„\(repeated.reason.title)“ jsi jako důvod uvedl \(repeated.count)×. Pojmenoval jsi problém a stejně se opakoval.")
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.orange)
                    }
                }
                .card()
            }
        }
    }

    /// The single most important takeaway of the week, visually separated from the rest.
    private var truth: some View {
        let highValue = ScoreEngine.completionRate(closed.filter { $0.category.isHighValue })
        let rest = ScoreEngine.completionRate(closed.filter { !$0.category.isHighValue })
        let verdict = truthVerdict
        return VStack(alignment: .leading, spacing: 14) {
            Text("PRAVDA").labelStyle(verdict.color)
            if let rest {
                Text("Sport, čtení a ostatní jsi splnil na \(rest.percentText).")
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textPrimary)
            }
            if let highValue {
                Text("To nejdůležitější jsi splnil na \(highValue.percentText).")
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text(verdict.text)
                .scaledFont(.title, weight: .bold)
                .foregroundStyle(verdict.color)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(verdict.color.opacity(0.5), lineWidth: 1))
    }

    private var truthVerdict: (text: String, color: Color) {
        if ScoreEngine.isBusyNotProductive(closed, now: now) {
            return (String(localized: "Byl jsi aktivní. Nebyl jsi produktivní.", bundle: .kept, locale: .kept), Theme.red)
        }
        let kept = promisesKept ?? ScoreEngine.completionRate(closed) ?? 0
        let productive = productivity ?? 0
        if kept >= Self.truthGood, productive >= Self.truthGood {
            return (String(localized: "Dodržel jsi slovo.", bundle: .kept, locale: .kept), Theme.green)
        }
        if kept < Self.truthPoor {
            return (String(localized: "Většinu toho, co sis slíbil, jsi nedodržel.", bundle: .kept, locale: .kept), Theme.red)
        }
        return (String(localized: "Slušný týden. Rezervy znáš sám nejlíp.", bundle: .kept, locale: .kept), Theme.orange)
    }
}

struct ExcuseList: View {
    let counts: [StatisticsService.ExcuseCount]

    var body: some View {
        let maximum = counts.first?.count ?? 1
        VStack(spacing: 14) {
            ForEach(counts) { item in
                VStack(spacing: 6) {
                    HStack {
                        Text(item.reason.title)
                            .scaledFont(.body)
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("\(item.count)×")
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    ThinBar(value: Double(item.count) / Double(maximum), color: Theme.red)
                    if item.highValue > 0 {
                        Text("Z toho \(item.highValue)× u toho nejdůležitějšího.")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .card()
    }
}

struct InsightList: View {
    let insights: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(insights, id: \.self) { insight in
                Text(insight)
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }
}
