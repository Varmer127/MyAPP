import SwiftUI
import SwiftData

extension TodayView {
    func declinedToday(_ now: Date) -> Set<String> {
        let parts = declinedSuggestions.split(separator: ":", maxSplits: 1)
        guard parts.count == 2, parts[0] == "\(now.daySeed)" else { return [] }
        return Set(parts[1].split(separator: ",").map(String.init))
    }

    /// Today's suggestions without the ones declined for the day.
    func visibleSuggestions(now: Date) -> [Suggestion] {
        let declined = declinedToday(now)
        let settings = settingsList.first
        return SuggestionService.suggestions(
            tasks: tasks,
            now: now,
            target: { settings?.weeklyTarget(for: $0) ?? $0.defaultWeeklyTarget }
        ).filter { !declined.contains($0.category.rawValue) }
    }

    @ViewBuilder
    func suggestionsSection(now: Date) -> some View {
        let declined = declinedToday(now)
        let suggestions = visibleSuggestions(now: now)
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                // One quiet box: a line per suggestion, the points said once in the header.
                HStack {
                    SectionLabel(text: String(localized: "Do týdenních cílů", bundle: .kept, locale: .kept))
                    Spacer()
                    Text("+\(PointsService.perSuggestion) bodů za splnění")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(Theme.green)
                }
                VStack(spacing: 0) {
                    ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                        if index > 0 {
                            Divider().overlay(Theme.border).padding(.leading, 54)
                        }
                        suggestionRow(suggestion, now: now) {
                            Haptics.light()
                            let all = declined.union([suggestion.category.rawValue])
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                declinedSuggestions = "\(now.daySeed):\(all.sorted().joined(separator: ","))"
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .trailing)))
                    }
                }
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
            }
        }
    }

    /// Icon, name and a bar of the way to the weekly goal, then one round "+" to add it for today.
    /// "Not today" sits in a long press and a swipe-free context menu, so the row stays calm.
    private func suggestionRow(_ suggestion: Suggestion, now: Date, onDecline: @escaping () -> Void) -> some View {
        let goal = suggestion.goal
        let share = goal.target > 0 ? Double(goal.done) / Double(goal.target) : 0
        let color = suggestion.isUrgent ? Theme.orange : Theme.green
        return HStack(spacing: 12) {
            Image(systemName: suggestion.category.icon)
                .scaledFont(.heading)
                .foregroundStyle(suggestion.isUrgent ? Theme.orange : Theme.textSecondary)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(suggestion.category.suggestionTitle)
                        .scaledFont(.body, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 6)
                    Text("\(goal.done) / \(goal.target)")
                        .scaledFont(.caption, weight: .semibold)
                        .foregroundStyle(suggestion.isUrgent ? Theme.orange : Theme.textSecondary)
                        .monospacedDigit()
                }
                ThinBar(value: share, color: color)
                if suggestion.isUrgent {
                    Text("Dnes, nebo týdenní cíl nesplníš")
                        .scaledFont(.caption)
                        .foregroundStyle(Theme.orange)
                }
            }
            Button {
                Haptics.light()
                editor = EditorRequest(date: now, suggestion: suggestion.category)
            } label: {
                Image(systemName: "plus")
                    .scaledFont(.body, weight: .bold)
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.textPrimary))
                    .contentShape(Circle())
            }
            .buttonStyle(PillPressStyle())
            .accessibilityLabel("Přidat na dnes")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Dnes ne", systemImage: "xmark", action: onDecline)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text("Dnes ne"), onDecline)
    }

    /// What was left open, so it does not pile up: only this week (and yesterday, on a Monday). One day shows at a time;
    /// with several days, small day chips switch between them (the most recent first). Anything older stays counted
    /// as a miss without an explanation and simply stops asking.
    @ViewBuilder
    func unresolvedSection(_ day: TodaySnapshot, now: Date) -> some View {
        let since = min(now.weekStart, now.startOfDay.addingDays(-1))
        let recent = day.unresolved.filter { $0.scheduledDate >= since }
        let openDays = Array(Set(recent.map { $0.scheduledDate.startOfDay })).sorted(by: >)
        if let latest = openDays.first {
            let shown = unresolvedDay.flatMap { chosen in openDays.first { $0 == chosen } } ?? latest
            let tasks = recent.filter { $0.scheduledDate.isSameDay(as: shown) }
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    SectionLabel(text: openDays.count > 1
                                 ? String(localized: "Uzavři · \(recent.count)", bundle: .kept, locale: .kept)
                                 : shown.howDidItGoQuestion + (recent.count > 1 ? " · \(recent.count)" : ""),
                                 color: Theme.orange)
                    if openDays.count > 1 {
                        Spacer(minLength: 4)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(openDays, id: \.self) { openDay in
                                    dayChip(openDay, count: recent.filter { $0.scheduledDate.isSameDay(as: openDay) }.count,
                                            isOn: openDay == shown)
                                }
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
                unresolvedRows("", tasks: tasks, showsDay: false, now: now)
                    .id(shown)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
            .sensoryFeedback(.selection, trigger: shown)
        }
    }

    /// "St · 2": one day with open tasks; the chosen one is filled.
    private func dayChip(_ day: Date, count: Int, isOn: Bool) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { unresolvedDay = day }
        } label: {
            Text("\(day.weekdayShortText.capitalizedFirst) · \(count)")
                .scaledFont(.caption, weight: .bold)
                .monospacedDigit()
                .foregroundStyle(isOn ? Theme.onPrimary : Theme.textPrimary)
                .padding(.horizontal, 10)
                .frame(minHeight: 30)
                .background(isOn ? Theme.orange : Theme.cardRaised, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PillPressStyle())
        .accessibilityLabel(day.longDayText)
        .accessibilityValue(String(localized: "otevřené: \(count)", bundle: .kept, locale: .kept))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Tasks of earlier days still waiting for an answer, one quiet line each with ✗ and ✓.
    func unresolvedRows(_ title: String, tasks: [TaskItem], showsDay: Bool, now: Date) -> some View {
        VStack(spacing: 8) {
            if !title.isEmpty {
                SectionLabel(text: title, color: Theme.orange)
            }
            ForEach(tasks) { task in
                UnresolvedRow(task: task,
                              pattern: PatternDetectionService.shortWarning(for: task, tasks: self.tasks, failures: failures, now: now),
                              showsDay: showsDay,
                              onOpen: { detailTask = task },
                              onDone: { confirmDone = task },
                              onFail: { giveUp(on: task, now: now) })
                    .transition(.asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity),
                                            removal: .move(edge: .trailing).combined(with: .opacity)))
            }
        }
    }

    /// One task as the full card, with every action it has.
    func taskCard(_ task: TaskItem, now: Date) -> some View {
        TaskCard(
            task: task,
            now: now,
            warning: PatternDetectionService.warning(for: task, tasks: self.tasks, failures: failures, now: now),
            onTap: {
                if task.status == .pending, !task.isMissed(now) {
                    editor = EditorRequest(task: task)
                } else {
                    detailTask = task
                }
            },
            onDone: { confirmDone = task },
            onFail: { giveUp(on: task, now: now) },
            onFocus: {
                if task.category == .gym {
                    // The workout starts before the screen opens, so nothing on this screen
                    // changes under the opening animation.
                    _ = task.startFocusIfNeeded(in: context)
                    gymTimerTask = task
                } else {
                    focusTask = task
                }
            },
            onPartial: { partialTask = task },
            onStop: { stopTask = task }
        )
        // A closed task shrinks away and the card settles into "Uzavřené".
        .transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity),
                                removal: .scale(scale: 0.9).combined(with: .opacity)))
        .matchedTransitionSource(id: task.uid, in: zoom)
        .contextMenu {
            if task.canReopen(now: now) {
                Button("Změnit rozhodnutí") { withAnimation { task.reopen() } }
            }
        }
    }

    /// Today's open tasks folded to one line each (variant C + D): a tap unfolds the full card, a swipe right
    /// is "done", a swipe left is "won't make it". Only one task is unfolded at a time.
    func compactSection(_ title: String, tasks: [TaskItem], now: Date) -> some View {
        VStack(spacing: 8) {
            SectionLabel(text: title)
            ForEach(tasks) { task in
                Group {
                    if expandedTask == task.uid {
                        taskCard(task, now: now)
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    Haptics.light()
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { expandedTask = nil }
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .scaledFont(.caption, weight: .bold)
                                        .foregroundStyle(Theme.textSecondary)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PillPressStyle())
                                .accessibilityLabel("Sbalit")
                            }
                    } else {
                        CompactTaskRow(
                            task: task, now: now,
                            hasWarning: PatternDetectionService.warning(for: task, tasks: self.tasks, failures: failures, now: now) != nil,
                            onExpand: { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { expandedTask = task.uid } },
                            onDone: { confirmDone = task },
                            onFail: { giveUp(on: task, now: now) })
                        .contextMenu {
                            if task.canReopen(now: now) {
                                Button("Změnit rozhodnutí") { withAnimation { task.reopen() } }
                            }
                        }
                    }
                }
                .transition(.asymmetric(insertion: .scale(scale: 0.96).combined(with: .opacity),
                                        removal: .scale(scale: 0.9).combined(with: .opacity)))
            }
        }
    }

    func section(_ title: String, color: Color = Theme.textSecondary, tasks: [TaskItem], now: Date) -> some View {
        VStack(spacing: 10) {
            if !title.isEmpty {
                SectionLabel(text: title, color: color)
            }
            ForEach(tasks) { task in
                taskCard(task, now: now)
            }
        }
    }
}
