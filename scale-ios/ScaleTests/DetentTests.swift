import Foundation
import Testing
@testable import Scale

@Suite("Detents")
struct DetentTests {
    @Test("Tick weights follow the printed dial: whole, half, tenth")
    func weights() {
        #expect(TickWeight(tenths: 1600) == .major)
        #expect(TickWeight(tenths: 1605) == .mid)
        #expect(TickWeight(tenths: 1603) == .minor)
        #expect(TickWeight.minor < .mid && TickWeight.mid < .major)
    }

    @Test("Nothing clicks until the dial rolls over the hump between notches")
    func hysteresis() {
        var counter = DetentCounter(position: 160)
        #expect(counter.update(position: 160.04).isEmpty)
        #expect(counter.update(position: 160.055).isEmpty)  // past the midpoint, inside the hysteresis
        #expect(counter.update(position: 160.058) == [1601])
        #expect(counter.index == 1601)
        // Resting on the hump going back doesn't chatter.
        #expect(counter.update(position: 160.046).isEmpty)
        #expect(counter.update(position: 160.042) == [1600])
    }

    @Test("A fast frame reports every detent it passed, in order of travel")
    func largeJumps() {
        var counter = DetentCounter(position: 160)
        #expect(counter.update(position: 161) == Array(1601...1610))
        #expect(counter.update(position: 160.5) == [1609, 1608, 1607, 1606, 1605])
    }

    @Test("Resetting re-seats silently")
    func reset() {
        var counter = DetentCounter(position: 160)
        counter.reset(to: 72.5)
        #expect(counter.index == 725)
        #expect(counter.update(position: 72.52).isEmpty)
    }
}

@Suite("Tick voice")
struct TickVoiceTests {
    static let speeds: [Double] = [0, 4, 9, 15, 25, 42, 80, 200]

    @Test("Long ticks always land heavier than short ones", arguments: TickVoiceTests.speeds)
    func hierarchy(speed: Double) {
        let major = TickVoice.intensity(.major, ticksPerSecond: speed)
        let mid = TickVoice.intensity(.mid, ticksPerSecond: speed)
        let minor = TickVoice.intensity(.minor, ticksPerSecond: speed)
        #expect(major > mid)
        #expect(mid > minor)
        #expect(minor > 0)
        #expect(TickVoice.sharpness(.major) < TickVoice.sharpness(.minor))
    }

    @Test("At a steady speed every tick plays at full weight")
    func steady() {
        for speed in stride(from: 0.0, through: TickVoice.steadySpeed, by: 0.5) {
            #expect(TickVoice.speedFactor(ticksPerSecond: speed) == 1)
        }
        #expect(TickVoice.intensity(.major, ticksPerSecond: 3) == TickVoice.baseIntensity(.major))
    }

    @Test("Going faster makes every tick lighter, down to a floor")
    func fasterIsLighter() {
        var previous = 1.0
        for speed in stride(from: 0.0, through: 200, by: 0.5) {
            let factor = TickVoice.speedFactor(ticksPerSecond: speed)
            #expect(factor <= previous + 1e-12)
            #expect(factor >= TickVoice.fastFloor - 1e-12)
            previous = factor
        }
        #expect(isClose(TickVoice.speedFactor(ticksPerSecond: TickVoice.fastSpeed), TickVoice.fastFloor))
        #expect(TickVoice.speedFactor(ticksPerSecond: 25) < 1)
    }

    @Test("Direction doesn't matter, only speed")
    func symmetric() {
        #expect(TickVoice.speedFactor(ticksPerSecond: -30) == TickVoice.speedFactor(ticksPerSecond: 30))
    }
}
