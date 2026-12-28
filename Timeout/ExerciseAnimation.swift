import AppKit
import SwiftUI

// Break exercise animations.
//
// Each exercise is performed by a small 3D-articulated figure seated on a stool. Arms are solved with
// two-bone inverse kinematics, so limbs keep their length while they move, and the whole scene is
// projected through a slightly turned camera so that motion towards or away from the viewer (pulling
// the elbows back, rolling the shoulders, twisting) stays readable. Poses are keyframed with easing
// and holds; distal joints (head, hands, fingers) sample the timeline slightly late, which gives the
// motion a little follow-through. Everything is drawn into a single Canvas.

struct ExerciseMotionView: View {
    private let prepared: PreparedExerciseAnimation
    @State private var startDate = Date()

    init(exercise: BreakExercise) {
        prepared = PreparedExerciseAnimation(exercise: exercise)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            ExerciseAnimationFrame(
                prepared: prepared,
                time: max(timeline.date.timeIntervalSince(startDate), 0)
            )
        }
    }
}

/// Draws a single frame of an exercise animation at `time` seconds after the animation started.
struct ExerciseAnimationFrame: View {
    let prepared: PreparedExerciseAnimation
    let time: TimeInterval

    var body: some View {
        Canvas { context, size in
            ExerciseRenderer(prepared: prepared).draw(in: context, size: size, time: time)
        }
    }
}

/// The per-exercise work that does not change from frame to frame: the choreography, the camera
/// framing, and the dotted guide path that shows the full range of motion.
struct PreparedExerciseAnimation {
    fileprivate let choreography: Choreography
    fileprivate let camera: SceneCamera
    fileprivate let bounds: CGRect
    fileprivate let guidePaths: [[CGPoint]]
    let tint: Color
    let accent: Color

    /// Length of the one-off lead-in plus one full loop, in seconds.
    var previewDuration: TimeInterval { choreography.intro.duration + choreography.loop.duration }

    init(exercise: BreakExercise) {
        let choreography = Choreography.make(for: exercise.motionStyle)
        let camera = SceneCamera(yaw: choreography.yaw, pitch: choreography.pitch)
        self.choreography = choreography
        self.camera = camera
        self.tint = exercise.primaryTint
        self.accent = exercise.secondaryTint

        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        func include(_ point: CGPoint) {
            minX = min(minX, point.x); maxX = max(maxX, point.x)
            minY = min(minY, point.y); maxY = max(maxY, point.y)
        }

        let start = choreography.intro.duration
        let loopDuration = choreography.loop.duration
        let samples = 72
        var guides = Array(repeating: [CGPoint](), count: choreography.traced.count)

        for index in 0...samples {
            let time = start + loopDuration * Double(index) / Double(samples)
            let skeleton = Rig.solve(choreography.pose(at: time))

            for point in skeleton.framingPoints(choreography.framing) {
                include(camera.project(point).point)
            }

            for (traceIndex, trace) in choreography.traced.enumerated() {
                guides[traceIndex].append(camera.project(skeleton.point(for: trace)).point)
            }
        }

        if choreography.framing == .seated {
            // Leave room below the hips so the stool reads before the frame fades out.
            include(camera.project(Vec3(0, 0.55, 0.3)).point)
        }

        let minimumHeight = choreography.framing == .seated ? 2.9 : 2.2
        if maxY - minY < minimumHeight {
            let grow = (minimumHeight - (maxY - minY)) / 2
            minY -= grow
            maxY += grow
        }

        bounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        guidePaths = choreography.showsGuide ? guides : []
    }
}

// MARK: - Vector math

private struct Vec3 {
    var x: Double
    var y: Double
    var z: Double

    init(_ x: Double, _ y: Double, _ z: Double) {
        self.x = x
        self.y = y
        self.z = z
    }

    static let zero = Vec3(0, 0, 0)

    static func + (lhs: Vec3, rhs: Vec3) -> Vec3 { Vec3(lhs.x + rhs.x, lhs.y + rhs.y, lhs.z + rhs.z) }
    static func - (lhs: Vec3, rhs: Vec3) -> Vec3 { Vec3(lhs.x - rhs.x, lhs.y - rhs.y, lhs.z - rhs.z) }
    static func * (lhs: Vec3, rhs: Double) -> Vec3 { Vec3(lhs.x * rhs, lhs.y * rhs, lhs.z * rhs) }
    static prefix func - (value: Vec3) -> Vec3 { Vec3(-value.x, -value.y, -value.z) }

    func dot(_ other: Vec3) -> Double { x * other.x + y * other.y + z * other.z }

    func cross(_ other: Vec3) -> Vec3 {
        Vec3(y * other.z - z * other.y, z * other.x - x * other.z, x * other.y - y * other.x)
    }

    var length: Double { sqrt(dot(self)) }

    var normalized: Vec3 {
        let length = self.length
        return length > 1e-9 ? self * (1 / length) : Vec3(0, 1, 0)
    }

    /// Mirrors a vector authored for the figure's left side onto `side` (+1 left, -1 right).
    func mirrored(_ side: Double) -> Vec3 { Vec3(x * side, y, z) }
}

/// A 3x3 rotation matrix stored as columns.
private struct Mat3 {
    var c0: Vec3
    var c1: Vec3
    var c2: Vec3

    static let identity = Mat3(c0: Vec3(1, 0, 0), c1: Vec3(0, 1, 0), c2: Vec3(0, 0, 1))

    static func * (lhs: Mat3, rhs: Vec3) -> Vec3 { lhs.c0 * rhs.x + lhs.c1 * rhs.y + lhs.c2 * rhs.z }
    static func * (lhs: Mat3, rhs: Mat3) -> Mat3 { Mat3(c0: lhs * rhs.c0, c1: lhs * rhs.c1, c2: lhs * rhs.c2) }

    static func rotationX(_ angle: Double) -> Mat3 {
        Mat3(c0: Vec3(1, 0, 0), c1: Vec3(0, cos(angle), sin(angle)), c2: Vec3(0, -sin(angle), cos(angle)))
    }

    static func rotationY(_ angle: Double) -> Mat3 {
        Mat3(c0: Vec3(cos(angle), 0, -sin(angle)), c1: Vec3(0, 1, 0), c2: Vec3(sin(angle), 0, cos(angle)))
    }

    static func rotationZ(_ angle: Double) -> Mat3 {
        Mat3(c0: Vec3(cos(angle), sin(angle), 0), c1: Vec3(-sin(angle), cos(angle), 0), c2: Vec3(0, 0, 1))
    }
}

private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

private func lerp(_ a: Vec3, _ b: Vec3, _ t: Double) -> Vec3 { a + (b - a) * t }

private func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double { min(max(value, lower), upper) }

private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
    let t = clamp((value - edge0) / (edge1 - edge0), 0, 1)
    return t * t * (3 - 2 * t)
}

/// Rotates `vector` around the unit `axis` by `angle` radians.
private func rotate(_ vector: Vec3, around axis: Vec3, by angle: Double) -> Vec3 {
    let cosine = cos(angle)
    return vector * cosine + axis.cross(vector) * sin(angle) + axis * (axis.dot(vector) * (1 - cosine))
}

/// Spherical interpolation between two unit directions.
private func slerp(_ a: Vec3, _ b: Vec3, _ t: Double) -> Vec3 {
    let cosine = clamp(a.dot(b), -1, 1)
    let angle = acos(cosine)
    guard angle > 1e-4 else { return lerp(a, b, t).normalized }
    guard angle < .pi - 1e-3 else { return lerp(a, b, t).normalized }
    let sine = sin(angle)
    return a * (sin((1 - t) * angle) / sine) + b * (sin(t * angle) / sine)
}

/// Position along a 0...1 move whose speed ramps up, cruises, and ramps down (trapezoidal velocity).
private func cruise(_ x: Double, ramp: Double = 0.14) -> Double {
    let x = clamp(x, 0, 1)
    let speed = 1 / (1 - ramp)
    if x < ramp { return 0.5 * speed / ramp * x * x }
    if x > 1 - ramp { return 1 - 0.5 * speed / ramp * (1 - x) * (1 - x) }
    return 0.5 * speed * ramp + speed * (x - ramp)
}

// MARK: - Poses

private enum Ease {
    case linear
    case inOut
    case inOutSine
    case out
    case accelerate
    case decelerate
    case gentleOvershoot

    func apply(_ t: Double) -> Double {
        let t = clamp(t, 0, 1)
        switch self {
        case .linear:
            return t
        case .inOut:
            return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
        case .inOutSine:
            return 0.5 - 0.5 * cos(.pi * t)
        case .out:
            return 1 - pow(1 - t, 3)
        case .accelerate:
            return t * t
        case .decelerate:
            return 1 - (1 - t) * (1 - t)
        case .gentleOvershoot:
            let overshoot = 1.0
            let shifted = t - 1
            return 1 + (overshoot + 1) * shifted * shifted * shifted + overshoot * shifted * shifted
        }
    }
}

