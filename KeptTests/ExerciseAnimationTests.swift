import SwiftUI
import Testing
@testable import Kept

@MainActor
struct ExerciseAnimationTests {
    /// Every built-in exercise has its own animation, so no detail falls back to the photos without anyone noticing.
    @Test func everyBuiltInExerciseIsAnimated() {
        let missing = ExerciseCatalog.all.filter { ExerciseMotions.motion(for: $0) == nil }.map(\.name)
        #expect(missing.isEmpty, "Bez animace: \(missing)")
    }

    /// Every joint of every pose along the way is a real number inside the scene, so nothing flies off or breaks.
    @Test func everyPoseStaysInsideThePicture() {
        for exercise in ExerciseCatalog.all {
            guard let motion = ExerciseMotions.motion(for: exercise) else { continue }
            for step in 0...20 {
                let t = Double(step) / 20
                let rig = (motion.cyclic ? motion.loopPose(t) : motion.pose(at: t)).resolve(motion.view)
                let points = rig.hands + rig.elbows + rig.knees + rig.ankles + rig.toes + [rig.head, rig.neck, rig.hip]
                for p in points {
                    let x = (p.x - motion.zoomAround.x) * motion.zoom + motion.zoomAround.x
                    let y = (p.y - motion.zoomAround.y) * motion.zoom + motion.zoomAround.y
                    #expect(x.isFinite && y.isFinite, "\(exercise.name): bod není číslo")
                    #expect((-8...208).contains(x) && (-20...214).contains(y), "\(exercise.name) t=\(t): bod \(Int(x)), \(Int(y)) mimo obrázek")
                }
            }
        }
    }

    /// Limbs keep their length while blending, so arms do not stretch or shrink halfway through a rep.
    @Test func limbsKeepTheirLengthHalfway() {
        let squat = ExerciseMotions.squat(.back)
        let rig = squat.pose(at: 0.5).resolve(.side)
        #expect(abs((rig.knees[0] - rig.hips[0]).length - FigureRig.thigh) < 0.5)
        #expect(abs((rig.ankles[0] - rig.knees[0]).length - FigureRig.shin) < 0.5)
        #expect(abs(rig.ankles[0].y - 196) < 0.5, "Chodidlo zůstává na zemi")
    }

    /// Renders every exercise in three moments into contact sheets, for looking them over by eye.
    /// Runs only with TEST_RUNNER_KEPT_ANIMATION_SHEETS=1 passed to xcodebuild.
    @Test func contactSheets() throws {
        guard ProcessInfo.processInfo.environment["KEPT_ANIMATION_SHEETS"] == "1" else { return }
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("kept-animation-sheets")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let all = ExerciseCatalog.all
        let perPage = 24
        for page in 0..<Int((Double(all.count) / Double(perPage)).rounded(.up)) {
            let slice = Array(all[(page * perPage)..<min(all.count, (page + 1) * perPage)])
            let view = ContactSheet(exercises: slice, offset: page * perPage).environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let image = renderer.uiImage, let data = image.pngData() else { continue }
            try data.write(to: folder.appendingPathComponent("sheet-\(page + 1).png"))
        }
        for scheme in [ColorScheme.dark, .light] {
            guard let squat = ExerciseCatalog.all.first(where: { $0.photo == "Barbell_Squat" }), let motion = ExerciseMotions.motion(for: squat) else { continue }
            let card = ExerciseAnimationView(exercise: squat, motion: motion)
                .frame(width: 362)
                .padding(20)
                .background(Theme.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: card)
            renderer.scale = 2
            if let data = renderer.uiImage?.pngData() {
                try data.write(to: folder.appendingPathComponent("card-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
        print("KEPT_SHEETS \(folder.path)")
    }
}

private struct ContactSheet: View {
    let exercises: [CatalogExercise]
    let offset: Int

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(450), spacing: 8), count: 3), spacing: 8) {
            ForEach(Array(exercises.enumerated()), id: \.offset) { index, exercise in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(offset + index + 1). \(exercise.name)").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    HStack(spacing: 0) {
                        ForEach([0.0, 0.5, 1.0], id: \.self) { t in frame(exercise, t) }
                    }
                }
            }
        }
        .padding(8)
        .background(Color(hex: 0x0A0A0A))
    }

    private func frame(_ exercise: CatalogExercise, _ t: Double) -> some View {
        let motion = ExerciseMotions.motion(for: exercise)
        return Canvas { context, size in
            guard let motion else { return }
            let pose = motion.cyclic ? motion.loopPose(t * 0.75) : motion.pose(at: t)
            let renderer = FigureRenderer(motion: motion, primary: exercise.primary, secondary: exercise.secondary)
            renderer.draw(&context, in: size, frame: .init(sample: .init(pose: pose, stroke: t, atEnd: t == 1), clock: t * 2, analysis: t == 1))
        }
        .frame(width: 150, height: 168)
        .background(Theme.card)
    }
}
