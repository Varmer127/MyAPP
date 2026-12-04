import SwiftUI

/// One exercise being entered in the workout log.
struct ExerciseDraft: Identifiable {
    let name: String
    var weightText = ""
    var reps = 8
    var sets = 3

    var id: String { name }

    private static let plausibleWeight = 0.0...600.0

    /// Empty means bodyweight (0 kg). Nil when the text is not a plausible weight.
    var weight: Double? {
        let trimmed = weightText.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return 0 }
        return Double(trimmed.replacingOccurrences(of: ",", with: "."))
            .flatMap { Self.plausibleWeight.contains($0) ? $0 : nil }
    }

    var isValid: Bool { weight != nil }
}

/// Picks the exercises of a workout from the whole library (or last workout's, one tap each)
/// and collects weight, reps and sets for each.
struct ExerciseInput: View {
    @Binding var drafts: [ExerciseDraft]
    let tasks: [TaskItem]
    let settings: UserSettings
    @State private var showsLibrary = false

    private static let repsRange = 1...50
    private static let setsRange = 1...12

    /// The exercises of the most recent workout that has any, for adding with one tap; the old presets otherwise.
    private var quickPicks: (title: String, names: [String]) {
        let latest = tasks.filter { !$0.exercises.isEmpty }.max { $0.scheduledDate < $1.scheduledDate }
        if let latest {
            var seen = Set<String>()
            let names = latest.exercises.sorted { $0.date < $1.date }.map(\.name).filter { seen.insert($0.activityKey).inserted }
            return (String(localized: "Z minulého tréninku · \(latest.scheduledDate.dayMonthText)", bundle: .kept, locale: .kept), Array(names.prefix(10)))
        }
        return (String(localized: "Tvoje cviky", bundle: .kept, locale: .kept), settings.exercisePresets)
    }

    private func lastLog(_ name: String) -> ExerciseLog? {
        tasks.flatMap(\.exercises).filter { $0.name == name }.max { $0.date < $1.date }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CVIKY").labelStyle()
            Button {
                Haptics.light()
                showsLibrary = true
            } label: {
                Label("PŘIDAT CVIK Z KNIHOVNY", systemImage: "plus")
            }
            .buttonStyle(SecondaryButtonStyle())
            let quick = quickPicks
            if !quick.names.isEmpty {
                Text(quick.title)
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.textSecondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                    ForEach(quick.names, id: \.self) { name in
                        let isSelected = drafts.contains { $0.name == name }
                        Button {
                            Haptics.light()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { toggle(name) }
                        } label: {
                            Text(name.exerciseShown)
                                .scaledFont(.caption, weight: .semibold)
                                .foregroundStyle(isSelected ? Theme.onPrimary : Theme.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .padding(.horizontal, 6)
                                .background(isSelected ? Theme.textPrimary : Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.border, lineWidth: 1))
                        }
                        .buttonStyle(PillPressStyle())
                    }
                }
            }
            ForEach($drafts) { $draft in
                row($draft)
                    .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
            }
            Text(drafts.isEmpty
                 ? "Nepovinné. Cviky vybereš z knihovny, u každého pak zapíšeš váhu, opakování a série."
                 : "Váhu nech prázdnou u cviků s vlastní vahou.")
                .scaledFont(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .sheet(isPresented: $showsLibrary) {
            ExerciseLibraryView(own: settings.exercisePresets) { name in
                guard !drafts.contains(where: { $0.name == name }) else { return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) { toggle(name) }
            }
        }
    }

    private func row(_ draft: Binding<ExerciseDraft>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.wrappedValue.name.exerciseShown)
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                ExerciseInfoButton(name: draft.wrappedValue.name)
                Spacer()
                Button {
                    toggle(draft.wrappedValue.name)
                } label: {
                    Image(systemName: "xmark")
                        .scaledFont(.caption, weight: .bold)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityLabel("Odebrat cvik \(draft.wrappedValue.name)")
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }
            HStack(alignment: .top, spacing: 8) {
                column("KG") {
                    TextField("0", text: draft.weightText)
                        .keyboardType(.decimalPad)
                        .scaledFont(.heading, weight: .semibold)
                        .multilineTextAlignment(.center)
                }
                column(String(localized: "OPAKOVÁNÍ", bundle: .kept, locale: .kept)) {
                    Picker("Opakování", selection: draft.reps) {
                        ForEach(Self.repsRange, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(Theme.textPrimary)
                }
                column(String(localized: "SÉRIE", bundle: .kept, locale: .kept)) {
                    Picker("Série", selection: draft.sets) {
                        ForEach(Self.setsRange, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(Theme.textPrimary)
                }
            }
            if let last = lastLog(draft.wrappedValue.name) {
                Text("Minule (\(last.date.dayMonthText)): \(last.summary)")
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            if !draft.wrappedValue.isValid {
                Text("Zadej váhu v kilogramech, např. 82,5.")
                    .scaledFont(.caption)
                    .foregroundStyle(Theme.orange)
            }
        }
        .card(padding: 12)
        .swipeToDelete(String(localized: "Odebrat cvik", bundle: .kept, locale: .kept), cornerRadius: Theme.radius) { toggle(draft.wrappedValue.name) }
    }

    /// One labelled input cell of an exercise row.
    private func column(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 4) {
            Text(label)
                .scaledFont(.caption, weight: .semibold)
                .tracking(0.6)
                .foregroundStyle(Theme.textTertiary)
            content()
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(Theme.cardRaised)
                .clipShape(RoundedRectangle(cornerRadius: 9))
        }
        .frame(maxWidth: .infinity)
    }

    /// Adds the exercise prefilled from last time, or removes it if it is already there.
    private func toggle(_ name: String) {
        if let index = drafts.firstIndex(where: { $0.name == name }) {
            drafts.remove(at: index)
            return
        }
        var draft = ExerciseDraft(name: name)
        if let last = lastLog(name) {
            draft.reps = last.reps
            draft.sets = last.sets
            if last.weight > 0 {
                draft.weightText = last.weight.formatted(.number.precision(.fractionLength(0...1)).locale(.app))
            }
        }
        drafts.append(draft)
    }
}