/// One arm's pose. Vectors are authored for the figure's left side, in the chest's frame
/// (x outward, y down, z forward), and mirrored for the right arm.
private struct ArmPose {
    /// Wrist position relative to the shoulder joint.
    var reach: Vec3
    /// Direction the elbow should bend towards.
    var pole: Vec3
    /// Wrist position in the seat's frame, used instead of `reach` as `anchorWeight` approaches 1.
    var anchor: Vec3 = .zero
    var anchorWeight: Double = 0
    /// How much the wrist is pulled onto the other arm's elbow (as when assisting a stretch).
    var assist: Double = 0
    /// Forearm rotation from a thumb-up neutral; positive turns the palm down.
    var pronation: Double = 0
    /// Wrist bend; positive bends the hand towards the palm.
    var wristFlex: Double = 0
    /// Wrist bend towards the thumb side.
    var wristDeviation: Double = 0
    var fingerSpread: Double = 0.12
    var fingerCurl: Double = 0.35
    /// Absolute hand orientation in the chest frame, blended in by `handOverride`.
    var handDirection: Vec3 = Vec3(0, -1, 0)
    var handNormal: Vec3 = Vec3(-1, 0, 0)
    var handOverride: Double = 0
    var shoulderLift: Double = 0
    var shoulderPull: Double = 0

    static func mix(_ a: ArmPose, _ b: ArmPose, _ t: Double) -> ArmPose {
        // Interpolate the reach in polar form around the shoulder so the hand travels on an arc
        // instead of cutting through the body.
        let aLength = a.reach.length, bLength = b.reach.length
        let reach = slerp(a.reach.normalized, b.reach.normalized, t) * lerp(aLength, bLength, t)

        return ArmPose(
            reach: reach,
            pole: lerp(a.pole.normalized, b.pole.normalized, t).normalized,
            anchor: lerp(a.anchor, b.anchor, t),
            anchorWeight: lerp(a.anchorWeight, b.anchorWeight, t),
            assist: lerp(a.assist, b.assist, t),
            pronation: lerp(a.pronation, b.pronation, t),
            wristFlex: lerp(a.wristFlex, b.wristFlex, t),
            wristDeviation: lerp(a.wristDeviation, b.wristDeviation, t),
            fingerSpread: lerp(a.fingerSpread, b.fingerSpread, t),
            fingerCurl: lerp(a.fingerCurl, b.fingerCurl, t),
            handDirection: lerp(a.handDirection.normalized, b.handDirection.normalized, t).normalized,
            handNormal: lerp(a.handNormal.normalized, b.handNormal.normalized, t).normalized,
            handOverride: lerp(a.handOverride, b.handOverride, t),
            shoulderLift: lerp(a.shoulderLift, b.shoulderLift, t),
            shoulderPull: lerp(a.shoulderPull, b.shoulderPull, t)
        )
    }

    mutating func takeHand(from other: ArmPose) {
        pronation = other.pronation
        wristFlex = other.wristFlex
        wristDeviation = other.wristDeviation
        fingerSpread = other.fingerSpread
        fingerCurl = other.fingerCurl
    }
}

private struct BodyPose {
    /// Forward bend of the spine.
    var flex: Double = 0
    /// Side bend towards the figure's left.
    var lean: Double = 0
    /// Rotation of the upper body towards the figure's left.
    var twist: Double = 0
    var headYaw: Double = 0
    /// Positive tips the chin down.
    var headPitch: Double = 0
    var headRoll: Double = 0
    var left: ArmPose
    var right: ArmPose

    init(arms: ArmPose) {
        left = arms
        right = arms
    }

    init(left: ArmPose, right: ArmPose) {
        self.left = left
        self.right = right
    }

    static func mix(_ a: BodyPose, _ b: BodyPose, _ t: Double) -> BodyPose {
        var pose = BodyPose(left: .mix(a.left, b.left, t), right: .mix(a.right, b.right, t))
        pose.flex = lerp(a.flex, b.flex, t)
        pose.lean = lerp(a.lean, b.lean, t)
        pose.twist = lerp(a.twist, b.twist, t)
        pose.headYaw = lerp(a.headYaw, b.headYaw, t)
        pose.headPitch = lerp(a.headPitch, b.headPitch, t)
        pose.headRoll = lerp(a.headRoll, b.headRoll, t)
        return pose
    }

    /// The same pose performed on the other side.
    var mirrored: BodyPose {
        var pose = BodyPose(left: right, right: left)
        pose.flex = flex
        pose.lean = -lean
        pose.twist = -twist
        pose.headYaw = -headYaw
        pose.headPitch = headPitch
        pose.headRoll = -headRoll
        return pose
    }

    func with(_ change: (inout BodyPose) -> Void) -> BodyPose {
        var copy = self
        change(&copy)
        return copy
    }
}

// MARK: - Keyframes

private struct Track {
    struct Key {
        var time: Double
        var pose: BodyPose
        var ease: Ease
    }

    var keys: [Key]

    var duration: Double { keys.last?.time ?? 0 }

    func sample(_ time: Double) -> BodyPose {
        guard let first = keys.first else { return Pose.rest }
        guard time > first.time else { return first.pose }

        for index in 1..<keys.count where time <= keys[index].time {
            let from = keys[index - 1], to = keys[index]
            let span = to.time - from.time
            let progress = span > 0 ? (time - from.time) / span : 1
            return BodyPose.mix(from.pose, to.pose, to.ease.apply(progress))
        }

        return keys[keys.count - 1].pose
    }
}

private struct Timeline {
    private(set) var keys: [Track.Key]

    init(_ pose: BodyPose) {
        keys = [Track.Key(time: 0, pose: pose, ease: .linear)]
    }

    private var last: Track.Key { keys[keys.count - 1] }

    func hold(_ duration: Double) -> Timeline {
        move(to: last.pose, over: duration, ease: .linear)
    }

    func move(to pose: BodyPose, over duration: Double, ease: Ease = .inOut) -> Timeline {
        var copy = self
        copy.keys.append(Track.Key(time: last.time + duration, pose: pose, ease: ease))
        return copy
    }

    /// Appends `other`'s keys after this timeline's last key.
    func then(_ other: Timeline) -> Timeline {
        var copy = self
        let offset = last.time
        for key in other.keys.dropFirst() {
            copy.keys.append(Track.Key(time: offset + key.time, pose: key.pose, ease: key.ease))
        }
        return copy
    }

    var track: Track { Track(keys: keys) }
}

// MARK: - Shared poses

private enum Pose {
    /// Hands resting on the thighs.
    static let restArm = ArmPose(
        reach: Vec3(-0.20, 0.96, 0.58),
        pole: Vec3(0.45, 0.1, -1),
        anchor: Vec3(0.27, -0.17, 0.60),
        anchorWeight: 1,
        pronation: 1.45,
        wristFlex: -0.1,
        fingerSpread: 0.08,
        fingerCurl: 0.22,
        handDirection: Vec3(-0.12, 0.25, 1),
        handNormal: Vec3(0, 1, -0.2),
        handOverride: 1
    )

    static let rest = BodyPose(arms: restArm)

    /// Elbows by the ribs, forearms reaching forward at waist height.
    static let forearmsForward = ArmPose(
        reach: Vec3(0.16, 0.56, 0.68),
        pole: Vec3(0.25, 1, -0.45),
        pronation: 0,
        fingerSpread: 0.1,
        fingerCurl: 0.2
    )
}

// MARK: - Choreography

private enum TracePoint {
    case leftFingertip, rightFingertip
    case leftThumb, rightThumb
    case leftWrist, rightWrist
    case leftElbow, rightElbow
    case leftShoulder, rightShoulder
}

private enum Framing {
    case seated
    case upperBody
}

private struct Choreography {
    let style: BreakExercise.MotionStyle
    /// Played once when the overlay appears, moving from rest into the exercise.
    let intro: Track
    /// Played on repeat after the intro.
    let loop: Track
    let yaw: Double
    let pitch: Double
    let framing: Framing
    let traced: [TracePoint]
    let trailDuration: Double
    let showsGuide: Bool

    func pose(at time: Double) -> BodyPose {
        var pose = rawPose(at: time)
        // Overlapping action: the head and the hands lag a moment behind the body.
        let head = rawPose(at: time - 0.16)
        let hands = rawPose(at: time - 0.07)
        pose.headYaw = head.headYaw
        pose.headPitch = head.headPitch
        pose.headRoll = head.headRoll
        pose.left.takeHand(from: hands.left)
        pose.right.takeHand(from: hands.right)
        return pose
    }

