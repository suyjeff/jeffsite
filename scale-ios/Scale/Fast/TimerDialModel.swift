import Foundation
import Observation

/// The fasting timer's dial: the scale's physics and clicks, in hours.
///
/// 0–24 hours in quarter-hour detents. Every quarter clicks; each hour lands a
/// little heavier and each printed numeral (every two hours) heaviest, like the
/// scale's printed ticks. Driven by the same `ScrubGesture` as the scale.
@MainActor
@Observable
final class TimerDialModel: TurnableDial {
    /// Continuous, in hours under the index. The dial draws from this.
    private(set) var position: Double
    /// The detent under the index, to a quarter hour. The readout shows this.
    private(set) var reading: Double
    private(set) var isHeld = false
    private(set) var completedScrubs = 0

    static let range: ClosedRange<Double> = 0...24
    static let resolution = 0.25
    /// Finger travel per hour: 8 pt a quarter, the scale's feel at the timer's grain.
    static let pointsPerHour: Double = 32

    @ObservationIgnored private var physics: DialPhysics
    @ObservationIgnored private var detents: DetentCounter
    @ObservationIgnored private var ticks: TickCrossings
    @ObservationIgnored private var ticksSinceGrab = 0
    @ObservationIgnored private var isCaught = false
    @ObservationIgnored private var wasOutOfBounds = false
    /// The exact time it opened at (a running fast's time left), kept until the dial
    /// moves, so confirming untouched doesn't round the fast's end to a quarter hour.
    @ObservationIgnored private var exactHours: Double?
    /// A reading set ahead of the dial (VoiceOver, taps), held until it arrives.
    @ObservationIgnored private var pinnedReading: Double?
    @ObservationIgnored private let driver = FrameDriver()
    @ObservationIgnored private let feedback: Feedback

    init(hours: Double, feedback: Feedback = .shared) {
        var configuration = DialPhysics.Configuration(bounds: Self.range)
        configuration.resolution = Self.resolution
        configuration.pointsPerUnit = Self.pointsPerHour
        configuration.flickSpeed = 270 / Self.pointsPerHour
        configuration.rubberBandDimension = 1.5
        let physics = DialPhysics(position: Self.range.clamp(hours), configuration: configuration)
        self.physics = physics
        self.position = physics.position
        self.reading = physics.value
        self.detents = DetentCounter(position: physics.position, perUnit: 4)
        self.ticks = TickCrossings(position: physics.position, perUnit: 4) { quarter in
            if quarter.isMultiple(of: 8) { return .major }   // a printed numeral
            if quarter.isMultiple(of: 4) { return .mid }     // an hour
            return .minor
        }
        self.feedback = feedback
        self.exactHours = Self.range.contains(hours) ? hours : nil
        driver.onFrame = { [weak self] dt in
            self?.advance(dt) ?? false
        }
    }

    var isMoving: Bool { physics.isMoving }

    /// What to set the timer to: where the dial is, or, mid-spin, where it will stop.
    var hours: Double {
        if physics.isMoving || isHeld { return physics.restingValue }
        return exactHours ?? reading
    }

    // MARK: TurnableDial

    func touchDown() -> Bool {
        guard !isHeld, physics.isMoving else { return false }
        isCaught = true
        physics.beginTracking()
        driver.pause()
        publish()
        feedback.engage()
        return true
    }

    func touchUp() {
        guard isCaught, !isHeld else { return }
        isCaught = false
        physics.release(velocityPoints: 0)
        startDriverIfNeeded()
    }

    func grab() {
        let alreadyCaught = isCaught
        isCaught = false
        isHeld = true
        ticksSinceGrab = 0
        pinnedReading = nil
        physics.beginTracking()
        driver.run(rate: 120)
        publish()
        if !alreadyCaught { feedback.engage() }
    }

    func drag(translation: Double, velocity: Double) {
        guard isHeld else { return }
        physics.track(translation: translation, velocityPoints: velocity)
        publish()
    }

    func release(velocity: Double) {
        guard isHeld else { return }
        isHeld = false
        physics.release(velocityPoints: velocity)
        if ticksSinceGrab > 0 { completedScrubs += 1 }
        startDriverIfNeeded()
    }

    func cancel() {
        guard isHeld else { return }
        isHeld = false
        physics.release(velocityPoints: 0)
        startDriverIfNeeded()
    }

    func nudge(_ side: Int) { adjust(byQuarters: side) }

    /// VoiceOver steps and taps: the reading changes at once, the dial follows.
    func adjust(byQuarters steps: Int) {
        let target = physics.snap(Self.range.clamp(reading + Double(steps) * Self.resolution))
        guard target != reading else { return }
        reading = target
        exactHours = nil
        pinnedReading = target
        physics.animate(to: target)
        startDriverIfNeeded()
    }

    // MARK: Simulation

    private func startDriverIfNeeded() {
        if physics.isMoving { driver.run(rate: 120) }
        publish()
    }

    private func advance(_ dt: Double) -> Bool {
        if isHeld { return true }
        let moving = physics.step(dt)
        publish()
        return moving
    }

    private func publish() {
        position = physics.position
        let crossing = ticks.update(position: Self.range.clamp(position))
        if crossing.count > 0 { ticksSinceGrab += crossing.count }
        if let heaviest = crossing.heaviest {
            // Speed in detents per second, the unit `TickVoice` attenuates by.
            feedback.tick(heaviest, ticksPerSecond: abs(physics.velocity) * 4)
        }
        detents.follow(position: position)
        if pinnedReading != nil, physics.isMoving {
            // Leave the announced reading alone until the dial gets there.
        } else {
            pinnedReading = nil
            let snapped = physics.snap(Self.range.clamp(Double(detents.index) * Self.resolution))
            if snapped != reading {
                reading = snapped
                exactHours = nil  // the dial moved: what's shown is what's set
            }
        }
        let outOfBounds = !Self.range.contains(position)
        if outOfBounds, !wasOutOfBounds { feedback.boundary() }
        wasOutOfBounds = outOfBounds
    }
}
