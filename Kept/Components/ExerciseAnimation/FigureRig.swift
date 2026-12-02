import SwiftUI

/// The figure seen from the side (facing right), from the front or from behind.
enum FigureView { case side, front, back }

/// One arm or leg in a key pose. Angles are in degrees: 0 points down, 90 forward (side view) or outwards (front and back),
/// 180 up. In the front and back views the left limb (index 1) mirrors the right one, so the same angle means the same move.
enum Limb {
    /// The absolute angle of the upper and of the lower part.
    case ang(Double, Double)
    /// The hand or the ankle at a point; the elbow or knee bends towards `bend`.
    case to(CGPoint, bend: Double)
    /// The hand or the ankle at a point measured from the neck in the trunk's own frame
    /// (x forwards, y down along the trunk), so it travels with the trunk, like hands on a bar resting on the back.
    case onTrunk(CGVector, bend: Double)
    /// Reaching straight to a point. Looks shorter when it points at the viewer.
    case straight(CGPoint)
    /// Resolved angles and lengths; only made while blending two different kinds of limb.
    case angLen(Double, Double, Double, Double)
}

/// A key pose of the whole figure.
struct FigurePose {
    var hip: CGPoint
    /// Side view: forward lean of the trunk (0 upright, 90 bent flat forwards, -90 lying on the back with the head on the left).
    /// Front and back views: sideways tilt, positive towards the right edge of the screen.
    var lean: Double = 0
    /// Lean of the head; nil follows the trunk.
    var head: Double?
    var arms: [Limb]
    var legs: [Limb]
    /// Absolute foot angles (90 = flat, pointing forwards); nil works it out.
    var feet: [Double?] = [nil, nil]
    var shrug: Double = 0
    /// Below 1 when the trunk points towards the viewer, as in a bent-over row seen from the front.
    var trunk: Double = 1
    /// The whole figure turned around the hip, degrees clockwise: -90 lays a front view down with the head on the left.
    var turn: Double = 0
}

/// Every joint of a pose, ready to draw.
struct FigureRig {
    var view: FigureView
    var hip: CGPoint
    var hips: [CGPoint]
    var neck: CGPoint
    var shoulders: [CGPoint]
    var head: CGPoint
    var elbows: [CGPoint]
    var hands: [CGPoint]
    var knees: [CGPoint]
    var ankles: [CGPoint]
    var toes: [CGPoint]
    var heels: [CGPoint]

    static let trunkLength = 56.0, headGap = 20.0, upperArm = 33.0, foreArm = 32.0, thigh = 50.0, shin = 46.0
    static let footLength = 19.0, heelLength = 6.0, shoulderHalf = 19.0, hipHalf = 9.0

    /// Unit vector of the trunk, from the hip to the neck.
    var trunkAxis: CGVector { (neck - hip).unit }
    /// Points forwards (side view) or to the right edge (front and back) at right angles to the trunk.
    var trunkSide: CGVector { CGVector(dx: -trunkAxis.dy, dy: trunkAxis.dx) }

    /// A point on the trunk: `along` from the hip (0) to the neck (1), `out` towards the chest or the right side.
    func onTrunk(_ along: Double, out: Double = 0) -> CGPoint {
        hip + (neck - hip) * along + trunkSide * out
    }
}

extension FigurePose {
    static func dir(_ degrees: Double, _ side: Double = 1) -> CGVector {
        let a = degrees * .pi / 180
        return CGVector(dx: side * sin(a), dy: cos(a))
    }

    static func angle(of v: CGVector, side: Double = 1) -> Double {
        atan2(side * v.dx, v.dy) * 180 / .pi
    }

    /// The default lean of the head for a trunk lean: upright looks ahead, bent over keeps the neck long, lying follows the trunk.
    static func headLean(_ lean: Double, view: FigureView) -> Double {
        guard view == .side else { return lean }
        if lean < 0 { return lean }
        return lean * (0.55 + 0.35 * min(1, max(0, (lean - 40) / 40)))
    }

