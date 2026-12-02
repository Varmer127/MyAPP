import SwiftUI

/// Draws one frame of an exercise animation: the shadow of the starting pose, the equipment, the figure with its working
/// muscles lit up, and the analysis (path, joint angle, cue). Everything is laid out on a 200 × 224 grid and scaled to fit.
struct FigureRenderer {
    static let size = CGSize(width: 200, height: 224)

    let motion: ExerciseMotion
    let primary: [Muscle]
    let secondary: [Muscle]

    struct Frame {
        let sample: ExerciseMotion.Sample
        let clock: Double
        let analysis: Bool
    }

    func draw(_ context: inout GraphicsContext, in size: CGSize, frame: Frame) {
        let scale = min(size.width / Self.size.width, size.height / Self.size.height)
        context.translateBy(x: (size.width - Self.size.width * scale) / 2, y: (size.height - Self.size.height * scale) / 2)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: 0, y: 14)
        let cueContext = context
        if motion.zoom != 1 {
            context.translateBy(x: motion.zoomAround.x, y: motion.zoomAround.y)
            context.scaleBy(x: motion.zoom, y: motion.zoom)
            context.translateBy(x: -motion.zoomAround.x, y: -motion.zoomAround.y)
        }

        let rig = frame.sample.pose.resolve(motion.view)
        let effort = motion.cyclic ? 0.65 + 0.25 * sin(frame.clock * 4) : frame.sample.stroke
        let pen = Pen(context: context)

        if frame.analysis && !motion.cyclic && frame.sample.stroke > 0.04 {
            let ghost = motion.frames[0].resolve(motion.view)
            for prop in motion.behind + motion.front where prop.isLoad {
                drawProp(prop, pen, ghost, back: true, ghostly: true, clock: frame.clock)
                drawProp(prop, pen, ghost, back: false, ghostly: true, clock: frame.clock)
            }
            drawFigure(pen, ghost, color: Theme.animGhost, effort: nil)
        }

        for prop in motion.behind { drawProp(prop, pen, rig, back: true, ghostly: false, clock: frame.clock) }
        for prop in motion.behind { drawProp(prop, pen, rig, back: false, ghostly: false, clock: frame.clock) }
        for prop in motion.front { drawProp(prop, pen, rig, back: true, ghostly: false, clock: frame.clock) }
        drawFigure(pen, rig, color: nil, effort: effort)
        for prop in motion.front { drawProp(prop, pen, rig, back: false, ghostly: false, clock: frame.clock) }

