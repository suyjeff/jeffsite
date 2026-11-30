import SwiftUI

/// Every color in the app. The object is a sterile white appliance: neutral
/// plastics, black print, graphite keys, and one red-orange signal color
/// that marks the single thing to act on (the index line, Log, Confirm).
nonisolated enum Palette {
    // Plastics, from the Figma shell (8:1024–8:1026).
    /// The housing. Figma "Raised lip" 0.955.
    static let body = Color(white: 0.955)
    /// Glossy molded white plastic: a hair grayer than `body`, so its highlights read.
    static let plastic = Color(white: 0.925)
    /// The fast sheet's surface: the same plastic, warmed a touch toward the timer.
    static let plasticNeutral = Color(red: 0.925, green: 0.918, blue: 0.900)
    /// The page behind the housing; a hair darker so the housing reads as an object on it.
    static let surround = Color(white: 0.935)
    /// The underside of the lip that the light doesn't reach. Figma "Lip underside" 0.79.
    static let underside = Color(white: 0.79)
    /// The printed dial face seen through the window. Figma "Recessed face" 0.96.
    static let face = Color(white: 0.965)
    /// The home gauge's face: a step darker than the plastic around it, so the
    /// window reads as set back into the housing.
    static let wellFace = Color(white: 0.935)
    /// The hairline around the recessed face. Figma stroke #6B6B6B at 45%.
    static let faceEdge = Color(white: 0.42).opacity(0.45)

    // Print.
    /// Dial and log ink. Not pure black: printed ink on plastic is a deep warm gray.
    static let ink = Color(red: 0.102, green: 0.102, blue: 0.110)
    /// Secondary print: labels, timestamps, unit marks.
    static let inkSecondary = Color(red: 0.40, green: 0.40, blue: 0.42)  // ≥ 4.5:1 even on the darkest grain and leather crease

    /// Small print on the home gauge's face, under its frosted cover (5.3:1).
    static let gaugePrint = Color(white: 0.32)

    /// The one accent: Braun's knob orange pulled toward red. Darkened (same hue and
    /// saturation, HSV value 0.89×) from 0.937/0.290/0.161 so the white label on Log
    /// reaches 4.54:1, the WCAG minimum for 17 pt text.
    static let signal = Color(red: 0.835, green: 0.258, blue: 0.143)
    /// The same red-orange before darkening, for marks on dark glass (the tab bar).
    static let signalOnDark = Color(red: 0.937, green: 0.290, blue: 0.161)
    /// The index line is printed on the cover, so it is the same pigment, slightly deeper.
    static let index = Color(red: 0.902, green: 0.235, blue: 0.137)

    // Leathers.
    /// The scale sheet: an almost-white, very faintly warm hide.
    static let leather = Color(red: 0.953, green: 0.948, blue: 0.937)
    /// Home below the white housing: the black mat of the Braun bathroom scale.
    static let mat = Color(white: 0.075)

    // Home's weights + log section: flat dark gray on the mat. Contrast on `ledger`:
    // ledgerInk 11.7:1, ledgerInkSecondary 5.3:1.
    static let ledger = Color(white: 0.185)
    static let ledgerInk = Color(white: 0.94)
    static let ledgerInkSecondary = Color(white: 0.64)
    static let ledgerRule = Color.white.opacity(0.10)

    // Range markers: glass beads on the home gauge, like the colored pins on the Braun
    // bathroom scale in the inspo. The same colors mark the numbers below the gauge.
    static let lowMarker = Color(red: 0.149, green: 0.420, blue: 0.851)
    static let highMarker = Color(red: 0.137, green: 0.592, blue: 0.341)
    /// The average's dot matches the red line it sits under.
    static var averageMarker: Color { index }

    // Graphite keys (the lb / kg switch).
    static let keyTop = Color(white: 0.26)
    /// A latched key sits below the tray rim, in its shadow.
    static let keyTopLatched = Color(white: 0.16)
    static let keyTopLit = Color(white: 0.34)
    static let keySide = Color(white: 0.12)

    // Fasting (owner, round 4: "a greener teal here as the accent"). White on
    // `teal` is 4.9:1, so the confirm check and the fast's + read like Log does.
    static let teal = Color(red: 0.04, green: 0.50, blue: 0.43)
    /// The kitchen timer's cream plastics, sampled from the owner's photo: the
    /// printed face, the raised disc the knob sits on, and the knob.
    static let timerCream = Color(red: 0.957, green: 0.902, blue: 0.761)
    /// Where the light lands on the cream, and where it rolls away at an edge.
    static let timerFaceLight = Color(red: 0.984, green: 0.945, blue: 0.839)
    static let timerFaceEdge = Color(red: 0.918, green: 0.851, blue: 0.690)
    static let timerDisc = Color(red: 0.965, green: 0.915, blue: 0.785)
    static let timerKnob = Color(red: 0.962, green: 0.912, blue: 0.778)
    /// The cream's own shadow color: warm, never gray.
    static let timerShade = Color(red: 0.36, green: 0.28, blue: 0.10)
    /// Print on the cream: the reference's green, leaned toward the app's teal (5.6:1).
    static let timerInk = Color(red: 0.17, green: 0.42, blue: 0.31)
    /// The wall clock's face, and the shades of a running fast on it: the part
    /// already done is a faint teal, the part still to go a step darker.
    static let clockFace = Color(red: 0.984, green: 0.972, blue: 0.940)
    static let fastDone = teal.opacity(0.11)
    static let fastLeft = teal.opacity(0.20)
    static let clockHand = Color(white: 0.22)

    // The clock's display window.
    static let lcdGlass = Color(red: 0.118, green: 0.129, blue: 0.122)
    static let lcdSegment = Color(red: 0.84, green: 0.93, blue: 0.86)
}
