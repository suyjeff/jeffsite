import Foundation
import Observation

/// The scale's dial: physics, the reading, and the click each tick makes.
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
    /// Increments every time a swipe actually turns the dial (at least one tick),
    /// so views can react: the hint retires once the gesture has been learned.
    private(set) var completedScrubs = 0

    @ObservationIgnored private var physics: DialPhysics
    @ObservationIgnored private var detents: DetentCounter
    @ObservationIgnored private var ticks: TickCrossings
    @ObservationIgnored private var ticksSinceGrab = 0
    /// A reading set ahead of the dial (VoiceOver), held until the dial arrives.
    @ObservationIgnored private var pinnedReading: Double?
    @ObservationIgnored private let driver = FrameDriver()
    @ObservationIgnored private var wasOutOfBounds = false
    @ObservationIgnored private let feedback: Feedback
    /// The weight in kilograms before a unit switch's rounding, kept until the dial
    /// moves, so toggling lb ↔ kg never drifts (160.4 lb → 72.8 kg → 160.4 lb).
    @ObservationIgnored private var exactKilograms: Double?
    /// A finger landed on the dial while it was spinning and stopped it, but
    /// hasn't started a swipe yet.
    @ObservationIgnored private var isCaught = false

    /// - Parameter kilograms: the exact weight `weight` was rounded from, if any
    ///   (the last logged reading), so logging it untouched stores it unchanged.
    init(unit: WeightUnit, weight: Double, kilograms: Double? = nil, feedback: Feedback = .shared) {
        let configuration = DialPhysics.Configuration(bounds: unit.dialRange)
        let physics = DialPhysics(position: WeightUnit.snap(weight), configuration: configuration)
        self.unit = unit
        self.physics = physics
        self.position = physics.position
        self.reading = physics.value
        self.detents = DetentCounter(position: physics.position)
        self.ticks = TickCrossings(position: physics.position, unit: unit)
        self.feedback = feedback
        // Only keep the exact weight if the dial can actually show it.
        self.exactKilograms = kilograms.flatMap { unit.dialRange.contains(unit.fromKilograms($0)) ? $0 : nil }
        driver.onFrame = { [weak self] dt in
            self?.advance(dt) ?? false
        }
    }

    /// The weight to log, in kilograms: where the dial is (or, mid-spin, where it is
    /// about to come to rest), keeping the exact value across unit switches.
    var kilograms: Double {
        if physics.isMoving || isHeld { return unit.toKilograms(physics.restingValue) }
        return exactKilograms ?? unit.toKilograms(reading)
    }

    /// True while the dial is coasting or seating on its own.
    var isMoving: Bool { physics.isMoving }

    /// Points of rim travel per unit; the dial view draws with the same scale
    /// the finger moves with, so a tick stays under the finger.
    var pointsPerUnit: Double { physics.configuration.pointsPerUnit }

    // MARK: Gesture

    /// A finger touched the dial itself. If it is still spinning, the touch stops
    /// it dead, like a fingertip on a turning wheel. Returns whether it caught it.
    @discardableResult
    func touchDown() -> Bool {
        guard !isHeld, physics.isMoving else { return false }
        isCaught = true
        physics.beginTracking()
        driver.pause()
        publish()
        feedback.engage()
        return true
    }

    /// The finger that caught a spin lifted (or scrolled away) without swiping.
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
        // Keep the 120 Hz clock running while the finger tracks, so ProMotion
        // doesn't settle at 60 during the most sensitive moment.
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
        physics.configuration.pointsPerUnit = DialGeometry.fingerPointsPerUnit * scale
    }

    // MARK: Programmatic

    /// VoiceOver's swipe up/down: one tenth per step, with the same detent feel.
    /// The reading changes at once so VoiceOver announces the new value, not the old one;
    /// the dial then turns to it and clicks as it seats.
    func adjust(byTenths steps: Int) {
        let target = WeightUnit.snap(physics.configuration.bounds.clamp(reading + Double(steps) * WeightUnit.resolution))
        guard target != reading else { return }
        reading = target
        pinnedReading = target
        exactKilograms = nil
        physics.animate(to: target)
        startDriverIfNeeded()
    }

    /// Switches units, keeping the same physical weight under the index line.
    func setUnit(_ newUnit: WeightUnit) {
        guard newUnit != unit else { return }
        let kilograms = exactKilograms ?? unit.toKilograms(reading)
        unit = newUnit
        physics.configuration.bounds = newUnit.dialRange
        physics.jump(to: newUnit.fromKilograms(kilograms))
        detents.reset(to: physics.position)
        ticks = TickCrossings(position: physics.position, unit: newUnit)
        wasOutOfBounds = false
        driver.pause()
        isHeld = false
        isCaught = false
        publish(reportDetents: false)
        // If the dial had to clamp (600 lb is past the kg dial's end), what's shown is what's logged.
        exactKilograms = newUnit.dialRange.contains(newUnit.fromKilograms(kilograms)) ? kilograms : nil
    }

    // MARK: Simulation

    private func startDriverIfNeeded() {
        if physics.isMoving { driver.run(rate: 120) }
        publish()
    }

    private func advance(_ dt: Double) -> Bool {
        // While the finger holds the dial, touches move it; the clock just keeps the
        // display at 120 Hz.
        if isHeld { return true }
        let moving = physics.step(dt)
        publish()
        return moving
    }

    /// Pushes physics state to the observed properties and clicks for the ticks
    /// that passed under the index line since the last frame (the heaviest one,
    /// if a fast spin carried several past in a single frame).
    private func publish(reportDetents: Bool = true) {
        position = physics.position
        let bounds = physics.configuration.bounds
        // Past either end the dial is rubber-banding over blank rim: no ticks there.
        let crossing = ticks.update(position: bounds.clamp(position))
        if crossing.count > 0 { ticksSinceGrab += crossing.count }
        if reportDetents, let heaviest = crossing.heaviest {
            feedback.tick(heaviest, ticksPerSecond: abs(physics.velocity) / WeightUnit.resolution)
        }
        detents.follow(position: position)
        if pinnedReading != nil {
            if physics.isMoving { return finishPublish(bounds) }
            pinnedReading = nil
        }
        let snapped = WeightUnit.snap(bounds.clamp(Double(detents.index) * WeightUnit.resolution))
        if snapped != reading {
            reading = snapped
            exactKilograms = nil  // the dial moved: the reading is what's shown
        }

        finishPublish(bounds)
    }

    private func finishPublish(_ bounds: ClosedRange<Double>) {
        let outOfBounds = !bounds.contains(position)
        if outOfBounds, !wasOutOfBounds { feedback.boundary() }
        wasOutOfBounds = outOfBounds
    }
}
