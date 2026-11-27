import SwiftUI
import SwiftData

extension TodayView {
    /// The day's promise when the big card has scrolled away: how many are kept and the streak, in one thin line.
    func compactBar(_ day: TodaySnapshot) -> some View {
        let done = day.doneCount
        let total = day.visible.count
        return HStack(spacing: 10) {
            Text("\(done) / \(total)")
                .scaledFont(.body, weight: .heavy)
                .foregroundStyle(done == total ? Theme.green : Theme.textPrimary)
            ThinBar(value: Double(done) / Double(max(total, 1)), color: done == total ? Theme.green : Theme.textPrimary)
            Label("\(day.streak)", systemImage: "flame.fill")
                .scaledFont(.caption, weight: .heavy)
                .foregroundStyle(day.streak > 0 ? Theme.orange : Theme.textTertiary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 40)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
        .padding(.horizontal, Theme.screenPadding)
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Dnešní slib \(done) z \(total), série \(String.days(day.streak))")
    }

    /// What else is still open today, always in sight under the next task: one tap on a chip makes it the main task
    /// above (the one with "Splnil jsem"), and the full cards follow right under this card.
    func upcoming(_ others: [TaskItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DALŠÍ NA DNES · \(others.count)").labelStyle()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(others) { task in
                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) { pinnedNext = task.uid }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: task.icon)
                                    .scaledFont(.body, weight: .semibold)
                                    .foregroundStyle(task.priority == .critical ? Theme.orange : Theme.textPrimary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(task.title)
                                        .scaledFont(.body, weight: .semibold)
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Text(task.deadline.map { String(localized: "do \($0.timeText)", bundle: .kept, locale: .kept) }
                                         ?? "\(task.plannedMinutes) min")
                                        .scaledFont(.caption)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 52)
                            .background(Theme.cardRaised)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(PillPressStyle())
                        .accessibilityHint("Udělá z něj hlavní úkol")
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    func header(now: Date, day: TodaySnapshot) -> some View {
        let streak = day.streak
        let atRisk = streakAtRisk(day, now: now)
        // The date shares a row with the flame and the bell (the bell in the corner, as on the other screens); the add button sits under them, across the width.
        // With larger text the date wraps or shrinks a little instead of pushing the bell and the flame to a row
        // of their own; only at the accessibility sizes do they stack.
        return VStack(alignment: .leading, spacing: 14) {
            if typeSize >= .accessibility1 {
                VStack(alignment: .leading, spacing: 12) {
                    dateBlock(now: now, atRisk: atRisk, streak: streak)
                    HStack(spacing: 12) {
                        Spacer()
                        flame(streak: streak, atRisk: atRisk)
                        NotificationBell()
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    dateBlock(now: now, atRisk: atRisk, streak: streak)
                        .layoutPriority(1)
                    Spacer(minLength: 0)
                    flame(streak: streak, atRisk: atRisk)
                        .fixedSize()
                    NotificationBell()
                        .fixedSize()
                }
            }
            HStack(spacing: 10) {
                addButton
                pointsButton
            }
        }
        .padding(.top, 8)
    }

    func dateBlock(now: Date, atRisk: Bool, streak: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("DNES").labelStyle()
            Text(now.longDayText)
                // Smaller than the title size so the date, the bell and the flame fit in one row.
                .scaledFont(24, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
            if atRisk {
                Text("Série zhasne o půlnoci")
                    .scaledFont(.caption, weight: .semibold)
                    .foregroundStyle(Theme.orange)
            } else if RestDays.contains(now) {
                Label("Odpočinkový den. Série čeká.", systemImage: "moon.zzz.fill")
                    .scaledFont(.caption, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    /// Days in a row at 80 % or better. Burns only while the streak is alive; on the evening of a day
    /// that would break it, it flickers faster and gutters. A new day in the streak makes it jump and spark.
    func flame(streak: Int, atRisk: Bool) -> some View {
        StreakFlame(streak: streak, atRisk: atRisk)
            .scaleEffect(flameJump ? 1.15 : 1)
            .overlay { SparkBurst(trigger: sparkTrigger) }
            .animation(.easeOut(duration: 0.4), value: streak)
            .onChange(of: streak) { old, new in
                guard new > old else { return }
                sparkTrigger += 1
                Haptics.medium()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) { flameJump = true }
                Task {
                    try? await Task.sleep(for: .seconds(0.3))
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { flameJump = false }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(streak == 0 ? "Série zatím nezačala, začni ji dnes"
                            : (atRisk ? "Série \(String.days(streak)), o půlnoci zhasne" : "Série \(String.days(streak))"))
    }

    var addButton: some View {
        Button {
            Haptics.light()
            editor = EditorRequest(date: .now)
        } label: {
            Label("PŘIDAT ÚKOL", systemImage: "plus")
                .scaledFont(.caption, weight: .heavy)
                .tracking(0.6)
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.cardRaised)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Přidat úkol")
    }

    /// The balance next to the add button; touching it opens the shop.
    var pointsButton: some View {
        let balance = PointsService.balance(tasks, purchases: purchases, diary: diary)
        return Button {
            Haptics.light()
            showsShop = true
        } label: {
            Label {
                Text(balance.formatted(.number.locale(.app)))
                    .contentTransition(.numericText())
            } icon: {
                Image(systemName: "star.fill").foregroundStyle(Theme.orange)
            }
            .scaledFont(.caption, weight: .heavy)
            .foregroundStyle(Theme.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Theme.cardRaised)
            .clipShape(Capsule())
            .animation(.easeOut(duration: 0.3), value: balance)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("Body: \(balance), otevřít obchod")
    }

    /// The streak is alive from earlier days, but today is still under the bar and the evening has come.
    func streakAtRisk(_ day: TodaySnapshot, now: Date) -> Bool {
        day.streak > 0 && now.minutesIntoDay >= Self.streakWarningFromMinutes
            && !RestDays.contains(now) && !day.scored.isEmpty && (day.productivity ?? 0) < ScoreEngine.Config.streakThreshold
    }

    /// Today's promise in one card: how much is kept, what comes next, and the way to start it.
    @ViewBuilder
    func todaysPromise(_ day: TodaySnapshot, now: Date) -> some View {
        if day.visible.isEmpty {
            emptyState
        } else {
            // A sealed promise that was taken out of the plan is gone from the list and cannot be done any more:
            // it shows as a broken promise of its own and does not hold the progress of what is left.
            let total = day.visible.count
            let done = day.doneCount
            let broken = day.scored.count - day.visible.count
            let open = day.critical + day.open
            // The user can pick which open task is the main one; otherwise it is the first.
            let next = open.first { $0.uid == pinnedNext } ?? open.first
            let allDone = done == total && broken == 0
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    ProgressRing(value: Double(done) / Double(total)) {
                        VStack(spacing: 0) {
                            Text("\(done)/\(total)")
                                .scaledFont(26, weight: .heavy)
                                .foregroundStyle(allDone ? Theme.green : Theme.textPrimary)
                                .contentTransition(.numericText())
                            Text("dodrženo")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(width: 104, height: 104)
                    VStack(alignment: .leading, spacing: 4) {
                        if let next {
                            Text("NA ŘADĚ").labelStyle()
                            Text(next.title)
                                .scaledFont(.heading, weight: .heavy)
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(2)
                            Text(next.deadline.map { "do \($0.timeText) · \(next.plannedMinutes) min" } ?? "\(next.plannedMinutes) min")
                                .scaledFont(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        } else {
                            Text(allDone ? "DEN DODRŽEN" : "HOTOVO").labelStyle(Theme.green)
                            Text(allDone ? "Takhle vypadá dodržené slovo." : "Zbytek je splněný.")
                                .scaledFont(.heading, weight: .heavy)
                                .foregroundStyle(Theme.textPrimary)
                        }
                        if broken > 0 || day.partialCount > 0 {
                            HStack(spacing: 8) {
                                if broken > 0 {
                                    Text("porušeno: \(broken)").scaledFont(.caption).foregroundStyle(Theme.red)
                                }
                                if day.partialCount > 0 {
                                    Text("částečně: \(day.partialCount)").scaledFont(.caption).foregroundStyle(Theme.orange)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                if let next {
                    if next.activeFocusSession == nil, next.category == .gym || next.usesFocus {
                        Button(next.category == .gym ? "ZAČÍT TRÉNINK" : "ZAČÍT FOCUS") {
                            if next.category == .gym {
                                _ = next.startFocusIfNeeded(in: context)
                                gymTimerTask = next
                            } else {
                                focusTask = next
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    } else if next.activeFocusSession != nil, next.category == .gym || next.usesFocus {
                        // A workout or focus left running in the background is one tap away, and so is stopping it.
                        HStack(spacing: 8) {
                            Button {
                                Haptics.light()
                                if next.category == .gym { gymTimerTask = next } else { focusTask = next }
                            } label: {
                                Label(next.category == .gym ? "POKRAČOVAT V TRÉNINKU" : "POKRAČOVAT VE FOCUSU",
                                      systemImage: "arrow.up.left.and.arrow.down.right")
                            }
                            .buttonStyle(PrimaryButtonStyle(color: Theme.green, textColor: Theme.onPrimary))
                            // Stopping the clock for a while, right here; ending is inside the timer and on the task card.
                            let held = next.category == .gym
                                ? next.activeFocusSession?.isHeld == true : next.activeFocusSession?.isPaused == true
                            Button {
                                Haptics.medium()
                                guard let session = next.activeFocusSession else { return }
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                    if next.category == .gym {
                                        GymActivityManager.setHold(!session.isHeld, task: next,
                                                                   rest: GymActivityManager.currentRest(in: context))
                                    } else {
                                        FocusView.togglePause(session, title: next.title)
                                    }
                                }
                            } label: {
                                Image(systemName: held ? "play.fill" : "pause.fill")
                                    .contentTransition(.symbolEffect(.replace))
                                    .scaledFont(.body, weight: .heavy)
                                    .foregroundStyle(held ? Theme.onPrimary : Theme.textPrimary)
                                    .frame(width: 52, height: 52)
                                    .background(held ? Theme.orange : Theme.cardRaised, in: RoundedRectangle(cornerRadius: 12))
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(PillPressStyle())
                            .sensoryFeedback(.impact(weight: .medium), trigger: held)
                            .accessibilityLabel(held ? (next.category == .gym ? "Spustit čas" : "Pokračovat ve focusu")
                                                     : (next.category == .gym ? "Zastavit čas" : "Pozastavit focus"))
                        }
                    } else if !next.requiresProof, next.category != .gym {
                        Button("SPLNIL JSEM") { confirmDone = next }
                            .buttonStyle(PrimaryButtonStyle(color: Theme.green, textColor: Theme.onPrimary))
                    }
                }
                let others = open.filter { $0.uid != next?.uid }
                if !others.isEmpty {
                    upcoming(others)
                }
            }
            .card()
            .overlay { SweepHighlight(trigger: allDone) }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radius)
                    .stroke(promiseFlash ?? .clear, lineWidth: 2)
                    .opacity(promiseFlash == nil ? 0 : 1)
                    .allowsHitTesting(false)
            }
            // The day slipping is a quiet red triangle in the corner of this card, not a card of its own:
            // the numbers it is about are right here. A tap says what is wrong. Last, so nothing covers it.
            .overlay(alignment: .topTrailing) {
                if isSlipping(day, now: now) {
                    SlippingBadge(message: slippingMessage(day))
                        .padding(10)
                }
            }
            .animation(.easeOut(duration: 0.3), value: done)
            .onChange(of: allDone) { old, new in
                if new && !old { Haptics.success() }
            }
            .onChange(of: broken) { old, new in
                guard new > old else { return }
                promiseFlash = Theme.red
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    withAnimation(.easeOut(duration: 0.4)) { promiseFlash = nil }
                }
            }
        }
    }
}
