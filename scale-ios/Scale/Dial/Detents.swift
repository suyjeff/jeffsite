import Foundation

/// How heavy a detent feels. Every tenth clicks; the ones that land on a printed
/// tick land heavier, long ticks heaviest (Figma haptic chart: long vs short ticks).
nonisolated enum TickWeight: Int, Sendable, Comparable {
    /// A tenth between printed ticks.
    case minor
    /// A short printed tick.
    case mid
    /// A long printed tick.
    case major

    init(tenths: Int, unit: WeightUnit = .pounds) {
        let g = unit.graduation
        if tenths.isMultiple(of: g.long * 10) {
            self = .major
        } else if tenths.isMultiple(of: g.short * 10) {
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

    /// Feeds a new position without reporting what was crossed (no allocation).
    mutating func follow(position: Double) {
        let p = position / WeightUnit.resolution
        guard abs(p - Double(index)) > 0.5 + hysteresis else { return }
        index = Int(p.rounded())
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

/// When to *click*: the moment a printed tick passes under the index line.
///
/// `DetentCounter` decides the reading (the nearest detent). The click is timed
/// separately, to the tick itself, so what you hear, what you feel and what the
/// red line shows coincide, and a dial seating into a detent lands with its click.
/// The tick just clicked won't click again until the dial has moved `rearm`
/// tenths away from it (about 4 pt of rim; a seat overshoots at most ~0.3), so a seat's overshoot-and-return and a
/// resting finger's tremor click once.
nonisolated struct TickCrossings: Sendable {
    private var previous: Double
    private var lastClicked: Int?
    private var armed = false
    let rearm: Double
    let unit: WeightUnit

    init(position: Double, unit: WeightUnit = .pounds, rearm: Double = 0.4) {
        self.unit = unit
        let p = Self.tenths(position)
        self.previous = p
        self.rearm = rearm
        // Resting exactly on a tick counts as having clicked it.
        let nearest = p.rounded()
        self.lastClicked = abs(p - nearest) < 1e-9 ? Int(nearest) : nil
    }

    mutating func reset(to position: Double) {
        self = TickCrossings(position: position, unit: unit, rearm: rearm)
    }

    /// Feeds a new position. Returns how many ticks were crossed and the heaviest
    /// of them. No allocation: this runs on every frame of a spin.
    mutating func update(position: Double) -> (count: Int, heaviest: TickWeight?) {
        let p = Self.tenths(position)
        defer { previous = p }
        if let lastClicked, abs(p - Double(lastClicked)) >= rearm { armed = true }
        guard p != previous else { return (0, nil) }

        // Integer ticks between the two positions, landing exactly on one included.
        let first: Int
        let last: Int
        if p > previous {
            first = Int(previous.rounded(.down)) + 1
            last = Int(p.rounded(.down))
        } else {
            first = Int(p.rounded(.up))
            last = Int(previous.rounded(.up)) - 1
        }
        guard first <= last else { return (0, nil) }

        var count = 0
        var heaviest: TickWeight?
        for tick in first...last {
            if tick == lastClicked, !armed { continue }
            count += 1
            let weight = TickWeight(tenths: tick, unit: unit)
            if heaviest == nil || weight > heaviest! { heaviest = weight }
        }
        if count > 0 {
            lastClicked = p > previous ? last : first
            armed = false
        }
        return (count, heaviest)
    }

    /// Position in tenths, with values within a hair of a tick snapped onto it, so
    /// a dial seated at 160.3 (1602.9999… in binary) counts as on tick 1603.
    private static func tenths(_ position: Double) -> Double {
        let raw = position * 10
        let nearest = raw.rounded()
        return abs(raw - nearest) < 1e-6 ? nearest : raw
    }
}
