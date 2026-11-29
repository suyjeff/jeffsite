import Foundation
import Testing
@testable import Scale

@Suite("Dial physics")
struct DialPhysicsTests {
    @Test("While the finger is down the dial follows it 1:1")
    func tracksOneToOne() {
        var dial = DialPhysics.test(at: 160)
        let pointsPerUnit = dial.configuration.pointsPerUnit
        dial.beginTracking()
        dial.track(translation: pointsPerUnit, velocityPoints: 0)
        #expect(isClose(dial.position, 159))  // dragging right brings lower numbers under the index
        dial.track(translation: -pointsPerUnit / 10, velocityPoints: 0)
        #expect(isClose(dial.position, 160.1))
        let advanced = dial.step(1 / 120)
        #expect(advanced == false)  // tracking is driven by the finger, not the clock
    }

    @Test("Past either end the dial resists and never runs further than the rubber band allows")
    func rubberBands() {
        let reach = DialPhysics.Configuration(bounds: 50...600).rubberBandDimension
        var dial = DialPhysics.test(at: 55)
        dial.beginTracking()
        var previous = dial.position
        for points in stride(from: 0.0, through: 200_000, by: 250) {
            dial.track(translation: points, velocityPoints: 0)
            #expect(dial.position <= previous + 1e-12)  // still moving the same way, just less
            #expect(dial.position > 50 - reach)
            previous = dial.position
        }

        var top = DialPhysics.test(at: 595)
        top.beginTracking()
        top.track(translation: -200_000, velocityPoints: 0)
        #expect(top.position > 600)
        #expect(top.position < 600 + reach)
    }

    @Test("Releasing out of bounds springs back exactly onto the end")
    func releaseOutOfBounds() {
        var dial = DialPhysics.test(at: 52)
        dial.beginTracking()
        dial.track(translation: 600, velocityPoints: 0)
        #expect(dial.position < 50)
        dial.release(velocityPoints: 0)
        dial.runToRest()
        #expect(dial.position == 50)
        #expect(dial.isMoving == false)
    }

    /// Where a slow release should seat: the detent nearest to where the detent
    /// spring alone would carry the dial (`position + v / ω`).
    private func expectedSeat(_ dial: DialPhysics, velocityPoints: Double) -> Int {
        let v = -velocityPoints / dial.configuration.pointsPerUnit
        let omega = 2 * Double.pi / dial.configuration.springResponse
        return WeightUnit.tenths(dial.position + v / omega)
    }

