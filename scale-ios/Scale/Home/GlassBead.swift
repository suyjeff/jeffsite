import SwiftUI

/// A shiny glass sphere, like the colored pins on the Braun bathroom scale in the
/// inspo. Lit by the app's one key light (above, a little to the left): a crisp
/// specular highlight up top, the body darkening toward its far edge, a bloom of
/// its own color where light passes through and gathers at the bottom, and a soft
/// contact shadow where it sits on the face.
struct GlassBead: View {
    let color: Color
    var diameter: CGFloat = 15
    var showsContactShadow = true

    var body: some View {
        let d = diameter
        ZStack {
            if showsContactShadow {
                Ellipse()
                    .fill(.black.opacity(0.30))
                    .frame(width: d * 0.86, height: d * 0.30)
                    .blur(radius: d * 0.09)
                    .offset(y: d * 0.50)
            }

            // Body: lit toward the top-left, falling off to a deep rim.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            color.mix(with: .white, by: 0.35),
                            color,
                            color.mix(with: .black, by: 0.45),
                        ],
                        center: UnitPoint(x: 0.38, y: 0.30),
                        startRadius: 0,
                        endRadius: d * 0.72
                    )
                )

            // Light refracted through the sphere gathers at the bottom, opposite the source.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [color.mix(with: .white, by: 0.55).opacity(0.75), .clear],
                        center: UnitPoint(x: 0.55, y: 0.86),
                        startRadius: 0,
                        endRadius: d * 0.42
                    )
                )

            // The room reflected along the bottom of the sphere: a faint curved rim light.
            Circle()
                .trim(from: 0.175, to: 0.325)
                .stroke(.white.opacity(0.38), style: StrokeStyle(lineWidth: d * 0.07, lineCap: .round))
                .padding(d * 0.07)
                .blur(radius: d * 0.03)

            // Specular highlight: small, crisp, an oval tilted toward the light.
            Ellipse()
                .fill(.white.opacity(0.97))
                .frame(width: d * 0.26, height: d * 0.17)
                .rotationEffect(.radians(-0.5))
                .blur(radius: d * 0.012)
                .offset(x: -d * 0.16, y: -d * 0.22)

            // A dark rim reads as the sphere's edge against a light face.
            Circle()
                .strokeBorder(.black.opacity(0.22), lineWidth: max(d * 0.04, 0.5))
        }
        .frame(width: d, height: d)
        .compositingGroup()
    }
}

/// A small glass dot, the same material as the beads on the gauge.
struct ColorDot: View {
    let color: Color
    var diameter: CGFloat = 8

    var body: some View {
        GlassBead(color: color, diameter: diameter, showsContactShadow: false)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 24) {
        GlassBead(color: Palette.lowMarker)
        GlassBead(color: Palette.highMarker)
        ColorDot(color: Palette.averageMarker)
    }
    .padding(40)
    .background(Palette.wellFace)
}
