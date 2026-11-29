import SwiftUI

/// One key light, directly above the device and a little in front of it.
///
/// Every shadow and highlight in the app is derived from this, so the housing,
/// the keys, the cover and the inset gauge all agree about where the light is:
/// drop shadows fall straight down (+y), top edges catch a white highlight,
/// recesses are shaded along their top inside edge and lit along the bottom.
///
/// Figma blur values are converted to SwiftUI radii at half (Figma's blur is a
/// diameter-like spread; SwiftUI's radius is closer to a Gaussian sigma).
nonisolated enum Light {
    /// Direction the light travels, in screen space. Shadows offset along this.
    static let direction = CGVector(dx: 0, dy: 1)

    // MARK: Raised parts (housing lip, keys)

    /// Figma "Lip underside" drop shadow: y 1.5, blur 2, black 17%.
    static var contact: ShadowStyle { ShadowStyle.drop(color: .black.opacity(0.17), radius: 1, x: 0, y: 1.5) }
    /// A soft ambient shadow under the whole housing, so it sits on the page.
    static var ambient: ShadowStyle { ShadowStyle.drop(color: .black.opacity(0.10), radius: 12, x: 0, y: 9) }

    /// Figma "Raised lip" inner shadows: white top edge, dark bottom edge.
    static var lipHighlight: ShadowStyle { ShadowStyle.inner(color: .white, radius: 0.55, x: 0, y: 1.1) }
    static var lipFalloff: ShadowStyle { ShadowStyle.inner(color: .black.opacity(0.22), radius: 0.65, x: 0, y: -1.2) }

    // MARK: Recessed parts (dial window, gauge well, display)

    /// Figma "Recessed face" inner shadows: the lip shades the top inside edge,
    /// light bounces back up off the bottom inside edge.
    static var recessShade: ShadowStyle { ShadowStyle.inner(color: .black.opacity(0.38), radius: 3.2, x: 0, y: 4) }
    static var recessBounce: ShadowStyle { ShadowStyle.inner(color: .white.opacity(0.85), radius: 0.7, x: 0, y: -1) }

    /// A deeper well for the home gauge: it is wider, so it reads as deeper.
    static var wellShade: ShadowStyle { ShadowStyle.inner(color: .black.opacity(0.34), radius: 5, x: 0, y: 5) }
    static var wellBounce: ShadowStyle { ShadowStyle.inner(color: .white.opacity(0.9), radius: 0.8, x: 0, y: -1.2) }
}

extension View {
    /// `contact` + `ambient` as view shadows, for views (not fills) that rest on the housing.
    /// Keep these numbers in step with the two tokens above.
    func restingShadow() -> some View {
        shadow(color: .black.opacity(0.17), radius: 1, x: 0, y: 1.5)
            .shadow(color: .black.opacity(0.10), radius: 12, x: 0, y: 9)
    }
}

extension ShapeStyle {
    /// A raised plastic surface: highlight on top edge, falloff at the bottom.
    func raised() -> some ShapeStyle {
        shadow(Light.lipHighlight).shadow(Light.lipFalloff)
    }

    /// A recessed surface lit by `Light`.
    func recessed() -> some ShapeStyle {
        shadow(Light.recessShade).shadow(Light.recessBounce)
    }

    /// The deeper well used by the home gauge.
    func well() -> some ShapeStyle {
        shadow(Light.wellShade).shadow(Light.wellBounce)
    }
}
