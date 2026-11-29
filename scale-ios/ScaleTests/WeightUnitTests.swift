import Foundation
import Testing
@testable import Scale

@Suite("Weight units")
struct WeightUnitTests {
    @Test("Every tenth of a pound survives the trip through kilograms")
    func poundsRoundTrip() {
        for tenths in 500...6000 {
            let value = Double(tenths) / 10
            let back = WeightUnit.pounds.fromKilograms(WeightUnit.pounds.toKilograms(value))
            #expect(WeightUnit.tenths(back) == tenths, "\(value) lb came back as \(back)")
        }
    }

    @Test("Every tenth of a kilogram is stored as itself")
    func kilogramsRoundTrip() {
        for tenths in 230...2720 {
            let value = Double(tenths) / 10
            let back = WeightUnit.kilograms.fromKilograms(WeightUnit.kilograms.toKilograms(value))
            #expect(WeightUnit.tenths(back) == tenths)
        }
    }

    @Test("An entry reads back the tenth it was logged at, in either unit")
    func entryReadsBackItsTenth() {
        let entry = WeightEntry(kilograms: pounds(160.3), date: referenceNow)
        #expect(WeightUnit.tenths(entry.value(in: .pounds)) == 1603)
        #expect(WeightUnit.tenths(entry.value(in: .kilograms)) == 727) // 72.711 kg
    }

    @Test("Snap and tenths round to the nearest tenth")
    func snapping() {
        #expect(WeightUnit.tenths(160.26) == 1603)
        #expect(WeightUnit.tenths(160.24) == 1602)
        #expect(isClose(WeightUnit.snap(160.26), 160.3))
        #expect(isClose(WeightUnit.snap(72.449), 72.4))
        #expect(isOnDetent(WeightUnit.snap(123.456)))
    }

    @Test("The pound is defined exactly")
    func exactConstant() {
        #expect(WeightUnit.kilogramsPerPound == 0.45359237)
    }

    @Test("The first-run weight sits inside the dial's travel", arguments: WeightUnit.allCases)
    func firstRunInsideRange(unit: WeightUnit) {
        #expect(unit.dialRange.contains(unit.firstRunWeight))
    }

    @Test("Both ends of the dial describe about the same body weight")
    func rangesAgree() {
        let lb = WeightUnit.pounds.dialRange
        let kg = WeightUnit.kilograms.dialRange
        #expect(abs(WeightUnit.pounds.toKilograms(lb.lowerBound) - kg.lowerBound) < 1)
        #expect(abs(WeightUnit.pounds.toKilograms(lb.upperBound) - kg.upperBound) < 1)
    }
}
