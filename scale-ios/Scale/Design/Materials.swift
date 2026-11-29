import SwiftUI

extension View {
    /// Molded-plastic grain from `Materials.metal`. Apply to a filled shape
    /// before its drop shadows so the shadows stay clean.
    func plasticGrain(_ amount: Double = 0.035) -> some View {
        modifier(GrainModifier(amount: amount))
    }

    /// Uneven pad-printed ink, for dial ticks and numerals.
    func inkWear(_ amount: Double = 0.04) -> some View {
        modifier(InkWearModifier(amount: amount))
    }
}

private struct GrainModifier: ViewModifier {
    let amount: Double
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content.colorEffect(
            ShaderLibrary.grain(.float(amount), .float(displayScale))
        )
    }
}

private struct InkWearModifier: ViewModifier {
    let amount: Double
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content.colorEffect(
            ShaderLibrary.inkWear(.float(amount), .float(displayScale))
        )
    }
}

/// The housing every hardware control sits on: the sheet's background and the
/// home gauge's bezel. Plain white plastic with grain; never glass.
struct PlasticSurface: View {
    var body: some View {
        Rectangle()
            .fill(Palette.body)
            .plasticGrain(0.03)
            .ignoresSafeArea()
    }
}
