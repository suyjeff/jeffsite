import SwiftUI

/// The scale: Figma's housing with a clear cover over a rotating printed dial.
///
/// Two layers (Figma 10:1146): the housing, cover and red index line never move;
/// only the dial beneath turns, with the weight and, very slightly, with the
/// device's lean. The housing scales to the available width at Figma proportions.
struct ScaleGauge: View {
    let dial: DialModel
    let tilt: TiltSensor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    /// Lip underside, then the raised lip on top of it (Figma 8:1024, 8:1025), both
    /// uniform offsets of the window so the lip is even all the way around.
    private func housing(scale s: CGFloat) -> some View {
        let underside = PathShape(path: ScaleShell.outline(outset: ScaleShell.undersideWidth, scale: s)
            .offsetBy(dx: 0, dy: ScaleShell.undersideDrop * s))
        let lip = PathShape(path: ScaleShell.outline(outset: ScaleShell.lipWidth, scale: s))
        return ZStack(alignment: .topLeading) {
            underside
                .fill(Palette.underside)
                .plasticGrain(0.025)
                // After the grain, so the shadow stays clean.
                .restingShadow()

            lip
                .fill(Palette.body.raised())
                .overlay {
                    // Form shading: the rim rolls away from the light toward the bottom.
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.02), location: 0),
                            .init(color: .clear, location: 0.5),
                            .init(color: .black.opacity(0.035), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .clipShape(lip)
                }
                .plasticGrain(0.03)
        }
        .frame(
            width: ScaleShell.frameSize.width * s,
            height: ScaleShell.frameSize.height * s,
            alignment: .topLeading
        )
    }

    // MARK: Window

    /// Everything seen through the cover, then the cover itself.
    private func window(scale s: CGFloat) -> some View {
        let shape = ScaleShell.window
        return ZStack(alignment: .topLeading) {
            // The printed face the dial is on.
            shape
                .fill(Palette.face)
                .overlay {
                    LinearGradient(
                        stops: [
                            // The lip shades the top of the face; light bounces up off the bottom.
                            .init(color: .black.opacity(0.05), location: 0),
                            .init(color: .black.opacity(0), location: 0.40),
                            .init(color: .white.opacity(0.25), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .clipShape(shape)
                }
                .plasticGrain(0.022)

            // The rotating dial. Observed in its own view: it is the only part of the
            // scale that changes per frame, so nothing else re-renders while it turns.
            TurningDial(dial: dial, tilt: tilt)
                .clipShape(shape)
                .id(dial.unit)
                .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))

            // The housing's lip shades the dial (Figma inner shadows, at half radius).
            Color.clear
                .innerShadow(shape, color: .black.opacity(Light.recessOpacity), radius: Light.recessRadius * s, y: Light.recessY * s)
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

            DialCover(shape: shape, scale: s, isHeld: dial.isHeld)

            // Figma stroke: 0.5 pt, inside, #6B6B6B at 45%.
            shape
                .strokeBorderCompat(Palette.faceEdge, lineWidth: 0.5 * s)
        }
    }
}

/// The clear cover over the window and the red index line printed on it. Never moves.
/// On a white face a broad specular sheen is invisible, so the cover is sold by its
/// molded edge catching the light and by the index line's shadow falling onto the dial.
/// Reads the dial's position and the tilt, and nothing else.
private struct TurningDial: View {
    let dial: DialModel
    let tilt: TiltSensor

    var body: some View {
        ScaleDial(position: dial.position, unit: dial.unit, lean: tilt.lean)
    }
}

private struct DialCover: View {
    let shape: SVGPathShape
    let scale: CGFloat
    let isHeld: Bool

    var body: some View {
        let s = scale
        let indexX = (ScaleShell.indexX - ScaleShell.windowRect.minX) * s
        let indexHeight = (ScaleShell.indexBottom - ScaleShell.windowRect.minY) * s

        ZStack(alignment: .topLeading) {
            // Index line: printed on the underside of the cover, so it casts a soft
            // shadow onto the dial a hair below it. That gap is what sells the depth.
            Rectangle()
                .fill(Palette.index)
                .frame(width: ScaleShell.indexWidth * s, height: indexHeight)
                // Held, the cover presses toward the dial and the line's shadow deepens
                // and spreads: the visible "it's engaged" for a hold that started off the dial.
                .shadow(
                    color: .black.opacity(isHeld ? 0.40 : 0.26),
                    radius: (isHeld ? 1.8 : 1.1) * s,
                    x: 0,
                    y: (isHeld ? 2.6 : 1.6) * s
                )
                .animation(.easeOut(duration: 0.12), value: isHeld)
                .offset(x: indexX - ScaleShell.indexWidth * s / 2)

            // The cover's molded edge catches the light along the top.
            shape
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.7), .white.opacity(0)],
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
