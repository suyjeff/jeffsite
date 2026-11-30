import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Turns a round dial by its angle: put a finger anywhere on the dial and the
/// knob follows it round, as a real timer's knob follows the hand. It engages on
/// the first few points of movement in any direction, hands its spin to the dial
/// when the finger lets go, and while it's possible the sheet's pull-down waits,
/// so turning never drags the sheet away.
final class RotaryRecognizer: UIGestureRecognizer {
    /// The dial, measured in window space (`TouchZones.dial`).
    weak var zones: TouchZones?
    /// A touch landed on the dial; returns whether it caught a spin.
    var onTouchDown: () -> Bool = { false }
    /// A tap on a resting dial, left (-1) or right (+1) of its center.
    var onTap: (Int) -> Void = { _ in }
    /// The touch ended without turning the dial.
    var onTouchEndedWithoutTurn: () -> Void = {}

    /// Radians turned since the gesture began, clockwise positive.
    private(set) var angle: CGFloat = 0
    /// Radians per second, clockwise positive.
    private(set) var angularVelocity: CGFloat = 0

    /// Movement before a touch counts as a turn, in points.
    var slop: CGFloat = 4
    /// Near the center a small move swings the angle wildly; those moves are skipped.
    var deadZone: CGFloat = 0.14

    private weak var trackedTouch: UITouch?
    private var center: CGPoint = .zero
    private var radius: CGFloat = 1
    private var origin: CGPoint = .zero
    private var lastAngle: CGFloat = 0
    private var touchBeganAt: TimeInterval = 0
    private var caughtSpin = false
    private var samples: [(time: TimeInterval, angle: CGFloat)] = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard trackedTouch == nil, let touch = touches.first else {
            for touch in touches where touch !== trackedTouch { ignore(touch, for: event) }
            return
        }
        let point = touch.location(in: nil)
        guard let frame = zones?.dialFrame else { return fail() }
        center = CGPoint(x: frame.midX, y: frame.midY)
        radius = min(frame.width, frame.height) / 2
        guard hypot(point.x - center.x, point.y - center.y) <= radius else { return fail() }
        for other in touches where other !== touch { ignore(other, for: event) }
        trackedTouch = touch
        origin = point
        touchBeganAt = touch.timestamp
        lastAngle = atan2(point.y - center.y, point.x - center.x)
        angle = 0
        samples = [(touch.timestamp, 0)]
        caughtSpin = onTouchDown()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        let point = touch.location(in: nil)
        let distance = hypot(point.x - center.x, point.y - center.y)
        let current = atan2(point.y - center.y, point.x - center.x)
        if distance > radius * deadZone {
            var delta = current - lastAngle
            if delta > .pi { delta -= 2 * .pi }
            if delta < -.pi { delta += 2 * .pi }
            angle += delta
        }
        lastAngle = current
        record(touch.timestamp)

        switch state {
        case .possible:
            if hypot(point.x - origin.x, point.y - origin.y) > slop {
                // Count the turn from here, so the dial doesn't jump by the slop.
                angle = 0
                samples = [(touch.timestamp, 0)]
                state = .began
            }
        case .began, .changed:
            state = .changed
        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        switch state {
        case .began, .changed:
            // A finger that stopped before lifting has no spin to hand over.
            let rested = touch.timestamp - (samples.last?.time ?? touch.timestamp)
            record(touch.timestamp)
            angularVelocity = rested > 0.05 ? 0 : releaseVelocity()
            state = .ended
        default:
            if !caughtSpin, touch.timestamp - touchBeganAt <= 0.3 {
                onTap(touch.location(in: nil).x < center.x ? -1 : 1)
            }
            fail()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        if state == .possible { fail() } else { state = .cancelled }
    }

    override func reset() {
        super.reset()
        trackedTouch = nil
        caughtSpin = false
        angle = 0
        angularVelocity = 0
        samples.removeAll(keepingCapacity: true)
    }

    override func shouldBeRequiredToFail(by otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // The sheet's pull-down and any scroll view wait for the dial to let go.
        otherGestureRecognizer is UIPanGestureRecognizer
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    private func fail() {
        onTouchEndedWithoutTurn()
        state = .failed
    }

    private func record(_ time: TimeInterval) {
        samples.append((time, angle))
        let cutoff = time - 0.1
        if let firstKept = samples.firstIndex(where: { $0.time >= cutoff }), firstKept > 0 {
            samples.removeFirst(min(firstKept, samples.count - 2))
        }
        angularVelocity = releaseVelocity()
    }

    /// Least-squares slope of angle over the last 80 ms.
    private func releaseVelocity() -> CGFloat {
        guard let newest = samples.last else { return 0 }
        let window = samples.filter { newest.time - $0.time <= 0.08 }
        guard window.count >= 3 else { return 0 }
        let n = Double(window.count)
        let meanT = window.reduce(0) { $0 + $1.time } / n
        let meanA = window.reduce(0) { $0 + Double($1.angle) } / n
        var numerator = 0.0
        var denominator = 0.0
        for sample in window {
            let dt = sample.time - meanT
            numerator += dt * (Double(sample.angle) - meanA)
            denominator += dt * dt
        }
        guard denominator > 1e-9 else { return 0 }
        return CGFloat(numerator / denominator)
    }
}

/// SwiftUI bridge: turns the timer's dial model by angle. A full turn is 24 hours.
struct RotaryGesture: UIGestureRecognizerRepresentable {
    let dial: TimerDialModel
    let zones: TouchZones

    /// Radians per hour on the dial.
    private static let radiansPerHour = TimerGeometry.degreesPerHour * .pi / 180

    func makeUIGestureRecognizer(context: Context) -> RotaryRecognizer {
        let recognizer = RotaryRecognizer()
        let dial = dial
        recognizer.onTouchDown = { dial.touchDown() }
        recognizer.onTap = { side in dial.nudge(side) }
        recognizer.onTouchEndedWithoutTurn = { dial.touchUp() }
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: RotaryRecognizer, context: Context) {
        recognizer.zones = zones
    }

    func handleUIGestureRecognizerAction(_ recognizer: RotaryRecognizer, context: Context) {
        // The dial's physics take finger travel; express the turn as the travel a
        // horizontal swipe would need for the same hours (clockwise = more time).
        let points = TimerDialModel.pointsPerHour / Self.radiansPerHour
        switch recognizer.state {
        case .began:
            dial.grab()
        case .changed:
            dial.drag(translation: -Double(recognizer.angle) * points, velocity: -Double(recognizer.angularVelocity) * points)
        case .ended:
            dial.release(velocity: -Double(recognizer.angularVelocity) * points)
        case .cancelled, .failed:
            dial.cancel()
        default:
            break
        }
    }
}
