import SwiftUI
import SwiftData

extension WeekView {
    var showsReviewLink: Bool { !showsNextWeek && plan?.tasks.isEmpty == false }

    var reviewLink: some View {
        NavigationLink {
            WeeklyReviewView(weekStart: weekStart)
        } label: {
            HStack {
                Text("PŘEHLED TÝDNE").labelStyle(Theme.textPrimary)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    var isSealedOrSealing: Bool { plan?.isCommitted == true || plan?.isSealing == true }

    func dayState(_ day: Date) -> WeekDayState {
        let items = tasksOn(day).filter(\.countsInScores)
        let now = Date.now
        if items.isEmpty {
            return RestDays.contains(day) || (isSealedOrSealing && tasksOn(day).isEmpty) ? .off : .empty
        }
        if items.allSatisfy(\.isDone) { return .kept }
        if day.endOfDay <= now { return .missed }
        if day.isSameDay(as: now) { return .today }
        return .pending
    }

    /// The ring with the week's score and the strip of days under it. Tapping either opens a day.
    var weekHero: some View {
        let states = days.map(dayState)
        let week = plan?.committableTasks ?? []
        let done = week.filter(\.isDone).count
        let value: String
        let caption: String
        if week.isEmpty {
            value = "0"
            caption = String(localized: "Naplánuj si týden", bundle: .kept, locale: .kept)
        } else if isSealedOrSealing {
            value = "\(done)/\(week.count)"
            caption = String(localized: "slibů splněno", bundle: .kept, locale: .kept)
        } else {
            value = "\(week.count)"
            caption = String(localized: "v plánu, zatím bez závazku", bundle: .kept, locale: .kept)
        }
        let selectedIndex = days.firstIndex { $0.isSameDay(as: shownDay) }
        return VStack(spacing: 18) {
            WeekRing(states: states, selected: selectedIndex, value: value, caption: caption) { index in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { selectedDay = days[index] }
            }
            .frame(maxWidth: .infinity)
            WeekDayStrip(days: days, states: states, selected: shownDay) { selectedDay = $0 }
        }
        .padding(.top, 4)
    }

    static let planMenuKey = "planMenu"

    /// One way in to every kind of planning, instead of three tiles.
    var planMenu: some View {
        let hasTasks = plan?.activeTasks.isEmpty == false
        return Menu {
            Button {
                Haptics.light()
                showsQuickPlan = true
            } label: {
                Label("Rychlé plánování", systemImage: "bolt.fill")
                Text("Jedna aktivita na víc dní")
            }
            Button {
                Haptics.light()
                editor = EditorRequest(date: max(Date.now, weekStart))
            } label: {
                Label("Jeden úkol", systemImage: "plus")
                Text("Čas, délka i deadline")
            }
            Button {
                Haptics.light()
                if planToCopy == nil { nothingToCopy = true } else { confirmsCopy = true }
            } label: {
                Label("Jako minule", systemImage: "doc.on.doc")
                Text("Týden \(weekStart.addingDays(-7).weekNumber) znovu")
            }
            if !resettableTasks.isEmpty {
                Divider()
                Button(role: .destructive) {
                    confirmsReset = true
                } label: {
                    Label("Začít plán znovu", systemImage: "arrow.counterclockwise")
                }
            }
        } label: {
            Label(hasTasks ? "PŘIDAT DO PLÁNU" : "NAPLÁNOVAT TÝDEN", systemImage: hasTasks ? "plus" : "calendar.badge.plus")
                .scaledFont(.body, weight: .heavy)
                .tracking(0.6)
                .foregroundStyle(hasTasks ? Theme.textPrimary : Theme.onPrimary)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(hasTasks ? Theme.card : Theme.textPrimary, in: Capsule())
                .overlay(Capsule().stroke(Theme.border, lineWidth: hasTasks ? 1 : 0))
                .contentShape(Capsule())
        }
        .buttonStyle(PillPressStyle())
        .flightFrame(WeekView.planMenuKey)
    }

    /// A small label beside the title: where the week stands with its seal.
    @ViewBuilder
    var statusChip: some View {
        if plan?.isCommitted == true {
            chip(String(localized: "Zapečetěno", bundle: .kept, locale: .kept), symbol: "checkmark.seal.fill", color: Theme.green)
        } else if plan?.isSealing == true {
            chip(String(localized: "Pečetí se", bundle: .kept, locale: .kept), symbol: "clock.fill", color: Theme.orange)
        } else if Date.now < weekStart.addingDays(7) {
            chip(String(localized: "Bez závazku", bundle: .kept, locale: .kept), symbol: "seal", color: Theme.orange)
        }
    }

    private func chip(_ text: String, symbol: String, color: Color) -> some View {
        Label(text, systemImage: symbol)
            .scaledFont(.caption, weight: .bold)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.14), in: Capsule())
            .fixedSize()
            .transition(.scale.combined(with: .opacity))
    }

    var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TÝDEN \(weekStart.weekNumber)").labelStyle()
                    Text("\(weekStart.dayMonthText) – \(weekStart.addingDays(6).dayMonthText)")
                        .scaledFont(.heading, weight: .bold)
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                statusChip
                NotificationBell(circled: true)
            }
            LiquidSegmented(options: [(false, "Tento týden"), (true, "Příští týden")],
                            selection: $showsNextWeek, accessibilityLabel: "Týden")
        }
    }

    /// The sealed week's details under the goals: how faithful the plan stayed, sharing, and the bet on yourself.
    func sealedCard(_ plan: WeeklyPlan) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("ZAPEČETĚNO", systemImage: "checkmark.seal.fill").labelStyle(Theme.textPrimary)
                    if let committedAt = plan.committedAt {
                        Text("Závazky: \(plan.committedTasks.count) · \(committedAt.stampText)")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
                if let share = SealedWeekShare(plan: plan) {
                    ShareLink(item: share, preview: SharePreview("Kept – týden \(share.weekNumber)",
                                                                 image: Image(systemName: "checkmark.seal.fill"))) {
                        Label("SDÍLET", systemImage: "square.and.arrow.up")
                            .scaledFont(.caption, weight: .bold)
                            .tracking(0.6)
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Theme.cardRaised)
                            .clipShape(Capsule())
                    }
                }
            }
            PerformanceBar(label: String(localized: "Dodržené sliby", bundle: .kept, locale: .kept), value: ScoreEngine.promisesKept(plan.tasks))
            promisesNote(plan)
            PerformanceBar(label: String(localized: "Věrnost plánu", bundle: .kept, locale: .kept), value: ScoreEngine.commitmentIntegrity(plan))
            SelfRewardProgress(plan: plan)
        }
        .card()
        .transition(.scale(scale: 0.94).combined(with: .opacity))
    }

    /// What the percentage is made of, so "0 %" next to green days is never a puzzle: only closed promises count,
    /// and what was done before the seal is not a promise.
    func promisesNote(_ plan: WeeklyPlan) -> some View {
        let now = Date.now
        let closed = plan.tasks.filter { $0.isCommitted && $0.isClosed(now) && $0.countsInScores }
        let kept = closed.filter(\.isDone).count
        let beforeSeal = plan.tasks.filter { !$0.isCommitted && !$0.isRemoved && $0.isDone }.count
        return VStack(alignment: .leading, spacing: 2) {
            Text(closed.isEmpty ? String(localized: "Zatím žádný uzavřený slib.", bundle: .kept, locale: .kept)
                 : String(localized: "Dodrženo \(kept) z \(closed.count) uzavřených slibů.", bundle: .kept, locale: .kept))
            if beforeSeal > 0 {
                Text("Hotové před zapečetěním (\(beforeSeal)) se do slibů nepočítají.")
            }
        }
        .scaledFont(.caption)
        .foregroundStyle(Theme.textSecondary)
        .padding(.top, -6)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// A rest day planned ahead keeps the streak alive. Two a month, so it stays a decision and not a loophole.
    func restDayButton(_ day: Date) -> some View {
        let isRest = RestDays.contains(day)
        return Button {
            switch RestDays.toggle(day) {
            case .set: Haptics.light()
            case .cleared: Haptics.light()
            case .limitReached: Haptics.warning(); restDayLimitHit = true
            case .inThePast: break
            }
        } label: {
            Image(systemName: isRest ? "moon.zzz.fill" : "moon.zzz")
                .scaledFont(.body, weight: .semibold)
                .foregroundStyle(isRest ? Theme.textPrimary : Theme.textTertiary)
                .frame(width: 36, height: 32)
        }
        .accessibilityLabel(isRest ? "Zrušit odpočinkový den" : "Označit jako odpočinkový den")
    }

    /// The open day as one card: its name, rest-day and add buttons, calendar events and the tasks.
    func daySection(_ day: Date) -> some View {
        let tasks = tasksOn(day)
        let isPast = day.endOfDay <= Date.now
        let isToday = day.isSameDay(as: .now)
        let isOff = dayState(day) == .off

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if isToday {
                        Text("DNES").labelStyle(Theme.orange)
                    }
                    Text(day.longDayText.capitalizedFirst)
                        .scaledFont(.body, weight: .bold)
                        .foregroundStyle(Theme.textPrimary)
                }
                if isOff {
                    Label("Volno", systemImage: "moon.zzz.fill")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if !isPast {
                    restDayButton(day)
                    Button {
                        Haptics.light()
                        editor = EditorRequest(date: day)
                    } label: {
                        Image(systemName: "plus")
                            .scaledFont(.body, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(Theme.cardRaised, in: Circle())
                    }
                    .buttonStyle(PillPressStyle())
                    .accessibilityLabel("Přidat úkol na \(day.longDayText)")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            let events = calendarEvents.filter { $0.start < day.endOfDay && $0.end > day.startOfDay }
            if !events.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(events) { event in
                        Label(event.summary, systemImage: "calendar")
                            .scaledFont(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
            if tasks.isEmpty {
                Divider().overlay(Theme.border)
                if isPast || isOff {
                    Text(isOff ? "Den volna, série nezhasne." : "Žádné závazky")
                        .scaledFont(.body)
                        .foregroundStyle(Theme.textTertiary)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .padding(.horizontal, 14)
                } else {
                    // An empty day invites the first task right where it would go.
                    Button {
                        Haptics.light()
                        editor = EditorRequest(date: day)
                    } label: {
                        Label("Přidat úkol na tento den", systemImage: "plus")
                            .scaledFont(.body, weight: .semibold)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .padding(.horizontal, 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                ForEach(tasks, id: \.id) { task in
                    Divider().overlay(Theme.border)
                    WeekTaskRow(task: task)
                        .flightFrame(task.uid.uuidString)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if task.status == .pending, !task.isMissed(.now) {
                                editor = EditorRequest(task: task)
                            } else {
                                detailTask = task
                            }
                        }
                }
            }
        }
        .card(padding: 0)
    }
}
