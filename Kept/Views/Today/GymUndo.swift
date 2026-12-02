import SwiftUI
import SwiftData

/// What a mistaken delete in the workout can bring back: a set, an exercise with its sets, or the whole list.
/// Only the last delete is kept, and only for a few seconds, like the undo in Mail.
@MainActor
@Observable
final class GymUndo {
    struct SetCopy {
        let order: Int, weight: Double, reps: Int, isWarmup: Bool, isDone: Bool
        init(_ set: SetLog) {
            order = set.order; weight = set.weight; reps = set.reps; isWarmup = set.isWarmup; isDone = set.isDone
        }
    }

    struct ExerciseCopy {
        let name: String, weight: Double, reps: Int, sets: Int, date: Date
        let setCopies: [SetCopy]
        init(_ log: ExerciseLog) {
            name = log.name; weight = log.weight; reps = log.reps; sets = log.sets; date = log.date
            setCopies = log.orderedSets.map(SetCopy.init)
        }
    }

    enum Removed {
        case set(SetCopy, into: ExerciseLog)
        case exercises([ExerciseCopy])
    }

    struct Pending: Identifiable {
        let id = UUID()
        let removed: Removed
        let message: String
    }

    private(set) var pending: Pending?

    func rememberSet(_ set: SetLog) {
        guard let log = set.log else { return }
        pending = Pending(removed: .set(SetCopy(set), into: log),
                          message: set.isWarmup ? String(localized: "Rozcvička smazána", bundle: .kept, locale: .kept)
                                                : String(localized: "Série smazána", bundle: .kept, locale: .kept))
    }

    func rememberExercises(_ logs: [ExerciseLog]) {
        guard !logs.isEmpty else { return }
        pending = Pending(removed: .exercises(logs.map(ExerciseCopy.init)),
                          message: logs.count == 1
                            ? String(localized: "Cvik \(logs[0].name.exerciseShown) odebrán", bundle: .kept, locale: .kept)
                            : String(localized: "Všechny cviky smazány", bundle: .kept, locale: .kept))
    }

    func dismiss(_ id: UUID) {
        if pending?.id == id { pending = nil }
    }

    /// Puts back exactly what was deleted, ticks and order included.
    func restore(into task: TaskItem, context: ModelContext) {
        guard let pending else { return }
        self.pending = nil
        switch pending.removed {
        case .set(let copy, let log):
            // The exercise itself may have gone since; then there is nothing to put the set back into.
            guard log.modelContext != nil else { return }
            insert(copy, into: log, context: context)
        case .exercises(let copies):
            for copy in copies {
                let log = ExerciseLog(name: copy.name, weight: copy.weight, reps: copy.reps, sets: copy.sets, date: copy.date)
                log.task = task
                context.insert(log)
                for set in copy.setCopies { insert(set, into: log, context: context) }
            }
        }
        Persistence.save(context)
    }

    private func insert(_ copy: SetCopy, into log: ExerciseLog, context: ModelContext) {
        let set = SetLog(order: copy.order, weight: copy.weight, reps: copy.reps, isWarmup: copy.isWarmup)
        set.isDone = copy.isDone
        set.log = log
        context.insert(set)
    }
}

/// "Série smazána · VRÁTIT" at the bottom of the workout for five seconds.
struct GymUndoToast: View {
    let pending: GymUndo.Pending
    let onUndo: () -> Void
    let onTimeout: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "trash")
                .foregroundStyle(Theme.textSecondary)
            Text(pending.message)
                .scaledFont(.body, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            Button {
                Haptics.success()
                onUndo()
            } label: {
                Label("VRÁTIT", systemImage: "arrow.uturn.backward")
                    .scaledFont(.caption, weight: .heavy)
                    .tracking(0.6)
                    .foregroundStyle(Theme.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.textPrimary))
            }
            .buttonStyle(PillPressStyle())
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Theme.cardRaised, in: Capsule())
        .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
        .padding(.horizontal, Theme.screenPadding)
        .task(id: pending.id) {
            try? await Task.sleep(for: .seconds(5))
            onTimeout()
        }
    }
}
