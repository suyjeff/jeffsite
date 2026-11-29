import Foundation

/// The three printed tick lengths on the dial, and the feel each one has.
/// Figma haptic chart: long ticks land heavier, short ticks lighter.
nonisolated enum TickWeight: Int, Sendable, Comparable {
    /// Every tenth.
    case minor
    /// Every half unit.
    case mid
    /// Every whole unit, carries a numeral.
    case major

    init(tenths: Int) {
        if tenths.isMultiple(of: 10) {
            self = .major
        } else if tenths.isMultiple(of: 5) {
            self = .mid
        } else {
            self = .minor
        }
    }

    static func < (lhs: TickWeight, rhs: TickWeight) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Counts detents as the dial turns and reports each one it passes.
///
/// A detent "clicks" when the dial crosses the midpoint between two notches,
/// the moment a ball bearing would roll over the hump and drop into the next
/// notch. That is also the moment the reading changes, so the click, the
/// number and the haptic all agree. A little hysteresis keeps a finger resting
/// on the hump from chattering.
nonisolated struct DetentCounter: Sendable {
    private(set) var index: Int
    let hysteresis: Double

    init(position: Double, hysteresis: Double = 0.06) {
        self.index = WeightUnit.tenths(position)
        self.hysteresis = hysteresis
    }

    /// Re-seats the counter without reporting anything (unit change, jump).
    mutating func reset(to position: Double) {
        index = WeightUnit.tenths(position)
    }

    /// Feeds a new position. Returns the detents crossed, in order of travel.
    mutating func update(position: Double) -> [Int] {
        let p = position / WeightUnit.resolution
        let distance = p - Double(index)
        guard abs(distance) > 0.5 + hysteresis else { return [] }
        let target = Int(p.rounded())
        guard target != index else { return [] }
        let step = target > index ? 1 : -1
        let crossed = Array(stride(from: index + step, through: target, by: step))
        index = target
        return crossed
    }
}

/// How hard each tick lands. The Figma chart, in numbers.
///
/// At a steady, deliberate speed every tick plays at its full weight.
/// As the swipe speeds up, every tick gets lighter, so a fast spin reads as a
/// smooth purr, not a jackhammer, and the long ticks still stand out inside it.
nonisolated enum TickVoice {
    /// Ticks per second below which nothing is attenuated ("at steady speed").
    static let steadySpeed = 9.0
    /// Ticks per second at which attenuation bottoms out.
    static let fastSpeed = 42.0
    /// The lightest a tick gets at speed, as a fraction of its full weight.
    static let fastFloor = 0.32

    static func baseIntensity(_ weight: TickWeight) -> Double {
        switch weight {
        case .major: 1.0
        case .mid: 0.66
        case .minor: 0.42
        }
    }

    /// Long ticks are rounder (lower sharpness), short ticks crisper.
    static func sharpness(_ weight: TickWeight) -> Double {
        switch weight {
        case .major: 0.40
        case .mid: 0.58
        case .minor: 0.78
        }
    }

    /// 1 at steady speed, easing down to `fastFloor` at `fastSpeed`.
    static func speedFactor(ticksPerSecond speed: Double) -> Double {
        let t = min(max((abs(speed) - steadySpeed) / (fastSpeed - steadySpeed), 0), 1)
        let eased = t * t * (3 - 2 * t)
        return 1 - (1 - fastFloor) * eased
    }

    static func intensity(_ weight: TickWeight, ticksPerSecond speed: Double) -> Double {
        baseIntensity(weight) * speedFactor(ticksPerSecond: speed)
    }
}