        guard frame.analysis else { return }
        for anchor in motion.trace { drawTrace(pen, anchor) }
        if let joint = motion.joint, !motion.cyclic { drawAngle(&context, pen, rig, joint, done: frame.sample.atEnd) }
        if let cue = motion.cue, frame.sample.atEnd {
            let text = cueContext.resolve(Text("✓ \(cue.text)").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.animGreen))
            let size = text.measure(in: CGSize(width: 190, height: 30))
            let pill = CGRect(x: 100 - size.width / 2 - 8, y: -3 - size.height / 2 - 3, width: size.width + 16, height: size.height + 6)
            cueContext.fill(Path(roundedRect: pill, cornerRadius: pill.height / 2), with: .color(Theme.background.opacity(0.85)))
            cueContext.draw(text, at: CGPoint(x: 100, y: -3), anchor: .center)
        }
    }

    // MARK: Figure

    private func drawFigure(_ pen: Pen, _ r: FigureRig, color: Color?, effort: Double?) {
        let body = color ?? Theme.animFigure
        let arm = color ?? Theme.animArm
        let far = color ?? Theme.animFar
        switch r.view {
        case .side:
            let back = CGVector(dx: -7, dy: -1)
            pen.cap(r.heels[1] + back, r.toes[1] + back, 4, 4, far)
            pen.cap(r.knees[1] + back, r.ankles[1] + back, 8.5, 5, far)
            pen.cap(r.hips[1] + back, r.knees[1] + back, 12, 8, far)
            pen.cap(r.shoulders[1] + back, r.elbows[1] + back, 7.5, 5, far)
            pen.cap(r.elbows[1] + back, r.hands[1] + back, 5, 3.5, far)

            pen.cap(r.hip, r.neck, 12.5, 15, body)
            pen.cap(r.neck.lerp(r.head, 0.3), r.neck.lerp(r.head, 0.7), 5, 5, body)
            pen.dot(r.head, 11.5, body)
            pen.cap(r.heels[0], r.toes[0], 4, 4, body)
            pen.cap(r.knees[0], r.ankles[0], 9, 5, body)
            pen.cap(r.hips[0], r.knees[0], 13, 8, body)
            if let effort { highlightSide(pen, r, effort: effort, arms: false) }
            pen.cap(r.shoulders[0], r.elbows[0], 8, 5.5, arm)
            pen.cap(r.elbows[0], r.hands[0], 5.5, 3.8, arm)
            if let effort { highlightSide(pen, r, effort: effort, arms: true) }
        case .front, .back:
            for i in 0..<2 {
                pen.cap(r.hips[i], r.knees[i], 11, 7.5, body)
                pen.cap(r.knees[i], r.ankles[i], 8, 4.5, body)
                pen.cap(r.ankles[i], r.toes[i], 4, 3.5, body)
            }
            pen.fill(trunkPath(r), body)
            pen.cap(r.neck, r.neck.lerp(r.head, 0.55), 6, 6, body)
            pen.dot(r.head, 11.5, body)
            if let effort { highlightFlat(pen, r, effort: effort, arms: false) }
            for i in 0..<2 {
                pen.cap(r.shoulders[i], r.elbows[i], 8, 5.5, arm)
                pen.cap(r.elbows[i], r.hands[i], 5.5, 3.8, arm)
            }
            if let effort { highlightFlat(pen, r, effort: effort, arms: true) }
        }
    }

    /// The trunk seen from the front or the back: wide shoulders, a waist, the hips.
    private func trunkPath(_ r: FigureRig) -> Path {
        let a = r.trunkAxis, s = r.trunkSide, t = (r.neck - r.hip).length
        func p(_ v: Double, _ u: Double) -> CGPoint { r.hip + a * u + s * v }
        var path = Path()
        path.move(to: p(-19, t))
        path.addQuadCurve(to: p(19, t), control: p(0, t + 6))
        path.addQuadCurve(to: p(13, t * 0.35), control: p(23, t * 0.7))
        path.addQuadCurve(to: p(13, -4), control: p(10, t * 0.12))
        path.addQuadCurve(to: p(-13, -4), control: p(0, -10))
        path.addQuadCurve(to: p(-13, t * 0.35), control: p(-10, t * 0.12))
        path.addQuadCurve(to: p(-19, t), control: p(-23, t * 0.7))
        path.closeSubpath()
        return path
    }

    // MARK: Working muscles

    private func strength(_ m: Muscle) -> Double? {
        if primary.contains(m) { return 1 }
        if secondary.contains(m) { return 0.45 }
        return nil
    }

    private func glow(_ pen: Pen, _ m: Muscle, _ effort: Double, _ draw: (Color) -> Void) {
        guard let k = strength(m) else { return }
        pen.alpha((0.3 + 0.7 * effort) * k) { draw(Theme.animGreen) }
    }

    private func highlightSide(_ pen: Pen, _ r: FigureRig, effort: Double, arms: Bool) {
        let hip = r.hips[0], knee = r.knees[0], ankle = r.ankles[0]
        let thigh = (knee - hip), thighFront = CGVector(dx: thigh.dy, dy: -thigh.dx).unit
        let shin = ankle - knee, shinFront = CGVector(dx: shin.dy, dy: -shin.dx).unit
        if arms {
            let sh = r.shoulders[0], el = r.elbows[0], hand = r.hands[0]
            let upper = el - sh, upperFront = CGVector(dx: upper.dy, dy: -upper.dx).unit
            glow(pen, .shoulders, effort) { pen.dot(sh, 8, $0) }
            glow(pen, .biceps, effort) { pen.cap(sh.lerp(el, 0.2) + upperFront * 1.5, sh.lerp(el, 0.86) + upperFront * 1.5, 5, 3.5, $0) }
            glow(pen, .triceps, effort) { pen.cap(sh.lerp(el, 0.2) - upperFront * 1.5, sh.lerp(el, 0.86) - upperFront * 1.5, 5, 3.5, $0) }
            glow(pen, .forearms, effort) { pen.cap(el.lerp(hand, 0.15), el.lerp(hand, 0.75), 4.5, 3, $0) }
            return
        }
        glow(pen, .quads, effort) { pen.cap(hip.lerp(knee, 0.14) + thighFront * 2.5, hip.lerp(knee, 0.84) + thighFront * 2, 9, 5.5, $0) }
        glow(pen, .hamstrings, effort) { pen.cap(hip.lerp(knee, 0.18) - thighFront * 3, hip.lerp(knee, 0.84) - thighFront * 2.5, 7.5, 4.5, $0) }
        glow(pen, .adductors, effort) { pen.cap(hip.lerp(knee, 0.12), hip.lerp(knee, 0.6), 5, 3.5, $0) }
        glow(pen, .glutes, effort) { pen.dot(hip - r.trunkSide * 4, 10.5, $0) }
        glow(pen, .calves, effort) { pen.cap(knee.lerp(ankle, 0.15) - shinFront * 2.5, knee.lerp(ankle, 0.62) - shinFront * 2, 6.5, 4, $0) }
        glow(pen, .chest, effort) { pen.cap(r.onTrunk(0.62, out: 7), r.onTrunk(0.9, out: 6), 7, 8, $0) }
        glow(pen, .abs, effort) { pen.cap(r.onTrunk(0.16, out: 7), r.onTrunk(0.55, out: 8), 5, 5.5, $0) }
        glow(pen, .obliques, effort) { pen.cap(r.onTrunk(0.2, out: 2), r.onTrunk(0.55, out: 3), 6, 6, $0) }
        glow(pen, .lowerBack, effort) { pen.cap(r.onTrunk(0.1, out: -7), r.onTrunk(0.5, out: -8), 5, 5.5, $0) }
        glow(pen, .lats, effort) { pen.cap(r.onTrunk(0.45, out: -5), r.onTrunk(0.85, out: -6), 6.5, 7.5, $0) }
        glow(pen, .upperBack, effort) { pen.cap(r.onTrunk(0.58, out: -8), r.onTrunk(0.92, out: -8), 6, 7, $0) }
        glow(pen, .traps, effort) { pen.cap(r.onTrunk(0.86, out: -6), r.neck.lerp(r.head, 0.3), 5.5, 4, $0) }
    }

    private func highlightFlat(_ pen: Pen, _ r: FigureRig, effort: Double, arms: Bool) {
        let front = r.view == .front
        if arms {
            for i in 0..<2 {
                let sh = r.shoulders[i], el = r.elbows[i], hand = r.hands[i]
                glow(pen, .shoulders, effort) { pen.dot(sh, 8.5, $0) }
                glow(pen, front ? .biceps : .triceps, effort) { pen.cap(sh.lerp(el, 0.22), sh.lerp(el, 0.86), 5, 3.5, $0) }
                glow(pen, front ? .triceps : .biceps, effort) { pen.cap(sh.lerp(el, 0.3), sh.lerp(el, 0.8), 2.5, 2, $0) }
                glow(pen, .forearms, effort) { pen.cap(el.lerp(hand, 0.15), el.lerp(hand, 0.75), 4.5, 3, $0) }
            }
            return
        }
        for i in 0..<2 {
            let s: Double = i == 0 ? 1 : -1
            let hip = r.hips[i], knee = r.knees[i], ankle = r.ankles[i]
            let inward = (r.hip - hip).unit
            if front {
                glow(pen, .quads, effort) { pen.cap(hip.lerp(knee, 0.12), hip.lerp(knee, 0.86), 9, 5.5, $0) }
                glow(pen, .adductors, effort) { pen.cap(hip.lerp(knee, 0.1) + inward * 4, hip.lerp(knee, 0.6) + inward * 3, 4.5, 3, $0) }
                glow(pen, .chest, effort) { pen.cap(r.onTrunk(0.84, out: s * 3.5), r.onTrunk(0.8, out: s * 13), 7, 6, $0) }
                glow(pen, .lats, effort) { pen.cap(r.onTrunk(0.5, out: s * 14), r.onTrunk(0.76, out: s * 17), 3, 3.5, $0) }
            } else {
                glow(pen, .hamstrings, effort) { pen.cap(hip.lerp(knee, 0.2), hip.lerp(knee, 0.86), 8, 5, $0) }
                glow(pen, .glutes, effort) { pen.dot(hip.offset(0, 0) + r.trunkAxis * -3, 9.5, $0) }
                glow(pen, .lats, effort) { pen.cap(r.onTrunk(0.82, out: s * 15), r.onTrunk(0.36, out: s * 6), 6, 3.5, $0) }
                glow(pen, .lowerBack, effort) { pen.cap(r.onTrunk(0.06, out: s * 4), r.onTrunk(0.4, out: s * 4), 3.5, 3.5, $0) }
            }
            glow(pen, .calves, effort) { pen.cap(knee.lerp(ankle, 0.15), knee.lerp(ankle, 0.6), 6, 4, $0) }
            glow(pen, .obliques, effort) { pen.cap(r.onTrunk(0.18, out: s * 11), r.onTrunk(0.55, out: s * 13.5), 4, 4, $0) }
            glow(pen, .traps, effort) { pen.cap(r.neck.lerp(r.head, 0.15), r.shoulders[i].lerp(r.neck, 0.35), 4.5, 4, $0) }
        }
        if front {
            glow(pen, .abs, effort) { pen.cap(r.onTrunk(0.16), r.onTrunk(0.6), 5.5, 6, $0) }
        } else {
            glow(pen, .upperBack, effort) {
                pen.cap(r.onTrunk(0.62), r.onTrunk(0.88), 6, 7, $0)
                pen.cap(r.onTrunk(0.8, out: -10), r.onTrunk(0.8, out: 10), 4.5, 4.5, $0)
            }
            glow(pen, .traps, effort) { pen.cap(r.onTrunk(0.98), r.onTrunk(0.72), 6, 3, $0) }
        }
    }

    // MARK: Equipment

    private func drawProp(_ prop: Prop, _ pen: Pen, _ r: FigureRig, back: Bool, ghostly: Bool, clock: Double) {
        let metal = ghostly ? Theme.animGhost : Theme.animMetal
        let plate = ghostly ? Theme.animGhost : Theme.animPlate
        let furniture = Theme.animProp
        switch prop {
        case .floor:
            if back { pen.line([CGPoint(x: 26, y: 203), CGPoint(x: 174, y: 203)], 2, Theme.animProp) }
        case let .barbell(a):
            let c = a.point(r)
            if r.view == .side {
                if back { pen.ring(c, 19, 6, plate) } else { pen.dot(c, 5, metal); if !ghostly { pen.dot(c, 2, Theme.card) } }
            } else if !back {
                let axis = r.view == .side ? CGVector(dx: 1, dy: 0) : (r.hands[0] - r.hands[1]).length > 4 ? (r.hands[0] - r.hands[1]).unit : CGVector(dx: 1, dy: 0)
                pen.line([c - axis * 74, c + axis * 74], 3, metal)
                for s in [-1.0, 1.0] {
                    let end = c + axis * (66 * s)
                    pen.cap(end + CGVector(dx: -axis.dy, dy: axis.dx) * 15, end - CGVector(dx: -axis.dy, dy: axis.dx) * 15, 4, 4, plate)
                }
            }
        case let .dumbbell(a):
            if !back {
                let c = a.point(r)
                pen.dot(c, 9, plate)
                if !ghostly { pen.ring(c, 9, 1.5, metal); pen.dot(c, 2.5, metal) }
            }
        case let .kettlebell(a):
            if !back {
                let c = a.point(r)
                pen.ring(c.offset(0, 1), 5, 2.5, metal)
                pen.dot(c.offset(0, 10), 9, plate)
            }
        case let .plate(a):
            if !back { let c = a.point(r); pen.ring(c, 14, 5, plate); pen.dot(c, 3, metal) }
        case let .ball(a):
            if !back { let c = a.point(r); pen.dot(c, 12, plate); if !ghostly { pen.ring(c, 12, 1.5, metal) } }
        case let .handle(a):
            if !back { pen.dot(a.point(r), 3.5, metal) }
        case let .handleBar(a):
            if !back {
                let c = a.point(r)
                if r.view == .side {
                    pen.dot(c, 3.5, metal)
                } else {
                    let axis = (r.hands[0] - r.hands[1]).length > 4 ? (r.hands[0] - r.hands[1]).unit : CGVector(dx: 1, dy: 0)
                    pen.line([c - axis * 62, c + axis * 62], 3.5, metal)
                }
            }
        case let .cable(pulley, a):
            if back {
                pen.line([pulley, a.point(r)], 1.5, Theme.animMetal.opacity(0.75))
                pen.ring(pulley, 4.5, 2, Theme.animMetal)
            } else {
                pen.dot(a.point(r), 3.5, Theme.animMetal)
            }
        case let .bench(from, to):
            if back {
                for t in [0.2, 0.8] {
                    let top = from.lerp(to, t)
                    pen.line([top, CGPoint(x: top.x, y: 201)], 4, furniture)
                }
                pen.cap(from, to, 5, 5, furniture)
            }
        case let .pad(from, to, radius):
            if back { pen.cap(from, to, radius, radius, furniture) }
        case let .lever(pivot, a):
            if back { pen.line([pivot, a.point(r)], 4, Theme.animPlate); pen.dot(pivot, 4.5, Theme.animMetal) }
        case let .roller(a):
            if !back { let c = a.point(r); pen.dot(c, 6, furniture); pen.ring(c, 6, 1.5, Theme.animPlate) }
        case let .platform(a, direction, length):
            if !back {
                let c = a.point(r), d = direction.unit * (length / 2)
                pen.cap(c - d, c + d, 4, 4, Theme.animPlate)
            }
        case let .bar(from, to):
            if back { pen.line([from, to], 5, Theme.animPlate) }
        case let .line(from, to, width):
            if back { pen.line([from, to], width, furniture) }
        case let .box(rect):
            if back { pen.fill(Path(roundedRect: rect, cornerRadius: 4), furniture) }
        case let .band(a, b):
            if !back { pen.line([a.point(r), b.point(r)], 3, Theme.animMetal.opacity(0.6)) }
        case let .wheel(a, radius):
            if !back { let c = a.point(r); pen.ring(c, radius, 3, Theme.animMetal); pen.dot(c, 2.5, Theme.animMetal) }
        case let .disc(center, radius):
            if back { pen.dot(center, radius, furniture); pen.ring(center, radius, 1.5, Theme.animPlate) }
        case let .wave(a, end):
            if back {
                let start = a.point(r)
                let points = (0...20).map { k -> CGPoint in
                    let t = Double(k) / 20
                    let base = start.lerp(end, t)
                    return base.offset(0, sin(t * 9 - clock * 9) * 7 * (1 - t * 0.6))
                }
                pen.line(points, 3, Theme.animPlate)
            }
        case .jumpRope:
            if back {
                let left = r.hands[1], right = r.hands[0]
                let phase = clock * 2 * .pi / motion.period
                let low = 205.0, high = r.head.y - 26
                let y = (low + high) / 2 + cos(phase) * (low - high) / 2
                let middle = left.lerp(right, 0.5)
                let control = CGPoint(x: middle.x, y: 2 * y - middle.y)
                var path = Path()
                path.move(to: left)
                path.addQuadCurve(to: right, control: control)
                pen.stroke(path, 1.5, Theme.animMetal)
            }
        }
    }

    // MARK: Analysis

    private func drawTrace(_ pen: Pen, _ anchor: PropAnchor) {
        let count = 28
        let points: [CGPoint] = (0...count).map { k in
            let t = Double(k) / Double(count)
            let pose = motion.cyclic ? motion.loopPose(t) : motion.pose(at: t)
            return anchor.point(pose.resolve(motion.view))
        }
        let spread = points.map { ($0 - points[0]).length }.max() ?? 0
        guard spread > 6 else { return }
        pen.dashed(points, 1.6, Theme.animGreen)
        guard !motion.cyclic, let end = points.last else { return }
        let before = points[count - 3]
        let a = atan2(end.y - before.y, end.x - before.x)
        pen.line([CGPoint(x: end.x - 6 * cos(a - 0.6), y: end.y - 6 * sin(a - 0.6)), end,
                  CGPoint(x: end.x - 6 * cos(a + 0.6), y: end.y - 6 * sin(a + 0.6))], 1.6, Theme.animGreen)
    }

    private func drawAngle(_ context: inout GraphicsContext, _ pen: Pen, _ r: FigureRig, _ joint: JointAngle, done: Bool) {
        let (a, j, b) = joint.points(r)
        let a1 = atan2(a.y - j.y, a.x - j.x), a2 = atan2(b.y - j.y, b.x - j.x)
        var d = a2 - a1
        while d > .pi { d -= 2 * .pi }
        while d < -.pi { d += 2 * .pi }
        let color = done ? Theme.animGreen : Theme.orange
        let arc = (0...16).map { k -> CGPoint in
            let t = a1 + d * Double(k) / 16
            return CGPoint(x: j.x + 14 * cos(t), y: j.y + 14 * sin(t))
        }
        pen.line(arc, 2.5, color)
        pen.dot(j, 3, Theme.textPrimary)

        // The number sits on the side of the joint away from the arc, inside the picture.
        let mid = a1 + d / 2
        let label = "\(Int((abs(d) * 180 / .pi).rounded()))°"
        var spot = CGPoint(x: j.x - 30 * cos(mid), y: j.y - 30 * sin(mid))
        spot.x = min(182, max(18, spot.x))
        spot.y = min(196, max(6, spot.y))
        let pill = Path(roundedRect: CGRect(x: spot.x - 17, y: spot.y - 9, width: 34, height: 18), cornerRadius: 9)
        pen.fill(pill, Theme.background.opacity(0.85))
        context.draw(Text(label).font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(color), at: spot, anchor: .center)
    }
}