    private func rawPose(at time: Double) -> BodyPose {
        let time = max(time, 0)
        let loopTime = time - intro.duration
        var pose = loopTime < 0 ? intro.sample(time) : loop.sample(loopTime.truncatingRemainder(dividingBy: loop.duration))

        applyMotion(to: &pose, loopTime: loopTime)

        // Breathing and a little idle sway keep holds alive.
        let breath = sin(2 * .pi * time / 4.2)
        pose.left.shoulderLift += 0.012 * breath
        pose.right.shoulderLift += 0.012 * breath
        pose.flex -= 0.012 * breath
        pose.lean += 0.008 * sin(2 * .pi * time / 6.3 + 0.7)
        pose.headYaw += 0.025 * sin(2 * .pi * time / 7.9)
        pose.headPitch += 0.015 * sin(2 * .pi * time / 5.1 + 1.3)
        return pose
    }

    /// Continuous motions that are easier to describe as functions of time than as keyframes.
    private func applyMotion(to pose: inout BodyPose, loopTime: Double) {
        switch style {
        case .wristCircles:
            let half = loop.duration / 2
            let wrapped = max(loopTime, 0).truncatingRemainder(dividingBy: loop.duration)
            // Three circles one way, ease to a stop, three circles back.
            let progress = wrapped < half ? cruise(wrapped / half) : 1 - cruise((wrapped - half) / half)
            let phase = 2 * .pi * 3 * progress
            let envelope = smoothstep(0, 0.7, loopTime)
            for side in [1.0, -1.0] {
                var arm = side > 0 ? pose.left : pose.right
                arm.wristFlex += envelope * 0.62 * sin(phase)
                arm.wristDeviation += envelope * 0.40 * cos(phase)
                arm.fingerCurl += envelope * 0.12 * sin(phase - 1.1)
                if side > 0 { pose.left = arm } else { pose.right = arm }
            }

        case .wristWaves:
            let envelope = smoothstep(0, 0.6, loopTime)
            let cycle = max(loopTime, 0) / 3.0
            let wave = smoothstep(0, 1, 0.5 - 0.5 * cos(2 * .pi * cycle))
            let flex = lerp(-0.70, 0.80, wave) * envelope
            let lag = sin(2 * .pi * cycle - 0.9) * envelope
            for side in [1.0, -1.0] {
                var arm = side > 0 ? pose.left : pose.right
                arm.wristFlex += flex
                arm.fingerCurl += 0.16 * lag
                if side > 0 { pose.left = arm } else { pose.right = arm }
            }

        case .shoulderRolls:
            let rolling = 7.2
            let local = max(loopTime, 0).truncatingRemainder(dividingBy: loop.duration)
            let phase = 2 * .pi * 3 * cruise(min(local / rolling, 1), ramp: 0.08)
            let envelope = loopTime < 0 ? 0 : smoothstep(0, 0.6, local) * (1 - smoothstep(rolling - 0.7, rolling + 0.4, local))
            let lift = (0.05 + 0.09 * sin(phase)) * envelope
            let pull = -0.09 * cos(phase) * envelope
            for side in [1.0, -1.0] {
                var arm = side > 0 ? pose.left : pose.right
                arm.shoulderLift += lift
                arm.shoulderPull += pull
                if side > 0 { pose.left = arm } else { pose.right = arm }
            }
            pose.flex -= max(pull, 0) * 0.5
            pose.headPitch -= lift * 0.25

        case .keyboardShakeout:
            let local = max(loopTime, 0).truncatingRemainder(dividingBy: loop.duration)
            let envelope = loopTime < 0 ? 0 : smoothstep(0.2, 0.7, local) * (1 - smoothstep(3.0, 3.6, local))
            let t = max(loopTime, 0)
            let frequency = 4.2
            for side in [1.0, -1.0] {
                let offset = side > 0 ? 0 : 1.9
                var arm = side > 0 ? pose.left : pose.right
                let beat = 2 * .pi * frequency * t + offset
                arm.wristFlex += envelope * (0.55 * sin(beat) + 0.18 * sin(2 * .pi * 7.3 * t + 1.3 + offset))
                arm.wristDeviation += envelope * 0.14 * sin(2 * .pi * 5.1 * t + 0.4 + offset)
                arm.fingerCurl += envelope * 0.26 * sin(beat - 1.4)
                arm.fingerSpread += envelope * 0.18 * (0.5 + 0.5 * sin(beat - 2.2))
                arm.reach = arm.reach + Vec3(
                    0.025 * sin(2 * .pi * 3.3 * t + offset),
                    0.02 * sin(beat * 2),
                    0.055 * sin(beat - 0.8)
                ) * envelope
                arm.shoulderLift += envelope * 0.02 * sin(beat * 2 + 0.6)
                if side > 0 { pose.left = arm } else { pose.right = arm }
            }
            pose.lean += envelope * 0.012 * sin(2 * .pi * frequency * t)

        default:
            break
        }
    }
}

extension Choreography {
    static func make(for style: BreakExercise.MotionStyle) -> Choreography {
        switch style {
        case .wristCircles: return wristCircles
        case .wristWaves: return wristWaves
        case .fingerFan: return fingerFan
        case .prayerPress: return prayerPress
        case .forearmRotations: return forearmRotations
        case .keyboardShakeout: return keyboardShakeout
        case .tricepsReach: return tricepsReach
        case .shoulderRolls: return shoulderRolls
        case .wallAngels: return wallAngels
        case .elbowOpeners: return elbowOpeners
        case .goalpostPullbacks: return goalpostPullbacks
        case .scapularSqueeze: return scapularSqueeze
        case .latSideStretch: return latSideStretch
        case .seatedTwist: return seatedTwist
        }
    }

    private static func degrees(_ value: Double) -> Double { value * .pi / 180 }

    // Hands raised in front of the chest, elbows relaxed by the sides.
    private static let handsUp = ArmPose(
        reach: Vec3(0.04, 0.34, 0.80),
        pole: Vec3(0.35, 1, -0.35),
        pronation: 1.1,
        fingerSpread: 0.12,
        fingerCurl: 0.3
    )

    private static var wristCircles: Choreography {
        let up = BodyPose(arms: handsUp)
        return Choreography(
            style: .wristCircles,
            intro: Timeline(Pose.rest).hold(0.5).move(to: up, over: 1.2).track,
            loop: Timeline(up).hold(13.2).track,
            yaw: degrees(16),
            pitch: degrees(12),
            framing: .upperBody,
            traced: [.leftFingertip, .rightFingertip],
            trailDuration: 0.55,
            showsGuide: true
        )
    }

    private static var wristWaves: Choreography {
        var arm = handsUp
        arm.reach = Vec3(0.14, 0.50, 0.80)
        arm.pronation = 1.5
        arm.fingerCurl = 0.12
        arm.fingerSpread = 0.06
        let up = BodyPose(arms: arm)
        return Choreography(
            style: .wristWaves,
            intro: Timeline(Pose.rest).hold(0.5).move(to: up, over: 1.2).track,
            loop: Timeline(up).hold(12).track,
            yaw: degrees(34),
            pitch: degrees(10),
            framing: .upperBody,
            traced: [.rightFingertip],
            trailDuration: 0.6,
            showsGuide: true
        )
    }

    private static var fingerFan: Choreography {
        let relaxed = ArmPose(
            reach: Vec3(0.34, 0.10, 0.42),
            pole: Vec3(0.1, 1, -0.1),
            fingerSpread: 0.0,
            fingerCurl: 0.55,
            handDirection: Vec3(0.22, -1, 0.10),
            handNormal: Vec3(0.05, 0.1, 1),
            handOverride: 1
        )
        var open = relaxed
        open.fingerSpread = 1.0
        open.fingerCurl = -0.08
        let closedPose = BodyPose(arms: relaxed)
        let openPose = BodyPose(arms: open).with { $0.headPitch = 0.04 }

        return Choreography(
            style: .fingerFan,
            intro: Timeline(Pose.rest).hold(0.5).move(to: closedPose, over: 1.2).track,
            loop: Timeline(closedPose)
                .hold(0.5)
                .move(to: openPose, over: 0.65, ease: .gentleOvershoot)
                .hold(1.4)
                .move(to: closedPose, over: 0.9, ease: .inOutSine)
                .hold(0.55)
                .track,
            yaw: degrees(14),
            pitch: degrees(6),
            framing: .upperBody,
            traced: [.leftFingertip, .rightFingertip],
            trailDuration: 0.3,
            showsGuide: false
        )
    }

