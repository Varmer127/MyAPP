import SwiftUI

struct TaskCard: View {
    let task: TaskItem
    let now: Date
    /// Failure-memory line shown when this task keeps being failed.
    var warning: String?
    var onTap: () -> Void = {}
    var onDone: () -> Void = {}
    var onFail: () -> Void = {}
    var onFocus: () -> Void = {}
    var onPartial: () -> Void = {}
    /// Stops the running timer without completing the task.
    var onStop: () -> Void = {}
    @Environment(\.modelContext) private var context

    private static let deadlineWarningWindow: TimeInterval = 3600

    private var isMissed: Bool { task.isMissed(now) }
    private var isOverdue: Bool { task.isOverdue(now) }
    private var isApproaching: Bool {
        guard task.status == .pending, let deadline = task.deadline else { return false }
        return now <= deadline && deadline.timeIntervalSince(now) <= Self.deadlineWarningWindow
    }

    private var isFocusing: Bool { task.status == .pending && task.activeFocusSession != nil }

    private var accent: Color {
        if task.isPartial { return Theme.orange }
        if task.isDone { return Theme.green }
        if isOverdue || task.status == .failed || task.status == .skipped { return Theme.red }
        if isApproaching || isFocusing { return Theme.orange }
        return .clear
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            badges
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    if task.isDone {
                        if task.isPartial {
                            Image(systemName: "circle.lefthalf.filled")
                                .foregroundStyle(Theme.orange)
                                .symbolEffect(.bounce, options: .nonRepeating, value: task.isDone)
                                .transition(.scale.combined(with: .opacity))
                        } else {
                            // Drawn with one stroke, like the check of the logo, when it was done just now.
                            DrawnCheck(isRecent: task.completedAt.map { Date.now.timeIntervalSince($0) < 4 } ?? false)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    Text(task.title)
                        .scaledFont(.heading, weight: .semibold)
                        .foregroundStyle(task.status == .pending ? Theme.textPrimary : Theme.textSecondary)
                    sealMark
                }
                HStack(spacing: 6) {
                    Image(systemName: task.icon)
                    Text(metadata)
                }
                .scaledFont(.caption)
                .foregroundStyle(Theme.textSecondary)
            }
            if let warning, task.status == .pending {
                Text(warning)
                    .scaledFont(.caption, weight: .medium)
                    .foregroundStyle(Theme.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if task.status == .pending {
                actions
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .overlay(alignment: .leading) {
            Rectangle().fill(accent).frame(width: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }

    @ViewBuilder
    private var badges: some View {
        let items = badgeItems
        if !items.isEmpty {
            HStack(spacing: 6) {
                ForEach(items, id: \.text) { Badge(text: $0.text, color: $0.color) }
            }
        }
    }

    private var badgeItems: [(text: String, color: Color)] {
        var items: [(String, Color)] = []
        switch task.status {
        case .completedLate: items.append((String(localized: "Pozdě", bundle: .kept, locale: .kept), Theme.orange))
        case .excused: items.append((task.excusedForBreak ? String(localized: "Pauza", bundle: .kept, locale: .kept)
                                                          : String(localized: "Zrušeno za body", bundle: .kept, locale: .kept), Theme.textSecondary))
        case .skipped: items.append((String(localized: "Přeskočeno", bundle: .kept, locale: .kept), Theme.red))
        case .failed: items.append((String(localized: "Nesplněno", bundle: .kept, locale: .kept), Theme.red))
        case .pending:
            if isMissed {
                items.append((String(localized: "Nesplněno: \(task.scheduledDate.weekdayText)", bundle: .kept, locale: .kept), Theme.red))
            } else if isOverdue {
                items.append((String(localized: "Po termínu \(overdueText)", bundle: .kept, locale: .kept), Theme.red))
            }
        case .completed: break
        }
        if task.isPartial {
            items.append((String(localized: "Částečně \(Int((task.completionShare * 100).rounded())) %", bundle: .kept, locale: .kept), Theme.orange))
        }
        if task.priority == .critical {
            items.append((TaskPriority.critical.badge, task.status == .pending ? Theme.textPrimary : Theme.textSecondary))
        } else if task.priority == .high {
            items.append((TaskPriority.high.badge, Theme.textSecondary))
        }
        if task.moveCount > 0 { items.append((String(localized: "Přesunuto", bundle: .kept, locale: .kept), Theme.textSecondary)) }
        if task.isAddedAfterCommitment { items.append((String(localized: "Přidáno později", bundle: .kept, locale: .kept), Theme.textSecondary)) }
        if task.isRecovery { items.append((String(localized: "Recovery", bundle: .kept, locale: .kept), Theme.orange)) }
        if task.requiresProof, task.status == .pending { items.append((String(localized: "Důkaz", bundle: .kept, locale: .kept), Theme.textSecondary)) }
        return items
    }

    private var overdueText: String {
        let minutes = max(Int(now.timeIntervalSince(task.dueDate) / 60), 1)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// A sealed promise carries the seal; one in a plan that is handed in and waiting for its seal carries it outlined.
    @ViewBuilder
    private var sealMark: some View {
        if task.isCommitted {
            Image(systemName: "checkmark.seal.fill")
                .scaledFont(.body)
                .foregroundStyle(Theme.textTertiary)
                .accessibilityLabel("Zapečetěný slib")
        } else if task.plan?.isSealing == true {
            Image(systemName: "checkmark.seal")
                .scaledFont(.body)
                .foregroundStyle(Theme.orange)
                .accessibilityLabel("Čeká na pečeť")
        }
    }

    private var metadata: String {
        var parts = [task.category.title, "\(task.shownMinutes) min"]
        if let deadline = task.deadline {
            parts.append(String(localized: "Deadline \(deadline.timeText)", bundle: .kept, locale: .kept))
        }
        if let workout = task.workoutSummary {
            parts.append(workout)
        }
        return parts.joined(separator: " · ")
    }

    /// The running focus timer, ticking right on the card. Tapping it opens the full-screen timer.
    private func liveTimer(_ session: FocusSession) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let remaining = session.remaining(at: timeline.date)
            let isOvertime = remaining < 0
            // Running over the plan is neutral, unless a deadline is set — then it means falling behind.
            let isBehind = isOvertime && task.deadline != nil
            let highlighted = session.isPaused || isBehind
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.isPaused ? "FOCUS POZASTAVEN" : (isBehind ? "NESTÍHÁŠ PLÁN" : (isOvertime ? "NAD PLÁN" : "FOCUS BĚŽÍ")))
                        .labelStyle(highlighted ? Theme.orange : Theme.textSecondary)
                    Text("\(isOvertime ? "+" : "")\(FocusView.clock(abs(remaining)))")
                        .scaledFont(34, weight: .heavy)
                        .monospacedDigit()
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                Button {
                    Haptics.medium()
                    onStop()
                } label: {
                    timerIcon("xmark", color: Theme.red)
                }
                .buttonStyle(PillPressStyle())
                .accessibilityLabel("Ukončit focus")
                Button {
                    FocusView.togglePause(session, title: task.title)
                } label: {
                    timerIcon(session.isPaused ? "play.fill" : "pause.fill")
                }
                .buttonStyle(.plain)
                timerIcon("arrow.up.left.and.arrow.down.right")
            }
            .padding(14)
            .background(Theme.cardRaised)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture(perform: onFocus)
        }
    }

    /// The running workout stopwatch: total time, or the current rest between sets.
    private func gymTimer(_ session: FocusSession) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let rest = session.pausedSince.map { timeline.date.timeIntervalSince($0) }
            let total = session.active(at: timeline.date) + session.paused(at: timeline.date)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.isHeld ? "ČAS STOJÍ" : (rest == nil ? "TRÉNINK BĚŽÍ" : "PAUZA"))
                        .labelStyle(rest == nil && !session.isHeld ? Theme.textSecondary : Theme.orange)
                    Text(FocusView.clock(rest ?? total))
                        .scaledFont(34, weight: .heavy)
                        .monospacedDigit()
                        .foregroundStyle(session.isHeld ? Theme.textSecondary : Theme.textPrimary)
                }
                Spacer()
                Button {
                    Haptics.medium()
                    onStop()
                } label: {
                    timerIcon("xmark", color: Theme.red)
                }
                .buttonStyle(PillPressStyle())
                .accessibilityLabel("Ukončit trénink")
                Button {
                    Haptics.medium()
                    GymActivityManager.setHold(!session.isHeld, task: task, rest: GymActivityManager.currentRest(in: context))
                } label: {
                    timerIcon(session.isHeld ? "play.fill" : "pause.fill", color: session.isHeld ? Theme.orange : Theme.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PillPressStyle())
                .accessibilityLabel(session.isHeld ? "Spustit čas" : "Zastavit čas")
                timerIcon("arrow.up.left.and.arrow.down.right")
            }
            .padding(14)
            .background(Theme.cardRaised)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture(perform: onFocus)
        }
    }

    private func timerIcon(_ name: String, color: Color = Theme.textPrimary) -> some View {
        Image(systemName: name)
            .scaledFont(.body, weight: .semibold)
            .foregroundStyle(color)
            .frame(width: 44, height: 44)
            .background(Theme.card)
            .clipShape(Circle())
    }

    private var actions: some View {
        VStack(spacing: 10) {
            // With a focus timer the main action is to start working; DONE moves to the second row.
            let isGym = task.category == .gym
            let offersFocus = (task.usesFocus || isFocusing || isGym) && !isMissed
            if offersFocus {
                if let session = task.activeFocusSession {
                    if isGym {
                        gymTimer(session)
                    } else {
                        liveTimer(session)
                    }
                } else {
                    Button(isGym ? "SPUSTIT TRÉNINK" : "SPUSTIT FOCUS", action: onFocus)
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            HStack(spacing: 8) {
                // One clear main action. Partial and skipping cost one more tap, so giving up never looks
                // as easy as keeping your word. A missed task keeps both answers in sight: it has to be closed.
                if isMissed {
                    Button("SPLNIL JSEM POZDĚJI", action: onDone)
                        .buttonStyle(PrimaryButtonStyle(color: Theme.orange))
                    Button("NESPLNIL JSEM", action: onFail)
                        .buttonStyle(SecondaryButtonStyle(textColor: Theme.red))
                } else {
                    if offersFocus {
                        Button("SPLNIL JSEM", action: onDone)
                            .buttonStyle(SecondaryButtonStyle(textColor: Theme.green))
                    } else {
                        Button("SPLNIL JSEM", action: onDone)
                            .buttonStyle(PrimaryButtonStyle(color: Theme.green))
                    }
                    Menu {
                        Button("Splnil jsem jen část", systemImage: "circle.lefthalf.filled", action: onPartial)
                        Button("Dnes to nezvládnu", systemImage: "xmark", role: .destructive, action: onFail)
                    } label: {
                        Image(systemName: "ellipsis")
                            .scaledFont(.heading, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 54, height: 50)
                            .background(Theme.cardRaised)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.border, lineWidth: 1))
                    }
                    .accessibilityLabel("Další možnosti: částečně nebo přeskočit")
                }
            }
        }
    }
}
