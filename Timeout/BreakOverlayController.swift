import AppKit
import SwiftUI

private let pictogramAccentColor = Color(red: 0.99, green: 0.82, blue: 0.51)

struct BreakExercise: Identifiable {
    enum FocusArea: String {
        case hands = "Hands"
        case arms = "Arms"
        case back = "Back"
    }

    enum MotionStyle {
        case wristCircles
        case wristWaves
        case fingerFan
        case prayerPress
        case forearmRotations
        case keyboardShakeout
        case tricepsReach
        case shoulderRolls
        case wallAngels
        case elbowOpeners
        case goalpostPullbacks
        case scapularSqueeze
        case latSideStretch
        case seatedTwist
    }

    let id: String
    let title: String
    let instruction: String
    let focusArea: FocusArea
    let motionStyle: MotionStyle
    let primaryTint: Color
    let secondaryTint: Color

    static let all: [BreakExercise] = [
        BreakExercise(
            id: "wrist-circles",
            title: "Wrist Circles",
            instruction: "Lift your hands off the desk and draw slow circles with both wrists.",
            focusArea: .hands,
            motionStyle: .wristCircles,
            primaryTint: Color(red: 0.45, green: 0.93, blue: 0.89),
            secondaryTint: Color(red: 0.61, green: 0.79, blue: 1.0)
        ),
        BreakExercise(
            id: "wrist-waves",
            title: "Wrist Waves",
            instruction: "Float the forearms and slowly wave both hands up and down from the wrists.",
            focusArea: .hands,
            motionStyle: .wristWaves,
            primaryTint: Color(red: 0.70, green: 0.88, blue: 1.0),
            secondaryTint: Color(red: 0.61, green: 0.97, blue: 0.80)
        ),
        BreakExercise(
            id: "finger-fan",
            title: "Finger Fan",
            instruction: "Open the fingers wide, hold for a beat, then relax without clenching.",
            focusArea: .hands,
            motionStyle: .fingerFan,
            primaryTint: Color(red: 0.55, green: 0.83, blue: 1.0),
            secondaryTint: Color(red: 0.76, green: 0.97, blue: 0.95)
        ),
        BreakExercise(
            id: "prayer-press",
            title: "Prayer Press",
            instruction: "Bring the palms together at chest height and press lightly for a few breaths.",
            focusArea: .hands,
            motionStyle: .prayerPress,
            primaryTint: Color(red: 0.97, green: 0.78, blue: 0.43),
            secondaryTint: Color(red: 1.0, green: 0.56, blue: 0.41)
        ),
        BreakExercise(
            id: "forearm-rotations",
            title: "Forearm Rotations",
            instruction: "Bend the elbows and rotate the palms up, then down, keeping shoulders relaxed.",
            focusArea: .arms,
            motionStyle: .forearmRotations,
            primaryTint: Color(red: 0.85, green: 0.79, blue: 1.0),
            secondaryTint: Color(red: 0.57, green: 0.89, blue: 1.0)
        ),
        BreakExercise(
            id: "keyboard-shakeout",
            title: "Keyboard Shakeout",
            instruction: "Drop the arms by your sides and gently shake tension out through the wrists.",
            focusArea: .arms,
            motionStyle: .keyboardShakeout,
            primaryTint: Color(red: 0.53, green: 0.95, blue: 0.72),
            secondaryTint: Color(red: 1.0, green: 0.85, blue: 0.48)
        ),
        BreakExercise(
            id: "triceps-reach",
            title: "Triceps Reach",
            instruction: "Reach one arm overhead, bend the elbow gently, then switch sides.",
            focusArea: .arms,
            motionStyle: .tricepsReach,
            primaryTint: Color(red: 0.94, green: 0.78, blue: 1.0),
            secondaryTint: Color(red: 0.58, green: 0.88, blue: 1.0)
        ),
        BreakExercise(
            id: "shoulder-rolls",
            title: "Shoulder Rolls",
            instruction: "Roll both shoulders up, back, and down in a smooth loop.",
            focusArea: .arms,
            motionStyle: .shoulderRolls,
            primaryTint: Color(red: 0.99, green: 0.60, blue: 0.49),
            secondaryTint: Color(red: 1.0, green: 0.83, blue: 0.55)
        ),
        BreakExercise(
            id: "wall-angels",
            title: "Wall Angels",
            instruction: "Sweep the arms up and down like they are sliding along a wall.",
            focusArea: .arms,
            motionStyle: .wallAngels,
            primaryTint: Color(red: 0.54, green: 0.91, blue: 0.64),
            secondaryTint: Color(red: 0.79, green: 0.97, blue: 0.79)
        ),
        BreakExercise(
            id: "elbow-openers",
            title: "Elbow Openers",
            instruction: "Keep the elbows close to the ribs and rotate the forearms outward.",
            focusArea: .arms,
            motionStyle: .elbowOpeners,
            primaryTint: Color(red: 0.98, green: 0.69, blue: 0.44),
            secondaryTint: Color(red: 1.0, green: 0.84, blue: 0.61)
        ),
        BreakExercise(
            id: "goalpost-pullbacks",
            title: "Goalpost Pullbacks",
            instruction: "Raise the elbows like goalposts and gently draw them back without shrugging.",
            focusArea: .back,
            motionStyle: .goalpostPullbacks,
            primaryTint: Color(red: 1.0, green: 0.76, blue: 0.62),
            secondaryTint: Color(red: 0.95, green: 0.91, blue: 0.64)
        ),
        BreakExercise(
            id: "scapular-squeeze",
            title: "Scapular Squeeze",
            instruction: "Lift the chest and gently pull the elbows back to wake up the upper back.",
            focusArea: .back,
            motionStyle: .scapularSqueeze,
            primaryTint: Color(red: 0.88, green: 0.74, blue: 0.45),
            secondaryTint: Color(red: 0.95, green: 0.91, blue: 0.64)
        ),
        BreakExercise(
            id: "lat-side-stretch",
            title: "Lat Side Stretch",
            instruction: "Reach overhead and lean side to side to stretch the upper back.",
            focusArea: .back,
            motionStyle: .latSideStretch,
            primaryTint: Color(red: 0.65, green: 0.95, blue: 1.0),
            secondaryTint: Color(red: 0.72, green: 0.86, blue: 1.0)
        ),
        BreakExercise(
            id: "seated-twist",
            title: "Seated Twist",
            instruction: "Stay tall and rotate through the upper back from side to side.",
            focusArea: .back,
            motionStyle: .seatedTwist,
            primaryTint: Color(red: 0.47, green: 0.88, blue: 0.95),
            secondaryTint: Color(red: 0.60, green: 0.76, blue: 1.0)
        )
    ]

