import SwiftUI

/// A point a prop or the drawn path follows: fixed, or a joint of the figure.
indirect enum PropAnchor {
    case p(CGPoint)
    case hand(Int), elbow(Int), shoulder(Int), knee(Int), ankle(Int), toe(Int)
    case hands, neck, hip, head
    /// A point on the trunk: `along` from the hip (0) to the neck (1), `out` forwards or to the right.
    case trunk(Double, Double)
    case offset(PropAnchor, Double, Double)
    case between(PropAnchor, PropAnchor, Double)

    func point(_ rig: FigureRig) -> CGPoint {
        switch self {
        case let .p(p): p
        case let .hand(i): rig.hands[i]
        case let .elbow(i): rig.elbows[i]
        case let .shoulder(i): rig.shoulders[i]
        case let .knee(i): rig.knees[i]
        case let .ankle(i): rig.ankles[i]
        case let .toe(i): rig.toes[i]
        case .hands: rig.view == .side ? rig.hands[0] : rig.hands[0].lerp(rig.hands[1], 0.5)
        case .neck: rig.neck
        case .hip: rig.hip
        case .head: rig.head
        case let .trunk(along, out): rig.onTrunk(along, out: out)
        case let .offset(a, dx, dy): a.point(rig).offset(dx, dy)
        case let .between(a, b, t): a.point(rig).lerp(b.point(rig), t)
        }
    }
}

/// Equipment and furniture around the figure.
enum Prop {
    case floor
    /// Side view: the plate seen from the side. Front and back views: the whole bar with plates.
    case barbell(PropAnchor)
    case dumbbell(PropAnchor)
    case kettlebell(PropAnchor)
    case plate(PropAnchor)
    case ball(PropAnchor)
    case handle(PropAnchor)
    /// A straight bar without plates, like a lat-pulldown bar.
    case handleBar(PropAnchor)
    /// A cable from a pulley to a handle.
    case cable(CGPoint, PropAnchor)
    /// A bench pad with legs down to the floor.
    case bench(CGPoint, CGPoint)
    /// A machine pad or seat.
    case pad(CGPoint, CGPoint, Double)
    /// A machine arm turning around a pivot.
    case lever(CGPoint, PropAnchor)
    case roller(PropAnchor)
    /// A flat pad or plate centred on a point, lying along `direction`: a leg-press platform, a shoulder pad.
    case platform(PropAnchor, CGVector, Double)
    case bar(CGPoint, CGPoint)
    case line(CGPoint, CGPoint, Double)
    case box(CGRect)
    case band(PropAnchor, PropAnchor)
    case wheel(PropAnchor, Double)
    case disc(CGPoint, Double)
    /// A battle rope waving from the hands to its anchor.
    case wave(PropAnchor, CGPoint)
    case jumpRope

    /// The thing being lifted; its starting place is drawn in the shadow too.
    var isLoad: Bool {
        switch self {
        case .barbell, .dumbbell, .kettlebell, .plate, .ball: true
        default: false
        }
    }
}

/// Which joint shows its angle.
enum JointAngle {
    case knee(Int), hip(Int), elbow(Int), shoulder(Int), ankle(Int)

    func points(_ rig: FigureRig) -> (CGPoint, CGPoint, CGPoint) {
        switch self {
        case let .knee(i): (rig.hips[i], rig.knees[i], rig.ankles[i])
        case let .hip(i): (rig.neck, rig.hips[i], rig.knees[i])
        case let .elbow(i): (rig.shoulders[i], rig.elbows[i], rig.hands[i])
        case let .shoulder(i): (rig.shoulders[i] - rig.trunkAxis * 30, rig.shoulders[i], rig.elbows[i])
        case let .ankle(i): (rig.knees[i], rig.ankles[i], rig.toes[i])
        }
    }
}

/// The short note shown when the movement reaches its end.
enum MotionCue {
    case deep, flatBack, barToChest, chinOverBar, elbowAtSide, shoulderHeight, lockout, squeeze, hipsUp, straightLine
    case slowDown, fullRange, bladesTogether, backKneeDown, fromHips, explosive, onToes, steadyPace, holdBreathe
    case elbowsHigh, noSwing, roundTrunk, softLanding, turnTrunk, wristsOnly, stretch

