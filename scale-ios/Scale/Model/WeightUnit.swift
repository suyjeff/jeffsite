import Foundation

/// The two units the hardware switch offers. Weights are stored in kilograms;
/// a unit only decides how a weight is shown and how the dial is graduated.
nonisolated enum WeightUnit: String, CaseIterable, Codable, Identifiable, Sendable {
    case pounds = "lb"
    case kilograms = "kg"

    var id: String { rawValue }

    /// Exact by definition (international avoirdupois pound, 1959).
    static let kilogramsPerPound = 0.45359237

    /// The dial and every readout move in tenths of the current unit.
    static let resolution = 0.1

    /// The symbol printed under the switch and beside every reading.
    var symbol: String { rawValue }

    /// What VoiceOver says after a number.
    var spokenName: String {
        switch self {
        case .pounds: "pounds"
        case .kilograms: "kilograms"
        }
    }

    func fromKilograms(_ kilograms: Double) -> Double {
        switch self {
        case .pounds: kilograms / Self.kilogramsPerPound
        case .kilograms: kilograms
        }
    }

    func toKilograms(_ value: Double) -> Double {
        switch self {
        case .pounds: value * Self.kilogramsPerPound
        case .kilograms: value
        }
    }

    /// How far the dial can turn, in this unit.
    var dialRange: ClosedRange<Double> {
        switch self {
        case .pounds: 50...600
        case .kilograms: 23...272
        }
    }

    /// Where the dial rests the very first time, before anything is logged.
    var firstRunWeight: Double {
        switch self {
        case .pounds: 160
        case .kilograms: 72.5
        }
    }

    /// How the dial is printed, after the reference scale: a numeral every `label`,
    /// a long tick every `long`, a short tick every `short` (all in this unit).
    var graduation: (label: Int, long: Int, short: Int) {
        switch self {
        case .pounds: (20, 10, 2)
        case .kilograms: (10, 5, 1)
        }
    }

    /// Rounds a value to the dial's resolution (a tenth). Working in integer
    /// tenths keeps 160.3 from drifting to 160.29999.
    static func snap(_ value: Double) -> Double {
        // Multiply-then-divide by 10 returns the double nearest the decimal
        // (160.3), where dividing by 0.1 and multiplying back does not (160.29999…).
        (value * 10).rounded() / 10
    }

    /// Integer tenths, the dial's detent index.
    static func tenths(_ value: Double) -> Int {
        Int((value * 10).rounded())
    }
}
