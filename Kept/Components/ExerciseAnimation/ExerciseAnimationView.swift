import SwiftUI

/// The animated figure of a built-in exercise, with the analysis layer, a switch to the real photos
/// and a note that it is only an illustration. Tapping the figure pauses it.
struct ExerciseAnimationView: View {
    let exercise: CatalogExercise
    let motion: ExerciseMotion

    @AppStorage("exerciseAnimationAnalysis") private var analysis = true
    @State private var paused = false
    @State private var clockAtPause: Double = 0
    @State private var started = Date()
    @State private var showsNote = false
    @State private var showsPhotos = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var renderer: FigureRenderer {
        FigureRenderer(motion: motion, primary: exercise.primary, secondary: exercise.secondary.filter { !exercise.primary.contains($0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            if showsPhotos {
                ExerciseMotionPhotos(photo: exercise.photo)
                    .padding(8)
                    .transition(.opacity)
            } else {
                figure
                    .transition(.opacity)
            }
            controls
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(Theme.border, lineWidth: 1))
        .animation(.easeInOut(duration: 0.25), value: showsPhotos)
    }

    private var figure: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: paused || reduceMotion)) { timeline in
            let clock = reduceMotion ? motion.endTime : paused ? clockAtPause : clockAtPause + timeline.date.timeIntervalSince(started)
            Canvas { context, size in
                renderer.draw(&context, in: size, frame: .init(sample: motion.sample(at: clock), clock: clock, analysis: analysis))
            }
        }
        .aspectRatio(FigureRenderer.size.width / FigureRenderer.size.height, contentMode: .fit)
        .frame(maxWidth: .infinity, maxHeight: 300)
        .padding(.top, 10)
        .contentShape(Rectangle())
        .onTapGesture { togglePause() }
        .overlay(alignment: .topTrailing) {
            if paused {
                Image(systemName: "pause.fill")
                    .scaledFont(.caption, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(12)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Ilustrační animace cviku \(exercise.name.exerciseShown)", bundle: .kept, locale: .kept))
        .accessibilityHint(String(localized: "Klepnutím animaci pozastavíš nebo spustíš.", bundle: .kept, locale: .kept))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { togglePause() }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button {
                Haptics.light()
                showsNote = true
            } label: {
                Label("Ilustrační animace", systemImage: "info.circle")
                    .scaledFont(.caption, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PillPressStyle())
            .popover(isPresented: $showsNote) {
                Text("Animace je jen grafické znázornění pohybu. Nemusí ukazovat přesnou ani správnou techniku, proto ji neber jako radu, jak cvik provádět. Když si nejsi jistý, poraď se s trenérem, a když něco bolí, přestaň.")
                    .scaledFont(.body)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(16)
                    .frame(idealWidth: 300)
                    .presentationCompactAdaptation(.popover)
            }
            Spacer(minLength: 4)
            if !showsPhotos {
                chip("Rozbor", systemImage: "scope", isOn: analysis) {
                    analysis.toggle()
                }
            }
            chip(showsPhotos ? "Animace" : "Fotky", systemImage: showsPhotos ? "figure.strengthtraining.traditional" : "photo", isOn: false) {
                showsPhotos.toggle()
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func chip(_ title: LocalizedStringKey, systemImage: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.light()
            withAnimation(.snappy) { action() }
        } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.titleAndIcon)
                .scaledFont(.caption, weight: .semibold)
                .foregroundStyle(isOn ? Theme.onPrimary : Theme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(isOn ? Theme.textPrimary : Theme.cardRaised, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PillPressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func togglePause() {
        Haptics.light()
        let now = Date()
        withAnimation(.snappy) {
            if paused {
                started = now
            } else {
                clockAtPause += now.timeIntervalSince(started)
            }
            paused.toggle()
        }
    }
}

extension ExerciseMotion {
    /// A moment in the hold at the end of the movement, for a still picture.
    var endTime: Double {
        if cyclic { return period * 0.3 }
        let segments = pow(Double(max(1, frames.count - 1)), 0.6)
        return (0.5 + 1.5 * segments + 0.2) / tempo
    }
}
