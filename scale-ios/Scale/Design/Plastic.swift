import SwiftUI

/// Glossy molded plastic, lit by the app's one key light (above, a little to the
/// left), after the owner's references: the enamel of the Junghans clock and the
/// cream timer. A gloss reads on white plastic through contrast, so the surface is
/// a touch gray in its body and the light does the rest:
/// - form shading: brighter at the top, falling off toward the bottom, and rolling
///   into shade at every edge, so the part looks molded and rounded;
/// - a broad soft glare where the light lands, and a softbox reflection, a bright
///   streak, down the left side (a fainter one on the right);
/// - a crisp rim highlight along the top edges;
/// - no grain and no offscreen flattening: housings draw far above their frames
///   (behind the bars), and a shader or a drawing group would clip them to it,
///   which is what showed as a gray band at the top. Gloss hides texture anyway.
struct GlossyPlastic<S: Shape>: View {
    let shape: S
    var tone = Palette.plastic
    /// Where the softbox reflections sit, in unit points of the visible frame.
    var glare = UnitPoint(x: 0.24, y: 0.18)

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            shape
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: tone.mix(with: .white, by: 0.45), location: 0),
                            .init(color: tone, location: 0.55),
                            .init(color: tone.mix(with: .black, by: 0.09), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .overlay {
                    ZStack {
                        // Where the light lands.
                        Ellipse()
                            .fill(.white.opacity(0.7))
                            .frame(width: size.width * 0.85, height: size.height * 0.75)
                            .position(x: size.width * glare.x, y: size.height * glare.y)
                            .blur(radius: 26)
                        // The softbox, reflected down the left side, and a fainter one at the right.
                        Capsule()
                            .fill(.white.opacity(0.9))
                            .frame(width: 30, height: size.height * 0.5)
                            .rotationEffect(.degrees(-7))
                            .position(x: 30, y: size.height * (glare.y + 0.25))
                            .blur(radius: 9)
                        Capsule()
                            .fill(.white.opacity(0.5))
                            .frame(width: 20, height: size.height * 0.36)
                            .rotationEffect(.degrees(7))
                            .position(x: size.width - 24, y: size.height * (glare.y + 0.3))
                            .blur(radius: 8)
                        // The surface rolls away from the light at every edge.
                        shape
                            .stroke(.black.opacity(0.2), lineWidth: 24)
                            .blur(radius: 10)
                    }
                    .clipShape(shape)
                    .allowsHitTesting(false)
                }
                .overlay {
                    // The rim catches the light along the top.
                    shape.stroke(
                        LinearGradient(colors: [.white, .white.opacity(0.25), .white.opacity(0)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.4
                    )
                    .allowsHitTesting(false)
                }
        }
    }
}

/// A flat expanse of the same plastic, for a whole sheet: no edges to roll into,
/// just the light's falloff and a soft glare.
struct PlasticSurface: View {
    var tone = Palette.plasticNeutral

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [tone.mix(with: .white, by: 0.5), tone, tone.mix(with: .black, by: 0.05)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .overlay {
                    ZStack {
                        Ellipse()
                            .fill(.white.opacity(0.65))
                            .frame(width: size.width * 1.1, height: size.height * 0.45)
                            .position(x: size.width * 0.3, y: size.height * 0.16)
                            .blur(radius: 40)
                        Capsule()
                            .fill(.white.opacity(0.55))
                            .frame(width: 26, height: size.height * 0.45)
                            .rotationEffect(.degrees(-6))
                            .position(x: 20, y: size.height * 0.38)
                            .blur(radius: 12)
                    }
                    .allowsHitTesting(false)
                }
                .plasticGrain(0.016)
                .drawingGroup()
        }
        .ignoresSafeArea()
    }
}
