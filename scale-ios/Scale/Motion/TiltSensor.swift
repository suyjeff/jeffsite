import CoreMotion
import Observation
import QuartzCore
import UIKit

/// How far the device leans left or right, smoothed, for the "VERY VERY slight"
/// rotation of a scale under its fixed window (Figma 10:1146).
///
/// Reads gravity rather than attitude: gravity has no yaw drift and no reference
/// frame to calibrate, and its x component is exactly "lean left / lean right".
/// Pull-based (no handler closures): sampled on a plain 30 Hz timer rather than a
/// display link, so an idle screen can still drop ProMotion's refresh rate.
/// Off entirely under Reduce Motion.
@MainActor
@Observable
final class TiltSensor {
    /// -1 (leaning fully left) … 1 (fully right), heavily smoothed. 0 under Reduce Motion.
    private(set) var lean: Double = 0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastSample: CFTimeInterval = 0
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var lastPublished: Double = 0

    static let shared = TiltSensor()

    private init() {
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        // Follow Reduce Motion while in use: switching it off mid-session brings the
        // tilt back without waiting for every view to disappear and reappear.
        NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { TiltSensor.shared.reduceMotionChanged() }
        }
    }

    /// Reference-counted so the home gauge and the scale sheet can both use it.
    func begin() {
        users += 1
        if users == 1 { startSensing() }
    }

    private func reduceMotionChanged() {
        guard users > 0 else { return }
        if UIAccessibility.isReduceMotionEnabled { stopSensing() } else { startSensing() }
    }

    private func startSensing() {
        guard timer == nil, manager.isDeviceMotionAvailable, !UIAccessibility.isReduceMotionEnabled else { return }
        manager.startDeviceMotionUpdates()
        lastSample = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func end() {
        users = max(users - 1, 0)
        if users == 0 { stopSensing() }
    }

    private func stopSensing() {
        manager.stopDeviceMotionUpdates()
        timer?.invalidate()
        timer = nil
        lean = 0
        lastPublished = 0
        filtered = 0
    }

    @ObservationIgnored private var filtered: Double = 0

    private func sample() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastSample, 0.2)
        lastSample = now
        let target = UIAccessibility.isReduceMotionEnabled ? 0 : (manager.deviceMotion?.gravity.x ?? 0)
        // One-pole low-pass with a ~0.35 s time constant: hand tremor disappears,
        // a deliberate tilt glides in like something with mass.
        let alpha = 1 - exp(-dt / 0.35)
        filtered += (target - filtered) * alpha
        // Publish only changes you could see (0.03 of a full lean ≈ 0.1 pt of dial),
        // so a phone held still doesn't redraw the dial for sensor noise.
        if abs(filtered - lastPublished) > 0.03 || (filtered == 0 && lastPublished != 0) {
            lastPublished = filtered
            lean = filtered
        }
    }
}
