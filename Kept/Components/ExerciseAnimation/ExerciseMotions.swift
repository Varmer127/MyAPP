import SwiftUI

/// The movement of every built-in exercise, found by its photo key (stable, unlike the shown name).
/// The figure stands on the floor at y = 196 and faces right in the side view; the grid is 200 wide.
enum ExerciseMotions {
    static func motion(for exercise: CatalogExercise) -> ExerciseMotion? {
        motion(photo: exercise.photo)
    }

    // MARK: Shared pieces

    static func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    /// Both feet planted at one spot (side view), knees bending forwards.
    static func feet(_ x: Double = 96, _ y: Double = 196, bend: Double = 90) -> [Limb] {
        [.to(P(x, y), bend: bend), .to(P(x, y), bend: bend)]
    }

    static func both(_ limb: Limb) -> [Limb] { [limb, limb] }

    /// Front and back views: the right limb and the left one mirrored around the middle of the picture.
    static func sym(_ limb: Limb, center: Double = 100) -> [Limb] { [limb, mirror(limb, center: center)] }

    static func mirror(_ limb: Limb, center: Double = 100) -> Limb {
        switch limb {
        case let .to(p, bend): .to(P(2 * center - p.x, p.y), bend: bend)
        case let .straight(p): .straight(P(2 * center - p.x, p.y))
        default: limb
        }
    }

    static func neck(_ hip: CGPoint, _ lean: Double) -> CGPoint { hip + FigurePose.dir(180 - lean) * FigureRig.trunkLength }

    /// A point on the trunk of a side-view pose: `along` 0 at the hip, 1 at the neck; `out` towards the chest.
    static func onTrunk(_ hip: CGPoint, _ lean: Double, _ along: Double, _ out: Double = 0) -> CGPoint {
        let axis = FigurePose.dir(180 - lean)
        return hip + axis * (FigureRig.trunkLength * along) + CGVector(dx: -axis.dy, dy: axis.dx) * out
    }

    /// A bench pad under a lying trunk, from below the hip to past the head.
    static func benchUnder(_ hip: CGPoint, _ lean: Double, gap: Double = 20, from: Double = -0.25, to: Double = 1.3) -> Prop {
        .bench(onTrunk(hip, lean, from, -gap), onTrunk(hip, lean, to, -gap))
    }

    /// A machine pad behind or under the trunk.
    static func padUnder(_ hip: CGPoint, _ lean: Double, gap: Double = 19, from: Double = 0.05, to: Double = 1.05, radius: Double = 6) -> Prop {
        .pad(onTrunk(hip, lean, from, -gap), onTrunk(hip, lean, to, -gap), radius)
    }

    static let hang: Limb = .ang(3, 1)
    static let armsForward: Limb = .ang(88, 88)
    static let crossed: Limb = .onTrunk(CGVector(dx: 12, dy: 20), bend: 0)
    static let handsBehindHead: Limb = .onTrunk(CGVector(dx: -2, dy: -10), bend: 140)
    static let onHips: Limb = .onTrunk(CGVector(dx: 2, dy: 50), bend: -90)

    static func standing(_ hip: CGPoint = P(96, 100), lean: Double = 2, arms: [Limb], feetAt x: Double = 96) -> FigurePose {
        FigurePose(hip: hip, lean: lean, arms: arms, legs: feet(x))
    }

    /// Seated upright on a bench or machine seat, thighs forwards, feet on the floor.
    static func seated(_ hip: CGPoint = P(80, 150), lean: Double = 0, arms: [Limb], feetX: Double? = nil) -> FigurePose {
        FigurePose(hip: hip, lean: lean, arms: arms, legs: feet(feetX ?? hip.x + 50, 196))
    }

    static func seat(_ hip: CGPoint, width: Double = 56, back: Bool = false, lean: Double = 0) -> [Prop] {
        var props: [Prop] = [.bench(P(hip.x - 18, hip.y + 17), P(hip.x - 18 + width, hip.y + 17))]
        if back { props.append(padUnder(hip, lean, gap: 18, from: 0.1, to: 1.05)) }
        return props
    }

