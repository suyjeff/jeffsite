import Foundation

/// The mechanics of the scale's dial, independent of any view.
///
/// Units are dial units (lb or kg) and seconds. The finger's travel converts to
/// dial units through `pointsPerUnit` (`DialModel` gears it to
/// `DialGeometry.fingerPointsPerUnit`, so tenths stay reachable).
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
        /// Finger travel per dial unit; `DialModel` replaces this default.
        var pointsPerUnit: Double = 60
        /// Detent spacing.
        var resolution: Double = WeightUnit.resolution
        /// Per-millisecond velocity retention while coasting (UIScrollView `.normal` is 0.998).
        /// A dial has more friction than a scroll view; 0.9965 stops a hard flick after ~25 lb.
        var decelerationRate: Double = 0.9965
        /// A release slower than this (units/s; about 270 pt/s of finger at 60 pt per unit) is a placement,
        /// not a throw: no coasting, the dial seats where it visibly is.
        var flickSpeed: Double = 4.5
        /// Below this speed (units/s) coasting hands over to the detent spring.
        var settleSpeed: Double = 0.8
        /// Detent spring, in Apple's response/damping terms.
        var springResponse: Double = 0.20
        var springDamping: Double = 0.85
        /// Spring used when a flick runs past an end of the dial.
        var boundaryResponse: Double = 0.32
        var boundaryDamping: Double = 1.0
        /// A flick that hits an end keeps at most this much speed (units/s) into
        /// the boundary spring, so the dial only peeks past the end (≈ 0.4 units),
        /// the way a scroll view bounces instead of flying off.
        var boundaryEntrySpeed: Double = 9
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
        configuration.bounds.clamp(snap(position))
    }

    // MARK: Gesture

    /// The finger lands (or the hold arms). Catches the dial mid-flight.
    mutating func beginTracking() {
        // If the dial is caught while it's bouncing past an end, anchor on the
        // un-banded position so the next `track` reproduces where it is now.
        phase = .tracking(anchor: unbanded(position))
        velocity = 0
    }

    /// `translation` is the finger's horizontal travel in points since `beginTracking`.
    /// Dragging right turns lower numbers under the index, like pulling a tape.
    mutating func track(translation: Double, velocityPoints: Double) {
        guard case let .tracking(anchor) = phase else { return }
        let raw = anchor - translation / configuration.pointsPerUnit
        position = rubberBanded(raw)
        // Past an end the dial moves slower than the finger; its velocity is the
        // finger's scaled by the rubber band's slope, so release doesn't lurch.
        velocity = -velocityPoints / configuration.pointsPerUnit * rubberBandSlope(at: raw)
    }

    /// The finger lifts. `velocityPoints` is the finger's horizontal speed in pt/s.
    mutating func release(velocityPoints: Double) {
        guard case .tracking = phase else { return }
        velocity = -velocityPoints / configuration.pointsPerUnit
        if configuration.bounds.contains(position) == false {
            if isHeadingInward, abs(velocity) >= configuration.flickSpeed {
                // Thrown back into range from past an end: a real flick, so it coasts.
                phase = .coasting
            } else {
                capOutwardVelocity()
                settle(to: configuration.bounds.clamp(position), boundary: true)
            }
        } else if abs(velocity) >= configuration.flickSpeed {
            phase = .coasting
        } else {
            settle(to: detent(after: position, velocity: velocity), boundary: false)
        }
    }

    /// Cancels any motion and seats the dial on `value` without animation.
    mutating func jump(to value: Double) {
        position = configuration.bounds.clamp(snap(value))
        velocity = 0
        phase = .idle
    }

    /// Moves to `value` with the detent spring (used by VoiceOver adjustments).
    mutating func animate(to value: Double) {
        settle(to: configuration.bounds.clamp(snap(value)), boundary: false)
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
            if !configuration.bounds.contains(position),
               !isHeadingInward || abs(velocity) <= configuration.settleSpeed {
                // Ran into an end (or an inward throw died before getting back):
                // cap the speed carried past it, then let the boundary spring absorb the rest.
                capOutwardVelocity()
                settle(to: configuration.bounds.clamp(position), boundary: true)
            } else if configuration.bounds.contains(position), abs(velocity) <= configuration.settleSpeed {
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

    /// Where the dial will come to rest if nothing touches it: the current reading
    /// when idle, otherwise the end of the running simulation. Used when the user
    /// confirms mid-spin, so the logged weight is the one the dial is about to show.
    var restingValue: Double {
        guard isMoving else { return value }
        var copy = self
        if case .tracking = copy.phase { copy.release(velocityPoints: -velocity * configuration.pointsPerUnit) }
        var elapsed = 0.0
        while copy.isMoving, elapsed < 10 {
            copy.step(1.0 / 120.0)
            elapsed += 1.0 / 120.0
        }
        return copy.value
    }

    // MARK: Helpers

    /// Outside the bounds and moving back toward them.
    private var isHeadingInward: Bool {
        (position < configuration.bounds.lowerBound && velocity > 0)
            || (position > configuration.bounds.upperBound && velocity < 0)
    }

    /// Caps only speed heading further out; an inward throw keeps its speed.
    private mutating func capOutwardVelocity() {
        let cap = configuration.boundaryEntrySpeed
        if position < configuration.bounds.lowerBound, velocity < -cap { velocity = -cap }
        if position > configuration.bounds.upperBound, velocity > cap { velocity = cap }
        if configuration.bounds.contains(position) { velocity = min(max(velocity, -cap), cap) }
    }

    private mutating func settle(to target: Double, boundary: Bool) {
        phase = .settling(
            target: target,
            response: boundary ? configuration.boundaryResponse : configuration.springResponse,
            damping: boundary ? configuration.boundaryDamping : configuration.springDamping
        )
    }

    /// The detent a slow-moving dial seats in: the one nearest where the detent
    /// spring would carry it on its own (about `v / ω`). With too little energy to
    /// clear the next bump, a detent drops *back* into its notch, so this may be
    /// behind the motion; what you see when you lift is what you get.
    func detent(after position: Double, velocity: Double) -> Double {
        let omega = 2 * Double.pi / configuration.springResponse
        return configuration.bounds.clamp(snap(position + velocity / omega))
    }

    /// Rounds to the detent spacing. Multiplying by the whole number of detents per
    /// unit (10 for tenths, 4 for quarter hours) returns the double nearest the
    /// decimal, where dividing by 0.1 would not (160.29999…).
    func snap(_ value: Double) -> Double {
        let perUnit = (1 / configuration.resolution).rounded()
        return (value * perUnit).rounded() / perUnit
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

    /// d(shown)/d(raw): 1 inside the bounds, falling toward 0 the further past an end.
    private func rubberBandSlope(at raw: Double) -> Double {
        let bounds = configuration.bounds
        let over: Double
        if raw < bounds.lowerBound { over = bounds.lowerBound - raw }
        else if raw > bounds.upperBound { over = raw - bounds.upperBound }
        else { return 1 }
        let c = configuration.rubberBandConstant
        let d = configuration.rubberBandDimension
        return c * d * d / ((d + c * over) * (d + c * over))
    }

    /// Inverse of `rubberBanded`.
    private func unbanded(_ shown: Double) -> Double {
        let bounds = configuration.bounds
        let c = configuration.rubberBandConstant
        let d = configuration.rubberBandDimension
        func inverse(_ y: Double) -> Double {
            // y = o·d·c / (d + c·o)  ⇒  o = y·d / (c·(d − y)); y never reaches d.
            let clamped = min(y, d * 0.999)
            return clamped * d / (c * (d - clamped))
        }
        if shown < bounds.lowerBound { return bounds.lowerBound - inverse(bounds.lowerBound - shown) }
        if shown > bounds.upperBound { return bounds.upperBound + inverse(shown - bounds.upperBound) }
        return shown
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
