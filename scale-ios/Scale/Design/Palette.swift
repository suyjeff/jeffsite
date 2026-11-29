import SwiftUI

/// Every color in the app. The object is a sterile white appliance: neutral
/// plastics, black print, graphite keys, and one red-orange signal color
/// that marks the single thing to act on (the index line, Log, Confirm).
nonisolated enum Palette {
    // Plastics, from the Figma shell (8:1024–8:1026).
    /// The housing. Figma "Raised lip" 0.955.
    static let body = Color(white: 0.955)
    /// The page behind the housing; a hair darker so the housing reads as an object on it.
    static let surround = Color(white: 0.935)
    /// The underside of the lip that the light doesn't reach. Figma "Lip underside" 0.79.
    static let underside = Color(white: 0.79)
    /// The printed dial face seen through the window. Figma "Recessed face" 0.96.
    static let face = Color(white: 0.965)
    /// The home gauge's well: a step darker than the bezel so it reads as a
    /// frosted window set into the housing, like the radio dial in the inspo.
    static let wellFace = Color(white: 0.945)
    /// The hairline around the recessed face. Figma stroke #6B6B6B at 45%.
    static let faceEdge = Color(white: 0.42).opacity(0.45)

    // Print.
    /// Dial and log ink. Not pure black: printed ink on plastic is a deep warm gray.
    static let ink = Color(red: 0.102, green: 0.102, blue: 0.110)
    /// Secondary print: labels, timestamps, unit marks.
    static let inkSecondary = Color(red: 0.42, green: 0.42, blue: 0.44)
    /// Tertiary print: legends silk-screened on the housing. The same gray as
    /// secondary print (4.6:1 on the housing); hierarchy comes from size and weight,
    /// since a lighter gray fails text contrast.
    static let inkTertiary = Color(red: 0.42, green: 0.42, blue: 0.44)

    /// The one accent: Braun's knob orange pulled toward red. Darkened (same hue and
    /// saturation, HSV value 0.89×) from 0.937/0.290/0.161 so the white label on Log
    /// reaches 4.54:1, the WCAG minimum for 17 pt text.
    static let signal = Color(red: 0.835, green: 0.258, blue: 0.143)
    /// The index line is printed on the cover, so it is the same pigment, slightly deeper.
    static let index = Color(red: 0.902, green: 0.235, blue: 0.137)

    // Leathers.
    /// The scale sheet: an almost-white, very faintly warm hide.
    static let leather = Color(red: 0.953, green: 0.948, blue: 0.937)
    /// Home's log well: the same hide a few shades darker, set into the housing.
    static let logWell = Color(red: 0.872, green: 0.868, blue: 0.858)

    /// Home's low · avg · high plate: light brushed aluminum (lighter than the dark
    /// panel in the reference, so the print stays easy to read).
    static let aluminum = Color(red: 0.812, green: 0.816, blue: 0.824)

    // Range markers: glass beads on the home gauge, like the colored pins on the Braun
    // bathroom scale in the inspo. The same colors mark the numbers below the gauge.
    static let lowMarker = Color(red: 0.149, green: 0.420, blue: 0.851)
    static let highMarker = Color(red: 0.137, green: 0.592, blue: 0.341)
    /// The average's dot matches the red line it sits under.
    static var averageMarker: Color { index }

    /// Labels engraved into the aluminum plate: 5.1:1 on its darkest brushing.
    static let engraved = Color(red: 0.30, green: 0.30, blue: 0.315)
    /// Secondary print inside the darker log well (timestamps, units): 4.9:1 on
    /// its darkest grain, where `inkSecondary` would only reach 3.6:1.
    static let inkOnWell = Color(red: 0.34, green: 0.34, blue: 0.355)

    // Graphite keys (the lb / kg switch).
    static let keyTop = Color(white: 0.235)
    /// A latched key sits below the tray rim, in its shadow.
    static let keyTopLatched = Color(white: 0.135)
    static let keyTopLit = Color(white: 0.31)
    static let keySide = Color(white: 0.12)
    static let keyLegend = Color(white: 0.86)

    // The clock's display window.
    static let lcdGlass = Color(red: 0.118, green: 0.129, blue: 0.122)
    static let lcdSegment = Color(red: 0.84, green: 0.93, blue: 0.86)
}
