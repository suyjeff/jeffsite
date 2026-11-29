import SwiftUI

/// Seven-segment glyphs, drawn rather than set in a font, so the unlit segments
/// can show faintly behind the lit ones the way they do on a real display
/// (the Rowenta time-o-mat's "88:88" ghost in the inspo).
nonisolated enum SevenSegment {
    /// Segments a…g, clockwise from the top, then the middle bar.
    struct Segments: OptionSet, Sendable {
        let rawValue: UInt8
        static let a = Segments(rawValue: 1 << 0)  // top
        static let b = Segments(rawValue: 1 << 1)  // top right
        static let c = Segments(rawValue: 1 << 2)  // bottom right
        static let d = Segments(rawValue: 1 << 3)  // bottom
        static let e = Segments(rawValue: 1 << 4)  // bottom left
        static let f = Segments(rawValue: 1 << 5)  // top left
        static let g = Segments(rawValue: 1 << 6)  // middle
        static let all: Segments = [.a, .b, .c, .d, .e, .f, .g]
    }

    static func segments(for character: Character) -> Segments {
        switch character {
        case "0": [.a, .b, .c, .d, .e, .f]
        case "1": [.b, .c]
        case "2": [.a, .b, .g, .e, .d]
        case "3": [.a, .b, .g, .c, .d]
        case "4": [.f, .g, .b, .c]
        case "5": [.a, .f, .g, .c, .d]
        case "6": [.a, .f, .g, .e, .c, .d]
        case "7": [.a, .b, .c]
        case "8": .all
        case "9": [.a, .b, .c, .d, .f, .g]
        case "-": [.g]
        default: []
        }
    }

    /// The outline of every segment for a digit cell of `size`, slanted like a
    /// real display (about 6°). Each segment is a hexagon with pointed ends.
    static func path(for segments: Segments, in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let t = max(w * 0.17, 1)  // stroke thickness
        let gap = t * 0.16
        let slant = h * 0.1
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            // Shear: the top of the cell leans right.
            CGPoint(x: rect.minX + x + slant * (1 - y / h) - slant / 2, y: rect.minY + y)
        }
        func horizontal(_ y: CGFloat) -> Path {
            var path = Path()
            let x0 = t / 2 + gap
            let x1 = w - t / 2 - gap
            path.move(to: p(x0, y))
            path.addLine(to: p(x0 + t / 2, y - t / 2))
            path.addLine(to: p(x1 - t / 2, y - t / 2))
            path.addLine(to: p(x1, y))
            path.addLine(to: p(x1 - t / 2, y + t / 2))
            path.addLine(to: p(x0 + t / 2, y + t / 2))
            path.closeSubpath()
            return path
        }
        func vertical(_ x: CGFloat, _ y0: CGFloat, _ y1: CGFloat) -> Path {
            var path = Path()
            let top = y0 + gap
            let bottom = y1 - gap
            path.move(to: p(x, top))
            path.addLine(to: p(x + t / 2, top + t / 2))
            path.addLine(to: p(x + t / 2, bottom - t / 2))
            path.addLine(to: p(x, bottom))
            path.addLine(to: p(x - t / 2, bottom - t / 2))
            path.addLine(to: p(x - t / 2, top + t / 2))
            path.closeSubpath()
            return path
        }
        let top = t / 2
        let middle = h / 2
        let bottom = h - t / 2
        let left = t / 2
        let right = w - t / 2

        var path = Path()
        if segments.contains(.a) { path.addPath(horizontal(top)) }
        if segments.contains(.g) { path.addPath(horizontal(middle)) }
        if segments.contains(.d) { path.addPath(horizontal(bottom)) }
        if segments.contains(.f) { path.addPath(vertical(left, top, middle)) }
        if segments.contains(.b) { path.addPath(vertical(right, top, middle)) }
        if segments.contains(.e) { path.addPath(vertical(left, middle, bottom)) }
        if segments.contains(.c) { path.addPath(vertical(right, middle, bottom)) }
        return path
    }
}

/// A run of seven-segment characters. Digits, "-", ":" (two dots) and "." (one low dot);
/// a space is a blank digit cell.
struct SegmentText: View {
    let text: String
    var digitSize = CGSize(width: 10, height: 18)
    var spacing: CGFloat = 3.2
    var lit = Palette.lcdSegment
    var brightness: Double = 1

    var body: some View {
        Canvas { context, size in
            var x: CGFloat = 0
            let h = digitSize.height
            let dot = max(digitSize.width * 0.2, 1.6)
            for character in text {
                switch character {
                case ":", ".":
                    var dots = Path()
                    let cx = x + dot / 2 + 0.5
                    if character == ":" {
                        dots.addEllipse(in: CGRect(x: cx - dot / 2, y: h * 0.28 - dot / 2, width: dot, height: dot))
                    }
                    dots.addEllipse(in: CGRect(x: cx - dot / 2 - (character == "." ? h * 0.05 : 0), y: h * 0.72 - dot / 2 + (character == "." ? h * 0.23 : 0), width: dot, height: dot))
                    context.fill(dots, with: .color(lit.opacity(brightness)))
                    x += dot + 1 + spacing
                default:
                    let cell = CGRect(x: x, y: 0, width: digitSize.width, height: h)
                    // Ghost of every segment, then the lit ones over it.
                    context.fill(SevenSegment.path(for: .all, in: cell), with: .color(lit.opacity(0.07)))
                    let on = SevenSegment.segments(for: character)
                    if !on.isEmpty {
                        context.fill(SevenSegment.path(for: on, in: cell), with: .color(lit.opacity(brightness)))
                    }
                    x += digitSize.width + spacing
                }
            }
        }
        .frame(width: Self.width(of: text, digitSize: digitSize, spacing: spacing), height: digitSize.height)
        // Phosphor bloom: lit segments glow faintly into the glass.
        .shadow(color: lit.opacity(0.45 * brightness), radius: 2.2)
        .accessibilityHidden(true)
    }

    static func width(of text: String, digitSize: CGSize, spacing: CGFloat) -> CGFloat {
        let dot = max(digitSize.width * 0.2, 1.6)
        let total = text.reduce(CGFloat(0)) { sum, character in
            sum + ((character == ":" || character == ".") ? dot + 1 + spacing : digitSize.width + spacing)
        }
        return max(total - spacing, 0)
    }
}