/// Drawing helpers on top of a graphics context.
final class Pen {
    private var context: GraphicsContext

    init(context: GraphicsContext) { self.context = context }

    /// Everything drawn inside `body` is see-through by `value`.
    func alpha(_ value: Double, _ body: () -> Void) {
        let before = context.opacity
        context.opacity = before * value
        body()
        context.opacity = before
    }

    func fill(_ path: Path, _ color: Color) { context.fill(path, with: .color(color)) }

    func stroke(_ path: Path, _ width: Double, _ color: Color) {
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func dot(_ c: CGPoint, _ radius: Double, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)), color)
    }

    func ring(_ c: CGPoint, _ radius: Double, _ width: Double, _ color: Color) {
        stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)), width, color)
    }

    func line(_ points: [CGPoint], _ width: Double, _ color: Color) {
        guard points.count > 1 else { return }
        var path = Path()
        path.addLines(points)
        stroke(path, width, color)
    }

    func dashed(_ points: [CGPoint], _ width: Double, _ color: Color) {
        var path = Path()
        path.addLines(points)
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, dash: [3, 4]))
    }

    /// A tapered capsule from `p` (radius `r1`) to `q` (radius `r2`): a limb or a trunk.
    func cap(_ p: CGPoint, _ q: CGPoint, _ r1: Double, _ r2: Double, _ color: Color) {
        let d = (q - p).length
        if d <= abs(r1 - r2) + 0.5 {
            dot(r1 > r2 ? p : q, max(r1, r2), color)
            return
        }
        let base = atan2(q.y - p.y, q.x - p.x), o = acos((r1 - r2) / d)
        var points: [CGPoint] = []
        let steps = 10
        for k in 0...steps {
            let t = base + o + (2 * .pi - 2 * o) * Double(k) / Double(steps)
            points.append(CGPoint(x: p.x + r1 * cos(t), y: p.y + r1 * sin(t)))
        }
        for k in 0...steps {
            let t = base - o + 2 * o * Double(k) / Double(steps)
            points.append(CGPoint(x: q.x + r2 * cos(t), y: q.y + r2 * sin(t)))
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        fill(path, color)
    }
}