    private static var prayerPress: Choreography {
        let high = ArmPose(
            reach: Vec3(-0.45, 0.02, 0.40),
            pole: Vec3(1, 0.7, -0.2),
            fingerSpread: 0.02,
            fingerCurl: 0.0,
            handDirection: Vec3(0, -1, 0.04),
            handNormal: Vec3(-1, 0, 0),
            handOverride: 1
        )
        var low = high
        low.reach = Vec3(-0.45, 0.46, 0.38)
        low.pole = Vec3(1, 0.15, -0.25)
        low.shoulderLift = -0.02

        let highPose = BodyPose(arms: high)
        let lowPose = BodyPose(arms: low).with { $0.flex = -0.04; $0.headPitch = 0.06 }

        return Choreography(
            style: .prayerPress,
            intro: Timeline(Pose.rest).hold(0.5).move(to: highPose, over: 1.4).track,
            loop: Timeline(highPose)
                .hold(0.7)
                .move(to: lowPose, over: 2.4, ease: .inOutSine)
                .hold(1.6)
                .move(to: highPose, over: 1.8, ease: .inOutSine)
                .hold(0.3)
                .track,
            yaw: degrees(26),
            pitch: degrees(10),
            framing: .upperBody,
            traced: [.leftWrist],
            trailDuration: 0.6,
            showsGuide: true
        )
    }

    private static var forearmRotations: Choreography {
        var down = Pose.forearmsForward
        down.pronation = 1.5
        down.fingerCurl = 0.12
        var up = down
        up.pronation = -1.5
        let downPose = BodyPose(arms: down)
        let upPose = BodyPose(arms: up)

        return Choreography(
            style: .forearmRotations,
            intro: Timeline(Pose.rest).hold(0.5).move(to: downPose, over: 1.2).track,
            loop: Timeline(downPose)
                .hold(0.45)
                .move(to: upPose, over: 1.3)
                .hold(0.45)
                .move(to: downPose, over: 1.3)
                .track,
            yaw: degrees(24),
            pitch: degrees(20),
            framing: .upperBody,
            traced: [.leftThumb, .rightThumb],
            trailDuration: 0.5,
            showsGuide: true
        )
    }

    private static var keyboardShakeout: Choreography {
        let hanging = ArmPose(
            reach: Vec3(0.12, 1.30, 0.06),
            pole: Vec3(0.25, 0, -1),
            pronation: 0.1,
            wristFlex: 0.15,
            fingerSpread: 0.1,
            fingerCurl: 0.35
        )
        let pose = BodyPose(arms: hanging).with { $0.headPitch = 0.05 }

        return Choreography(
            style: .keyboardShakeout,
            intro: Timeline(Pose.rest).hold(0.5).move(to: pose, over: 1.1).track,
            loop: Timeline(pose).hold(4.6).track,
            yaw: degrees(20),
            pitch: degrees(8),
            framing: .seated,
            traced: [.leftFingertip, .rightFingertip],
            trailDuration: 0.16,
            showsGuide: false
        )
    }

    private static var tricepsReach: Choreography {
        let rest = Pose.rest
        // Reaching arm is the right arm; the left hand steadies its elbow.
        var overhead = Pose.restArm
        overhead.reach = Vec3(0.0, -1.32, 0.08)
        overhead.pole = Vec3(0.3, 0, -1)
        overhead.anchorWeight = 0
        overhead.handOverride = 0
        overhead.pronation = 0.0
        overhead.fingerCurl = 0.15

        var bent = overhead
        bent.reach = Vec3(-0.30, -0.08, -0.30)
        bent.pole = Vec3(0.2, -1, 0.15)
        bent.wristFlex = 0.3
        bent.fingerCurl = 0.3

        var helper = Pose.restArm
        helper.anchorWeight = 0
        helper.handOverride = 0
        helper.reach = Vec3(-0.35, -0.75, 0.20)
        helper.pole = Vec3(0.7, -1, 0.3)
        helper.assist = 1
        helper.pronation = 0.4
        helper.fingerCurl = 0.55

        let reachUp = BodyPose(left: rest.left, right: overhead)
        let hold = BodyPose(left: helper, right: bent).with {
            $0.headPitch = 0.30
            $0.headRoll = 0.12
            $0.lean = 0.04
        }

        let side = Timeline(rest)
            .hold(0.4)
            .move(to: reachUp, over: 1.3)
            .move(to: hold, over: 1.1)
            .hold(1.8)
            .move(to: reachUp, over: 0.9)
            .move(to: rest, over: 1.2)

        let other = Timeline(rest)
            .hold(0.4)
            .move(to: reachUp.mirrored, over: 1.3)
            .move(to: hold.mirrored, over: 1.1)
            .hold(1.8)
            .move(to: reachUp.mirrored, over: 0.9)
            .move(to: rest, over: 1.2)

        return Choreography(
            style: .tricepsReach,
            intro: Timeline(rest).hold(0.1).track,
            loop: side.then(other).track,
            yaw: degrees(18),
            pitch: degrees(6),
            framing: .upperBody,
            traced: [.leftWrist, .rightWrist],
            trailDuration: 0.55,
            showsGuide: false
        )
    }

    private static var shoulderRolls: Choreography {
        let pose = Pose.rest.with { $0.headPitch = 0.02 }
        return Choreography(
            style: .shoulderRolls,
            intro: Timeline(Pose.rest).hold(0.4).track,
            loop: Timeline(pose).hold(8.6).track,
            yaw: degrees(54),
            pitch: degrees(8),
            framing: .upperBody,
            traced: [.rightShoulder],
            trailDuration: 0.9,
            showsGuide: true
        )
    }

    private static var wallAngels: Choreography {
        let goalpost = ArmPose(
            reach: Vec3(0.74, -0.30, -0.12),
            pole: Vec3(0.6, 0.8, -0.1),
            pronation: 0,
            fingerSpread: 0.15,
            fingerCurl: 0.2,
            handDirection: Vec3(0.1, -1, 0),
            handNormal: Vec3(0, 0, 1),
            handOverride: 0.85,
            shoulderPull: 0.03
        )
        var raised = goalpost
        raised.reach = Vec3(0.50, -1.30, -0.10)
        raised.pole = Vec3(1, 0.15, -0.1)
        raised.handDirection = Vec3(0.3, -1, 0)

        let lowPose = BodyPose(arms: goalpost)
        let highPose = BodyPose(arms: raised).with { $0.flex = -0.06; $0.headPitch = -0.05 }

        return Choreography(
            style: .wallAngels,
            intro: Timeline(Pose.rest).hold(0.4).move(to: lowPose, over: 1.3).track,
            loop: Timeline(lowPose)
                .hold(0.5)
                .move(to: highPose, over: 2.0, ease: .inOutSine)
                .hold(0.7)
                .move(to: lowPose, over: 2.0, ease: .inOutSine)
                .hold(0.3)
                .track,
            yaw: degrees(12),
            pitch: degrees(6),
            framing: .seated,
            traced: [.leftWrist, .rightWrist],
            trailDuration: 0.6,
            showsGuide: true
        )
    }

    private static var elbowOpeners: Choreography {
        var closed = Pose.forearmsForward
        closed.reach = Vec3(0.04, 0.70, 0.66)
        closed.pronation = -1.45
        closed.fingerCurl = 0.15
        var open = closed
        open.reach = Vec3(0.56, 0.70, 0.42)
        open.pole = Vec3(0.1, 1, -0.5)
        open.shoulderPull = 0.06

        let closedPose = BodyPose(arms: closed)
        let openPose = BodyPose(arms: open).with { $0.flex = -0.05 }

        return Choreography(
            style: .elbowOpeners,
            intro: Timeline(Pose.rest).hold(0.4).move(to: closedPose, over: 1.2).track,
            loop: Timeline(closedPose)
                .hold(0.4)
                .move(to: openPose, over: 1.4)
                .hold(1.2)
                .move(to: closedPose, over: 1.3)
                .hold(0.3)
                .track,
            yaw: degrees(16),
            pitch: degrees(34),
            framing: .upperBody,
            traced: [.leftFingertip, .rightFingertip],
            trailDuration: 0.6,
            showsGuide: true
        )
    }

    private static var goalpostPullbacks: Choreography {
        let forward = ArmPose(
            reach: Vec3(0.70, -0.60, 0.28),
            pole: Vec3(0.6, 1, 0.1),
            pronation: 0,
            fingerSpread: 0.15,
            fingerCurl: 0.25,
            handDirection: Vec3(0, -1, 0),
            handNormal: Vec3(0, 0, 1),
            handOverride: 0.7
        )
        var back = forward
        back.reach = Vec3(0.62, -0.58, -0.32)
        back.pole = Vec3(0.6, 1, -0.3)
        back.shoulderPull = 0.09

        let forwardPose = BodyPose(arms: forward)
        let backPose = BodyPose(arms: back).with { $0.flex = -0.08; $0.headPitch = -0.05 }

        return Choreography(
            style: .goalpostPullbacks,
            intro: Timeline(Pose.rest).hold(0.4).move(to: forwardPose, over: 1.3).track,
            loop: Timeline(forwardPose)
                .hold(0.4)
                .move(to: backPose, over: 1.5)
                .hold(1.4)
                .move(to: forwardPose, over: 1.3)
                .hold(0.3)
                .track,
            yaw: degrees(64),
            pitch: degrees(16),
            framing: .seated,
            traced: [.rightElbow],
            trailDuration: 0.7,
            showsGuide: true
        )
    }

