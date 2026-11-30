import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Recognizes the scale's weight gesture (Figma 10:1104):
///
/// - **Anywhere on the sheet**: a slight long press (`holdDuration`) arms it, then
///   it tracks horizontally only. Moving before it arms fails it at once, so a
///   vertical drag still scrolls or pulls the sheet down with no delay you can feel.
/// - **On the dial itself**: a horizontal swipe engages immediately, because the
///   finger is already on the thing it is turning.
///
/// While it is possible or active, other pan gestures (the sheet's pull-down)
/// wait for it to fail, so scrubbing never drags the sheet.
final class ScrubRecognizer: UIGestureRecognizer {
    /// "A slight long press to initiate."
    var holdDuration: TimeInterval = 0.16
    /// Movement allowed while waiting for the hold, in points.
    var holdSlop: CGFloat = 9
    /// Movement before a direct swipe on the dial commits to an axis.
    var directSlop: CGFloat = 5
    /// Where a swipe engages immediately (the dial, and the hint and reading below
    /// it), measured by UIKit at touch time. Set by `ScrubGesture`.
    weak var zones: TouchZones?
    /// A touch landed on the dial (before any swipe). Lets a spinning dial be caught;
    /// returns whether it did.
    var onDialTouchDown: () -> Bool = { false }
    /// A tap on a resting dial, left (-1) or right (+1) of the index: nudges a tenth.
    /// The drag-free way to set the weight (WCAG 2.5.7).
    var onDialTap: (Int) -> Void = { _ in }
    /// The touch ended without ever becoming a swipe.
    var onTouchEndedWithoutSwipe: () -> Void = {}
    /// Leave touches on the dial to another recognizer (the timer turns by angle).
    var excludesDial = false

    /// Horizontal travel since the gesture began, in points.
    private(set) var translation: CGFloat = 0
    /// Horizontal finger speed, in points per second.
    private(set) var velocity: CGFloat = 0

    private weak var trackedTouch: UITouch?
    private var origin: CGPoint = .zero
    private var isDirect = false
    private var caughtSpin = false
    private var touchBeganAt: TimeInterval = 0
    /// Longer than this, a lift without a swipe was a rest, not a tap.
    var tapDuration: TimeInterval = 0.3
    private var holdTimer: Timer?
    private var samples: [(time: TimeInterval, x: CGFloat)] = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard trackedTouch == nil, let touch = touches.first else {
            // A second finger: ignore it, keep tracking the first.
            for touch in touches where touch !== trackedTouch { ignore(touch, for: event) }
            return
        }
        trackedTouch = touch
        touchBeganAt = touch.timestamp
        for other in touches where other !== touch { ignore(other, for: event) }
        origin = touch.location(in: view)
        samples = [(touch.timestamp, origin.x)]
        let point = touch.location(in: nil)
        if excludesDial, zones?.isOnDial(point) ?? false {
            state = .failed
            return
        }
        isDirect = zones?.isDirect(point) ?? false
        if zones?.isOnDial(point) ?? false {
            caughtSpin = onDialTouchDown()
        }
        if !isDirect {
            let timer = Timer(timeInterval: holdDuration, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.armHold() }
            }
            // Common modes: the hold still arms while something else is tracking or scrolling.
            RunLoop.main.add(timer, forMode: .common)
            holdTimer = timer
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        let point = touch.location(in: view)
        let dx = point.x - origin.x
        let dy = point.y - origin.y

