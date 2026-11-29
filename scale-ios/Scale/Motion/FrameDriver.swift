import QuartzCore
import UIKit

/// A display-synced clock. Runs only while something is moving, at up to 120 Hz
/// on ProMotion (Info.plist sets `CADisableMinimumFrameDurationOnPhone`).
@MainActor
final class FrameDriver {
    /// Called once per frame with the elapsed time in seconds.
    /// Return `false` to let the driver pause itself.
    var onFrame: ((Double) -> Bool)?

    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private let target = Target()

    init() {
        target.owner = self
    }

    isolated deinit {
        link?.invalidate()
    }

    var isRunning: Bool { link != nil }

    /// Starts (or keeps) the clock running. Safe to call every time motion begins.
    /// `rate` is a hint: interaction wants 120, ambient sensing is fine at 60.
    func run(rate: Float = 120) {
        if let link {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(rate, 60), maximum: 120, preferred: rate)
            return
        }
        let link = CADisplayLink(target: target, selector: #selector(Target.step(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: min(rate, 60), maximum: 120, preferred: rate)
        link.add(to: .main, forMode: .common)
        self.link = link
        lastTimestamp = nil
    }

    func pause() {
        link?.invalidate()
        link = nil
        lastTimestamp = nil
    }

    fileprivate func step(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        let dt = lastTimestamp.map { now - $0 } ?? (link.targetTimestamp - link.timestamp)
        lastTimestamp = now
        if onFrame?(dt) != true {
            pause()
        }
    }

    /// CADisplayLink retains its target; a separate object keeps that from
    /// retaining the driver (and whatever owns the driver).
    private final class Target: NSObject {
        weak var owner: FrameDriver?

        @MainActor @objc func step(_ link: CADisplayLink) {
            guard let owner else {
                // The driver is gone; never leave an orphaned link on the run loop.
                link.invalidate()
                return
            }
            owner.step(link)
        }
    }
}