    /// Front view standing.
    static func facing(_ hip: CGPoint = P(100, 100), lean: Double = 0, arms: [Limb], stance: Double = 11, shrug: Double = 0) -> FigurePose {
        FigurePose(hip: hip, lean: lean, arms: arms, legs: sym(.to(P(100 + stance, 196), bend: 90)), shrug: shrug)
    }

    /// Front or back view seated: thighs point at the viewer, so they look short.
    static func frontSeated(_ hip: CGPoint = P(100, 146), arms: [Limb], spread: Double = 12, trunk: Double = 1, lean: Double = 0) -> FigurePose {
        FigurePose(hip: hip, lean: lean, arms: arms, legs: sym(.angLen(spread, 0, 16, 44)), trunk: trunk)
    }

    static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint { a.lerp(b, t) }
}

// MARK: - Legs: squats, lunges, hinges, bridges, machines

extension ExerciseMotions {
    enum SquatLoad { case back, front, goblet, zercher, none, dumbbells, kettlebellFront }

    static func squat(_ load: SquatLoad, depth: Double = 1, box: Bool = false, smith: Bool = false, jump: Bool = false) -> ExerciseMotion {
        let upright: Bool = load == .front || load == .goblet || load == .zercher || load == .kettlebellFront
        let bottomHip = upright ? P(76, 156) : P(72, 156)
        let topHip = P(96, 100)
        let hip = topHip.lerp(bottomHip, depth)
        let bottomLean = (upright ? 20 : 37) * depth + 3 * (1 - depth)

        let arms: [Limb]
        var props: [Prop] = [.floor]
        var front: [Prop] = []
        var trace: PropAnchor = .hip
        switch load {
        case .back:
            arms = both(.onTrunk(CGVector(dx: -6, dy: 1), bend: -30))
            front = [.barbell(.trunk(0.99, -6))]
            trace = .trunk(0.99, -6)
        case .front:
            arms = both(.onTrunk(CGVector(dx: 10, dy: 2), bend: 90))
            front = [.barbell(.trunk(0.98, 10))]
            trace = .trunk(0.98, 10)
        case .goblet:
            arms = both(.onTrunk(CGVector(dx: 16, dy: 14), bend: 0))
            front = [.dumbbell(.trunk(0.74, 18))]
            trace = .trunk(0.74, 18)
        case .kettlebellFront:
            arms = both(.ang(80, 80))
            front = [.kettlebell(.hand(0))]
            trace = .hand(0)
        case .zercher:
            arms = both(.onTrunk(CGVector(dx: 12, dy: 12), bend: 20))
            front = [.barbell(.elbow(0))]
            trace = .elbow(0)
        case .none:
            arms = both(armsForward)
        case .dumbbells:
            arms = both(hang)
            front = [.dumbbell(.hand(0))]
            trace = .hand(0)
        }
        if box { props.append(.box(CGRect(x: 40, y: 168, width: 38, height: 35))) }
        if smith { props.append(.line(P(110, -10), P(110, 201), 3)) }

        var frames = [FigurePose(hip: topHip, lean: 3, arms: arms, legs: feet()),
                      FigurePose(hip: hip, lean: bottomLean, arms: arms, legs: feet())]
        if jump {
            frames.append(FigurePose(hip: P(97, 84), lean: 4, arms: both(.ang(150, 160)), legs: both(.ang(1, 0)), feet: [30, 30]))
            frames[1].arms = both(.ang(-30, -20))
            frames[0].arms = both(hang)
        }
        return ExerciseMotion(frames: frames, behind: props, front: front, trace: [trace], joint: .knee(0),
                              cue: jump ? .softLanding : .deep, zoom: jump ? 0.9 : 1)
    }

