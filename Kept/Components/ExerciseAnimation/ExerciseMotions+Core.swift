import SwiftUI

// MARK: - Core

extension ExerciseMotions {
    static func plank(side: Bool) -> ExerciseMotion {
        if side {
            let upper: Limb = .ang(108, 108), support: Limb = .angLen(72, 150, 33, 12)
            let legs: [Limb] = [.ang(-3, -3), .ang(3, 3)]
            return ExerciseMotion(view: .front, frames: [
                FigurePose(hip: P(104, 160), arms: [upper, support], legs: legs, turn: -68),
                FigurePose(hip: P(104, 154), arms: [upper, support], legs: legs, turn: -72),
            ], trace: [.hip], cue: .straightLine, tempo: 0.6, zoom: 0.85)
        }
        let legs = both(.to(P(2, 190), bend: 0))
        let arms = both(.ang(0, 90))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(95, 176), lean: 82, arms: arms, legs: legs, feet: [60, 60]),
            FigurePose(hip: P(95, 172), lean: 80, arms: arms, legs: legs, feet: [60, 60]),
        ], cue: .holdBreathe, tempo: 0.6, zoom: 0.9)
    }

    enum CrunchKind { case situp, crunch, oblique, crossBody }

    static func crunch(_ kind: CrunchKind) -> ExerciseMotion {
        let hip = P(110, 186)
        let legs = both(.to(P(154, 196), bend: 180))
        let arms: [Limb] = kind == .situp ? both(crossed) : both(handsBehindHead)
        let topLean: Double = kind == .situp ? -14 : -58
        var topLegs = legs
        if kind == .crossBody || kind == .oblique { topLegs[0] = .ang(160, 80) }
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: -93, arms: arms, legs: legs),
            FigurePose(hip: hip, lean: topLean, arms: arms, legs: topLegs),
        ], trace: [.neck], joint: .hip(0), cue: kind == .situp ? .slowDown : .roundTrunk, zoom: 0.94)
    }

    static func hangingLegRaise() -> ExerciseMotion {
        let arms = both(.to(P(102, -10), bend: 180))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(100, 110), lean: 0, arms: arms, legs: both(.ang(0, 0)), feet: [20, 20]),
            FigurePose(hip: P(104, 108), lean: -6, arms: arms, legs: both(.ang(96, 94)), feet: [170, 170]),
        ], behind: [.bar(P(40, -10), P(160, -10))], front: [.handle(.hand(0))], trace: [.ankle(0)], joint: .hip(0), cue: .noSwing,
        zoom: 0.82, zoomAround: P(100, 100))
    }

    static func lyingLegRaise() -> ExerciseMotion {
        let hip = P(108, 150), lean = -90.0
        let arms = both(.to(P(32, 154), bend: 180))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: arms, legs: both(.ang(86, 86))),
            FigurePose(hip: hip, lean: lean, arms: arms, legs: both(.ang(176, 176))),
        ], behind: [.floor, benchUnder(hip, lean, from: -0.4, to: 1.25)], trace: [.ankle(0)], joint: .hip(0), cue: .slowDown, zoom: 0.94)
    }

    static func cableCrunch(standing: Bool) -> ExerciseMotion {
        if standing {
            let arms = both(.onTrunk(CGVector(dx: -4, dy: -8), bend: 150))
            return ExerciseMotion(frames: [
                ExerciseMotions.standing(lean: 0, arms: arms),
                ExerciseMotions.standing(P(92, 104), lean: 56, arms: arms),
            ], behind: [.floor, .cable(P(20, -6), .hand(0))], trace: [.head], joint: .hip(0), cue: .roundTrunk)
        }
        let legs = both(.to(P(46, 194), bend: 30))
        let arms = both(.onTrunk(CGVector(dx: 6, dy: -10), bend: 120))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(96, 146), lean: 10, arms: arms, legs: legs),
            FigurePose(hip: P(90, 150), lean: 78, arms: arms, legs: legs),
        ], behind: [.floor, .cable(P(150, -8), .hand(0))], trace: [.head], joint: .hip(0), cue: .roundTrunk)
    }

    static func russianTwist() -> ExerciseMotion {
        let hip = P(100, 160)
        let legs = sym(.angLen(30, -10, 20, 30))
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: hip, lean: 14, arms: [.to(P(136, 130), bend: 0), .to(P(136, 130), bend: 0)], legs: legs, trunk: 0.8),
            FigurePose(hip: hip, lean: -14, arms: [.to(P(64, 130), bend: 0), .to(P(64, 130), bend: 0)], legs: legs, trunk: 0.8),
        ], behind: [.floor], front: [.ball(.hand(0))], trace: [.hand(0)], cue: .turnTrunk)
    }

    static func abWheel() -> ExerciseMotion {
        let legs = both(.to(P(36, 194), bend: 20))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(88, 144), lean: 58, arms: both(.to(P(124, 190), bend: 0)), legs: legs, feet: [200, 200]),
            FigurePose(hip: P(110, 168), lean: 84, arms: both(.to(P(184, 190), bend: 0)), legs: legs, feet: [200, 200]),
        ], front: [.wheel(.hand(0), 9)], trace: [.hand(0)], joint: .hip(0), cue: .straightLine, zoom: 0.9)
    }

    static func deadBug() -> ExerciseMotion {
        let hip = P(110, 186)
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: -93, arms: both(.ang(180, 180)), legs: both(.ang(178, 90))),
            FigurePose(hip: hip, lean: -93, arms: [.ang(262, 262), .ang(180, 180)], legs: [.ang(178, 90), .ang(98, 96)]),
        ], trace: [.hand(0)], cue: .slowDown, zoom: 0.94)
    }

    static func pallofPress() -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            facing(arms: [.to(P(103, 94), bend: 0), .to(P(103, 94), bend: 0)], stance: 16),
            facing(arms: [.straight(P(102, 100)), .straight(P(102, 100))], stance: 16),
        ], behind: [.floor, .cable(P(194, 96), .hand(0))], trace: [], cue: .squeeze)
    }

    static func mountainClimbers() -> ExerciseMotion {
        let hand = P(150, 196)
        let arms = both(.to(hand, bend: 205))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(98, 154), lean: 68, arms: arms, legs: [.to(P(104, 192), bend: 120), .to(P(9, 190), bend: 0)], feet: [60, 60]),
            FigurePose(hip: P(98, 154), lean: 68, arms: arms, legs: [.to(P(9, 190), bend: 0), .to(P(104, 192), bend: 120)], feet: [60, 60]),
        ], cyclic: true, cue: .steadyPace, tempo: 0.9, zoom: 0.92)
    }

    static func machineCrunch() -> ExerciseMotion {
        let hip = P(76, 150)
        let arms = both(.onTrunk(CGVector(dx: 10, dy: 4), bend: 60))
        return ExerciseMotion(frames: [
            seated(hip, lean: -2, arms: arms),
            seated(hip, lean: 44, arms: arms),
        ], behind: [.floor] + seat(hip, width: 44), front: [.platform(.trunk(0.95, 14), CGVector(dx: 0, dy: 1), 24)],
        trace: [.head], joint: .hip(0), cue: .roundTrunk)
    }

    static func reverseCrunch() -> ExerciseMotion {
        let arms = both(.ang(270, 270))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(112, 186), lean: -93, arms: arms, legs: both(.ang(170, 92))),
            FigurePose(hip: P(110, 180), lean: -102, arms: arms, legs: both(.ang(226, 140))),
        ], trace: [.knee(0)], joint: .hip(0), cue: .slowDown, zoom: 0.94)
    }

    static func woodChop() -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            facing(lean: 8, arms: [.straight(P(156, 30)), .straight(P(150, 34))], stance: 18),
            facing(lean: -10, arms: [.straight(P(56, 150)), .straight(P(52, 146))], stance: 18),
        ], behind: [.floor, .cable(P(194, 12), .hands)], trace: [.hands], cue: .turnTrunk)
    }

    static func flutterKicks() -> ExerciseMotion {
        let hip = P(92, 186)
        let arms = both(.ang(88, 88))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: -93, arms: arms, legs: [.ang(104, 104), .ang(118, 118)]),
            FigurePose(hip: hip, lean: -93, arms: arms, legs: [.ang(118, 118), .ang(104, 104)]),
        ], cyclic: true, cue: .steadyPace, tempo: 0.8, zoom: 0.94)
    }

    static func sideBend() -> ExerciseMotion {
        let arms: [Limb] = [.ang(2, 2), .to(P(84, 30), bend: 140)]
        return ExerciseMotion(view: .front, frames: [
            facing(arms: arms),
            facing(P(96, 100), lean: 18, arms: arms),
        ], front: [.dumbbell(.hand(0))], trace: [.hand(0)], cue: .slowDown)
    }

    static func captainsChair() -> ExerciseMotion {
        let arms = both(.ang(0, 90))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(94, 100), lean: 0, arms: arms, legs: both(.ang(0, 0)), feet: [20, 20]),
            FigurePose(hip: P(96, 98), lean: -4, arms: arms, legs: both(.ang(104, 4))),
        ], behind: [.floor, .pad(P(86, 76), P(130, 76), 5), .pad(P(74, 104), P(74, 54), 6), .line(P(74, 104), P(74, 201), 4)],
        trace: [.knee(0)], joint: .hip(0), cue: .noSwing)
    }

    static func vUp() -> ExerciseMotion {
        let hip = P(118, 186)
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: -93, arms: both(.ang(264, 264)), legs: both(.ang(88, 88))),
            FigurePose(hip: hip, lean: -38, arms: both(.ang(150, 150)), legs: both(.ang(140, 140))),
        ], trace: [.hand(0)], joint: .hip(0), cue: .roundTrunk, zoom: 0.94)
    }
}