        switch state {
        case .possible:
            if isDirect {
                guard hypot(dx, dy) > directSlop else { return }
                if abs(dx) > abs(dy) * 1.15 {
                    // Commit to horizontal. Start counting from here so the dial
                    // doesn't jump by the slop it took to decide.
                    origin = point
                    samples = [(touch.timestamp, point.x)]
                    translation = 0
                    velocity = 0
                    state = .began
                } else {
                    fail()
                }
            } else if hypot(dx, dy) > holdSlop {
                // Moved before the hold armed: this is a scroll or a sheet drag.
                fail()
            }
        case .began, .changed:
            record(touch, at: point)
            translation = point.x - origin.x
            state = .changed
        default:
            break
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        switch state {
        case .began, .changed:
            // Measure how long the finger rested *before* adding the lift sample:
            // a finger that stopped, then lifted, has no speed to hand over.
            let rested = touch.timestamp - (samples.last?.time ?? touch.timestamp)
            record(touch, at: touch.location(in: view))
            velocity = rested > 0.05 ? 0 : releaseVelocity()
            state = .ended
        case .possible:
            // Lifted without swiping. On a resting dial that's a tap: nudge toward
            // the side that was tapped, like flicking a dial's edge with a fingertip.
            if !caughtSpin, touch.timestamp - touchBeganAt <= tapDuration,
               let side = zones?.dialSide(of: touch.location(in: nil)) {
                onDialTap(side)
            }
            fail()
        default:
            fail()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        if state == .possible { fail() } else { state = .cancelled }
    }

    override func reset() {
        super.reset()
        holdTimer?.invalidate()
        holdTimer = nil
        trackedTouch = nil
        isDirect = false
        caughtSpin = false
        translation = 0
        velocity = 0
        samples.removeAll(keepingCapacity: true)
    }

    override func shouldBeRequiredToFail(by otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Pans (the sheet's pull-down, any scroll view) wait for us to fail.
        otherGestureRecognizer is UIPanGestureRecognizer
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    // MARK: Private

    private func fail() {
        onTouchEndedWithoutSwipe()
        state = .failed
    }

    private func armHold() {
        holdTimer = nil
        guard state == .possible, let touch = trackedTouch else { return }
        let point = touch.location(in: view)
        origin = point
        samples = [(touch.timestamp, point.x)]
        translation = 0
        velocity = 0
        state = .began
    }

    private func record(_ touch: UITouch, at point: CGPoint) {
        samples.append((touch.timestamp, point.x))
        // Keep ~100 ms of history: enough to measure a flick, short enough
        // that a pause before lifting reads as "stopped".
        let cutoff = touch.timestamp - 0.1
        if let firstKept = samples.firstIndex(where: { $0.time >= cutoff }), firstKept > 0 {
            samples.removeFirst(min(firstKept, samples.count - 2))
        }
        velocity = releaseVelocity()
    }

    /// Least-squares slope of x over the last 80 ms: steadier than a two-point
    /// difference, which swings with a single noisy touch sample.
    private func releaseVelocity() -> CGFloat {
        guard let newest = samples.last else { return 0 }
        let window = samples.filter { newest.time - $0.time <= 0.08 }
        guard window.count >= 3 else { return 0 }
        let n = Double(window.count)
        let meanT = window.reduce(0) { $0 + $1.time } / n
        let meanX = window.reduce(0) { $0 + Double($1.x) } / n
        var numerator = 0.0
        var denominator = 0.0
        for sample in window {
            let dt = sample.time - meanT
            numerator += dt * (Double(sample.x) - meanX)
            denominator += dt * dt
        }
        guard denominator > 1e-9 else { return 0 }
        return CGFloat(numerator / denominator)
    }
}

/// Anything the scrub gesture can turn: the scale's dial and the fasting timer.
@MainActor
protocol TurnableDial: AnyObject {
    /// A finger touched the dial itself; returns whether it caught a spin.
    func touchDown() -> Bool
    func touchUp()
    func grab()
    func drag(translation: Double, velocity: Double)
    func release(velocity: Double)
    func cancel()
    /// One detent toward the tapped side (-1 left, +1 right).
    func nudge(_ side: Int)
}

/// SwiftUI bridge for `ScrubRecognizer`, driving a dial.
struct ScrubGesture<Dial: TurnableDial>: UIGestureRecognizerRepresentable {
    let dial: Dial
    let zones: TouchZones
    var excludesDial = false

    func makeUIGestureRecognizer(context: Context) -> ScrubRecognizer {
        let recognizer = ScrubRecognizer()
        recognizer.excludesDial = excludesDial
        let dial = dial
        recognizer.onDialTouchDown = { dial.touchDown() }
        recognizer.onDialTap = { side in dial.nudge(side) }
        recognizer.onTouchEndedWithoutSwipe = { dial.touchUp() }
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: ScrubRecognizer, context: Context) {
        recognizer.zones = zones
    }

    func handleUIGestureRecognizerAction(_ recognizer: ScrubRecognizer, context: Context) {
        switch recognizer.state {
        case .began:
            dial.grab()
        case .changed:
            dial.drag(translation: recognizer.translation, velocity: recognizer.velocity)
        case .ended:
            dial.release(velocity: recognizer.velocity)
        case .cancelled, .failed:
            dial.cancel()
        default:
            break
        }
    }
}

/// The views that make up the scale's touch zones, measured in window coordinates
/// by UIKit at the moment of the touch, the same space `UITouch.location(in: nil)`
/// reports. (SwiftUI's `.global` inside a sheet isn't guaranteed to be that space.)
@MainActor
final class TouchZones {
    weak var dial: UIView?
    weak var hint: UIView?
    weak var readout: UIView?

    func isOnDial(_ point: CGPoint) -> Bool {
        windowFrame(of: dial)?.contains(point) ?? false
    }

    /// The dial's frame in window coordinates, if it's on screen.
    var dialFrame: CGRect? { windowFrame(of: dial) }

    /// -1 left of the index line, +1 right of it, nil off the dial.
    func dialSide(of point: CGPoint) -> Int? {
        guard let frame = windowFrame(of: dial), frame.contains(point) else { return nil }
        return point.x < frame.midX ? -1 : 1
    }

    func isDirect(_ point: CGPoint) -> Bool {
        [dial, hint, readout].contains { windowFrame(of: $0)?.contains(point) ?? false }
    }

    private func windowFrame(of view: UIView?) -> CGRect? {
        guard let view, view.window != nil else { return nil }
        return view.convert(view.bounds, to: nil)
    }
}

/// An invisible UIKit view placed behind a SwiftUI view so `TouchZones` can measure it.
struct ZoneProbe: UIViewRepresentable {
    let register: (UIView) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        register(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
