import SwiftUI

extension View {
    /// Molded-plastic grain from `Materials.metal`. Apply to a filled shape
    /// before its drop shadows so the shadows stay clean.
    func plasticGrain(_ amount: Double = 0.035) -> some View {
        modifier(GrainModifier(amount: amount))
    }

    /// Pebbled leather (`Materials.metal`). Barely there by design.
    func leatherTexture(_ amount: Double = 0.026, cellSize: Double = 2.6) -> some View {
        modifier(LeatherModifier(amount: amount, cellSize: cellSize))
    }

    /// Brushed aluminum streaks running horizontally (`Materials.metal`).
    func brushedMetal(_ amount: Double = 0.05) -> some View {
        modifier(BrushedMetalModifier(amount: amount))
    }
}

private struct GrainModifier: ViewModifier {
    let amount: Double
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content.colorEffect(ShaderLibrary.grain(.float(amount), .float(displayScale)))
    }
}

private struct LeatherModifier: ViewModifier {
    let amount: Double
    let cellSize: Double
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content.colorEffect(ShaderLibrary.leather(.float(amount), .float(cellSize), .float(displayScale)))
    }
}

private struct BrushedMetalModifier: ViewModifier {
    let amount: Double
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        content.colorEffect(ShaderLibrary.brushedMetal(.float(amount), .float(displayScale)))
    }
}

/// The plastic housing behind home's hardware. Plain white plastic with grain.
struct PlasticSurface: View {
    var body: some View {
        Rectangle()
            .fill(Palette.body)
            .plasticGrain(0.03)
            .ignoresSafeArea()
    }
}

/// The scale sheet's surface: an almost-white leather, very slight but apparent.
struct LeatherSurface: View {
    var body: some View {
        Rectangle()
            .fill(Palette.leather)
            .leatherTexture(0.024, cellSize: 2.6)
            .ignoresSafeArea()
    }
}
