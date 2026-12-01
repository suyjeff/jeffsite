import SwiftUI

/// Every curve the app animates with. Springs carry velocity when interrupted;
/// bounce stays at 0 except where something physical overshoots.
nonisolated enum Motion {
    /// Data and state settling into place: ruler re-framing, numbers rolling, rows arriving.
    static let settle = Animation.spring(duration: 0.25, bounce: 0)
    /// A label or hint appearing or going.
    static let reveal = Animation.spring(duration: 0.3, bounce: 0)
    /// Something following a gesture home (the gauge's swipe, a seat).
    static let release = Animation.spring(duration: 0.45, bounce: 0)
    /// What Reduce Motion gets instead of movement: a short fade-like settle.
    static let reduced = Animation.easeOut(duration: 0.2)

    /// The strong ease-out, for things entering, leaving or swapping.
    static func easeOut(_ duration: Double) -> Animation {
        .timingCurve(0.23, 1, 0.32, 1, duration: duration)
    }

    /// `settle` or nothing, under Reduce Motion (for implicit `.animation`).
    static func settling(_ reduceMotion: Bool) -> Animation? { reduceMotion ? nil : settle }
    /// `reveal`, or `reduced` under Reduce Motion (for `withAnimation`).
    static func revealing(_ reduceMotion: Bool) -> Animation { reduceMotion ? reduced : reveal }
}