    func resolve(_ view: FigureView) -> FigureRig {
        let axis = Self.dir(180 - lean)
        let side = CGVector(dx: -axis.dy, dy: axis.dx)
        let trunkLength = FigureRig.trunkLength * trunk
        let neck = hip + axis * (trunkLength + shrug * 0.3)
        let headDir = Self.dir(180 - (head ?? Self.headLean(lean, view: view)))
        let headPoint = neck + headDir * FigureRig.headGap

        let sides: [Double] = view == .side ? [1, 1] : [1, -1]
        let shoulders: [CGPoint]
        let hips: [CGPoint]
        if view == .side {
            shoulders = [neck + axis * shrug * 0.7, neck + axis * shrug * 0.7]
            hips = [hip, hip]
        } else {
            shoulders = [neck + side * FigureRig.shoulderHalf + axis * shrug, neck - side * FigureRig.shoulderHalf + axis * shrug]
            hips = [hip + side * FigureRig.hipHalf, hip - side * FigureRig.hipHalf]
        }

        var elbows: [CGPoint] = [], hands: [CGPoint] = [], knees: [CGPoint] = [], ankles: [CGPoint] = []
        var toes: [CGPoint] = [], heels: [CGPoint] = []
        for i in 0..<2 {
            let s = sides[i]
            let (e, h) = Self.solve(arms[i], root: shoulders[i], neck: neck, axis: axis, l1: FigureRig.upperArm, l2: FigureRig.foreArm, side: s)
            elbows.append(e); hands.append(h)
            let (k, a) = Self.solve(legs[i], root: hips[i], neck: neck, axis: axis, l1: FigureRig.thigh, l2: FigureRig.shin, side: s)
            knees.append(k); ankles.append(a)
            if view == .side {
                let footAngle: Double
                if let set = feet[i] {
                    footAngle = set
                } else if case .to = legs[i] {
                    footAngle = 90
                } else {
                    footAngle = Self.angle(of: a - k) + 90
                }
                toes.append(a + Self.dir(footAngle) * FigureRig.footLength)
                heels.append(a - Self.dir(footAngle) * FigureRig.heelLength + CGVector(dx: 0, dy: 2))
            } else {
                let down = (a - k).unit
                let outward = CGVector(dx: -down.dy, dy: down.dx) * s
                toes.append(a + down * 5 + outward * 6)
                heels.append(a + down * 4)
            }
        }

        var rig = FigureRig(view: view, hip: hip, hips: hips, neck: neck, shoulders: shoulders, head: headPoint,
                            elbows: elbows, hands: hands, knees: knees, ankles: ankles, toes: toes, heels: heels)
        if turn != 0 { rig.rotate(by: turn, around: hip) }
        return rig
    }

    /// Two-part limb: where the elbow or knee and the hand or ankle end up.
    static func solve(_ limb: Limb, root: CGPoint, neck: CGPoint, axis: CGVector, l1: Double, l2: Double, side: Double) -> (CGPoint, CGPoint) {
        switch limb {
        case let .ang(upper, lower):
            let mid = root + dir(upper, side) * l1
            return (mid, mid + dir(lower, side) * l2)
        case let .angLen(upper, lower, len1, len2):
            let mid = root + dir(upper, side) * len1
            return (mid, mid + dir(lower, side) * len2)
        case let .straight(target):
            return (root + (target - root) * 0.5, target)
        case let .to(target, bend):
            return (ik(root: root, target: target, l1: l1, l2: l2, prefer: dir(bend, side)), target)
        case let .onTrunk(offset, bend):
            let forward = CGVector(dx: -axis.dy, dy: axis.dx)
            let target = neck + forward * offset.dx - axis * offset.dy
            return (ik(root: root, target: target, l1: l1, l2: l2, prefer: dir(bend, side)), target)
        }
    }

    static func ik(root: CGPoint, target: CGPoint, l1: Double, l2: Double, prefer: CGVector) -> CGPoint {
        let v = target - root
        let d = max(abs(l1 - l2) + 0.1, min(l1 + l2 - 0.05, v.length))
        let base = atan2(v.dy, v.dx)
        let offset = acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
        let a = root + CGVector(dx: cos(base + offset), dy: sin(base + offset)) * l1
        let b = root + CGVector(dx: cos(base - offset), dy: sin(base - offset)) * l1
        return (a - root).dot(prefer) >= (b - root).dot(prefer) ? a : b
    }

