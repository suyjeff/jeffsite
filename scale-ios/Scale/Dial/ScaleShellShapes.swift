import SwiftUI

/// The scale's housing, traced from the Figma frame "Scale shell · thin raised lip"
/// (node 8:1023, 370 × 228 pt). Paths are the exact Figma vector data; each shape
/// scales from its Figma size into whatever rect it is given.
nonisolated enum ScaleShell {
    /// The Figma frame size. Everything is laid out in this space and scaled.
    static let frameSize = CGSize(width: 370, height: 228)

    /// Where each layer sits inside the frame (Figma x/y/w/h).
    static let undersideRect = CGRect(x: 0, y: 0, width: 370, height: 225)
    static let lipRect = CGRect(x: 1.25, y: 1.25, width: 367.5, height: 222.5)
    static let windowRect = CGRect(x: 6, y: 6, width: 358, height: 211)

    /// The red index line (Figma 8:1027): x 185, from the window's top to y 115.5, 3 pt.
    static let indexX: CGFloat = 185
    static let indexBottom: CGFloat = 115.5
    static let indexWidth: CGFloat = 3

    /// "Lip underside" (8:1024), 370 × 225.
    static let underside = SVGPathShape(
        size: CGSize(width: 370, height: 225),
        data: "M 24 24 C 61 7 125 0 183 0 C 244 0 305 8 345 25 C 364 33 370 47 370 66 L 369 160 C 369 181 363 192 345 200 C 300 218 242 225 184 225 C 125 225 66 217 25 199 C 6 191 0 179 0 158 L 1 67 C 1 47 6 33 24 24 Z"
    )

    /// "Raised lip" (8:1025), 367.5 × 222.5.
    static let lip = SVGPathShape(
        size: CGSize(width: 367.5, height: 222.5),
        data: "M 23.83783783783784 23.733333333333334 C 60.58783783783784 6.922222222222224 124.15540540540542 0 181.76351351351352 0 C 242.35135135135135 0 302.93918918918916 7.911111111111111 342.6689189189189 24.72222222222222 C 361.5405405405405 32.63333333333333 367.5 46.477777777777774 367.5 65.26666666666667 L 366.5067567567567 158.22222222222223 C 366.5067567567567 178.98888888888888 360.5472972972973 189.86666666666667 342.6689189189189 197.77777777777777 C 297.97297297297297 215.57777777777778 240.36486486486484 222.5 182.75675675675674 222.5 C 124.15540540540539 222.5 65.55405405405405 214.5888888888889 24.83108108108108 196.7888888888889 C 5.95945945945946 188.8777777777778 0 177.01111111111112 0 156.24444444444444 L 0.9932432432432432 66.25555555555556 C 0.9932432432432432 46.47777777777778 5.95945945945946 32.63333333333333 23.83783783783784 23.733333333333334 Z"
    )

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
