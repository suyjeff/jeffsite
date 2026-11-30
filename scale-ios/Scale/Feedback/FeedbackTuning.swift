import Foundation

/// The numbers behind `Feedback`, kept pure so they can be tested.
nonisolated enum FeedbackTuning {
    /// How many prebuilt intensity levels each tick weight has. Six steps across
    /// `TickVoice.fastFloor…1` are ~0.14 apart, finer than anyone can tell apart
    /// in a tick, and it keeps the player count small (3 weights × 6 × 2 = 36).
    static let tickLevels = 6

    /// How long a press on + takes to arm its menu, and how long its swell builds.
    /// A little longer than the scale's hold (0.16 s), shorter than the system's
    /// 0.5 s, so it never feels like waiting.
    static let chargeDuration: TimeInterval = 0.34

    /// A fast starting: a run of quick ticks, slowing as it goes, like a wind-up
    /// timer let go. The clock's shading sweeps in over the same time.
    static let windUpTicks = 17
    /// The run's length: the clock's sweep takes exactly as long.
    static var windUpDuration: TimeInterval { windUpTimes().last ?? 0.7 }

    /// The sweep's progress at `fraction` of the run's time, stepping with the
    /// ticks: each tick lands on one sixteenth more of the sweep.
    static func windUpProgress(at fraction: Double) -> Double {
        let times = windUpTimes()
        guard let total = times.last, fraction > 0 else { return 0 }
        guard fraction < 1 else { return 1 }
        let t = fraction * total
        guard let i = times.firstIndex(where: { $0 >= t }), i > 0 else { return 0 }
        let local = (t - times[i - 1]) / (times[i] - times[i - 1])
        return (Double(i - 1) + local) / Double(times.count - 1)
    }

    /// When each wind-up tick lands: 30 ms apart at first, easing out to 75 ms.
    static func windUpTimes() -> [TimeInterval] {
        var times: [TimeInterval] = []
        var t = 0.0
        for i in 0..<windUpTicks {
            times.append(t)
            let progress = Double(i) / Double(windUpTicks - 1)
            t += 0.03 + 0.045 * progress * progress
        }
        return times
    }

    /// Two pitch variants alternate so a run of identical ticks never sounds
    /// like a sample loop. ±0.03 is below conscious pitch perception for a
    /// 10 ms click but enough to break the machine-gun effect.
    static let pitchSpread: Float = 0.03

    /// Minimum spacing between ticks (≈70 per second). Core Haptics can queue
    /// faster, but the Taptic Engine smears transients closer than ~12 ms into
    /// a buzz, which is the opposite of a detent.
    static let tickMinimumInterval = 0.014

    /// Spacing for the end-of-travel bump, so bouncing on the rubber band
    /// doesn't rattle.
    static let boundaryMinimumInterval = 0.35

    /// The quantized level for a speed factor in `TickVoice.fastFloor…1`.
    static func level(forSpeedFactor factor: Double) -> Int {
        let floor = TickVoice.fastFloor
        let t = min(max((factor - floor) / (1 - floor), 0), 1)
        return Int((t * Double(tickLevels - 1)).rounded())
    }

    /// The speed factor a level stands for (inverse of `level(forSpeedFactor:)`).
    static func speedFactor(forLevel level: Int) -> Double {
        let clamped = min(max(level, 0), tickLevels - 1)
        let floor = TickVoice.fastFloor
        return floor + (1 - floor) * Double(clamped) / Double(tickLevels - 1)
    }

    /// Sound attenuates a little less than touch as speed rises: the ear
    /// tolerates density better than the hand, and the purr of a fast spin is
    /// part of the fun.
    static func tickVolume(speedFactor factor: Double) -> Double {
        pow(min(max(factor, 0), 1), 0.8)
    }
}

/// Decides whether a tick may play now.
///
/// Ticks closer than `minimumInterval` are dropped, except that a heavier tick
/// arriving after a lighter one cuts in once half the interval has passed: a
/// fast spin must never swallow the whole-unit ticks in favor of the tenths.
nonisolated struct TickGate: Sendable {
    let minimumInterval: Double
    private(set) var lastTime: Double = -.infinity
    private(set) var lastWeight: TickWeight = .minor

    init(minimumInterval: Double) {
        self.minimumInterval = minimumInterval
    }

    mutating func admit(_ weight: TickWeight, at time: Double) -> Bool {
        let elapsed = time - lastTime
        let admitted = elapsed >= minimumInterval
            || (weight > lastWeight && elapsed >= minimumInterval / 2)
        if admitted {
            lastTime = time
            lastWeight = weight
        }
        return admitted
    }
}
