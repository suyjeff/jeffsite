import SwiftUI

/// The scale's housing, from the Figma frame "Scale shell · thin raised lip"
/// (node 8:1023, 370 × 228 pt).
///
/// The window is the exact Figma vector. The raised lip and its underside are *not*
/// the Figma vectors: those were drawn by hand and run thicker on some sides than
/// others. Both are built as uniform offsets of the window outline instead, so the
/// lip is the same width all the way around.
nonisolated enum ScaleShell {
    /// The Figma frame size. Everything is laid out in this space and scaled.
    static let frameSize = CGSize(width: 370, height: 228)

    /// Where each layer sits inside the frame (Figma x/y/w/h).
    static let windowRect = CGRect(x: 6, y: 6, width: 358, height: 211)

    /// Uniform lip width around the window, and how far the underside shows past it.
    static let lipWidth: CGFloat = 5
    static let undersideWidth: CGFloat = 6.25
    /// The underside sits a hair low: light from above shows more of it at the bottom.
    static let undersideDrop: CGFloat = 1

    /// The window outline in the housing's own coordinates at `scale`.
    static func windowPath(scale s: CGFloat) -> Path {
        window.path(in: CGRect(
            x: windowRect.minX * s, y: windowRect.minY * s,
            width: windowRect.width * s, height: windowRect.height * s
        ))
    }

    /// The window outline grown outward by `distance` points, evenly on every side:
    /// the window unioned with a round-joined stroke of twice that width.
    static func outline(outset distance: CGFloat, scale s: CGFloat) -> Path {
        let base = windowPath(scale: s)
        let ring = base.strokedPath(StrokeStyle(lineWidth: distance * 2 * s, lineCap: .round, lineJoin: .round))
        return base.union(ring)
    }

    /// The red index line (Figma 8:1027): x 185, 3 pt, from the window's top.
    static let indexX: CGFloat = 185
    /// Runs just past the bottom of the numeral under it (owner, round 3).
    static let indexBottom: CGFloat = 150
    static let indexWidth: CGFloat = 3

    /// "Recessed face" (8:1026), 358 × 211: the window the dial is seen through.
    static let window = SVGPathShape(
        size: CGSize(width: 358, height: 211),
        data: "M 18.442424242424245 25.951871657754012 C 60.75151515151516 6.770053475935828 123.67272727272729 0 176.83030303030304 0 C 236.4969696969697 0 297.2484848484849 6.770053475935828 337.38787878787883 25.951871657754012 C 351.49090909090916 32.721925133689844 356.91515151515154 44.00534759358289 356.91515151515154 62.05882352941177 L 358.00000000000006 147.81283422459893 C 358.00000000000006 166.99465240641712 352.5757575757576 177.14973262032086 337.38787878787883 183.9197860962567 C 292.90909090909093 203.1016042780749 234.32727272727277 211 177.91515151515154 211 C 119.33333333333334 211 62.92121212121212 203.1016042780749 20.612121212121213 185.048128342246 C 4.33939393939394 178.27807486631016 0 165.86631016042782 0 148.94117647058823 L 1.084848484848485 63.18716577540107 C 1.084848484848485 44.00534759358288 4.33939393939394 32.721925133689844 18.442424242424245 25.951871657754012 Z"
    )
}

/// A shape defined by absolute SVG path data (M, L, C, Z — all Figma exports here)
/// drawn at `size`, scaled to fill whatever rect it's given.
nonisolated struct SVGPathShape: Shape {
    let size: CGSize
    private let commands: [Command]

    init(size: CGSize, data: String) {
        self.size = size
        self.commands = Self.parse(data)
    }

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / size.width
        let sy = rect.height / size.height
        func p(_ point: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + point.x * sx, y: rect.minY + point.y * sy)
        }
        var path = Path()
        for command in commands {
            switch command {
            case let .move(to): path.move(to: p(to))
            case let .line(to): path.addLine(to: p(to))
            case let .curve(c1, c2, to): path.addCurve(to: p(to), control1: p(c1), control2: p(c2))
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    private enum Command: Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case curve(CGPoint, CGPoint, CGPoint)
        case close
    }

    private static func parse(_ data: String) -> [Command] {
        let tokens = data.split(whereSeparator: { $0 == " " || $0 == "," })
        var commands: [Command] = []
        var index = 0
        func number() -> CGFloat {
            defer { index += 1 }
            return CGFloat(Double(tokens[index]) ?? 0)
        }
        func point() -> CGPoint {
            let x = number()
            let y = number()
            return CGPoint(x: x, y: y)
        }
        while index < tokens.count {
            let token = tokens[index]
            index += 1
            switch token {
            case "M": commands.append(.move(point()))
            case "L": commands.append(.line(point()))
            case "C": commands.append(.curve(point(), point(), point()))
            case "Z", "z": commands.append(.close)
            default: break
            }
        }
        return commands
    }
}

/// A fixed, precomputed path as a shape (for the offset outlines above).
nonisolated struct PathShape: Shape {
    let path: Path

    func path(in rect: CGRect) -> Path { path }
}