    private static var scapularSqueeze: Choreography {
        var forward = Pose.forearmsForward
        forward.reach = Vec3(0.22, 0.70, 0.70)
        forward.pronation = -0.6
        var squeeze = forward
        squeeze.reach = Vec3(0.46, 0.68, 0.26)
        squeeze.pole = Vec3(0.3, 0.8, -1)
        squeeze.shoulderPull = 0.11
        squeeze.shoulderLift = -0.03

        let forwardPose = BodyPose(arms: forward)
        let squeezePose = BodyPose(arms: squeeze).with { $0.flex = -0.09; $0.headPitch = -0.06 }

        return Choreography(
            style: .scapularSqueeze,
            intro: Timeline(Pose.rest).hold(0.4).move(to: forwardPose, over: 1.2).track,
            loop: Timeline(forwardPose)
                .hold(0.4)
                .move(to: squeezePose, over: 1.3)
                .hold(1.6)
                .move(to: forwardPose, over: 1.2)
                .hold(0.4)
                .track,
            yaw: degrees(66),
            pitch: degrees(16),
            framing: .seated,
            traced: [.rightElbow],
            trailDuration: 0.7,
            showsGuide: true
        )
    }

    private static var latSideStretch: Choreography {
        let rest = Pose.rest
        var reaching = Pose.restArm
        reaching.anchorWeight = 0
        reaching.handOverride = 0
        reaching.reach = Vec3(-0.30, -1.28, 0.04)
        reaching.pole = Vec3(1, 0.2, -0.2)
        reaching.pronation = 0.2
        reaching.fingerCurl = 0.12

        var bracing = Pose.restArm
        bracing.anchor = Vec3(0.52, 0.02, 0.10)
        bracing.reach = Vec3(0.02, 1.12, 0.10)
        bracing.pole = Vec3(0.5, 0, -1)
        bracing.handDirection = Vec3(0.2, 1, 0.3)
        bracing.handNormal = Vec3(0, 0.3, -1)

        // Lean to the figure's left, reaching over with the right arm.
        let leanLeft = BodyPose(left: bracing, right: reaching).with {
            $0.lean = 0.36
            $0.headRoll = 0.12
            $0.headYaw = 0.05
        }

        // On the way up the reaching arm sweeps out to the side rather than across the chest.
        var sweeping = reaching
        sweeping.reach = Vec3(0.75, -0.55, 0.35)
        sweeping.pole = Vec3(0.3, 1, -0.4)
        let rising = BodyPose(left: bracing, right: sweeping).with { $0.lean = 0.10 }
        let lowering = BodyPose(left: Pose.restArm, right: sweeping).with { $0.lean = 0.08 }

        let side = Timeline(rest)
            .hold(0.3)
            .move(to: rising, over: 0.9, ease: .accelerate)
            .move(to: leanLeft, over: 1.2, ease: .decelerate)
            .hold(1.8)
            .move(to: lowering, over: 1.0, ease: .accelerate)
            .move(to: rest, over: 0.9, ease: .decelerate)

        let other = Timeline(rest)
            .hold(0.3)
            .move(to: rising.mirrored, over: 0.9, ease: .accelerate)
            .move(to: leanLeft.mirrored, over: 1.2, ease: .decelerate)
            .hold(1.8)
            .move(to: lowering.mirrored, over: 1.0, ease: .accelerate)
            .move(to: rest, over: 0.9, ease: .decelerate)

        return Choreography(
            style: .latSideStretch,
            intro: Timeline(rest).hold(0.1).track,
            loop: side.then(other).track,
            yaw: degrees(8),
            pitch: degrees(6),
            framing: .seated,
            traced: [.leftFingertip, .rightFingertip],
            trailDuration: 0.6,
            showsGuide: false
        )
    }

    private static var seatedTwist: Choreography {
        let rest = Pose.rest
        // Turn to the figure's left: right hand to the left knee, left hand behind on the seat.
        var toKnee = Pose.restArm
        toKnee.anchor = Vec3(-0.24, -0.14, 0.78)
        toKnee.reach = Vec3(-0.6, 1.0, 0.5)
        toKnee.pole = Vec3(0.6, 0.4, -0.6)
        toKnee.handDirection = Vec3(-0.6, 0.3, 0.6)

        var behind = Pose.restArm
        behind.anchor = Vec3(0.44, 0.08, -0.40)
        behind.reach = Vec3(0.1, 1.2, -0.3)
        behind.pole = Vec3(0.6, 0, -1)
        behind.handDirection = Vec3(0, 0.4, -1)
        behind.handNormal = Vec3(0, 1, 0)

        let turnLeft = BodyPose(left: behind, right: toKnee).with {
            $0.twist = 0.80
            $0.headYaw = 0.45
            $0.flex = -0.02
        }

        // The back hand swings out past the hip on its way behind.
        var passing = behind
        passing.anchor = Vec3(0.58, -0.02, 0.12)
        let turning = BodyPose.mix(Pose.rest, turnLeft, 0.45).with { $0.left = passing }

        let side = Timeline(rest)
            .hold(0.3)
            .move(to: turning, over: 0.9, ease: .accelerate)
            .move(to: turnLeft, over: 1.0, ease: .decelerate)
            .hold(2.0)
            .move(to: turning, over: 0.8, ease: .accelerate)
            .move(to: rest, over: 0.9, ease: .decelerate)

        let other = Timeline(rest)
            .hold(0.3)
            .move(to: turning.mirrored, over: 0.9, ease: .accelerate)
            .move(to: turnLeft.mirrored, over: 1.0, ease: .decelerate)
            .hold(2.0)
            .move(to: turning.mirrored, over: 0.8, ease: .accelerate)
            .move(to: rest, over: 0.9, ease: .decelerate)

        return Choreography(
            style: .seatedTwist,
            intro: Timeline(rest).hold(0.1).track,
            loop: side.then(other).track,
            yaw: degrees(0),
            pitch: degrees(38),
            framing: .seated,
            traced: [.leftShoulder, .rightShoulder],
            trailDuration: 0.7,
            showsGuide: true
        )
    }
}

// MARK: - Rig

private struct HandGeometry {
    var palm: [Vec3]
    var fingers: [[Vec3]]
    var thumb: [Vec3]
    var normal: Vec3
    var center: Vec3
    var fingertip: Vec3
}

private struct ArmGeometry {
    var side: Double
    var shoulder: Vec3
    var elbow: Vec3
    var wrist: Vec3
    var hand: HandGeometry
}

private struct TorsoSection {
    var center: Vec3
    /// Half-width axis.
    var lateral: Vec3
    /// Half-depth axis.
    var forward: Vec3
}

private struct Skeleton {
    var pelvis: Vec3
    var chestCenter: Vec3
    var headCenter: Vec3
    var headRotation: Mat3
    /// Elliptical cross-sections of the torso from the neck down to the seat.
    var torsoSections: [TorsoSection]
    var left: ArmGeometry
    var right: ArmGeometry
    var legs: [[Vec3]]

    func point(for trace: TracePoint) -> Vec3 {
        switch trace {
        case .leftFingertip: return left.hand.fingertip
        case .rightFingertip: return right.hand.fingertip
        case .leftThumb: return left.hand.thumb[left.hand.thumb.count - 1]
        case .rightThumb: return right.hand.thumb[right.hand.thumb.count - 1]
        case .leftWrist: return left.wrist
        case .rightWrist: return right.wrist
        case .leftElbow: return left.elbow
        case .rightElbow: return right.elbow
        case .leftShoulder: return left.shoulder + Vec3(0, -0.05, 0)
        case .rightShoulder: return right.shoulder + Vec3(0, -0.05, 0)
        }
    }

    func framingPoints(_ framing: Framing) -> [Vec3] {
        var points = [
            headCenter + headRotation * Vec3(0, -Rig.headRadius, 0),
            headCenter + Vec3(Rig.headRadius, 0, 0),
            headCenter - Vec3(Rig.headRadius, 0, 0),
            left.shoulder, right.shoulder,
            left.elbow, right.elbow,
            left.hand.fingertip, right.hand.fingertip,
            left.hand.center, right.hand.center,
            chestCenter
        ]
        if framing == .seated {
            points.append(pelvis + Vec3(0, 0.42, 0))
        }
        return points
    }
}

private enum Rig {
    static let lowerSpine = 0.60
    static let upperSpine = 0.66
    static let shoulderWidth = 0.50
    static let shoulderHeight = 0.50
    static let neckLength = 0.12
    static let headRadius = 0.30
    static let upperArm = 0.74
    static let forearm = 0.64
    static let handScale = 1.2

