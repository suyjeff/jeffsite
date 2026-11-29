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

    @Test("The reading doesn't change until the dial rolls over the hump between notches")
    func hysteresis() {
        var counter = DetentCounter(position: 160)
        let a = counter.update(position: 160.04)
        #expect(a.isEmpty)
        let b = counter.update(position: 160.055)  // past the midpoint, inside the hysteresis
        #expect(b.isEmpty)
        let c = counter.update(position: 160.058)
        #expect(c == [1601])
        #expect(counter.index == 1601)
        // Resting on the hump going back doesn't chatter.
        let d = counter.update(position: 160.046)
        #expect(d.isEmpty)
        let e = counter.update(position: 160.042)
        #expect(e == [1600])
    }

    @Test("A fast frame reports every detent it passed, in order of travel")
    func largeJumps() {
        var counter = DetentCounter(position: 160)
        let up = counter.update(position: 161)
        #expect(up == Array(1601...1610))
        let down = counter.update(position: 160.5)
        #expect(down == [1609, 1608, 1607, 1606, 1605])
    }

    @Test("Resetting re-seats silently")
    func reset() {
        var counter = DetentCounter(position: 160)
        counter.reset(to: 72.5)
        #expect(counter.index == 725)
        let crossed = counter.update(position: 72.52)
        #expect(crossed.isEmpty)
    }
}

@Suite("Tick crossings")
struct TickCrossingTests {
    @Test("Passing printed ticks clicks each one, the heaviest reported")
    func crossingUp() {
        var ticks = TickCrossings(position: 160.0)
        let result = ticks.update(position: 160.35)  // passes 1601, 1602, 1603
        #expect(result.count == 3)
        #expect(result.heaviest == .minor)
    }

    @Test("Landing exactly on a tick clicks it once")
    func landingOnATick() {
        var ticks = TickCrossings(position: 160.4)
        let result = ticks.update(position: 160.5)
        #expect(result.count == 1)
        #expect(result.heaviest == .mid)
    }

    @Test("A seat's small overshoot and return clicks once")
    func overshootAndReturn() {
        var ticks = TickCrossings(position: 160.4)
        let seat = ticks.update(position: 160.5)
        #expect(seat.count == 1)
        let over = ticks.update(position: 160.52)  // 0.2 tenths past: inside the re-arm distance
        #expect(over.count == 0)
        let back = ticks.update(position: 160.50)
        #expect(back.count == 0)
        #expect(back.heaviest == nil)
    }

    @Test("Moving clearly away and back clicks the tick again")
    func rearms() {
        var ticks = TickCrossings(position: 160.4)
        let seat = ticks.update(position: 160.5)
        #expect(seat.count == 1)
        let away = ticks.update(position: 160.55)  // 0.5 tenths away: re-armed, no tick passed
        #expect(away.count == 0)
        let back = ticks.update(position: 160.50)
        #expect(back.count == 1)
        #expect(back.heaviest == .mid)
    }

    @Test("Starting on a tick counts as already clicked")
    func startingOnATick() {
        var ticks = TickCrossings(position: 160.3)
        let result = ticks.update(position: 160.3)
        #expect(result.count == 0)
    }

    @Test("A big jump counts every tick and reports the whole unit")
    func bigJump() {
        var ticks = TickCrossings(position: 160.0)
        let result = ticks.update(position: 161.0)
        #expect(result.count == 10)
        #expect(result.heaviest == .major)
    }

    @Test("Resetting re-seats silently")
    func reset() {
        var ticks = TickCrossings(position: 160.0)
        ticks.reset(to: 72.5)
        let result = ticks.update(position: 72.5)
        #expect(result.count == 0)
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
