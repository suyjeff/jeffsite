import Foundation
@testable import Scale

/// Compares doubles produced by unit math, which are exact to the tenth but not to the bit.
func isClose(_ a: Double, _ b: Double, tolerance: Double = 1e-9) -> Bool {
    abs(a - b) <= tolerance
}

/// True when `value` sits exactly on a detent (a whole number of tenths).
func isOnDetent(_ value: Double) -> Bool {
    let tenths = value / WeightUnit.resolution
    return isClose(tenths, tenths.rounded(), tolerance: 1e-7)
}

/// A fixed reference time so date math in tests never depends on when they run.
let referenceNow = Date(timeIntervalSince1970: 1_796_000_000) // Nov 2026

func daysAgo(_ days: Double, from now: Date = referenceNow) -> Date {
    now.addingTimeInterval(-days * 86_400)
}

func pounds(_ value: Double) -> Double {
    WeightUnit.pounds.toKilograms(value)
}

extension DialPhysics {
    /// A dial with the shipping constants over the pound range.
    static func test(at position: Double = 160) -> DialPhysics {
        DialPhysics(position: position, configuration: .init(bounds: WeightUnit.pounds.dialRange))
    }

    /// Runs the simulation at `rate` Hz until it stops. Returns the simulated seconds,
    /// and the extreme positions reached along the way.
    @discardableResult
    mutating func runToRest(rate: Double = 120, limit: Double = 5) -> (seconds: Double, min: Double, max: Double) {
        var seconds = 0.0
        var low = position
        var high = position
        let dt = 1 / rate
        while step(dt) {
            seconds += dt
            low = Swift.min(low, position)
            high = Swift.max(high, position)
            if seconds > limit { break }
        }
        return (seconds, low, high)
    }
}