    static let upperArmWidth = 0.19
    static let forearmWidth = 0.16
    static let thighWidth = 0.29
    static let shinWidth = 0.20
    static let footWidth = 0.13
    static let fingerWidth = 0.046
    static let thumbWidth = 0.052

    static func solve(_ pose: BodyPose) -> Skeleton {
        let pelvis = Vec3.zero
        let lower = Mat3.rotationY(pose.twist * 0.35) * Mat3.rotationZ(pose.lean * 0.45) * Mat3.rotationX(-pose.flex * 0.4)
        let chest = Mat3.rotationY(pose.twist) * Mat3.rotationZ(pose.lean) * Mat3.rotationX(-pose.flex)
        let mid = pelvis + lower * Vec3(0, -lowerSpine, 0)
        let neck = mid + chest * Vec3(0, -upperSpine, 0)
        let headRotation = chest * Mat3.rotationY(pose.headYaw) * Mat3.rotationX(-pose.headPitch) * Mat3.rotationZ(pose.headRoll)
        let headCenter = neck + headRotation * Vec3(0, -(neckLength + headRadius), 0.02)

        var left = solveArm(side: 1, pose: pose.left, chest: chest, mid: mid, assistTarget: nil)
        var right = solveArm(side: -1, pose: pose.right, chest: chest, mid: mid, assistTarget: nil)
        if pose.left.assist > 0.001 {
            left = solveArm(side: 1, pose: pose.left, chest: chest, mid: mid, assistTarget: right.elbow)
        }
        if pose.right.assist > 0.001 {
            right = solveArm(side: -1, pose: pose.right, chest: chest, mid: mid, assistTarget: left.elbow)
        }

        let shoulderMid = (left.shoulder + right.shoulder) * 0.5
        let shoulderAxis = left.shoulder - right.shoulder
        let torsoSections = [
            TorsoSection(center: mid + chest * Vec3(0, -0.70, 0.0), lateral: chest * Vec3(0.12, 0, 0), forward: chest * Vec3(0, 0, 0.09)),
            TorsoSection(center: shoulderMid + chest * Vec3(0, -0.05, 0), lateral: shoulderAxis.normalized * (shoulderAxis.length / 2 + 0.07), forward: chest * Vec3(0, 0, 0.15)),
            TorsoSection(center: mid + chest * Vec3(0, -0.30, 0.01), lateral: chest * Vec3(0.42, 0, 0), forward: chest * Vec3(0, 0, 0.20)),
            TorsoSection(center: mid + chest * Vec3(0, -0.04, 0.01), lateral: chest * Vec3(0.36, 0, 0), forward: chest * Vec3(0, 0, 0.19)),
            TorsoSection(center: pelvis + lower * Vec3(0, -0.36, 0), lateral: lower * Vec3(0.29, 0, 0), forward: lower * Vec3(0, 0, 0.16)),
            TorsoSection(center: pelvis + lower * Vec3(0, -0.06, 0), lateral: lower * Vec3(0.33, 0, 0), forward: lower * Vec3(0, 0, 0.18)),
            TorsoSection(center: pelvis + lower * Vec3(0, 0.10, 0), lateral: lower * Vec3(0.24, 0, 0), forward: lower * Vec3(0, 0, 0.15))
        ]

        var legs: [[Vec3]] = []
        for side in [1.0, -1.0] {
            legs.append([
                Vec3(0.20 * side, 0.0, 0.02),
                Vec3(0.27 * side, 0.03, 0.92),
                Vec3(0.30 * side, 0.98, 0.96),
                Vec3(0.32 * side, 1.02, 1.18)
            ])
        }

        return Skeleton(
            pelvis: pelvis,
            chestCenter: mid + chest * Vec3(0, -0.30, 0),
            headCenter: headCenter,
            headRotation: headRotation,
            torsoSections: torsoSections,
            left: left,
            right: right,
            legs: legs
        )
    }

    private static func solveArm(side: Double, pose: ArmPose, chest: Mat3, mid: Vec3, assistTarget: Vec3?) -> ArmGeometry {
        let reachDirection = pose.reach.normalized
        // The shoulder blade rides up as the arm goes overhead.
        let autoLift = 0.07 * max(0, -reachDirection.y)
        let shoulderLocal = Vec3(side * shoulderWidth, -shoulderHeight - pose.shoulderLift - autoLift, -pose.shoulderPull)
        let shoulder = mid + chest * shoulderLocal

        var target = shoulder + chest * pose.reach.mirrored(side)
        target = lerp(target, pose.anchor.mirrored(side), pose.anchorWeight)
        if let assistTarget {
            let grip = assistTarget + chest * Vec3(side * 0.03, -0.02, 0.07)
            target = lerp(target, grip, pose.assist)
        }

        let pole = (chest * pose.pole.mirrored(side)).normalized
        let (elbow, wrist) = solveIK(shoulder: shoulder, target: target, pole: pole)
        let hand = solveHand(side: side, pose: pose, chest: chest, shoulder: shoulder, elbow: elbow, wrist: wrist, pole: pole)
        return ArmGeometry(side: side, shoulder: shoulder, elbow: elbow, wrist: wrist, hand: hand)
    }

    private static func solveIK(shoulder: Vec3, target: Vec3, pole: Vec3) -> (Vec3, Vec3) {
        let offset = target - shoulder
        let direction = offset.normalized
        let distance = clamp(offset.length, abs(upperArm - forearm) + 0.02, upperArm + forearm - 0.002)
        let along = (upperArm * upperArm - forearm * forearm + distance * distance) / (2 * distance)
        let height = sqrt(max(upperArm * upperArm - along * along, 0))
        var bend = pole - direction * pole.dot(direction)
        if bend.length < 1e-4 {
            bend = Vec3(0, 0, -1) - direction * Vec3(0, 0, -1).dot(direction)
        }
        let elbow = shoulder + direction * along + bend.normalized * height
        let wrist = shoulder + direction * distance
        return (elbow, wrist)
    }

    private static func solveHand(
        side: Double,
        pose: ArmPose,
        chest: Mat3,
        shoulder: Vec3,
        elbow: Vec3,
        wrist: Vec3,
        pole: Vec3
    ) -> HandGeometry {
        let forearmDirection = (wrist - elbow).normalized
        let armAxis = (wrist - shoulder).normalized

        // Neutral palm faces the body's midline; derive it from the bend plane so it stays stable
        // even with a straight elbow.
        var normal = armAxis.cross(pole) * side
        normal = (normal - forearmDirection * normal.dot(forearmDirection)).normalized
        normal = rotate(normal, around: forearmDirection, by: -side * pose.pronation)

        var direction = forearmDirection
        var thumbSide = direction.cross(normal) * side

        let flexed = direction * cos(pose.wristFlex) + normal * sin(pose.wristFlex)
        normal = normal * cos(pose.wristFlex) - direction * sin(pose.wristFlex)
        direction = flexed

        let deviated = direction * cos(pose.wristDeviation) + thumbSide * sin(pose.wristDeviation)
        thumbSide = thumbSide * cos(pose.wristDeviation) - direction * sin(pose.wristDeviation)
        direction = deviated

        if pose.handOverride > 0.001 {
            let targetDirection = (chest * pose.handDirection.mirrored(side)).normalized
            let targetNormal = (chest * pose.handNormal.mirrored(side)).normalized
            direction = lerp(direction, targetDirection, pose.handOverride).normalized
            normal = lerp(normal, targetNormal, pose.handOverride)
            normal = (normal - direction * normal.dot(direction)).normalized
            thumbSide = direction.cross(normal) * side
        }

        let s = handScale
        let palmLength = 0.18 * s
        let knuckleIndex = wrist + direction * palmLength + thumbSide * (0.072 * s)
        let knucklePinky = wrist + direction * (palmLength * 0.9) - thumbSide * (0.062 * s)
        let palm = [
            wrist + thumbSide * (0.060 * s) + direction * (0.02 * s),
            knuckleIndex,
            knucklePinky,
            wrist - thumbSide * (0.058 * s) + direction * (0.015 * s)
        ]

        let lengths = [0.165, 0.18, 0.17, 0.135]
        let curl = pose.fingerCurl
        var fingers: [[Vec3]] = []
        for index in 0..<4 {
            let blend = Double(index) / 3
            let knuckle = lerp(knuckleIndex, knucklePinky, blend)
            let fan = (1.5 - Double(index)) * (0.05 + clamp(pose.fingerSpread, 0, 1.2) * 0.2)
            let base = direction * cos(fan) + thumbSide * sin(fan)
            let proximal = base * cos(curl * 0.9) + normal * sin(curl * 0.9)
            let distal = base * cos(curl * 2.0) + normal * sin(curl * 2.0)
            let length = lengths[index] * s
            let middle = knuckle + proximal * (length * 0.52)
            fingers.append([knuckle, middle, middle + distal * (length * 0.48)])
        }

        let thumbBase = wrist + thumbSide * (0.055 * s) + direction * (0.035 * s)
        let thumbAngle = 0.55 + clamp(pose.fingerSpread, 0, 1.2) * 0.45
        let thumbDirection = (direction * cos(thumbAngle) + thumbSide * sin(thumbAngle)).normalized
        let thumbBend = (thumbDirection * cos(0.35 + curl * 0.5) + normal * sin(0.35 + curl * 0.5)).normalized
        let thumbMiddle = thumbBase + thumbDirection * (0.075 * s)
        let thumb = [thumbBase, thumbMiddle, thumbMiddle + thumbBend * (0.065 * s)]

        return HandGeometry(
            palm: palm,
            fingers: fingers,
            thumb: thumb,
            normal: normal,
            center: wrist + direction * (palmLength * 0.6),
            fingertip: fingers[1][2]
        )
    }
}