    /// The pose part of the way from `self` to `other`. Limbs of the same kind blend their targets, so a hand stays on the bar.
    func blend(to other: FigurePose, _ t: Double, view: FigureView) -> FigurePose {
        let sides: [Double] = view == .side ? [1, 1] : [1, -1]
        func limb(_ a: Limb, _ b: Limb, rootA: CGPoint, rootB: CGPoint, endA: CGPoint, endB: CGPoint,
                  midA: CGPoint, midB: CGPoint, side: Double) -> Limb {
            switch (a, b) {
            case let (.ang(u1, f1), .ang(u2, f2)):
                return .ang(Self.lerpAngle(u1, u2, t), Self.lerpAngle(f1, f2, t))
            case let (.to(p1, b1), .to(p2, b2)):
                return .to(p1.lerp(p2, t), bend: Self.lerpAngle(b1, b2, t))
            case let (.onTrunk(o1, b1), .onTrunk(o2, b2)):
                return .onTrunk(CGVector(dx: o1.dx + (o2.dx - o1.dx) * t, dy: o1.dy + (o2.dy - o1.dy) * t), bend: Self.lerpAngle(b1, b2, t))
            case let (.straight(p1), .straight(p2)):
                return .straight(p1.lerp(p2, t))
            default:
                // Turns undone first, so the angles stay in the figure's own frame.
                let ua = Self.angle(of: midA - rootA, side: side), fa = Self.angle(of: endA - midA, side: side)
                let ub = Self.angle(of: midB - rootB, side: side), fb = Self.angle(of: endB - midB, side: side)
                let l1 = (midA - rootA).length + ((midB - rootB).length - (midA - rootA).length) * t
                let l2 = (endA - midA).length + ((endB - midB).length - (endA - midA).length) * t
                return .angLen(Self.lerpAngle(ua, ub, t), Self.lerpAngle(fa, fb, t), l1, l2)
            }
        }
        // Mixed limbs need the unturned joints, so resolve again without the turn.
        var plainA = self, plainB = other
        plainA.turn = 0; plainB.turn = 0
        let pa = plainA.resolve(view), pb = plainB.resolve(view)
        var arms: [Limb] = [], legs: [Limb] = []
        for i in 0..<2 {
            arms.append(limb(self.arms[i], other.arms[i], rootA: pa.shoulders[i], rootB: pb.shoulders[i], endA: pa.hands[i], endB: pb.hands[i],
                             midA: pa.elbows[i], midB: pb.elbows[i], side: sides[i]))
            legs.append(limb(self.legs[i], other.legs[i], rootA: pa.hips[i], rootB: pb.hips[i], endA: pa.ankles[i], endB: pb.ankles[i],
                             midA: pa.knees[i], midB: pb.knees[i], side: sides[i]))
        }
        let headA = head ?? Self.headLean(lean, view: view), headB = other.head ?? Self.headLean(other.lean, view: view)
        var feet: [Double?] = [nil, nil]
        for i in 0..<2 {
            if let fa = self.feet[i] ?? (other.feet[i] != nil ? 90 : nil), let fb = other.feet[i] ?? (self.feet[i] != nil ? 90 : nil) {
                feet[i] = fa + (fb - fa) * t
            }
        }
        return FigurePose(hip: hip.lerp(other.hip, t), lean: lean + (other.lean - lean) * t, head: headA + (headB - headA) * t,
                          arms: arms, legs: legs, feet: feet, shrug: shrug + (other.shrug - shrug) * t,
                          trunk: trunk + (other.trunk - trunk) * t, turn: turn + (other.turn - turn) * t)
    }

    static func lerpAngle(_ a: Double, _ b: Double, _ t: Double) -> Double {
        var d = (b - a).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return a + d * t
    }
}

extension FigureRig {
    mutating func rotate(by degrees: Double, around c: CGPoint) {
        let a = degrees * .pi / 180, cs = cos(a), sn = sin(a)
        func r(_ p: CGPoint) -> CGPoint {
            let x = p.x - c.x, y = p.y - c.y
            return CGPoint(x: c.x + x * cs - y * sn, y: c.y + x * sn + y * cs)
        }
        hip = r(hip); hips = hips.map(r); neck = r(neck); shoulders = shoulders.map(r); head = r(head)
        elbows = elbows.map(r); hands = hands.map(r); knees = knees.map(r); ankles = ankles.map(r)
        toes = toes.map(r); heels = heels.map(r)
    }
}

// MARK: - Small vector maths

extension CGPoint {
    static func + (p: CGPoint, v: CGVector) -> CGPoint { CGPoint(x: p.x + v.dx, y: p.y + v.dy) }
    static func - (p: CGPoint, v: CGVector) -> CGPoint { CGPoint(x: p.x - v.dx, y: p.y - v.dy) }
    static func - (a: CGPoint, b: CGPoint) -> CGVector { CGVector(dx: a.x - b.x, dy: a.y - b.y) }
    func lerp(_ other: CGPoint, _ t: Double) -> CGPoint { CGPoint(x: x + (other.x - x) * t, y: y + (other.y - y) * t) }
    func offset(_ dx: Double, _ dy: Double) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
}

extension CGVector {
    static func * (v: CGVector, k: Double) -> CGVector { CGVector(dx: v.dx * k, dy: v.dy * k) }
    static func + (a: CGVector, b: CGVector) -> CGVector { CGVector(dx: a.dx + b.dx, dy: a.dy + b.dy) }
    static prefix func - (v: CGVector) -> CGVector { CGVector(dx: -v.dx, dy: -v.dy) }
    var length: Double { hypot(dx, dy) }
    var unit: CGVector { let l = max(length, 0.0001); return CGVector(dx: dx / l, dy: dy / l) }
    func dot(_ o: CGVector) -> Double { dx * o.dx + dy * o.dy }
}
