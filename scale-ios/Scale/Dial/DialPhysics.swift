import Foundation

/// The mechanics of the scale's dial, independent of any view.
///
/// Units are dial units (lb or kg) and seconds. The finger's travel converts to
/// dial units through `pointsPerUnit`, measured along the dial's rim at the index
/// line, so a tick under the finger stays under the finger.
///
/// Phases follow the "Designing Fluid Interfaces" model:
/// - **tracking**: position follows the finger 1:1, rubber-banding past the ends.
/// - **coasting**: after a flick, velocity decays exponentially (UIScrollView's
///   deceleration curve), so a flick throws the dial.
/// - **settling**: once slow, a lightly under-damped spring seats the dial in the
///   nearest detent in the direction of travel, inheriting the current velocity.
///   The small overshoot is the feel of a ball dropping into a notch.
nonisolated struct DialPhysics: Sendable {
    struct Configuration: Sendable, Equatable {
        /// Rim travel per dial unit at the index line. 6 pt per tenth.
        var pointsPerUnit: Double = 60
        /// Detent spacing.
        var resolution: Double = WeightUnit.resolution
        /// Per-millisecond velocity retention while coasting (UIScrollView `.normal` is 0.998).
        /// A dial has more friction than a scroll view; 0.9965 stops a hard flick after ~25 lb.
        var decelerationRate: Double = 0.9965
        /// Below this speed (units/s) coasting hands over to the detent spring.
        var settleSpeed: Double = 1.2
        /// Detent spring, in Apple's response/damping terms.
        var springResponse: Double = 0.26
        var springDamping: Double = 0.78
        /// Spring used when a flick runs past an end of the dial.
        var boundaryResponse: Double = 0.32
        var boundaryDamping: Double = 1.0
        /// A flick that hits an end keeps at most this much speed (units/s) into
        /// the boundary spring, so the dial only peeks past the end (≈ 0.4 units),
        /// the way a scroll view bounces instead of flying off.
        var boundaryEntrySpeed: Double = 9
        /// Below this speed (units/s) a release seats in the nearest detent even if
        /// it is fractionally behind; above it, the dial never seats backward.
        var directionalSpeed: Double = 0.3
        /// Rubber-band stiffness and reach (units), Apple's 0.55 constant.
        var rubberBandConstant: Double = 0.55
        var rubberBandDimension: Double = 4
        var bounds: ClosedRange<Double>
    }

    enum Phase: Sendable, Equatable {
        case idle
        case tracking(anchor: Double)
        case coasting
        case settling(target: Double, response: Double, damping: Double)
    }

    var configuration: Configuration
    private(set) var position: Double
    /// Units per second. Positive means the value is increasing.
    private(set) var velocity: Double = 0
    private(set) var phase: Phase = .idle

    init(position: Double, configuration: Configuration) {
        self.configuration = configuration
        self.position = configuration.bounds.clamp(position)
    }

    var isMoving: Bool { phase != .idle }

    /// The detent nearest the current position: the reading.
    var value: Double {
        configuration.bounds.clamp(WeightUnit.snap(position))
    }

    // MARK: Gesture

    /// The finger lands (or the hold arms). Catches the dial mid-flight.
    mutating func beginTracking() {
        phase = .tracking(anchor: position)
        velocity = 0
    }

    /// `translation` is the finger's horizontal travel in points since `beginTracking`.
    /// Dragging right turns lower numbers under the index, like pulling a tape.
    mutating func track(translation: Double, velocityPoints: Double) {
        guard case let .tracking(anchor) = phase else { return }
        let raw = anchor - translation / configuration.pointsPerUnit
        position = rubberBanded(raw)
        velocity = -velocityPoints / configuration.pointsPerUnit
    }

    /// The finger lifts. `velocityPoints` is the finger's horizontal speed in pt/s.
    mutating func release(velocityPoints: Double) {
        guard case .tracking = phase else { return }
        velocity = -velocityPoints / configuration.pointsPerUnit
        if configuration.bounds.contains(position) == false {
            let cap = configuration.boundaryEntrySpeed
            velocity = min(max(velocity, -cap), cap)
            settle(to: configuration.bounds.clamp(position), boundary: true)
        } else if abs(velocity) > configuration.settleSpeed {
            phase = .coasting
        } else {
            settle(to: detent(after: position, velocity: velocity), boundary: false)
        }
    }

    /// Cancels any motion and seats the dial on `value` without animation.
    mutating func jump(to value: Double) {
        position = configuration.bounds.clamp(WeightUnit.snap(value))
        velocity = 0
        phase = .idle
    }

    /// Moves to `value` with the detent spring (used by VoiceOver adjustments).
    mutating func animate(to value: Double) {
        settle(to: configuration.bounds.clamp(WeightUnit.snap(value)), boundary: false)
    }

    // MARK: Simulation

    /// Advances the simulation. Returns `true` while there is still motion.
    @discardableResult
    mutating func step(_ dt: Double) -> Bool {
        let dt = min(max(dt, 0), 1.0 / 30.0)  // never integrate across a hitch
        switch phase {
        case .idle, .tracking:
            return false

        case .coasting:
            velocity *= pow(configuration.decelerationRate, dt * 1000)
            position += velocity * dt
            if !configuration.bounds.contains(position) {
                // Hit an end: cap the speed carried past it, then let the boundary
                // spring absorb the rest.
                let cap = configuration.boundaryEntrySpeed
                velocity = min(max(velocity, -cap), cap)
                settle(to: configuration.bounds.clamp(position), boundary: true)
            } else if abs(velocity) <= configuration.settleSpeed {
                settle(to: detent(after: position, velocity: velocity), boundary: false)
            }
            return true

        case let .settling(target, response, damping):
            // Semi-implicit Euler in fixed sub-steps: stable for any frame rate.
            let omega = 2 * Double.pi / response
            let stiffness = omega * omega
            let friction = 2 * damping * omega
            var remaining = dt
            let substep = 1.0 / 480.0
            while remaining > 0 {
                let h = min(substep, remaining)
                let acceleration = -stiffness * (position - target) - friction * velocity
                velocity += acceleration * h
                position += velocity * h
                remaining -= h
            }
            if abs(position - target) < 0.0004, abs(velocity) < 0.02 {
                position = target
                velocity = 0
                phase = .idle
                return false
            }
            return true
        }
    }

    // MARK: Helpers

    private mutating func settle(to target: Double, boundary: Bool) {
        phase = .settling(
            target: target,
            response: boundary ? configuration.boundaryResponse : configuration.springResponse,
            damping: boundary ? configuration.boundaryDamping : configuration.springDamping
        )
    }

    /// The detent a slow-moving dial should seat in: where the detent spring would
    /// carry it on its own (about `v / ω`), rounded, and never behind the motion.
    /// Handing coasting over to a target farther away would make the spring
    /// visibly speed the dial up, which reads as a shove instead of a seat.
    func detent(after position: Double, velocity: Double) -> Double {
        let omega = 2 * Double.pi / configuration.springResponse
        let projected = position + velocity / omega
        var target = WeightUnit.snap(projected)
        let r = configuration.resolution
        let directional = abs(velocity) > configuration.directionalSpeed
        if velocity > 0, directional, target <= position { target = WeightUnit.snap(target + r) }
        if velocity < 0, directional, target >= position { target = WeightUnit.snap(target - r) }
        return configuration.bounds.clamp(target)
    }

    private func rubberBanded(_ raw: Double) -> Double {
        let bounds = configuration.bounds
        if raw < bounds.lowerBound {
            return bounds.lowerBound - rubberBand(bounds.lowerBound - raw)
        }
        if raw > bounds.upperBound {
            return bounds.upperBound + rubberBand(raw - bounds.upperBound)
        }
        return raw
    }

    /// Apple's rubber band: the further past the end, the less the dial follows.
    private func rubberBand(_ overshoot: Double) -> Double {
        let c = configuration.rubberBandConstant
        let d = configuration.rubberBandDimension
        return (overshoot * d * c) / (d + c * overshoot)
    }
}

nonisolated extension ClosedRange where Bound == Double {
    func clamp(_ value: Double) -> Double {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