// MARK: - Camera

private struct SceneCamera {
    let rotation: Mat3
    let focalLength = 11.0

    init(yaw: Double, pitch: Double) {
        rotation = Mat3.rotationX(-pitch) * Mat3.rotationY(yaw)
    }

    func project(_ point: Vec3) -> (point: CGPoint, depth: Double) {
        let rotated = rotation * point
        let scale = focalLength / (focalLength - rotated.z)
        return (CGPoint(x: rotated.x * scale, y: rotated.y * scale), rotated.z)
    }

    func facesViewer(_ normal: Vec3) -> Bool {
        (rotation * normal).z > 0
    }
}

// MARK: - Rendering

private typealias RGB = (red: Double, green: Double, blue: Double)

private let figureColor: RGB = (0.96, 0.92, 0.80)
private let palmColor: RGB = (0.99, 0.80, 0.56)
private let hairColor: RGB = (0.42, 0.32, 0.22)
private let gapColor = Color.black

private struct ExerciseRenderer {
    let prepared: PreparedExerciseAnimation

    private struct DrawItem {
        var key: Double
        var draw: (GraphicsContext) -> Void
    }

    func draw(in context: GraphicsContext, size: CGSize, time: TimeInterval) {
        var context = context
        context.clip(to: Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12, style: .continuous))

        let choreography = prepared.choreography
        let camera = prepared.camera
        let bounds = prepared.bounds

        let scale = min(size.width * 0.86 / bounds.width, size.height * 0.80 / bounds.height, size.height / 2.0)
        let origin = CGPoint(x: size.width / 2 - bounds.midX * scale, y: size.height * 0.47 - bounds.midY * scale)
        func toCanvas(_ point: CGPoint) -> CGPoint {
            CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
        }
        func project(_ point: Vec3) -> CGPoint { toCanvas(camera.project(point).point) }
        func depth(_ point: Vec3) -> Double { camera.project(point).depth }
        let unit = CGFloat(scale)
        let gap = 0.032 * unit

        let skeleton = Rig.solve(choreography.pose(at: time))

        // A soft key light from above: every part of the figure shares one vertical gradient.
        let lightTop = project(skeleton.headCenter).y - CGFloat(Rig.headRadius) * unit
        let lightBottom = size.height
        func lit(_ base: RGB, depth: Double) -> GraphicsContext.Shading {
            let light = 0.84 + 0.16 * clamp(0.5 + depth * 0.6, 0, 1)
            func tone(_ amount: Double) -> Color {
                Color(red: min(base.red * light * amount, 1), green: min(base.green * light * amount, 1), blue: min(base.blue * light * amount, 1))
            }
            return .linearGradient(
                Gradient(colors: [tone(1.06), tone(0.97), tone(0.80)]),
                startPoint: CGPoint(x: 0, y: lightTop),
                endPoint: CGPoint(x: 0, y: lightBottom)
            )
        }

        drawBackdrop(in: context, size: size, center: project(skeleton.chestCenter), unit: unit)
        drawStool(in: context, project: project, unit: unit)

        var items: [DrawItem] = []
        let torsoKey = depth(skeleton.chestCenter)

        // Legs sit just above the torso in the draw order so the lap reads in front of the hips.
        for leg in skeleton.legs {
            let points = leg.map(project)
            let legDepth = depth(leg[1])
            let shading = lit(figureColor, depth: legDepth)
            items.append(DrawItem(key: torsoKey + 0.0005 + legDepth * 0.0001) { context in
                let widths = [Rig.thighWidth, Rig.shinWidth, Rig.footWidth].map { CGFloat($0) * unit }
                for pass in 0..<2 {
                    for index in 0..<3 {
                        var path = Path()
                        path.move(to: points[index])
                        path.addLine(to: points[index + 1])
                        let style = StrokeStyle(lineWidth: widths[index] + (pass == 0 ? gap * 2 : 0), lineCap: .round, lineJoin: .round)
                        context.stroke(path, with: pass == 0 ? .color(gapColor) : shading, style: style)
                    }
                }
            })
        }

        // Torso: the silhouette of a loft through elliptical cross-sections, so its width stays
        // right as the body twists or the camera turns.
        let torsoPath = torsoSilhouette(skeleton.torsoSections, project: project)
        let torsoShading = lit(figureColor, depth: 0)
        items.append(DrawItem(key: torsoKey) { context in
            context.stroke(torsoPath, with: .color(gapColor), style: StrokeStyle(lineWidth: gap * 2, lineJoin: .round))
            context.fill(torsoPath, with: torsoShading)
        })