    private static let newlyAddedExerciseIDs: Set<String> = [
        "triceps-reach",
        "goalpost-pullbacks",
        "lat-side-stretch"
    ]

    static func random(excluding previousExerciseID: String? = nil) -> BreakExercise {
        let candidates = all.filter { $0.id != previousExerciseID }
        let weightedCandidates = candidates.flatMap { exercise in
            newlyAddedExerciseIDs.contains(exercise.id) ? [exercise, exercise] : [exercise]
        }

        return weightedCandidates.randomElement() ?? all[0]
    }
}

struct BreakOverlayContent {
    let exercise: BreakExercise
    var subtitle: String

    static let preview = BreakOverlayContent(
        exercise: BreakExercise.all[0],
        subtitle: "Break ends in 00:30."
    )
}

@MainActor
final class BreakOverlayController {
    final class OverlayWindow: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { true }
    }

    fileprivate final class OverlayState: ObservableObject {
        @Published var content = BreakOverlayContent.preview
    }

    private let state = OverlayState()
    private var windows: [NSWindow] = []
    private var keyMonitor: Any?
    var onEscape: (() -> Void)?

    func show(exercise: BreakExercise, subtitle: String) {
        state.content = BreakOverlayContent(
            exercise: exercise,
            subtitle: subtitle
        )
        ensureWindows()
        installEscapeMonitor()

        NSApp.activate(ignoringOtherApps: true)

        for window in windows where window !== preferredKeyWindow {
            window.orderFrontRegardless()
        }

        preferredKeyWindow?.makeKeyAndOrderFront(nil)
    }

    func updateSubtitle(_ subtitle: String) {
        guard !windows.isEmpty else {
            return
        }

        state.content.subtitle = subtitle
    }

    func hide() {
        removeEscapeMonitor()
        windows.forEach { $0.close() }
        windows.removeAll()
    }

    private var preferredKeyWindow: NSWindow? {
        windows.first(where: { $0.screen == NSScreen.main }) ?? windows.first
    }

    private func ensureWindows() {
        let screens = NSScreen.screens

        guard windows.count == screens.count else {
            rebuildWindows(for: screens)
            return
        }

        for (window, screen) in zip(windows, screens) where window.frame != screen.frame {
            rebuildWindows(for: screens)
            return
        }
    }

    private func rebuildWindows(for screens: [NSScreen]) {
        removeEscapeMonitor()
        windows.forEach { $0.close() }
        windows = screens.map(makeWindow(for:))
    }

    private func makeWindow(for screen: NSScreen) -> NSWindow {
        let window = OverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.backgroundColor = .clear
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.hasShadow = false
        window.isMovable = false
        window.isOpaque = false
        window.level = .screenSaver
        window.titleVisibility = .hidden
        window.contentView = NSHostingView(rootView: BreakOverlayView(state: state))

        return window
    }

    private func installEscapeMonitor() {
        guard keyMonitor == nil else {
            return
        }

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else {
                return event
            }

            self?.onEscape?()
            return nil
        }
    }

    private func removeEscapeMonitor() {
        guard let keyMonitor else {
            return
        }

        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
    }
}

