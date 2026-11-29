import SwiftUI

/// The scale: Figma's housing with a clear cover over a rotating printed dial.
///
/// Two layers (Figma 10:1146): the housing, cover and red index line never move;
/// only the dial beneath turns, with the weight and, very slightly, with the
/// device's lean. The housing scales to the available width at Figma proportions.
struct ScaleGauge: View {
    let dial: DialModel
    let tilt: TiltSensor

    var body: some View {
        GeometryReader { proxy in
            let s = proxy.size.width / ScaleShell.frameSize.width
            ZStack(alignment: .topLeading) {
                housing(scale: s)
                window(scale: s)
                    .frame(
                        width: ScaleShell.windowRect.width * s,
                        height: ScaleShell.windowRect.height * s
                    )
                    .offset(x: ScaleShell.windowRect.minX * s, y: ScaleShell.windowRect.minY * s)
            }
            .onAppear { dial.setDrawingScale(s) }
            .onChange(of: s) { _, newValue in dial.setDrawingScale(newValue) }
        }
        .aspectRatio(ScaleShell.frameSize, contentMode: .fit)
        .allowsHitTesting(false)
    }

    // MARK: Housing

    /// Lip underside, then the raised lip on top of it (Figma 8:1024, 8:1025).
    private func housing(scale s: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ScaleShell.underside
                .fill(Palette.underside.shadow(Light.contact).shadow(Light.ambient))
                .plasticGrain(0.025)
                .frame(width: ScaleShell.undersideRect.width * s, height: ScaleShell.undersideRect.height * s)

            ScaleShell.lip
                .fill(Palette.body.raised())
                .plasticGrain(0.03)
                .frame(width: ScaleShell.lipRect.width * s, height: ScaleShell.lipRect.height * s)
                .offset(x: ScaleShell.lipRect.minX * s, y: ScaleShell.lipRect.minY * s)
        }
    }

    // MARK: Window

    /// Everything seen through the cover, then the cover itself.
    private func window(scale s: CGFloat) -> some View {
        let shape = ScaleShell.window
        return ZStack(alignment: .topLeading) {
            // The printed face the dial is on. Lit from above, so a touch brighter at the top.
            shape
                .fill(Palette.face)
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.55), location: 0),
                            .init(color: .white.opacity(0), location: 0.45),
                            .init(color: .black.opacity(0.035), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .clipShape(shape)
                }
                .plasticGrain(0.022)

            // The rotating dial.
            ScaleDial(position: dial.position, unit: dial.unit, lean: tilt.lean)
                .clipShape(shape)
                .id(dial.unit)
                .transition(.blurReplace)

            // The housing's lip shades the dial (Figma inner shadows, at half radius).
            Color.clear
                .innerShadow(shape, color: .black.opacity(0.30), radius: 2.25 * s, y: 3 * s)
                .innerShadow(shape, color: .white.opacity(0.85), radius: 0.7 * s, y: -1 * s)
                .overlay {
                    // The cover is thicker at the sides where it curves into the lip.
                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.07), location: 0),
                            .init(color: .black.opacity(0), location: 0.16),
                            .init(color: .black.opacity(0), location: 0.84),
                            .init(color: .black.opacity(0.07), location: 1),
                        ],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .clipShape(shape)
                }

            DialCover(shape: shape, scale: s, lean: tilt.lean, isHeld: dial.isHeld)

            // Figma stroke: 0.5 pt, inside, #6B6B6B at 45%.
            shape
                .strokeBorderCompat(Palette.faceEdge, lineWidth: 0.5 * s)
        }
    }
}

/// The clear cover over the window and the red index line printed on it.
/// Never moves; only the reflection on it drifts a little as the light would.
private struct DialCover: View {
    let shape: SVGPathShape
    let scale: CGFloat
    let lean: Double
    let isHeld: Bool

    var body: some View {
        let s = scale
        let windowWidth = ScaleShell.windowRect.width * s
        let indexX = (ScaleShell.indexX - ScaleShell.windowRect.minX) * s
        let indexHeight = (ScaleShell.indexBottom - ScaleShell.windowRect.minY) * s

        ZStack(alignment: .topLeading) {
            // Index line: printed on the underside of the cover, so it casts a soft
            // shadow onto the dial a hair below it. That gap is what sells the depth.
            Rectangle()
                .fill(Palette.index)
                .frame(width: ScaleShell.indexWidth * s, height: indexHeight)
                .shadow(color: .black.opacity(isHeld ? 0.34 : 0.26), radius: 1.1 * s, x: 0, y: 1.6 * s)
                .offset(x: indexX - ScaleShell.indexWidth * s / 2)

            // Specular reflection of the room light on the convex cover. It drifts
            // opposite the lean, a few points at most; the cover itself never moves.
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0)],
                        center: .center, startRadius: 0, endRadius: windowWidth * 0.34
                    )
                )
                .frame(width: windowWidth * 0.78, height: 70 * s)
                .blur(radius: 6 * s)
                .opacity(0.42)
                .offset(x: windowWidth * 0.11 - CGFloat(lean) * 5 * s, y: -18 * s)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipShape(shape)
                .blendMode(.screen)

            // The cover's molded edge catches the light along the top.
            shape
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.9), .white.opacity(0)],
                        startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.35)
                    ),
                    lineWidth: 1.4 * s
                )
                .padding(1.2 * s)
                .blendMode(.screen)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .compositingGroup()
    }
}

private extension Shape {
    /// A stroke kept entirely inside the shape, like Figma's "inside" alignment.
    func strokeBorderCompat(_ color: Color, lineWidth: CGFloat) -> some View {
        stroke(color, lineWidth: lineWidth * 2).clipShape(self)
    }
}