        // Head, with a hair cap and a nose that only shows once the head turns.
        let headCenter = project(skeleton.headCenter)
        let headRadius = CGFloat(Rig.headRadius) * unit
        let hairCenter = project(skeleton.headCenter + skeleton.headRotation * Vec3(0, -0.11, -0.13))
        let noseCenter = project(skeleton.headCenter + skeleton.headRotation * Vec3(0, 0.04, Rig.headRadius * 0.96))
        let headDepth = depth(skeleton.headCenter)
        let headShading = lit(figureColor, depth: headDepth)
        let hairShading = lit(hairColor, depth: headDepth)
        items.append(DrawItem(key: headDepth + 0.02) { context in
            func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            }
            let head = circle(headCenter, headRadius)
            let nose = circle(noseCenter, headRadius * 0.24)
            context.fill(circle(headCenter, headRadius + gap), with: .color(gapColor))
            context.fill(circle(noseCenter, headRadius * 0.24 + gap), with: .color(gapColor))
            context.fill(head, with: hairShading)
            var face = context
            face.clip(to: head)
            let faceCenter = CGPoint(x: 2 * headCenter.x - hairCenter.x, y: 2 * headCenter.y - hairCenter.y)
            face.fill(circle(faceCenter, headRadius), with: headShading)
            context.fill(nose, with: headShading)
        })

        // Arms, sorted against the torso: the near arm stays in front unless it is clearly behind,
        // and the far arm stays behind unless it is clearly in front. An arm whose hand reaches
        // behind the back is split so the forearm can tuck behind the torso.
        for arm in [skeleton.left, skeleton.right] {
            let isNear = depth(arm.shoulder) > torsoKey
            func sortKey(_ value: Double, behind: Double, inFront: Double) -> Double {
                if isNear, value < torsoKey, value > torsoKey - behind { return torsoKey + 0.001 }
                if !isNear, value > torsoKey, value < torsoKey + inFront { return torsoKey - 0.001 }
                return value
            }
            let upperDepth = (depth(arm.shoulder) + depth(arm.elbow)) / 2
            let lowerDepth = (depth(arm.wrist) + depth(arm.hand.center)) / 2
            let upperKey = sortKey(upperDepth, behind: 0.35, inFront: 0.30)
            let lowerKey = sortKey(lowerDepth, behind: 0.08, inFront: 0.30)
            let wholeKey = sortKey((depth(arm.elbow) + depth(arm.wrist) + depth(arm.hand.center)) / 3, behind: 0.35, inFront: 0.30)
            let split = (upperKey - torsoKey) * (lowerKey - torsoKey) < 0

            let shoulder = project(arm.shoulder)
            let elbow = project(arm.elbow)
            let wrist = project(arm.wrist)
            let palm = arm.hand.palm.map(project)
            let fingers = arm.hand.fingers.map { $0.map(project) }
            let thumb = arm.hand.thumb.map(project)
            let showsPalm = camera.facesViewer(arm.hand.normal)
            let armShading = lit(figureColor, depth: (upperDepth + lowerDepth) / 2)
            let handShading = showsPalm ? lit(palmColor, depth: lowerDepth) : lit(figureColor, depth: lowerDepth)
            let fingerOrder = showsPalm ? Array(0..<4) : Array((0..<4).reversed())

            let drawArm: (GraphicsContext, Bool, Bool) -> Void = { context, drawsUpper, drawsLower in
                func stroke(_ points: [CGPoint], width: CGFloat, shading: GraphicsContext.Shading) {
                    var path = Path()
                    path.addLines(points)
                    context.stroke(path, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                }
                let gapShading = GraphicsContext.Shading.color(gapColor)
                let palmPath = smoothClosedPath(palm, tension: 0.35)
                let fingerWidth = CGFloat(Rig.fingerWidth * Rig.handScale) * unit
                let thumbWidth = CGFloat(Rig.thumbWidth * Rig.handScale) * unit
                let palmRounding = 0.06 * unit

                // Gap pass around the whole arm.
                if drawsUpper {
                    stroke([shoulder, elbow], width: CGFloat(Rig.upperArmWidth) * unit + gap * 2, shading: gapShading)
                }
                if drawsLower {
                    stroke([elbow, wrist], width: CGFloat(Rig.forearmWidth) * unit + gap * 2, shading: gapShading)
                    context.fill(palmPath, with: gapShading)
                    context.stroke(palmPath, with: gapShading, style: StrokeStyle(lineWidth: palmRounding + gap * 2, lineJoin: .round))
                    for finger in fingers { stroke(finger, width: fingerWidth + gap * 2, shading: gapShading) }
                    stroke(thumb, width: thumbWidth + gap * 2, shading: gapShading)
                }

                // Fill pass, with thin gaps between the fingers so the hand stays legible.
                if drawsUpper {
                    stroke([shoulder, elbow], width: CGFloat(Rig.upperArmWidth) * unit, shading: armShading)
                }
                if drawsLower {
                    stroke([elbow, wrist], width: CGFloat(Rig.forearmWidth) * unit, shading: armShading)
                    context.fill(palmPath, with: handShading)
                    context.stroke(palmPath, with: handShading, style: StrokeStyle(lineWidth: palmRounding, lineJoin: .round))
                    for index in fingerOrder {
                        stroke(fingers[index], width: fingerWidth + gap * 0.8, shading: gapShading)
                        stroke(fingers[index], width: fingerWidth, shading: handShading)
                    }
                    stroke(thumb, width: thumbWidth + gap * 0.8, shading: gapShading)
                    stroke(thumb, width: thumbWidth, shading: handShading)
                }
            }

            if split {
                items.append(DrawItem(key: upperKey) { drawArm($0, true, false) })
                items.append(DrawItem(key: lowerKey) { drawArm($0, false, true) })
            } else {
                items.append(DrawItem(key: wholeKey) { drawArm($0, true, true) })
            }
        }

        for item in items.sorted(by: { $0.key < $1.key }) {
            item.draw(context)
        }

        drawGuides(in: context, toCanvas: toCanvas, unit: unit)
        drawTrails(in: context, time: time, project: project, unit: unit)

        // Fade out below the framed part of the body so the crop reads as intentional.
        let fadeStart = min(max(toCanvas(CGPoint(x: 0, y: bounds.maxY)).y, size.height * 0.74), size.height * 0.88)
        context.fill(
            Path(CGRect(x: 0, y: fadeStart, width: size.width, height: size.height - fadeStart + 1)),
            with: .linearGradient(
                Gradient(colors: [Color.black.opacity(0), Color.black.opacity(0.75), Color.black]),
                startPoint: CGPoint(x: 0, y: fadeStart),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )
    }

    private func torsoSilhouette(_ sections: [TorsoSection], project: (Vec3) -> CGPoint) -> Path {
        var rightEdge: [CGPoint] = []
        var leftEdge: [CGPoint] = []
        for index in sections.indices {
            let section = sections[index]
            let center = project(section.center)
            let lateral = project(section.center + section.lateral) - center
            let forward = project(section.center + section.forward) - center
            let above = project(sections[max(index - 1, 0)].center)
            let below = project(sections[min(index + 1, sections.count - 1)].center)
            let spine = (below - above).unit
            let across = CGPoint(x: spine.y, y: -spine.x)
            let extent = sqrt(pow(lateral.dot(across), 2) + pow(forward.dot(across), 2))
            rightEdge.append(center + across * extent)
            leftEdge.append(center - across * extent)
        }
        return smoothClosedPath(rightEdge + leftEdge.reversed(), tension: 0.85)
    }

    private func drawBackdrop(in context: GraphicsContext, size: CGSize, center: CGPoint, unit: CGFloat) {
        let glow = Gradient(colors: [prepared.tint.opacity(0.13), prepared.tint.opacity(0.04), prepared.tint.opacity(0)])
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(glow, center: center, startRadius: 0, endRadius: unit * 2.6)
        )
    }

    private func drawGuides(in context: GraphicsContext, toCanvas: (CGPoint) -> CGPoint, unit: CGFloat) {
        for guide in prepared.guidePaths where guide.count > 1 {
            var path = Path()
            path.addLines(guide.map(toCanvas))
            context.stroke(
                path,
                with: .color(prepared.tint.opacity(0.38)),
                style: StrokeStyle(lineWidth: max(1.5, unit * 0.02), lineCap: .round, dash: [0.1, max(5, unit * 0.06)])
            )
        }
    }

    private func drawStool(in context: GraphicsContext, project: (Vec3) -> CGPoint, unit: CGFloat) {
        let color = Color(red: figureColor.red, green: figureColor.green, blue: figureColor.blue).opacity(0.12)
        let top = 0.16, bottom = 0.26, floor = 1.06
        let corners = [Vec3(-0.46, top, -0.40), Vec3(0.46, top, -0.40), Vec3(0.46, top, 0.50), Vec3(-0.46, top, 0.50)]
        for corner in corners {
            var leg = Path()
            leg.move(to: project(Vec3(corner.x * 0.82, bottom, corner.z * 0.82)))
            leg.addLine(to: project(Vec3(corner.x * 0.9, floor, corner.z * 0.9)))
            context.stroke(leg, with: .color(color), style: StrokeStyle(lineWidth: unit * 0.07, lineCap: .round))
        }
        context.fill(Path { $0.addLines(corners.map { project(Vec3($0.x, bottom, $0.z)) }); $0.closeSubpath() }, with: .color(color))
        context.fill(Path { $0.addLines(corners.map(project)); $0.closeSubpath() }, with: .color(color))
    }

    private func drawTrails(in context: GraphicsContext, time: TimeInterval, project: (Vec3) -> CGPoint, unit: CGFloat) {
        let choreography = prepared.choreography
        guard !choreography.traced.isEmpty else { return }
        let steps = 12
        var history: [[CGPoint]] = Array(repeating: [], count: choreography.traced.count)
        for step in 0...steps {
            let sampleTime = time - choreography.trailDuration * Double(step) / Double(steps)
            guard sampleTime >= 0 else { break }
            let skeleton = Rig.solve(choreography.pose(at: sampleTime))
            for (index, trace) in choreography.traced.enumerated() {
                history[index].append(project(skeleton.point(for: trace)))
            }
        }

        for points in history where points.count > 1 {
            for index in 0..<(points.count - 1) {
                let fraction = Double(index) / Double(steps)
                var path = Path()
                path.move(to: points[index])
                path.addLine(to: points[index + 1])
                context.stroke(
                    path,
                    with: .color(prepared.tint.opacity(pow(1 - fraction, 1.6) * 0.95)),
                    style: StrokeStyle(lineWidth: unit * CGFloat(lerp(0.075, 0.012, fraction)), lineCap: .round)
                )
            }
        }
    }
}

private extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y) }
    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y) }
    static func * (lhs: CGPoint, rhs: CGFloat) -> CGPoint { CGPoint(x: lhs.x * rhs, y: lhs.y * rhs) }
    func dot(_ other: CGPoint) -> CGFloat { x * other.x + y * other.y }
    var unit: CGPoint {
        let length = sqrt(x * x + y * y)
        return length > 1e-6 ? CGPoint(x: x / length, y: y / length) : CGPoint(x: 0, y: 1)
    }
}

/// A closed Catmull-Rom spline through `points`, for soft organic outlines.
private func smoothClosedPath(_ points: [CGPoint], tension: CGFloat = 0.5) -> Path {
    var path = Path()
    let count = points.count
    guard count > 2 else { return path }
    path.move(to: points[0])
    for index in 0..<count {
        let p0 = points[(index - 1 + count) % count]
        let p1 = points[index]
        let p2 = points[(index + 1) % count]
        let p3 = points[(index + 2) % count]
        let control1 = CGPoint(x: p1.x + (p2.x - p0.x) * tension / 3, y: p1.y + (p2.y - p0.y) * tension / 3)
        let control2 = CGPoint(x: p2.x - (p3.x - p1.x) * tension / 3, y: p2.y - (p3.y - p1.y) * tension / 3)
        path.addCurve(to: p2, control1: control1, control2: control2)
    }
    path.closeSubpath()
    return path
}
