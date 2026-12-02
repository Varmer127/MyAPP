import SwiftUI

// MARK: - Chest and pressing

extension ExerciseMotions {
    enum PressLoad { case barbell, dumbbell, smith }

    /// Lying presses on a bench: `incline` in degrees (negative is a decline bench).
    static func benchPress(incline: Double = 0, load: PressLoad = .barbell, close: Bool = false, floor: Bool = false,
                           jm: Bool = false) -> ExerciseMotion {
        let lean = -90 + incline
        let hip: CGPoint = floor ? P(124, 186) : incline > 5 ? P(122, 146) : incline < -5 ? P(124, 128) : P(124, 137)
        let neckPoint = neck(hip, lean)
        let along = incline > 5 ? 0.88 : close ? 0.74 : 0.8
        var bottom = onTrunk(hip, lean, along, load == .dumbbell ? 12 : 17)
        if jm { bottom = onTrunk(hip, lean, 1.0, 22) }
        var top = P(neckPoint.x + 1, neckPoint.y - 63)
        if load == .smith { top.x = bottom.x }
        let bend: Double = jm ? 120 : 0
        let legs: [Limb] = incline < -5 ? both(.to(P(150, 158), bend: 180)) : both(.to(P(floor ? 160 : 166, 196), bend: 180))
        var props: [Prop] = [.floor]
        if !floor { props.append(benchUnder(hip, lean, gap: 20, from: incline > 5 ? 0 : -0.25)) }
        if incline > 5 { props.append(.bench(P(hip.x - 14, hip.y + 21), P(hip.x + 20, hip.y + 21))) }
        if load == .smith { props.append(.line(P(top.x, -14), P(top.x, 201), 3)) }
        let loadProp: Prop = load == .dumbbell ? .dumbbell(.hand(0)) : .barbell(.hand(0))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: both(.to(top, bend: 0)), legs: legs),
            FigurePose(hip: hip, lean: lean, arms: both(.to(bottom, bend: bend)), legs: legs),
        ], behind: props, front: [loadProp], trace: [.hand(0)], joint: .elbow(0), cue: floor ? .lockout : .barToChest, zoom: 0.96)
    }

    /// Flyes seen from above: the figure lies on the bench, arms open wide and meet over the chest.
    static func flyTopView() -> ExerciseMotion {
        let hip = P(118, 105)
        let legs = sym(.angLen(0, 0, 50, 12), center: hip.x)
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: hip, arms: sym(.straight(P(hip.x + 79, 58)), center: hip.x), legs: legs, turn: -90),
            FigurePose(hip: hip, arms: sym(.straight(P(hip.x + 9, 52)), center: hip.x), legs: legs, turn: -90),
        ], behind: [.box(CGRect(x: 24, y: 94, width: 128, height: 22))], front: [.dumbbell(.hand(0)), .dumbbell(.hand(1))],
        trace: [.hand(0), .hand(1)], cue: .squeeze)
    }

    static func cableCrossover(fromLow: Bool = false) -> ExerciseMotion {
        let wide = fromLow ? P(170, 168) : P(170, 46), close = fromLow ? P(106, 66) : P(106, 116)
        let pulleyY = fromLow ? 196.0 : 20.0
        return ExerciseMotion(view: .front, frames: [
            facing(lean: 0, arms: sym(.straight(wide))),
            facing(lean: 0, arms: sym(.straight(close))),
        ], behind: [.floor, .cable(P(194, pulleyY), .hand(0)), .cable(P(6, pulleyY), .hand(1))],
        trace: [.hand(0), .hand(1)], cue: .squeeze)
    }

    static func peckDeck(reverse: Bool = false) -> ExerciseMotion {
        let open = sym(.angLen(90, 180, 33, 30)), shut = sym(.angLen(90, 180, 8, 30))
        let hip = P(100, 146)
        if reverse {
            return ExerciseMotion(view: .back, frames: [
                frontSeated(hip, arms: sym(.straight(P(110, 90)))),
                frontSeated(hip, arms: sym(.straight(P(176, 92)))),
            ], behind: [.floor, .pad(P(84, 162), P(116, 162), 7)], front: [.handle(.hand(0)), .handle(.hand(1))],
            trace: [.hand(0), .hand(1)], cue: .bladesTogether)
        }
        return ExerciseMotion(view: .front, frames: [
            frontSeated(hip, arms: open),
            frontSeated(hip, arms: shut),
        ], behind: [.floor, .pad(P(84, 162), P(116, 162), 7), .pad(P(100, 140), P(100, 70), 16)],
        trace: [.elbow(0), .elbow(1)], cue: .squeeze)
    }

    static func chestPressMachine(incline: Bool = false) -> ExerciseMotion {
        let hip = P(70, 150), lean = -6.0
        let start = incline ? P(98, 90) : P(100, 96), end = incline ? P(128, 58) : P(138, 94)
        return ExerciseMotion(frames: [
            seated(hip, lean: lean, arms: both(.to(start, bend: -60))),
            seated(hip, lean: lean, arms: both(.to(end, bend: -60))),
        ], behind: [.floor] + seat(hip, width: 48, back: true, lean: lean) + [.lever(P(150, 196), .hand(0))],
        front: [.handle(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout)
    }

    static func standingCablePress() -> ExerciseMotion {
        let legs: [Limb] = [.to(P(118, 196), bend: 90), .to(P(72, 196), bend: 90)]
        return ExerciseMotion(frames: [
            FigurePose(hip: P(94, 102), lean: 10, arms: both(.to(P(112, 90), bend: -60)), legs: legs),
            FigurePose(hip: P(94, 102), lean: 10, arms: both(.to(P(152, 88), bend: -60)), legs: legs),
        ], behind: [.floor, .cable(P(12, 86), .hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .squeeze)
    }

    enum PushUpKind { case normal, feetUp, close }

    static func pushUp(_ kind: PushUpKind) -> ExerciseMotion {
        let up = kind == .feetUp
        let ankle = up ? P(10, 150) : P(9, 190)
        let topHip = up ? P(105, 138) : P(98, 154), topLean = up ? 83.0 : 68.0
        let lowHip = up ? P(105, 166) : P(105, 184), lowLean = up ? 100.0 : 86.0
        let hand = P(up ? 160 : 150, 196)
        let bend: Double = kind == .close ? 250 : 205
        let legs = both(.to(ankle, bend: 0))
        var props: [Prop] = [.floor]
        if up { props.append(.box(CGRect(x: -6, y: 156, width: 36, height: 47))) }
        return ExerciseMotion(frames: [
            FigurePose(hip: topHip, lean: topLean, arms: both(.to(hand, bend: bend)), legs: legs, feet: [60, 60]),
            FigurePose(hip: lowHip, lean: lowLean, arms: both(.to(hand, bend: bend)), legs: legs, feet: [60, 60]),
        ], behind: props, trace: [.neck], joint: .elbow(0), cue: .straightLine, zoom: 0.92)
    }

    static func dips(chest: Bool) -> ExerciseMotion {
        let hand = P(100, 110)
        let topLean = chest ? 25.0 : 6.0, lowLean = chest ? 35.0 : 10.0
        let topNeck = P(100, 46), lowNeck = P(96, 80)
        let topHip = topNeck - FigurePose.dir(180 - topLean) * 56, lowHip = lowNeck - FigurePose.dir(180 - lowLean) * 56
        let legs = both(.ang(-16, -96))
        return ExerciseMotion(frames: [
            FigurePose(hip: topHip, lean: topLean, arms: both(.to(hand, bend: 200)), legs: legs),
            FigurePose(hip: lowHip, lean: lowLean, arms: both(.to(hand, bend: 200)), legs: legs),
        ], behind: [.floor, .bar(P(78, 111), P(126, 111)), .line(P(120, 111), P(120, 201), 4)],
        trace: [.neck], joint: .elbow(0), cue: .lockout)
    }

    static func benchDips() -> ExerciseMotion {
        let hand = P(62, 146)
        let legs = both(.to(P(150, 196), bend: 180))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(60, 138), lean: 4, arms: both(.to(hand, bend: 200)), legs: legs),
            FigurePose(hip: P(66, 168), lean: 6, arms: both(.to(hand, bend: 200)), legs: legs),
        ], behind: [.floor, .bench(P(14, 152), P(64, 152))], trace: [.neck], joint: .elbow(0), cue: .lockout)
    }

    static func svendPress() -> ExerciseMotion {
        ExerciseMotion(frames: [
            standing(arms: both(.to(P(114, 88), bend: 0))),
            standing(arms: both(.to(P(156, 88), bend: 0))),
        ], front: [.plate(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .squeeze)
    }
}

// MARK: - Shoulders

extension ExerciseMotions {
    enum OverheadKind { case barbell, dumbbellStanding, pushPress, seatedDumbbell, smith, cable, machine }

    static func overheadPress(_ kind: OverheadKind) -> ExerciseMotion {
        switch kind {
        case .barbell, .dumbbellStanding, .pushPress:
            let rack = both(.to(P(108, 52), bend: 20)), up = both(.to(P(100, -20), bend: 180))
            let load: Prop = kind == .dumbbellStanding ? .dumbbell(.hand(0)) : .barbell(.hand(0))
            var frames = [standing(arms: rack), standing(arms: up)]
            if kind == .pushPress {
                frames.insert(FigurePose(hip: P(90, 114), lean: 4, arms: both(.to(P(102, 66), bend: 20)), legs: feet()), at: 1)
            }
            return ExerciseMotion(frames: frames, front: [load], trace: [.hand(0)], joint: .elbow(0),
                                  cue: kind == .pushPress ? .explosive : .lockout, zoom: 0.82)
        case .seatedDumbbell, .smith, .cable, .machine:
            let hip = P(82, 150), lean = -4.0
            let x = kind == .smith ? 94.0 : 90.0
            let start = P(x, 88), end = P(kind == .smith ? x : 84, 28)
            var props: [Prop] = [.floor] + seat(hip, width: 44, back: true, lean: lean)
            var front: [Prop] = []
            switch kind {
            case .smith: props.append(.line(P(x, -14), P(x, 201), 3)); front = [.barbell(.hand(0))]
            case .cable: props.append(.cable(P(56, 196), .hand(0))); front = [.handle(.hand(0))]
            case .machine: props.append(.lever(P(40, 40), .hand(0))); front = [.handle(.hand(0))]
            default: front = [.dumbbell(.hand(0))]
            }
            return ExerciseMotion(frames: [
                seated(hip, lean: lean, arms: both(.to(start, bend: 30))),
                seated(hip, lean: lean, arms: both(.to(end, bend: 180))),
            ], behind: props, front: front, trace: [.hand(0)], joint: .elbow(0), cue: .lockout)
        }
    }

    static func arnoldPress() -> ExerciseMotion {
        let hip = P(100, 146)
        return ExerciseMotion(view: .front, frames: [
            frontSeated(hip, arms: sym(.to(P(110, 78), bend: 0))),
            frontSeated(hip, arms: sym(.to(P(116, 30), bend: 90))),
        ], behind: [.floor, .pad(P(84, 162), P(116, 162), 7)], front: [.dumbbell(.hand(0)), .dumbbell(.hand(1))],
        trace: [.hand(0), .hand(1)], joint: .elbow(0), cue: .lockout)
    }

    static func lateralRaise(seated: Bool = false, cable: Bool = false) -> ExerciseMotion {
        let down: Limb = .ang(8, 6), up: Limb = .ang(88, 84)
        if cable {
            return ExerciseMotion(view: .front, frames: [
                facing(arms: [down, .ang(24, 24)]),
                facing(arms: [up, .ang(24, 24)]),
            ], behind: [.floor, .cable(P(30, 194), .hand(0))], trace: [.hand(0)], joint: .shoulder(0), cue: .shoulderHeight)
        }
        let frames = seated ? [frontSeated(arms: sym(down)), frontSeated(arms: sym(up))] : [facing(arms: sym(down)), facing(arms: sym(up))]
        return ExerciseMotion(view: .front, frames: frames,
                              behind: seated ? [.floor, .pad(P(84, 162), P(116, 162), 7)] : [.floor],
                              front: [.dumbbell(.hand(0)), .dumbbell(.hand(1))], trace: [.hand(0), .hand(1)],
                              joint: .shoulder(0), cue: .shoulderHeight)
    }

    static func frontRaise(plate: Bool = false) -> ExerciseMotion {
        ExerciseMotion(frames: [
            standing(arms: both(.ang(6, 6))),
            standing(arms: both(.ang(92, 92))),
        ], front: [plate ? .plate(.hand(0)) : .dumbbell(.hand(0))], trace: [.hand(0)], joint: .shoulder(0), cue: .shoulderHeight)
    }

    static func rearDeltRaise() -> ExerciseMotion {
        let hip = P(100, 146)
        return ExerciseMotion(view: .front, frames: [
            FigurePose(hip: hip, arms: sym(.ang(4, 4)), legs: sym(.angLen(12, 0, 16, 44)), trunk: 0.5),
            FigurePose(hip: hip, arms: sym(.ang(84, 92)), legs: sym(.angLen(12, 0, 16, 44)), trunk: 0.5),
        ], behind: [.floor, .pad(P(84, 162), P(116, 162), 7)], front: [.dumbbell(.hand(0)), .dumbbell(.hand(1))],
        trace: [.hand(0), .hand(1)], joint: .shoulder(0), cue: .bladesTogether)
    }

    static func reverseFly(band: Bool) -> ExerciseMotion {
        let view: FigureView = band ? .front : .back
        return ExerciseMotion(view: view, frames: [
            facing(arms: sym(.straight(P(band ? 110 : 112, 88)))),
            facing(arms: sym(.straight(P(176, 90)))),
        ], front: band ? [.band(.hand(0), .hand(1))] : [.handle(.hand(0)), .handle(.hand(1))],
        trace: [.hand(0), .hand(1)], cue: .bladesTogether)
    }

    static func uprightRow(dumbbells: Bool) -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            facing(arms: sym(.to(P(110, 110), bend: 90))),
            facing(arms: sym(.to(P(110, 56), bend: 130))),
        ], front: dumbbells ? [.dumbbell(.hand(0)), .dumbbell(.hand(1))] : [.barbell(.hands)],
        trace: [.hand(0)], joint: .elbow(0), cue: .elbowsHigh)
    }

    static func externalRotation() -> ExerciseMotion {
        ExerciseMotion(view: .front, frames: [
            facing(arms: [.angLen(4, 90, 33, 6), .ang(-6, -6)]),
            facing(arms: [.angLen(4, 90, 33, 30), .ang(-6, -6)]),
        ], behind: [.floor, .cable(P(26, 128), .hand(0))], trace: [.hand(0)], cue: .elbowAtSide)
    }

    static func facePull() -> ExerciseMotion {
        let legs: [Limb] = [.to(P(108, 196), bend: 90), .to(P(84, 196), bend: 90)]
        return ExerciseMotion(frames: [
            FigurePose(hip: P(94, 100), lean: -4, arms: both(.to(P(152, 52), bend: -100)), legs: legs),
            FigurePose(hip: P(94, 100), lean: -4, arms: both(.to(P(112, 32), bend: -100)), legs: legs),
        ], behind: [.floor, .cable(P(184, 44), .hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .elbowsHigh)
    }

    enum ShrugLoad { case dumbbells, barbell, cable }

    static func shrug(_ load: ShrugLoad) -> ExerciseMotion {
        let arms = sym(.ang(3, 2))
        var behind: [Prop] = [.floor]
        let front: [Prop]
        switch load {
        case .dumbbells: front = [.dumbbell(.hand(0)), .dumbbell(.hand(1))]
        case .barbell: front = [.barbell(.hands)]
        case .cable:
            behind += [.cable(P(126, 196), .hand(0)), .cable(P(74, 196), .hand(1))]
            front = []
        }
        return ExerciseMotion(view: .front, frames: [facing(arms: arms), facing(arms: arms, shrug: 13)],
                              behind: behind, front: front, trace: [.shoulder(0)], cue: .squeeze)
    }
}

// MARK: - Arms

extension ExerciseMotions {
    enum CurlLoad { case barbell, dumbbell, cable, rope }

    static func curl(_ load: CurlLoad) -> ExerciseMotion {
        var behind: [Prop] = [.floor]
        let front: [Prop]
        switch load {
        case .barbell: front = [.barbell(.hand(0))]
        case .dumbbell: front = [.dumbbell(.hand(0))]
        case .cable, .rope:
            behind.append(.cable(P(152, 194), .hand(0)))
            front = []
        }
        return ExerciseMotion(frames: [
            standing(arms: both(.ang(2, 4))),
            standing(arms: both(.ang(2, 148))),
        ], behind: behind, front: front, trace: [.hand(0)], joint: .elbow(0), cue: .elbowAtSide)
    }

    static func preacherCurl(machine: Bool = false) -> ExerciseMotion {
        let hip = P(84, 150), lean = 14.0
        let neckPoint = neck(hip, lean)
        let elbow = neckPoint + FigurePose.dir(52) * FigureRig.upperArm
        let below = CGVector(dx: -0.62, dy: 0.79) * 10
        var behind: [Prop] = [.floor] + seat(hip, width: 40) + [
            .pad(neckPoint.lerp(elbow, 0.3) + below, elbow + below, 6),
            .line(elbow + below, P(elbow.x, 201), 4),
        ]
        if machine { behind.append(.lever(elbow, .hand(0))) }
        return ExerciseMotion(frames: [
            seated(hip, lean: lean, arms: both(.ang(52, 62))),
            seated(hip, lean: lean, arms: both(.ang(52, 172))),
        ], behind: behind, front: machine ? [.handle(.hand(0))] : [.barbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .squeeze)
    }

    static func concentrationCurl() -> ExerciseMotion {
        let hip = P(76, 150), lean = 42.0
        return ExerciseMotion(frames: [
            seated(hip, lean: lean, arms: [.ang(8, 2), .to(P(118, 146), bend: 90)]),
            seated(hip, lean: lean, arms: [.ang(8, 150), .to(P(118, 146), bend: 90)]),
        ], behind: [.floor] + seat(hip, width: 40), front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .squeeze)
    }

    static func inclineCurl() -> ExerciseMotion {
        let hip = P(110, 150), lean = -55.0
        let legs = both(.to(P(156, 196), bend: 120))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: both(.ang(-4, -4)), legs: legs),
            FigurePose(hip: hip, lean: lean, arms: both(.ang(-4, 140)), legs: legs),
        ], behind: [.floor, benchUnder(hip, lean, gap: 18, from: 0, to: 1.15), .bench(P(96, 170), P(130, 170))],
        front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .stretch)
    }

    static func spiderCurl() -> ExerciseMotion {
        let hip = P(64, 124), lean = 50.0
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: both(.ang(0, 0)), legs: feet(58)),
            FigurePose(hip: hip, lean: lean, arms: both(.ang(0, 150)), legs: feet(58)),
        ], behind: [.floor, .pad(onTrunk(hip, lean, 0.05, 18), onTrunk(hip, lean, 0.95, 18), 6),
                    .line(onTrunk(hip, lean, 0.3, 22), P(onTrunk(hip, lean, 0.3, 22).x, 201), 4)],
        front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .squeeze)
    }

    enum TricepsKind { case skull, pushdown, overheadDumbbell, overheadRope, kickback, machine }

    static func triceps(_ kind: TricepsKind) -> ExerciseMotion {
        switch kind {
        case .skull:
            let hip = P(124, 137), lean = -90.0
            let legs = both(.to(P(166, 196), bend: 180))
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: lean, arms: both(.ang(192, 186)), legs: legs),
                FigurePose(hip: hip, lean: lean, arms: both(.ang(192, 268)), legs: legs),
            ], behind: [.floor, benchUnder(hip, lean)], front: [.barbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0),
            cue: .elbowsHigh, zoom: 0.96)
        case .pushdown:
            return ExerciseMotion(frames: [
                standing(lean: 8, arms: both(.ang(-2, 140))),
                standing(lean: 8, arms: both(.ang(-2, 4))),
            ], behind: [.floor, .cable(P(124, -8), .hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout)
        case .overheadDumbbell:
            return ExerciseMotion(frames: [
                standing(arms: both(.ang(176, -12))),
                standing(arms: both(.ang(176, 178))),
            ], front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout, zoom: 0.84)
        case .overheadRope:
            let legs: [Limb] = [.to(P(124, 196), bend: 90), .to(P(70, 196), bend: 90)]
            return ExerciseMotion(frames: [
                FigurePose(hip: P(94, 104), lean: 30, arms: both(.ang(158, -20)), legs: legs),
                FigurePose(hip: P(94, 104), lean: 30, arms: both(.ang(158, 152)), legs: legs),
            ], behind: [.floor, .cable(P(14, 120), .hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout, zoom: 0.9)
        case .kickback:
            let legs: [Limb] = [.to(P(110, 196), bend: 90), .to(P(76, 196), bend: 90)]
            return ExerciseMotion(frames: [
                FigurePose(hip: P(80, 108), lean: 72, arms: [.ang(-84, 0), .to(P(128, 144), bend: 0)], legs: legs),
                FigurePose(hip: P(80, 108), lean: 72, arms: [.ang(-84, -86), .to(P(128, 144), bend: 0)], legs: legs),
            ], front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout)
        case .machine:
            let hip = P(74, 150), lean = 4.0
            let elbow = neck(hip, lean) + FigurePose.dir(80) * FigureRig.upperArm
            return ExerciseMotion(frames: [
                seated(hip, lean: lean, arms: both(.ang(80, 172))),
                seated(hip, lean: lean, arms: both(.ang(80, 84))),
            ], behind: [.floor] + seat(hip, width: 44) + [.pad(elbow.offset(-26, 9), elbow.offset(4, 9), 6), .lever(elbow, .hand(0))],
            front: [.handle(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .lockout)
        }
    }

    static func wristCurl() -> ExerciseMotion {
        let hip = P(76, 142)
        return ExerciseMotion(frames: [
            seated(hip, lean: 30, arms: both(.to(P(126, 138), bend: 0))),
            seated(hip, lean: 30, arms: both(.to(P(124, 126), bend: 0))),
        ], behind: [.floor] + seat(hip, width: 40), front: [.barbell(.hand(0))], trace: [.hand(0)], cue: .wristsOnly)
    }

    static func wristRoller() -> ExerciseMotion {
        ExerciseMotion(frames: [
            standing(arms: both(.ang(88, 92))),
            standing(arms: both(.ang(88, 80))),
        ], front: [.band(.hand(0), .offset(.hand(0), 0, 52)), .plate(.offset(.hand(0), 0, 58))],
        cue: .wristsOnly, tempo: 1.4)
    }

    static func farmersWalk() -> ExerciseMotion {
        let arms = both(hang)
        return ExerciseMotion(frames: [
            FigurePose(hip: P(96, 102), lean: 2, arms: arms, legs: [.to(P(116, 196), bend: 90), .to(P(78, 196), bend: 90)]),
            FigurePose(hip: P(96, 99), lean: 2, arms: arms, legs: [.to(P(96, 196), bend: 90), .to(P(96, 182), bend: 90)]),
            FigurePose(hip: P(96, 102), lean: 2, arms: arms, legs: [.to(P(78, 196), bend: 90), .to(P(116, 196), bend: 90)]),
            FigurePose(hip: P(96, 99), lean: 2, arms: arms, legs: [.to(P(96, 182), bend: 90), .to(P(96, 196), bend: 90)]),
        ], cyclic: true, front: [.dumbbell(.hand(0))], cue: .steadyPace, tempo: 0.6)
    }
}

// MARK: - Back and pulling

extension ExerciseMotions {
    enum PullUpKind { case wide, chin, weighted }

    static func pullUp(_ kind: PullUpKind) -> ExerciseMotion {
        let chin = kind == .chin
        let hand = chin ? P(124, 4) : P(140, 4)
        let arms = sym(.to(hand, bend: chin ? 30 : 90))
        let legs = sym(.angLen(4, 2, 40, 30))
        var front: [Prop] = [.handle(.hand(0)), .handle(.hand(1))]
        if kind == .weighted { front.append(.plate(.offset(.hip, 0, 30))) }
        return ExerciseMotion(view: chin ? .front : .back, frames: [
            FigurePose(hip: P(100, 120), arms: arms, legs: legs),
            FigurePose(hip: P(100, 76), arms: arms, legs: legs),
        ], behind: [.bar(P(24, 4), P(176, 4))], front: front, trace: [.head], joint: .elbow(0), cue: .chinOverBar)
    }

    static func invertedRow() -> ExerciseMotion {
        let legs = both(.to(P(202, 194), bend: 0))
        return ExerciseMotion(frames: [
            FigurePose(hip: P(106, 186), lean: -85.5, arms: both(.to(P(50, 118), bend: 0)), legs: legs, feet: [180, 180]),
            FigurePose(hip: P(111, 164), lean: -71.5, arms: both(.to(P(50, 118), bend: 0)), legs: legs, feet: [180, 180]),
        ], behind: [.floor, .bar(P(30, 118), P(72, 118)), .line(P(34, 118), P(34, 201), 4)],
        trace: [.neck], joint: .elbow(0), cue: .straightLine, zoom: 0.86)
    }

    enum PulldownKind { case wide, vBar, oneArm }

    static func pulldown(_ kind: PulldownKind) -> ExerciseMotion {
        if kind == .vBar {
            let hip = P(80, 150), lean = -12.0
            return ExerciseMotion(frames: [
                seated(hip, lean: lean, arms: both(.to(P(98, 26), bend: 90))),
                seated(hip, lean: lean, arms: both(.to(P(98, 92), bend: -30))),
            ], behind: [.floor] + seat(hip, width: 44) + [.cable(P(104, -12), .hand(0))], trace: [.hand(0)], joint: .elbow(0),
            cue: .elbowAtSide)
        }
        let hip = P(100, 146)
        let up = sym(.to(P(150, 34), bend: 90)), down = sym(.to(P(148, 94), bend: 10))
        var arms = (up, down)
        if kind == .oneArm { arms = ([.to(P(124, 30), bend: 60), .to(P(84, 156), bend: 0)], [.to(P(122, 104), bend: 10), .to(P(84, 156), bend: 0)]) }
        return ExerciseMotion(view: .back, frames: [
            frontSeated(hip, arms: arms.0),
            frontSeated(hip, arms: arms.1),
        ], behind: [.floor, .pad(P(84, 160), P(116, 160), 7), .cable(P(kind == .oneArm ? 120 : 100, -12), kind == .oneArm ? .hand(0) : .hands)],
        front: kind == .oneArm ? [.handle(.hand(0))] : [.handleBar(.hands)], trace: [.hand(0)], joint: .elbow(0), cue: .elbowAtSide)
    }

    static func straightArmPulldown() -> ExerciseMotion {
        ExerciseMotion(frames: [
            standing(lean: 22, arms: both(.ang(148, 148))),
            standing(lean: 22, arms: both(.ang(14, 14))),
        ], behind: [.floor, .cable(P(166, -6), .hand(0))], front: [.handle(.hand(0))], trace: [.hand(0)], joint: .shoulder(0),
        cue: .squeeze)
    }

    enum CableRowKind { case seated, oneArm, machine, high }

    static func cableRow(_ kind: CableRowKind) -> ExerciseMotion {
        switch kind {
        case .seated, .oneArm:
            let hip = P(66, 168)
            let legs = both(.to(P(146, 176), bend: 180))
            let far: Limb = kind == .oneArm ? .onTrunk(CGVector(dx: 6, dy: 50), bend: 0) : .to(P(150, 138), bend: 0)
            let farEnd: Limb = kind == .oneArm ? far : .to(P(108, 130), bend: -90)
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: 20, arms: [.to(P(150, 138), bend: 0), far], legs: legs),
                FigurePose(hip: hip, lean: -4, arms: [.to(P(108, 130), bend: -90), farEnd], legs: legs),
            ], behind: [.floor, .bench(P(30, 186), P(110, 186)), .line(P(150, 166), P(156, 196), 5), .cable(P(180, 168), .hand(0))],
            front: [.handle(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .bladesTogether)
        case .machine, .high:
            let hip = P(66, 150), lean = 4.0
            let high = kind == .high
            return ExerciseMotion(frames: [
                seated(hip, lean: lean, arms: both(.to(high ? P(146, 50) : P(150, 108), bend: -90))),
                seated(hip, lean: lean, arms: both(.to(high ? P(106, 92) : P(104, 114), bend: -100))),
            ], behind: [.floor] + seat(hip, width: 44) + [.pad(onTrunk(hip, lean, 0.45, 20), onTrunk(hip, lean, 0.9, 20), 6),
                                                          .lever(P(160, high ? 196 : 186), .hand(0))],
            front: [.handle(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .bladesTogether)
        }
    }

    enum RowKind { case barbell, dumbbells, oneArmBench, tBar, landmine, inclineBench }

    static func row(_ kind: RowKind) -> ExerciseMotion {
        switch kind {
        case .barbell, .dumbbells:
            let hip = kind == .dumbbells ? P(76, 104) : P(78, 108), lean = kind == .dumbbells ? 78.0 : 60.0
            let n = neck(hip, lean)
            let load: Prop = kind == .dumbbells ? .dumbbell(.hand(0)) : .barbell(.hand(0))
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: lean, arms: both(.to(P(n.x + 2, n.y + 64), bend: 90)), legs: feet()),
                FigurePose(hip: hip, lean: lean, arms: both(.to(onTrunk(hip, lean, 0.42, 18), bend: 200)), legs: feet()),
            ], front: [load], trace: [.hand(0)], joint: .elbow(0), cue: .bladesTogether)
        case .oneArmBench:
            let hip = P(70, 122), lean = 82.0
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: lean, arms: [.to(P(122, 184), bend: 0), .to(P(126, 146), bend: 0)],
                           legs: [.to(P(80, 196), bend: 90), .ang(4, -88)]),
                FigurePose(hip: hip, lean: lean, arms: [.to(P(100, 130), bend: 200), .to(P(126, 146), bend: 0)],
                           legs: [.to(P(80, 196), bend: 90), .ang(4, -88)]),
            ], behind: [.floor, .bench(P(40, 154), P(140, 154))], front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0),
            cue: .elbowAtSide)
        case .tBar, .landmine:
            let hip = P(80, 112), lean = 55.0
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: lean, arms: both(.to(P(112, 168), bend: 90)), legs: feet()),
                FigurePose(hip: hip, lean: lean, arms: both(.to(P(104, 128), bend: 200)), legs: feet()),
            ], behind: [.floor, .lever(P(12, 198), .hand(0))], front: [.barbell(.offset(.hand(0), 14, 3))], trace: [.hand(0)],
            joint: .elbow(0), cue: .bladesTogether)
        case .inclineBench:
            let hip = P(60, 140), lean = 50.0
            let n = neck(hip, lean)
            return ExerciseMotion(frames: [
                FigurePose(hip: hip, lean: lean, arms: both(.to(P(n.x + 1, n.y + 64), bend: 90)), legs: feet(52)),
                FigurePose(hip: hip, lean: lean, arms: both(.to(onTrunk(hip, lean, 0.45, 20), bend: 200)), legs: feet(52)),
            ], behind: [.floor, .pad(onTrunk(hip, lean, 0.05, 18), onTrunk(hip, lean, 1.0, 18), 6),
                        .line(onTrunk(hip, lean, 0.3, 22), P(onTrunk(hip, lean, 0.3, 22).x, 201), 4)],
            front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .elbow(0), cue: .bladesTogether)
        }
    }

    static func pullover() -> ExerciseMotion {
        let hip = P(112, 150), lean = -80.0
        let legs = both(.to(P(150, 196), bend: 180))
        return ExerciseMotion(frames: [
            FigurePose(hip: hip, lean: lean, arms: both(.ang(186, 186)), legs: legs),
            FigurePose(hip: hip, lean: lean, arms: both(.ang(262, 262)), legs: legs),
        ], behind: [.floor, .bench(P(36, 156), P(82, 156))], front: [.dumbbell(.hand(0))], trace: [.hand(0)], joint: .shoulder(0),
        cue: .stretch)
    }
}