// MARK: - Whole body and cardio

extension ExerciseMotions {
    enum LiftKind { case powerClean, snatch, cleanAndJerk, kettlebellClean, kettlebellSnatch, thruster }

    static func olympic(_ kind: LiftKind) -> ExerciseMotion {
        let floorPose = FigurePose(hip: P(61, 131), lean: 70, arms: both(.to(P(108, 179), bend: 90)), legs: feet())
        let rack = FigurePose(hip: P(88, 112), lean: 8, arms: both(.to(P(108, 52), bend: 70)), legs: feet())
        let overhead = FigurePose(hip: P(96, 101), lean: 2, arms: both(.to(P(96, -18), bend: 180)), legs: feet())
        let hingeKB = FigurePose(hip: P(76, 114), lean: 62, arms: both(.ang(-18, -26)), legs: feet())
        let kbRack = FigurePose(hip: P(96, 100), lean: 2, arms: both(.to(P(110, 56), bend: 10)), legs: feet())
        switch kind {
        case .powerClean:
            let pull = FigurePose(hip: P(96, 96), lean: -4, arms: both(.to(P(102, 106), bend: 90)), legs: feet(96, 190), feet: [50, 50],
                                  shrug: 8)
            return ExerciseMotion(frames: [floorPose, pull, rack], front: [.barbell(.hand(0))], trace: [.hand(0)], cue: .explosive)
        case .snatch:
            var wide = floorPose
            wide.arms = both(.to(P(108, 182), bend: 90))
            let catchPose = FigurePose(hip: P(86, 122), lean: 10, arms: both(.to(P(98, -6), bend: 180)), legs: feet())
            return ExerciseMotion(frames: [wide, catchPose], front: [.barbell(.hand(0))], trace: [.hand(0)], cue: .explosive, zoom: 0.84)
        case .cleanAndJerk:
            let split = FigurePose(hip: P(92, 118), lean: 2, arms: both(.to(P(98, -6), bend: 180)),
                                   legs: [.to(P(126, 196), bend: 90), .to(P(56, 192), bend: 20)], feet: [nil, 45])
            return ExerciseMotion(frames: [floorPose, rack, split], front: [.barbell(.hand(0))], trace: [.hand(0)], cue: .lockout, zoom: 0.84)
        case .kettlebellClean:
            return ExerciseMotion(frames: [hingeKB, kbRack], front: [.kettlebell(.hand(0))], trace: [.hand(0)], cue: .fromHips)
        case .kettlebellSnatch:
            return ExerciseMotion(frames: [hingeKB, overhead], front: [.kettlebell(.hand(0))], trace: [.hand(0)], cue: .lockout, zoom: 0.84)
        case .thruster:
            let low = FigurePose(hip: P(76, 154), lean: 22, arms: both(.to(onTrunk(P(76, 154), 22, 0.98, 12), bend: 60)), legs: feet())
            return ExerciseMotion(frames: [kbRack, low, overhead], front: [.kettlebell(.hand(0))], trace: [.hand(0)], cue: .lockout,
                                  zoom: 0.84)
        }
    }