    @Test("A slow release doesn't coast: it seats in the detent its momentum reaches, quickly")
    func slowReleaseSeatsAhead() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.track(translation: -1.8, velocityPoints: 0)  // 160.03
        let velocityPoints = -60.0  // value increasing at 1 lb/s, below the flick speed
        let expected = expectedSeat(dial, velocityPoints: velocityPoints)
        dial.release(velocityPoints: velocityPoints)
        #expect(dial.phase != .coasting)
        let run = dial.runToRest()
        #expect(run.seconds < 1)
        #expect(WeightUnit.tenths(dial.position) == expected)
        #expect(expected == 1601)
        #expect(isOnDetent(dial.position))
        // The seat may overshoot a hair, but never far enough to click the next detent.
        #expect(run.max - dial.position < WeightUnit.resolution / 2)
    }

    @Test("Without the energy to clear the next bump, a release drops back into its notch")
    func gentleReleaseSeatsBackward() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.track(translation: -1.8, velocityPoints: 0)  // 160.03, moving up very slowly
        let velocityPoints = -24.0  // 0.4 lb/s
        let expected = expectedSeat(dial, velocityPoints: velocityPoints)
        dial.release(velocityPoints: velocityPoints)
        let run = dial.runToRest()
        #expect(run.seconds < 1)
        #expect(expected == 1600)
        #expect(WeightUnit.tenths(dial.position) == expected)
        #expect(isOnDetent(dial.position))
    }

    @Test("Releasing at rest seats in the nearest detent")
    func restingReleaseSeatsNearest() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.track(translation: 2.4, velocityPoints: 0)  // 159.96
        dial.release(velocityPoints: 0)
        dial.runToRest()
        #expect(WeightUnit.tenths(dial.position) == 1600)
        #expect(isOnDetent(dial.position))
    }

    @Test("A flick coasts, then lands exactly on a tenth", arguments: [-500.0, -1500, -3000, -6000, 2000])
    func flickLandsOnTenth(velocityPoints: Double) {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.release(velocityPoints: velocityPoints)
        #expect(dial.phase == .coasting)
        let run = dial.runToRest()
        #expect(dial.isMoving == false)
        #expect(run.seconds < 2)
        #expect(isOnDetent(dial.position))
        // It went the way it was thrown, and farther for a harder throw.
        if velocityPoints < 0 {
            #expect(dial.position > 160)
        } else {
            #expect(dial.position < 160)
        }
    }

    @Test("Harder flicks travel farther")
    func flickDistanceGrows() {
        var distances: [Double] = []
        for speed in [500.0, 1500, 3000, 6000] {
            var dial = DialPhysics.test(at: 160)
            dial.beginTracking()
            dial.release(velocityPoints: -speed)
            dial.runToRest()
            distances.append(dial.position - 160)
        }
        #expect(zip(distances, distances.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test("A flick into an end settles exactly on the end")
    func flickIntoBounds() {
        var top = DialPhysics.test(at: 598)
        top.beginTracking()
        top.release(velocityPoints: -9000)
        let run = top.runToRest()
        #expect(top.position == 600)
        #expect(run.seconds < 2)

        var bottom = DialPhysics.test(at: 52)
        bottom.beginTracking()
        bottom.release(velocityPoints: 9000)
        bottom.runToRest()
        #expect(bottom.position == 50)
    }

    @Test("Catching the dial mid-flight stops it where it is")
    func catchMidFlight() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.release(velocityPoints: -3000)
        for _ in 0..<10 { dial.step(1 / 120) }
        let caught = dial.position
        #expect(caught > 160)
        dial.beginTracking()
        #expect(dial.velocity == 0)
        let advanced = dial.step(1 / 120)
        #expect(advanced == false)
        #expect(dial.position == caught)
    }

    @Test("A frame hitch or a zero-length frame never throws the dial")
    func degenerateFrames() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.release(velocityPoints: -3000)
        dial.step(1)
        #expect(dial.position.isFinite)
        #expect(dial.position < 162)  // a 1 s hitch integrates as one 1/30 s frame
        let before = dial.position
        dial.step(0)
        #expect(dial.position == before)
        dial.runToRest()
        #expect(dial.position.isFinite)
        #expect(isOnDetent(dial.position))
    }

    @Test("Jumping clamps to the dial and snaps to a tenth")
    func jump() {
        var dial = DialPhysics.test(at: 160)
        dial.jump(to: 700)
        #expect(dial.position == 600)
        dial.jump(to: 160.04)
        #expect(WeightUnit.tenths(dial.position) == 1600)
        #expect(dial.isMoving == false)
    }

    @Test("Animating to a value seats there with the detent spring")
    func animate() {
        var dial = DialPhysics.test(at: 160)
        dial.animate(to: 160.5)
        #expect(dial.isMoving)
        dial.runToRest()
        #expect(WeightUnit.tenths(dial.position) == 1605)
    }

    @Test("The reading is always on a tenth and inside the dial")
    func valueIsClean() {
        var dial = DialPhysics.test(at: 160)
        dial.beginTracking()
        dial.track(translation: -1.9, velocityPoints: 0)
        #expect(isOnDetent(dial.value))
        dial.track(translation: 10_000_000, velocityPoints: 0)
        #expect(dial.value == 50)
    }
}
