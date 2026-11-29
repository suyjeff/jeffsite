import CoreMotion
import Observation
import UIKit

/// How far the device leans left or right, smoothed, for the "VERY VERY slight"
/// rotation of a scale under its fixed window (Figma 10:1146).
///
/// Reads gravity rather than attitude: gravity has no yaw drift and no reference
/// frame to calibrate, and its x component is exactly "lean left / lean right".
/// Pull-based (no handler closures): the value is read on our own clock.
@MainActor
@Observable
final class TiltSensor {
    /// -1 (leaning fully left) … 1 (fully right), heavily smoothed. 0 under Reduce Motion.
    private(set) var lean: Double = 0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private let driver = FrameDriver()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var lastPublished: Double = 0

    static let shared = TiltSensor()

    private init() {
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        driver.onFrame = { [weak self] dt in
            self?.sample(dt) ?? false
        }
    }

    /// Reference-counted so the home gauge and the scale sheet can both use it.
    func begin() {
        users += 1
        guard users == 1, manager.isDeviceMotionAvailable else { return }
        manager.startDeviceMotionUpdates()
        driver.run(rate: 60)
    }

    func end() {
        users = max(users - 1, 0)
        guard users == 0 else { return }
        manager.stopDeviceMotionUpdates()
        driver.pause()
        lean = 0
        lastPublished = 0
        filtered = 0
    }

    @ObservationIgnored private var filtered: Double = 0

    private func sample(_ dt: Double) -> Bool {
        guard users > 0 else { return false }
        let target = UIAccessibility.isReduceMotionEnabled ? 0 : (manager.deviceMotion?.gravity.x ?? 0)
        // One-pole low-pass with a ~0.35 s time constant: hand tremor disappears,
        // a deliberate tilt glides in like something with mass.
        let alpha = 1 - exp(-dt / 0.35)
        filtered += (target - filtered) * alpha
        // Only publish meaningful changes so views redraw at the rate of motion,
        // not the rate of the clock.
        if abs(filtered - lastPublished) > 0.002 {
            lastPublished = filtered
            lean = filtered
        }
        return true
    }
}