    var text: String {
        switch self {
        case .deep: String(localized: "Dost hluboko", bundle: .kept, locale: .kept)
        case .flatBack: String(localized: "Rovná záda", bundle: .kept, locale: .kept)
        case .barToChest: String(localized: "Osa u hrudníku", bundle: .kept, locale: .kept)
        case .chinOverBar: String(localized: "Brada nad osou", bundle: .kept, locale: .kept)
        case .elbowAtSide: String(localized: "Loket u těla", bundle: .kept, locale: .kept)
        case .shoulderHeight: String(localized: "Do výšky ramen", bundle: .kept, locale: .kept)
        case .lockout: String(localized: "Nahoře propnout", bundle: .kept, locale: .kept)
        case .squeeze: String(localized: "Stáhni a podrž", bundle: .kept, locale: .kept)
        case .hipsUp: String(localized: "Pánev nahoru", bundle: .kept, locale: .kept)
        case .straightLine: String(localized: "Tělo v jedné linii", bundle: .kept, locale: .kept)
        case .slowDown: String(localized: "Pomalu zpátky", bundle: .kept, locale: .kept)
        case .fullRange: String(localized: "Plný rozsah", bundle: .kept, locale: .kept)
        case .bladesTogether: String(localized: "Lopatky k sobě", bundle: .kept, locale: .kept)
        case .backKneeDown: String(localized: "Zadní koleno k zemi", bundle: .kept, locale: .kept)
        case .fromHips: String(localized: "Pohyb z boků", bundle: .kept, locale: .kept)
        case .explosive: String(localized: "Výbušně", bundle: .kept, locale: .kept)
        case .onToes: String(localized: "Na špičky", bundle: .kept, locale: .kept)
        case .steadyPace: String(localized: "Plynulé tempo", bundle: .kept, locale: .kept)
        case .holdBreathe: String(localized: "Drž a dýchej", bundle: .kept, locale: .kept)
        case .elbowsHigh: String(localized: "Lokty vysoko", bundle: .kept, locale: .kept)
        case .noSwing: String(localized: "Bez houpání", bundle: .kept, locale: .kept)
        case .roundTrunk: String(localized: "Zakulať trup", bundle: .kept, locale: .kept)
        case .softLanding: String(localized: "Měkký dopad", bundle: .kept, locale: .kept)
        case .turnTrunk: String(localized: "Otáčej trupem", bundle: .kept, locale: .kept)
        case .wristsOnly: String(localized: "Jen zápěstí", bundle: .kept, locale: .kept)
        case .stretch: String(localized: "Protáhni", bundle: .kept, locale: .kept)
        }
    }
}

/// How one exercise moves: key poses, the equipment, and what the analysis layer points out.
struct ExerciseMotion {
    var view: FigureView = .side
    var frames: [FigurePose]
    /// Runs round in a loop (cardio, walking) instead of there and back.
    var cyclic = false
    var behind: [Prop] = [.floor]
    var front: [Prop] = []
    var trace: [PropAnchor] = []
    var joint: JointAngle?
    var cue: MotionCue?
    /// Above 1 is quicker.
    var tempo: Double = 1
    /// Below 1 shrinks the scene around `zoomAround`, for figures reaching overhead or lying full length.
    var zoom: Double = 1
    var zoomAround = CGPoint(x: 100, y: 203)

    struct Sample {
        let pose: FigurePose
        /// 0 at the start of the movement, 1 at its end.
        let stroke: Double
        let atEnd: Bool
    }

    var period: Double {
        if cyclic { return 1.4 / tempo }
        let segments = Double(max(1, frames.count - 1))
        return (0.5 + 0.7 + (1.5 + 1.1) * pow(segments, 0.6)) / tempo
    }

    func sample(at time: Double) -> Sample {
        if cyclic {
            let p = (time / period).truncatingRemainder(dividingBy: 1)
            return Sample(pose: loopPose(p), stroke: p, atEnd: false)
        }
        let segments = pow(Double(max(1, frames.count - 1)), 0.6)
        let rest = 0.5 / tempo, go = 1.5 * segments / tempo, hold = 0.7 / tempo, back = 1.1 * segments / tempo
        let c = time.truncatingRemainder(dividingBy: period)
        let stroke: Double
        if c < rest { stroke = 0 }
        else if c < rest + go { stroke = Self.ease((c - rest) / go) }
        else if c < rest + go + hold { stroke = 1 }
        else { stroke = 1 - Self.ease(min(1, (c - rest - go - hold) / back)) }
        let atEnd = c >= rest + go && c < rest + go + hold
        return Sample(pose: pose(at: stroke), stroke: stroke, atEnd: atEnd)
    }

    /// The pose part of the way through the key poses, 0...1.
    func pose(at stroke: Double) -> FigurePose {
        guard frames.count > 1 else { return frames[0] }
        let x = max(0, min(1, stroke)) * Double(frames.count - 1)
        let i = min(frames.count - 2, Int(x))
        return frames[i].blend(to: frames[i + 1], x - Double(i), view: view)
    }

    func loopPose(_ p: Double) -> FigurePose {
        guard frames.count > 1 else { return frames[0] }
        let x = p * Double(frames.count)
        let i = Int(x) % frames.count
        let f = x - Double(Int(x))
        let smooth = f * f * (3 - 2 * f)
        return frames[i].blend(to: frames[(i + 1) % frames.count], smooth, view: view)
    }

    static func ease(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
}
