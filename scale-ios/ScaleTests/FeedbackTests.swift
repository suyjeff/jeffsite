import Testing
@testable import Scale

@Suite("Feedback tuning")
struct FeedbackTuningTests {
    @Test("Steady speed plays the full-weight level")
    func steadySpeedIsTopLevel() {
        let factor = TickVoice.speedFactor(ticksPerSecond: TickVoice.steadySpeed)
        #expect(FeedbackTuning.level(forSpeedFactor: factor) == FeedbackTuning.tickLevels - 1)
    }

    @Test("Fast speed plays the lightest level")
    func fastSpeedIsBottomLevel() {
        let factor = TickVoice.speedFactor(ticksPerSecond: TickVoice.fastSpeed * 2)
        #expect(FeedbackTuning.level(forSpeedFactor: factor) == 0)
    }

    @Test("Levels round-trip through their speed factor", arguments: 0..<FeedbackTuning.tickLevels)
    func levelRoundTrip(level: Int) {
        let factor = FeedbackTuning.speedFactor(forLevel: level)
        #expect(FeedbackTuning.level(forSpeedFactor: factor) == level)
    }

    @Test("Going faster never makes a tick heavier")
    func fasterIsNeverHeavier() {
        var previous = Int.max
        for speed in stride(from: 0.0, through: 80.0, by: 0.5) {
            let level = FeedbackTuning.level(forSpeedFactor: TickVoice.speedFactor(ticksPerSecond: speed))
            #expect(level <= previous)
            previous = level
        }
    }

    @Test("Out-of-range factors clamp")
    func clamps() {
        #expect(FeedbackTuning.level(forSpeedFactor: -1) == 0)
        #expect(FeedbackTuning.level(forSpeedFactor: 5) == FeedbackTuning.tickLevels - 1)
        #expect(abs(FeedbackTuning.speedFactor(forLevel: -3) - TickVoice.fastFloor) < 1e-12)
        #expect(abs(FeedbackTuning.speedFactor(forLevel: 99) - 1) < 1e-12)
    }

    @Test("Volume falls with speed but stays above the haptic")
    func volumeCurve() {
        #expect(FeedbackTuning.tickVolume(speedFactor: 1) == 1)
        let floor = TickVoice.fastFloor
        #expect(FeedbackTuning.tickVolume(speedFactor: floor) > floor)
        #expect(FeedbackTuning.tickVolume(speedFactor: floor) < 1)
    }
}

@Suite("Tick gate")
struct TickGateTests {
    let interval = FeedbackTuning.tickMinimumInterval

    @Test("The first tick always plays")
    func firstTickPlays() {
        var gate = TickGate(minimumInterval: interval)
        #expect(gate.admit(.minor, at: 0))
    }

    @Test("A tick inside the interval is dropped; after it, it plays")
    func spacing() {
        var gate = TickGate(minimumInterval: interval)
        #expect(gate.admit(.minor, at: 1.0))
        #expect(!gate.admit(.minor, at: 1.0 + interval * 0.6))
        #expect(gate.admit(.minor, at: 1.0 + interval))
    }

    @Test("A whole-unit tick cuts in after a tenth once half the interval has passed")
    func majorCutsIn() {
        var gate = TickGate(minimumInterval: interval)
        #expect(gate.admit(.minor, at: 1.0))
        #expect(!gate.admit(.major, at: 1.0 + interval * 0.3))
        #expect(gate.admit(.major, at: 1.0 + interval * 0.55))
    }

    @Test("A lighter tick never cuts in after a heavier one")
    func minorDoesNotCutIn() {
        var gate = TickGate(minimumInterval: interval)
        #expect(gate.admit(.major, at: 1.0))
        #expect(!gate.admit(.minor, at: 1.0 + interval * 0.6))
        #expect(!gate.admit(.mid, at: 1.0 + interval * 0.6))
    }

    @Test("Two heavy ticks still respect the full interval")
    func majorsSpaced() {
        var gate = TickGate(minimumInterval: interval)
        #expect(gate.admit(.major, at: 1.0))
        #expect(!gate.admit(.major, at: 1.0 + interval * 0.6))
    }
}