struct BreakOverlayScreen: View {
    let content: BreakOverlayContent

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                overlayBackground
                pictogramLayout(size: proxy.size)
            }
        }
    }

    private var overlayBackground: some View {
        LinearGradient(
            colors: [Color(red: 0.12, green: 0.14, blue: 0.19), Color(red: 0.04, green: 0.05, blue: 0.07)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func pictogramLayout(size: CGSize) -> some View {
        let titleSize = min(max(size.height * 0.16, 128), 180)
        let focusSize = min(max(size.height * 0.018, 16), 20)
        let exerciseTitleSize = min(max(size.height * 0.046, 38), 56)
        let instructionSize = min(max(size.height * 0.026, 22), 30)
        let subtitleSize = min(max(size.height * 0.024, 18), 24)
        let stageWidth = min(size.width * 0.54, 720)
        let stageHeight = min(size.height * 0.31, 340)

        VStack(spacing: 18) {
            Spacer(minLength: 0)

            Text("Timeout!")
                .font(overlayFont("AppleSDGothicNeo-Heavy", size: titleSize, fallbackWeight: .black))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .minimumScaleFactor(0.72)

            Text(content.exercise.focusArea.rawValue.uppercased())
                .font(overlayFont("AppleSDGothicNeo-Bold", size: focusSize, fallbackWeight: .bold))
                .kerning(3)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .background(Capsule().fill(pictogramAccentColor.opacity(0.18)))
                .overlay(
                    Capsule()
                        .stroke(pictogramAccentColor.opacity(0.42), lineWidth: 1)
                )
                .foregroundStyle(pictogramAccentColor)

            VStack(spacing: 8) {
                Text(content.exercise.title)
                    .font(overlayFont("AppleSDGothicNeo-Heavy", size: exerciseTitleSize, fallbackWeight: .black))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.72)

                Text(content.exercise.instruction)
                    .font(overlayFont("AppleSDGothicNeo-Medium", size: instructionSize, fallbackWeight: .medium))
                    .foregroundStyle(Color.white.opacity(0.80))
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .frame(maxWidth: min(size.width * 0.60, 760))
            }

            ExerciseMotionCard(exercise: content.exercise)
                .frame(width: stageWidth, height: stageHeight)

            Text(content.subtitle)
                .font(overlayFont("AppleSDGothicNeo-Bold", size: subtitleSize, fallbackWeight: .bold))
                .foregroundStyle(Color.white.opacity(0.72))
                .multilineTextAlignment(.center)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 72)
        .padding(.vertical, 42)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct BreakOverlayView: View {
    @ObservedObject var state: BreakOverlayController.OverlayState

    var body: some View {
        BreakOverlayScreen(content: state.content)
    }
}

private struct ExerciseMotionCard: View {
    let exercise: BreakExercise

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.black.opacity(0.98))

            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Color.black.opacity(0.98), lineWidth: 1)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.07), style: StrokeStyle(lineWidth: 1, dash: [8, 12]))
                .padding(22)

            ExerciseMotionView(exercise: exercise)
                .id(exercise.id)
                .padding(20)
        }
    }
}

private func overlayFont(_ name: String, size: CGFloat, fallbackWeight: NSFont.Weight) -> Font {
    let resolvedFont = NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size, weight: fallbackWeight)
    return Font(resolvedFont)
}
