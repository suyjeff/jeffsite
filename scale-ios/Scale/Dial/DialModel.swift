import Foundation
import Observation

/// The scale's dial: physics, detents, and the feedback each detent makes.
/// Views read `position` (continuous, for drawing) and `reading` (the detent, for the readout).
@MainActor
@Observable
final class DialModel {
    /// Continuous position in the current unit. The dial draws from this.
    private(set) var position: Double
    /// The detent under the index line, to a tenth. The readout shows this.
    private(set) var reading: Double
    /// True while a finger is on the dial (directly, or after the hold armed).
    private(set) var isHeld = false
    private(set) var unit: WeightUnit
    /// Increments every time a scrub finishes, so views can react (the hint retires).
    private(set) var completedScrubs = 0

    @ObservationIgnored private var physics: DialPhysics
    @ObservationIgnored private var detents: DetentCounter
    @ObservationIgnored private let driver = FrameDriver()
    @ObservationIgnored private var wasOutOfBounds = false
    @ObservationIgnored private let feedback: Feedback

    init(unit: WeightUnit, weight: Double, feedback: Feedback = .shared) {
        let configuration = DialPhysics.Configuration(bounds: unit.dialRange)
        let physics = DialPhysics(position: WeightUnit.snap(weight), configuration: configuration)
        self.unit = unit
        self.physics = physics
        self.position = physics.position
        self.reading = physics.value
        self.detents = DetentCounter(position: physics.position)
        self.feedback = feedback
        driver.onFrame = { [weak self] dt in
            self?.advance(dt) ?? false
        }
    }

    /// The reading in kilograms, for logging.
    var kilograms: Double { unit.toKilograms(reading) }

    /// Points of rim travel per unit; the dial view draws with the same scale
    /// the finger moves with, so a tick stays under the finger.
    var pointsPerUnit: Double { physics.configuration.pointsPerUnit }

    // MARK: Gesture

    func grab() {
        isHeld = true
        physics.beginTracking()
        driver.pause()
        publish()
        feedback.engage()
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
        completedScrubs += 1
        startDriverIfNeeded()
    }

    /// The system cancelled the touch (a call came in, the sheet was pulled).
    func cancel() {
        guard isHeld else { return }
        isHeld = false
        physics.release(velocityPoints: 0)
        startDriverIfNeeded()
    }

    /// Matches finger travel to the drawn dial when the housing is scaled to the screen
    /// (the Figma frame is 370 pt wide; phones range from about 343 to 408 pt of room).
    func setDrawingScale(_ scale: Double) {
        guard scale > 0 else { return }
        physics.configuration.pointsPerUnit = DialGeometry.rimPointsPerUnit * scale
    }

    // MARK: Programmatic

    /// VoiceOver's swipe up/down: one tenth per step, with the same detent feel.
    func adjust(byTenths steps: Int) {
        let target = physics.configuration.bounds.clamp(reading + Double(steps) * WeightUnit.resolution)
        physics.animate(to: target)
        startDriverIfNeeded()
    }

    /// Switches units, keeping the same physical weight under the index line.
    func setUnit(_ newUnit: WeightUnit) {
        guard newUnit != unit else { return }
        let kilograms = unit.toKilograms(reading)
        unit = newUnit
        physics.configuration.bounds = newUnit.dialRange
        physics.jump(to: newUnit.fromKilograms(kilograms))
        detents.reset(to: physics.position)
        wasOutOfBounds = false
        driver.pause()
        isHeld = false
        publish(reportDetents: false)
    }

    // MARK: Simulation

    private func startDriverIfNeeded() {
        if physics.isMoving { driver.run(rate: 120) }
        publish()
    }

    private func advance(_ dt: Double) -> Bool {
        let moving = physics.step(dt)
        publish()
        return moving
    }

    /// Pushes physics state to the observed properties and plays a tick for
    /// every detent crossed since the last frame (the heaviest one, if a fast
    /// spin crossed several in a single frame).
    private func publish(reportDetents: Bool = true) {
        position = physics.position
        let bounds = physics.configuration.bounds
        // Past either end the dial is rubber-banding over blank rim: no detents there.
        let crossed = detents.update(position: position).filter {
            bounds.contains(Double($0) * WeightUnit.resolution)
        }
        if reportDetents, let heaviest = crossed.map(TickWeight.init(tenths:)).max() {
            feedback.tick(heaviest, ticksPerSecond: abs(physics.velocity) / WeightUnit.resolution)
        }
        let snapped = bounds.clamp(Double(detents.index) * WeightUnit.resolution)
        if snapped != reading { reading = WeightUnit.snap(snapped) }

        let outOfBounds = !bounds.contains(position)
        if outOfBounds, !wasOutOfBounds { feedback.boundary() }
        wasOutOfBounds = outOfBounds
    }
}
