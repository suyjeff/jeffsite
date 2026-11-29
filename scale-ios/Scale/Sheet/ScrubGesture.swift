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
    /// Decides whether a touch starts on the dial. Set by `ScrubGesture`.
    var startsOnDial: () -> Bool = { false }

    /// Horizontal travel since the gesture began, in points.
    private(set) var translation: CGFloat = 0
    /// Horizontal finger speed, in points per second.
    private(set) var velocity: CGFloat = 0

    private weak var trackedTouch: UITouch?
    private var origin: CGPoint = .zero
    private var isDirect = false
    private var holdTimer: Timer?
    private var samples: [(time: TimeInterval, x: CGFloat)] = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard trackedTouch == nil, let touch = touches.first else {
            // A second finger: ignore it, keep tracking the first.
            for touch in touches where touch !== trackedTouch { ignore(touch, for: event) }
            return
        }
        trackedTouch = touch
        for other in touches where other !== touch { ignore(other, for: event) }
        origin = touch.location(in: view)
        samples = [(touch.timestamp, origin.x)]
        isDirect = startsOnDial()
        if !isDirect {
            holdTimer = Timer.scheduledTimer(withTimeInterval: holdDuration, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated { self?.armHold() }
            }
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
                    state = .failed
                }
            } else if hypot(dx, dy) > holdSlop {
                // Moved before the hold armed: this is a scroll or a sheet drag.
                state = .failed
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
            record(touch, at: touch.location(in: view))
            velocity = releaseVelocity(at: touch.timestamp)
            state = .ended
        default:
            state = .failed
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        state = (state == .possible) ? .failed : .cancelled
    }

    override func reset() {
        super.reset()
        holdTimer?.invalidate()
        holdTimer = nil
        trackedTouch = nil
        isDirect = false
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
        velocity = releaseVelocity(at: touch.timestamp)
    }

    private func releaseVelocity(at time: TimeInterval) -> CGFloat {
        guard let first = samples.first, let last = samples.last else { return 0 }
        // A finger that stopped before lifting has no speed, whatever the history says.
        if time - last.time > 0.06 { return 0 }
        let span = last.time - first.time
        guard span > 0.004 else { return 0 }
        return (last.x - first.x) / CGFloat(span)
    }
}

/// SwiftUI bridge for `ScrubRecognizer`, driving a `DialModel`.
struct ScrubGesture: UIGestureRecognizerRepresentable {
    let dial: DialModel
    /// The dial's frame in the coordinate space of the view this gesture is attached to.
    let dialFrame: CGRect

    func makeUIGestureRecognizer(context: Context) -> ScrubRecognizer {
        ScrubRecognizer()
    }

    func updateUIGestureRecognizer(_ recognizer: ScrubRecognizer, context: Context) {
        let converter = context.converter
        let frame = dialFrame
        recognizer.startsOnDial = {
            frame.contains(converter.localLocation)
        }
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
