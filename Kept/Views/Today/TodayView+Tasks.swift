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
            workoutPresets: settings?.workoutPresets ?? UserSettings.defaultWorkoutPresets,
            now: now,
            target: { settings?.weeklyTarget(for: $0) ?? $0.defaultWeeklyTarget }
        ).filter { !declined.contains($0.category.rawValue) }
    }

    @ViewBuilder
    func suggestionsSection(now: Date) -> some View {
        let declined = declinedToday(now)
        let suggestions = visibleSuggestions(now: now)
        if !suggestions.isEmpty {
            VStack(spacing: 10) {
                SectionLabel(text: String(localized: "Kept doporučuje", bundle: .kept, locale: .kept))
                ForEach(suggestions) { suggestion in
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Label(suggestion.category.suggestionTitle, systemImage: suggestion.category.icon)
                                .scaledFont(.heading, weight: .semibold)
                                .foregroundStyle(Theme.textPrimary)
                            Text(suggestion.reason)
                                .scaledFont(.caption)
                                .foregroundStyle(suggestion.isUrgent ? Theme.orange : Theme.textSecondary)
                            if let hint = suggestion.hint {
                                Text(hint)
                                    .scaledFont(.caption, weight: .semibold)
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            Text("+\(PointsService.perSuggestion) bodů za splnění")
                                .scaledFont(.caption, weight: .semibold)
                                .foregroundStyle(Theme.green)
                        }
                        HStack(spacing: 10) {
                            Button("PŘIDAT NA DNES") {
                                editor = EditorRequest(date: now, suggestion: suggestion.category)
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            Button("DNES NE") {
                                let all = declined.union([suggestion.category.rawValue])
                                withAnimation { declinedSuggestions = "\(now.daySeed):\(all.sorted().joined(separator: ","))" }
                            }
                            .buttonStyle(QuietButtonStyle())
                        }
                    }
                    .card()
                }
            }
        }
    }

    /// What was left open, so it does not pile up: only this week (and yesterday, on a Monday). The most recent day
    /// shows in full, older days of the week fold under it. Anything older stays counted as a miss without an
    /// explanation and simply stops asking.
    @ViewBuilder
    func unresolvedSection(_ day: TodaySnapshot, now: Date) -> some View {
        let since = min(now.weekStart, now.startOfDay.addingDays(-1))
        let recent = day.unresolved.filter { $0.scheduledDate >= since }
        if let latestDay = recent.first?.scheduledDate {
            let latest = recent.filter { $0.scheduledDate.isSameDay(as: latestDay) }
            let older = recent.filter { !$0.scheduledDate.isSameDay(as: latestDay) }
            VStack(spacing: 10) {
                section(String(localized: "Uzavři, co zůstalo otevřené · \(recent.count)", bundle: .kept, locale: .kept),
                        color: Theme.orange, tasks: latest, now: now)
                if !older.isEmpty {
                    Button {
                        Haptics.light()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { showsOlderUnresolved.toggle() }
                    } label: {
                        HStack(spacing: 8) {
                            Text(showsOlderUnresolved ? String(localized: "Skrýt starší", bundle: .kept, locale: .kept)
                                 : String(localized: "Starší z tohoto týdne · \(older.count)", bundle: .kept, locale: .kept))
                                .scaledFont(.body, weight: .semibold)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .scaledFont(.caption, weight: .bold)
                                .rotationEffect(.degrees(showsOlderUnresolved ? 180 : 0))
                        }
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 48)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PillPressStyle())
                    if showsOlderUnresolved {
                        section("", tasks: older, now: now)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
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
