import SwiftUI

/// The numeral face: SF Pro Compressed, tall and narrow like the figures printed
/// on a mechanical scale's dial. Used on the dial, for the scale's reading, and for
/// low · avg · high, so a weight looks the same wherever it's printed.
nonisolated enum Numerals {
    static func font(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight).width(.compressed)
    }

    /// The same face scaled with Dynamic Type from a text style.
    static func font(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, weight: weight).width(.compressed)
    }
}