    static func turkishGetUp() -> ExerciseMotion {
        let up: Limb = .ang(180, 180)
        return ExerciseMotion(frames: [
            FigurePose(hip: P(116, 186), lean: -93, arms: [up, .ang(240, 240)], legs: [.to(P(154, 196), bend: 180), .ang(88, 88)]),
            FigurePose(hip: P(114, 184), lean: -40, arms: [up, .to(P(70, 196), bend: 200)], legs: [.to(P(154, 196), bend: 180), .to(P(146, 194), bend: 180)]),
            FigurePose(hip: P(100, 142), lean: 4, arms: [up, .ang(10, 10)], legs: [.to(P(132, 196), bend: 90), .to(P(56, 194), bend: 20)],
                       feet: [nil, 30]),
            FigurePose(hip: P(100, 100), lean: 2, arms: [up, .ang(6, 6)], legs: feet(100)),
        ], front: [.kettlebell(.offset(.hand(0), 0, -16))], trace: [.hand(0)], cue: .lockout, tempo: 0.8, zoom: 0.8)
    }

    static func windmill() -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            facing(arms: [.ang(180, 180), .ang(6, 6)], stance: 18),
            FigurePose(hip: P(116, 106), lean: -62, arms: [.ang(180, 180), .to(P(84, 186), bend: 60)],
                       legs: sym(.to(P(118, 196), bend: 90), center: 100)),
        ], front: [.kettlebell(.offset(.hand(0), 0, -16))], trace: [.hand(1)], cue: .slowDown, zoom: 0.84)
    }

    static func battleRopes() -> ExerciseMotion {
        let legs = feet(100)
        return ExerciseMotion(frames: [
            FigurePose(hip: P(86, 126), lean: 18, arms: [.ang(60, 104), .ang(26, 50)], legs: legs),
            FigurePose(hip: P(86, 126), lean: 18, arms: [.ang(26, 50), .ang(60, 104)], legs: legs),
        ], cyclic: true, behind: [.floor, .wave(.hand(0), P(198, 194))], cue: .steadyPace, tempo: 1.3)
    }

    static func sledPush() -> ExerciseMotion {
        let arms = both(.to(P(150, 110), bend: 0))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(80, 132), lean: 58, arms: arms, legs: [.to(P(110, 196), bend: 90), .to(P(40, 190), bend: 0)], feet: [nil, 40]),
            FigurePose(hip: P(80, 132), lean: 58, arms: arms, legs: [.to(P(40, 190), bend: 0), .to(P(110, 196), bend: 90)], feet: [40, nil]),
        ], cyclic: true, behind: [.floor, .box(CGRect(x: 150, y: 150, width: 44, height: 50)), .line(P(150, 108), P(164, 152), 5)],
        cue: .steadyPace, tempo: 0.7)
    }

    static func ballSlam() -> ExerciseMotion {
        ExerciseMotion(frames: [
            standing(lean: -4, arms: both(.to(P(100, -12), bend: 180))),
            FigurePose(hip: P(74, 140), lean: 48, arms: both(.to(P(124, 186), bend: 0)), legs: feet()),
        ], front: [.ball(.hands)], trace: [.hands], cue: .explosive, tempo: 1.2, zoom: 0.84)
    }

    static func jumpRope() -> ExerciseMotion {
        let arms = sym(.to(P(128, 122), bend: 0))
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: P(100, 101), arms: arms, legs: sym(.to(P(108, 196), bend: 90))),
            FigurePose(hip: P(100, 92), arms: arms, legs: sym(.ang(1, 0))),
        ], cyclic: true, behind: [.floor, .jumpRope], cue: .softLanding, tempo: 1.4)
    }

    enum CardioKind { case bike, airBike, elliptical, stairs, treadmill, rower }

    static func cardio(_ kind: CardioKind) -> ExerciseMotion {
        switch kind {
        case .bike, .airBike:
            let crank = P(108, 168), radius = 17.0
            let hip = P(80, 112), lean = 32.0
            var frames: [FigurePose] = []
            for k in 0..<4 {
                let a = Double(k) * .pi / 2
                let near = P(crank.x + radius * cos(a), crank.y + radius * sin(a))
                let far = P(crank.x - radius * cos(a), crank.y - radius * sin(a))
                var arms = both(.to(P(140, 96), bend: 0))
                if kind == .airBike {
                    arms = [.to(P(k % 2 == 0 ? 146 : 130, 92), bend: -60), .to(P(k % 2 == 0 ? 130 : 146, 92), bend: -60)]
                }
                frames.append(FigurePose(hip: hip, lean: lean, arms: arms, legs: [.to(near, bend: 90), .to(far, bend: 90)]))
            }
            var behind: [Prop] = [.floor, .disc(crank, 24), .pad(P(66, 126), P(88, 126), 5), .line(P(78, 128), P(104, 196), 5),
                                  .line(P(108, 168), P(142, 96), 5), .line(P(40, 201), P(170, 201), 6)]
            if kind == .airBike { behind.insert(.disc(P(150, 160), 30), at: 1) }
            return ExerciseMotion(frames: frames, cyclic: true, behind: behind, trace: [.ankle(0)], cue: .steadyPace, tempo: 0.8)
        case .elliptical:
            var frames: [FigurePose] = []
            for k in 0..<4 {
                let a = Double(k) * .pi / 2
                let near = P(96 + 20 * cos(a), 176 + 8 * sin(a)), far = P(96 - 20 * cos(a), 176 - 8 * sin(a))
                let hands: [Limb] = [.to(P(120 + 10 * cos(a + .pi), 92), bend: 0), .to(P(120 + 10 * cos(a), 92), bend: 0)]
                frames.append(FigurePose(hip: P(94, 84), lean: 6, arms: hands, legs: [.to(near, bend: 90), .to(far, bend: 90)]))
            }
            return ExerciseMotion(frames: frames, cyclic: true, behind: [.floor, .line(P(60, 196), P(150, 186), 6), .line(P(136, 92), P(150, 186), 4)],
                                  trace: [.ankle(0)], cue: .steadyPace, tempo: 0.8)
        case .stairs:
            let arms = both(.to(P(126, 104), bend: 0))
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, 92), lean: 6, arms: arms, legs: [.to(P(106, 170), bend: 90), .to(P(98, 190), bend: 90)]),
                FigurePose(hip: P(96, 90), lean: 6, arms: arms, legs: [.to(P(102, 180), bend: 90), .to(P(102, 180), bend: 90)]),
                FigurePose(hip: P(96, 92), lean: 6, arms: arms, legs: [.to(P(98, 190), bend: 90), .to(P(106, 170), bend: 90)]),
                FigurePose(hip: P(96, 90), lean: 6, arms: arms, legs: [.to(P(102, 180), bend: 90), .to(P(102, 180), bend: 90)]),
            ], cyclic: true, behind: [.floor, .line(P(60, 201), P(150, 201), 6), .line(P(126, 104), P(140, 201), 4)],
            trace: [.ankle(0)], cue: .steadyPace, tempo: 0.6)
        case .treadmill:
            let swingA: [Limb] = [.ang(-30, 30), .ang(40, 110)], swingB: [Limb] = [.ang(40, 110), .ang(-30, 30)]
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, 104), lean: 8, arms: swingA, legs: [.to(P(126, 192), bend: 90), .ang(-40, -100)]),
                FigurePose(hip: P(96, 98), lean: 8, arms: both(.ang(5, 90)), legs: [.to(P(100, 192), bend: 90), .ang(30, -60)]),
                FigurePose(hip: P(96, 104), lean: 8, arms: swingB, legs: [.ang(-40, -100), .to(P(126, 192), bend: 90)]),
                FigurePose(hip: P(96, 98), lean: 8, arms: both(.ang(5, 90)), legs: [.ang(30, -60), .to(P(100, 192), bend: 90)]),
            ], cyclic: true, behind: [.floor, .line(P(30, 197), P(170, 197), 7), .line(P(150, 197), P(156, 80), 4), .line(P(144, 86), P(170, 80), 6)],
            cue: .steadyPace, tempo: 0.9)
        case .rower:
            let footplate = P(150, 180)
            return ExerciseMotion(frames: [
                FigurePose(hip: P(96, 178), lean: 26, arms: both(.to(P(158, 152), bend: 0)), legs: both(.to(footplate, bend: 160))),
                FigurePose(hip: P(60, 178), lean: -20, arms: both(.to(P(76, 140), bend: -90)), legs: both(.to(footplate, bend: 160))),
            ], cyclic: true, behind: [.floor, .line(P(24, 196), P(176, 196), 6), .disc(P(176, 170), 18), .cable(P(170, 166), .hand(0))],
            trace: [.hand(0)], cue: .steadyPace, tempo: 0.55)
        }
    }
}
