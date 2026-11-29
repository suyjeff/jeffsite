import SwiftUI

/// One key light, above the device and a little in front of it. Every shadow and
/// highlight derives from these tokens, so the scale and the home gauge agree:
/// drop shadows fall straight down, top edges catch light, recesses are shaded
/// along their top inside edge and lit along the bottom.
nonisolated enum Light {
    // Raised parts (housing lip, keys): a tight contact shadow plus a soft, wide one.
    static let contactOpacity = 0.25, contactRadius: CGFloat = 1.4, contactY: CGFloat = 2
    static let ambientOpacity = 0.20, ambientRadius: CGFloat = 22, ambientY: CGFloat = 14

    static var contact: ShadowStyle { .drop(color: .black.opacity(contactOpacity), radius: contactRadius, x: 0, y: contactY) }
    static var ambient: ShadowStyle { .drop(color: .black.opacity(ambientOpacity), radius: ambientRadius, x: 0, y: ambientY) }

    static var lipHighlight: ShadowStyle { .inner(color: .white, radius: 0.55, x: 0, y: 1.1) }
    static var lipFalloff: ShadowStyle { .inner(color: .black.opacity(0.26), radius: 0.8, x: 0, y: -1.3) }

    // Recessed parts (dial window, display trays): the lip shades the top inside
    // edge softly and widely; light bounces back off the bottom inside edge.
    static let recessOpacity = 0.6, recessRadius: CGFloat = 5.6, recessY: CGFloat = 5.5
    static var recessShade: ShadowStyle { .inner(color: .black.opacity(recessOpacity), radius: recessRadius, x: 0, y: recessY) }
    static var recessBounce: ShadowStyle { .inner(color: .white.opacity(0.85), radius: 0.7, x: 0, y: -1) }

    /// The home gauge sits further back from its surface than the scale's window.
    static let wellOpacity = 0.68, wellRadius: CGFloat = 9, wellY: CGFloat = 10
}

extension View {
    /// `Light.contact` + `Light.ambient` as view shadows, for views that rest on a surface.
    func restingShadow() -> some View {
        shadow(color: .black.opacity(Light.contactOpacity), radius: Light.contactRadius, x: 0, y: Light.contactY)
            .shadow(color: .black.opacity(Light.ambientOpacity), radius: Light.ambientRadius, x: 0, y: Light.ambientY)
    }
}

extension ShapeStyle {
    /// A raised plastic surface: highlight on the top edge, falloff at the bottom.
    func raised() -> some ShapeStyle {
        shadow(Light.lipHighlight).shadow(Light.lipFalloff)
    }

    /// A recessed surface lit by `Light`.
    func recessed() -> some ShapeStyle {
        shadow(Light.recessShade).shadow(Light.recessBounce)
    }
}