    static func sumoGobletSquat() -> ExerciseMotion {
        let arms = sym(.to(P(102, 150), bend: 30))
        let low = sym(.to(P(102, 172), bend: 30))
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: P(100, 104), arms: arms, legs: sym(.to(P(134, 196), bend: 90))),
            FigurePose(hip: P(100, 138), arms: low, legs: sym(.to(P(134, 196), bend: 90))),
        ], front: [.dumbbell(.hands)], trace: [.hip], joint: .knee(0), cue: .deep)
    }

    static func hackSquat() -> ExerciseMotion {
        let arms = both(.onTrunk(CGVector(dx: 4, dy: -2), bend: 0))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(92, 102), lean: -8, arms: arms, legs: feet(104, 192)),
            FigurePose(hip: P(68, 150), lean: 2, arms: arms, legs: feet(104, 192)),
        ], behind: [.floor, .line(P(40, 201), P(100, 10), 5), .line(P(96, 194), P(130, 188), 5)],
        front: [.roller(.trunk(1.0, 4))], trace: [.hip], joint: .knee(0), cue: .deep)
    }

    static func sissySquat() -> ExerciseMotion {
        ExerciseMotion(frames: [
            FigurePose(hip: P(96, 100), lean: 0, arms: both(armsForward), legs: feet()),
            FigurePose(hip: P(116, 142), lean: -28, head: -10, arms: both(armsForward), legs: feet(), feet: [55, 55]),
        ], trace: [.knee(0)], joint: .knee(0), cue: .slowDown)
    }

    static func pistolSquat() -> ExerciseMotion {
        let arms = both(.ang(82, 84))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(96, 100), lean: 3, arms: arms, legs: [.to(P(96, 196), bend: 90), .ang(25, 30)]),
            FigurePose(hip: P(74, 160), lean: 32, arms: arms, legs: [.to(P(96, 196), bend: 90), .ang(80, 86)]),
        ], front: [.kettlebell(.hand(0))], trace: [.hip], joint: .knee(0), cue: .deep)
    }

    static func legPress(calves: Bool = false) -> ExerciseMotion {
        let hip = P(70, 158), lean = -55.0
        let arms = both(.to(P(78, 176), bend: 0))
        let bent = FigurePose(hip: hip, lean: lean, arms: arms, legs: both(.to(P(116, 118), bend: 160)), feet: [222, 222])
        let straight = FigurePose(hip: hip, lean: lean, arms: arms, legs: both(.to(P(140, 92), bend: 160)), feet: [222, 222])
        var pointed = straight
        pointed.feet = [250, 250]
        let platform: Prop = calves ? .platform(.p(P(156, 92)), CGVector(dx: -0.65, dy: -0.76), 26)
                                    : .platform(.between(.toe(0), .ankle(0), 0.4), CGVector(dx: -0.65, dy: -0.76), 26)
        return ExerciseMotion(frames: calves ? [straight, pointed] : [bent, straight],
                              behind: [.floor, padUnder(hip, lean, gap: 17, from: -0.2, to: 1.1, radius: 7), .line(P(60, 201), P(70, 176), 4)],
                              front: [platform], trace: [.ankle(0)], joint: calves ? .ankle(0) : .knee(0),
                              cue: calves ? .onToes : .fullRange)
    }

    enum LungeKind { case forward, reverse, walking, barbell, bulgarian }

    static func lunge(_ kind: LungeKind) -> ExerciseMotion {
        let barbell = kind == .barbell
        let arms: [Limb] = barbell ? both(.onTrunk(CGVector(dx: -6, dy: 1), bend: -30)) : both(hang)
        let loads: [Prop] = barbell ? [.barbell(.trunk(0.99, -6))] : kind == .walking ? [] : [.dumbbell(.hand(0))]
        let armsWalk: [Limb] = kind == .walking ? both(onHips) : arms
        var props: [Prop] = [.floor]
        let frames: [FigurePose]
        switch kind {
        case .bulgarian:
            props.append(.bench(P(14, 156), P(60, 156)))
            frames = [
                FigurePose(hip: P(88, 104), lean: 6, arms: arms, legs: [.to(P(112, 196), bend: 90), .to(P(48, 146), bend: 0)], feet: [nil, 200]),
                FigurePose(hip: P(80, 144), lean: 12, arms: arms, legs: [.to(P(112, 196), bend: 90), .to(P(48, 146), bend: 0)], feet: [nil, 200]),
            ]
        case .reverse:
            frames = [
                FigurePose(hip: P(96, 100), lean: 3, arms: arms, legs: feet()),
                FigurePose(hip: P(86, 144), lean: 6, arms: arms, legs: [.to(P(104, 196), bend: 90), .to(P(40, 190), bend: 20)], feet: [nil, 45]),
            ]
        default:
            frames = [
                FigurePose(hip: P(80, 100), lean: 3, arms: armsWalk, legs: feet(80)),
                FigurePose(hip: P(94, 144), lean: 4, arms: armsWalk, legs: [.to(P(126, 196), bend: 90), .to(P(50, 190), bend: 20)], feet: [nil, 45]),
            ]
        }
        return ExerciseMotion(frames: frames, behind: props, front: loads, trace: [.hip], joint: .knee(0), cue: .backKneeDown)
    }

    static func stepUp(jump: Bool = false) -> ExerciseMotion {
        let box = CGRect(x: 104, y: jump ? 150 : 158, width: 60, height: jump ? 53 : 45)
        let top = box.minY - 2
        if jump {
            return ExerciseMotion(frames: [
                FigurePose(hip: P(66, 100), lean: 3, arms: both(hang), legs: feet(66)),
                FigurePose(hip: P(58, 132), lean: 35, arms: both(.ang(-40, -30)), legs: feet(66)),
                FigurePose(hip: P(124, 116), lean: 14, arms: both(.ang(70, 80)), legs: feet(132, top)),
            ], behind: [.floor, .box(box)], trace: [.hip], cue: .softLanding, zoom: 0.92)
        }
        let arms = both(hang)
        return ExerciseMotion(frames: [
            FigurePose(hip: P(80, 104), lean: 12, arms: arms, legs: [.to(P(126, top), bend: 90), .to(P(80, 196), bend: 90)]),
            FigurePose(hip: P(122, 62), lean: 3, arms: arms, legs: [.to(P(126, top), bend: 90), .to(P(118, top - 6), bend: 90)]),
        ], behind: [.floor, .box(box)], front: [.dumbbell(.hand(0))], trace: [.hip], joint: .knee(0), cue: .lockout, zoom: 0.92)
    }

    enum HingeKind { case conventional, romanian, stiff, dumbbell, trapBar, rack, goodMorning }

    static func hinge(_ kind: HingeKind) -> ExerciseMotion {
        let top = P(96, 100)
        var hip = P(61, 131), lean = 70.0, bar = P(108, 179)
        var topBar = P(100, 109)
        var props: [Prop] = [.floor]
        switch kind {
        case .conventional: break
        case .romanian: hip = P(70, 106); lean = 76; bar = P(106, 152)
        case .stiff: hip = P(72, 102); lean = 84; bar = P(104, 164)
        case .dumbbell: hip = P(70, 106); lean = 76; bar = P(106, 154)
        case .trapBar: hip = P(70, 140); lean = 46; bar = P(97, 176); topBar = P(97, 109)
        case .rack:
            hip = P(76, 112); lean = 44; bar = P(104, 140)
            props += [.line(P(128, 146), P(128, 201), 4), .line(P(118, 146), P(138, 146), 3)]
        case .goodMorning: hip = P(76, 104); lean = 80
        }
        if kind == .goodMorning {
            let arms = both(.onTrunk(CGVector(dx: -6, dy: 1), bend: -30))
            return ExerciseMotion(frames: [
                FigurePose(hip: top, lean: 2, arms: arms, legs: feet()),
                FigurePose(hip: hip, lean: lean, arms: arms, legs: feet()),
            ], behind: props, front: [.barbell(.trunk(0.99, -6))], trace: [.trunk(0.99, -6)], joint: .hip(0), cue: .flatBack)
        }
        let load: Prop = kind == .dumbbell ? .dumbbell(.hand(0)) : .barbell(.hand(0))
        return ExerciseMotion(frames: [
            FigurePose(hip: top, lean: 2, arms: both(.to(topBar, bend: 90)), legs: feet()),
            FigurePose(hip: hip, lean: lean, arms: both(.to(bar, bend: 90)), legs: feet()),
        ], behind: props, front: [load], trace: [.hand(0)], joint: .hip(0), cue: .flatBack)
    }

    static func sumoDeadlift() -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            FigurePose(hip: P(100, 102), arms: sym(.to(P(110, 150), bend: 90)), legs: sym(.to(P(138, 196), bend: 90))),
            FigurePose(hip: P(100, 136), arms: sym(.to(P(110, 178), bend: 90)), legs: sym(.to(P(138, 196), bend: 90)), trunk: 0.72),
        ], front: [.barbell(.hands)], trace: [.hands], joint: .knee(0), cue: .flatBack)
    }

    static func singleLegDeadlift() -> ExerciseMotion {
        ExerciseMotion(frames: [
            FigurePose(hip: P(96, 100), lean: 2, arms: both(hang), legs: [.to(P(96, 196), bend: 90), .ang(-4, -4)]),
            FigurePose(hip: P(88, 104), lean: 82, arms: both(.ang(4, 4)), legs: [.to(P(96, 196), bend: 90), .ang(-84, -88)]),
        ], front: [.kettlebell(.hand(0))], trace: [.hand(0)], joint: .hip(0), cue: .flatBack)
    }

    static func kettlebellSwing() -> ExerciseMotion {
        ExerciseMotion(frames: [
            FigurePose(hip: P(76, 114), lean: 62, arms: both(.ang(-22, -30)), legs: feet()),
            FigurePose(hip: P(96, 100), lean: -3, arms: both(.ang(92, 94)), legs: feet()),
        ], front: [.kettlebell(.hand(0))], trace: [.hand(0)], joint: .hip(0), cue: .fromHips, tempo: 1.3)
    }

    static func pullThrough() -> ExerciseMotion {
        ExerciseMotion(frames: [
            FigurePose(hip: P(110, 112), lean: 66, arms: both(.to(P(84, 170), bend: 0)), legs: feet(118)),
            FigurePose(hip: P(118, 100), lean: -2, arms: both(.to(P(126, 116), bend: 0)), legs: feet(118)),
        ], behind: [.floor, .cable(P(22, 192), .hand(0))], trace: [.hand(0)], joint: .hip(0), cue: .fromHips)
    }

    static func hyperextension() -> ExerciseMotion {
        let hip = P(100, 112)
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: 160, arms: both(crossed), legs: both(.to(P(52, 184), bend: 180)), feet: [150, 150]),
            FigurePose(hip: hip, lean: 34, arms: both(crossed), legs: both(.to(P(52, 184), bend: 180)), feet: [150, 150]),
        ], behind: [.floor, .pad(P(104, 128), P(120, 110), 6), .line(P(110, 124), P(70, 201), 4),
                    .line(P(40, 194), P(60, 186), 5)], trace: [.head], joint: .hip(0), cue: .straightLine)
    }

    static func gluteHamRaise(onFloor: Bool) -> ExerciseMotion {
        let knee = onFloor ? 190.0 : 150.0
        let shift = onFloor ? -30.0 : -20.0
        let ankle = P(54 + shift, knee - 4)
        let legs = both(.to(ankle, bend: 60))
        var props: [Prop] = [.floor]
        if !onFloor { props += [.pad(P(86 + shift, knee + 12), P(118 + shift, knee + 12), 7), .line(P(100 + shift, knee + 18), P(100 + shift, 201), 4)] }
        return ExerciseMotion(frames: [
            FigurePose(hip: P(100 + shift, knee - 50), lean: 2, arms: both(crossed), legs: legs, feet: [180, 180]),
            FigurePose(hip: P(148 + shift, knee - 6), lean: 88, arms: both(onFloor ? .to(P(150, 196), bend: 200) : crossed), legs: legs, feet: [180, 180]),
        ], behind: props, front: [.roller(.p(P(52 + shift, knee - 12)))], trace: [.head], joint: .knee(0), cue: .slowDown, zoom: 0.92)
    }

    enum BridgeKind { case hipThrust, floor, floorBarbell, singleLeg }

    static func bridge(_ kind: BridgeKind) -> ExerciseMotion {
        let thrust = kind == .hipThrust
        let low = thrust ? P(82, 178) : P(119, 186)
        let high = thrust ? P(104, 138) : P(119, 165)
        let lowLean = thrust ? -36.0 : -94.0
        let highLean = thrust ? -90.0 : -112.0
        let feetAt = P(thrust ? 126 : 156, 196)
        let barbell = thrust || kind == .floorBarbell
        let arms: [Limb] = barbell ? both(.onTrunk(CGVector(dx: 14, dy: 52), bend: 0)) : both(.ang(270, 270))
        var props: [Prop] = [.floor]
        if thrust { props.append(.bench(P(14, 152), P(60, 152))) }
        var legsLow: [Limb] = both(.to(feetAt, bend: 180)), legsHigh = legsLow
        if kind == .singleLeg {
            legsLow[1] = .ang(100, 100)
            legsHigh[1] = .ang(112, 112)
        }
        return ExerciseMotion(frames: [
            FigurePose(hip: low, lean: lowLean, arms: arms, legs: legsLow),
            FigurePose(hip: high, lean: highLean, arms: arms, legs: legsHigh),
        ], behind: props, front: barbell ? [.barbell(.trunk(0.04, 14))] : [], trace: [.hip], joint: .hip(0), cue: .hipsUp,
        zoom: kind == .singleLeg ? 0.9 : 1)
    }

    enum LegMachine { case extensionMachine, seatedCurl, lyingCurl, standingCurl }

    static func legMachine(_ kind: LegMachine) -> ExerciseMotion {
        switch kind {
        case .extensionMachine, .seatedCurl:
            let hip = P(78, 146)
            let start: Limb = kind == .extensionMachine ? .ang(90, 2) : .ang(90, 82)
            let end: Limb = kind == .extensionMachine ? .ang(90, 86) : .ang(90, -12)
            let arms = both(.to(P(90, 166), bend: 0))
            var props: [Prop] = [.floor] + seat(hip, width: 64, back: true, lean: -6)
            props.append(.lever(P(128, 146), .ankle(0)))
            if kind == .seatedCurl { props.append(.pad(P(102, 132), P(128, 132), 5)) }
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: -6, arms: arms, legs: both(start)),
                FigurePose(hip: hip, lean: -6, arms: arms, legs: both(end)),
            ], behind: props, front: [.roller(.offset(.ankle(0), kind == .seatedCurl ? -8 : 4, kind == .seatedCurl ? 0 : -6))],
            trace: [.ankle(0)], joint: .knee(0), cue: .squeeze)
        case .lyingCurl:
            let hip = P(104, 150)
            let arms = both(.to(P(150, 172), bend: 0))
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: 90, arms: arms, legs: both(.ang(-90, -90)), feet: [0, 0]),
                FigurePose(hip: hip, lean: 90, arms: arms, legs: both(.ang(-90, 168)), feet: [-100, -100]),
            ], behind: [.floor, .bench(P(54, 171), P(176, 171)), .lever(P(56, 158), .ankle(0))],
            front: [.roller(.offset(.ankle(0), 0, 0))], trace: [.ankle(0)], joint: .knee(0), cue: .squeeze, zoom: 0.94)
        case .standingCurl:
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, 100), lean: 12, arms: both(.to(P(130, 104), bend: 0)), legs: [.ang(2, 2), .to(P(96, 196), bend: 90)]),
                FigurePose(hip: P(96, 100), lean: 12, arms: both(.to(P(130, 104), bend: 0)), legs: [.ang(6, -120), .to(P(96, 196), bend: 90)]),
            ], behind: [.floor, .pad(P(124, 120), P(124, 90), 5), .lever(P(98, 150), .ankle(0))],
            front: [.roller(.ankle(0))], trace: [.ankle(0)], joint: .knee(0), cue: .squeeze)
        }
    }

    static func thighMachine(adductor: Bool) -> ExerciseMotion {
        let open = sym(.angLen(48, 20, 16, 44)), closed = sym(.angLen(10, 2, 16, 44))
        let arms = sym(.to(P(130, 150), bend: 0))
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: P(100, 146), arms: arms, legs: adductor ? open : closed),
            FigurePose(hip: P(100, 146), arms: arms, legs: adductor ? closed : open),
        ], behind: [.floor, .pad(P(80, 160), P(120, 160), 7), .pad(P(84, 90), P(116, 90), 14)],
        front: [.roller(.knee(0)), .roller(.knee(1))], trace: [.knee(0), .knee(1)], cue: .squeeze)
    }

    enum CalfKind { case standing, seated, dumbbellStep }

    static func calfRaise(_ kind: CalfKind) -> ExerciseMotion {
        switch kind {
        case .standing, .dumbbellStep:
            let step = kind == .dumbbellStep
            let base = step ? 182.0 : 192.0
            let arms: [Limb] = step ? both(hang) : both(.onTrunk(CGVector(dx: 4, dy: -2), bend: 0))
            var props: [Prop] = [.floor]
            if step { props.append(.box(CGRect(x: 92, y: 186, width: 44, height: 17))) }
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, base - 92), lean: 2, arms: arms, legs: feet(96, base), feet: [104, 104]),
                FigurePose(hip: P(96, base - 104), lean: 2, arms: arms, legs: feet(96, base - 12), feet: [46, 46]),
            ], behind: props, front: step ? [.dumbbell(.hand(0))] : [.platform(.trunk(1.02, -2), CGVector(dx: 1, dy: 0), 30)], trace: [.ankle(0)],
            joint: .ankle(0), cue: .onToes)
        case .seated:
            let hip = P(70, 140)
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: 4, arms: both(.to(P(118, 132), bend: 0)), legs: feet(122, 184), feet: [100, 100]),
                FigurePose(hip: hip, lean: 4, arms: both(.to(P(118, 124), bend: 0)), legs: feet(122, 174), feet: [50, 50]),
            ], behind: [.floor] + seat(hip, width: 40) + [.box(CGRect(x: 116, y: 188, width: 30, height: 15))],
            front: [.platform(.offset(.knee(0), 0, -9), CGVector(dx: 1, dy: 0), 30)],
            trace: [.knee(0)], joint: .ankle(0), cue: .onToes)
        }
    }

    static func kickback(cable: Bool) -> ExerciseMotion {
        if cable {
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, 100), lean: 14, arms: both(.to(P(136, 96), bend: 0)), legs: [.ang(2, 2), .to(P(96, 196), bend: 90)]),
                FigurePose(hip: P(96, 100), lean: 18, arms: both(.to(P(136, 96), bend: 0)), legs: [.ang(-38, -34), .to(P(96, 196), bend: 90)]),
            ], behind: [.floor, .cable(P(160, 192), .ankle(0)), .line(P(140, 60), P(140, 201), 4)],
            trace: [.ankle(0)], joint: .hip(0), cue: .squeeze)
        }
        let hip = P(84, 146), lean = 90.0
        let arms = both(.to(P(140, 196), bend: 0))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: arms, legs: both(.ang(0, -90)), feet: [-90, -90]),
            FigurePose(hip: hip, lean: lean, arms: arms, legs: [.ang(-112, 172), .ang(0, -90)], feet: [-100, -90]),
        ], trace: [.ankle(0)], joint: .hip(0), cue: .squeeze)
    }

    static func monsterWalk() -> ExerciseMotion {
        let arms = sym(onHips)
        let hip = P(100, 114)
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: hip, arms: arms, legs: sym(.to(P(124, 196), bend: 90))),
            FigurePose(hip: hip.offset(4, -2), arms: arms, legs: [.to(P(140, 186), bend: 90), .to(P(76, 196), bend: 90)]),
            FigurePose(hip: hip.offset(8, 0), arms: arms, legs: [.to(P(140, 196), bend: 90), .to(P(84, 196), bend: 90)]),
            FigurePose(hip: hip.offset(4, -2), arms: arms, legs: [.to(P(132, 196), bend: 90), .to(P(80, 186), bend: 90)]),
        ], cyclic: true, front: [.band(.ankle(0), .ankle(1))], cue: .steadyPace, tempo: 0.5)
    }
}
