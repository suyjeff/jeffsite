import Observation
import SwiftUI

/// The three sections in the tab bar.
enum AppTab: Hashable, CaseIterable, Identifiable {
    case scale, fast, log

    var id: Self { self }

    var title: String {
        switch self {
        case .scale: "Scale"
        case .fast: "Fast"
        case .log: "Log"
        }
    }

    /// SF Symbols with true outline and fill states: outline in the bar, filled
    /// when it's the current tab.
    func symbol(selected: Bool) -> String {
        let name = switch self {
        case .scale: "scalemass"
        case .fast: "stopwatch"
        case .log: "list.bullet.clipboard"
        }
        return selected ? name + ".fill" : name
    }

    /// The sheet + opens on this tab. Log has no +.
    var compose: AppSheet? {
        switch self {
        case .scale: .scale
        case .fast: .fast(.new)
        case .log: nil
        }
    }
}

/// The sheets the app presents, each zooming out of the control that opened it.
enum AppSheet: Identifiable, Hashable {
    case scale
    /// The timer: a new fast, or the running one to change. `fromDial` when opened
    /// by tapping Fast home's timer, which it then zooms out of instead of +.
    case fast(FastSheet.Mode, fromDial: Bool = false)

    var id: String {
        switch self {
        case .scale: "scale"
        case .fast(.new, _): "fast"
        case .fast(.edit, _): "fast-edit"
        }
    }

    /// +'s color for this sheet: red-orange for the scale, teal for the fast.
    var tint: Color {
        switch self {
        case .scale: Palette.signal
        case .fast: Palette.teal
        }
    }

    /// The `matchedTransitionSource` the sheet zooms out of and back into.
    var zoomSource: String {
        switch self {
        case .scale: "plus"
        case let .fast(_, fromDial): fromDial ? "fastDial" : "plus"
        }
    }
}

/// App-wide navigation state: the current tab, the sheet on screen, and whether
/// scrolling has tucked the tab bar away.
@MainActor
@Observable
final class AppModel {
    var tab: AppTab = .scale {
        didSet {
            guard tab != oldValue else { return }
            isMinimized = false
            needsSync = true
        }
    }
    var sheet: AppSheet?
    /// Follows the system bar's `.onScrollDown`: scrolling down tucks it into the
    /// current tab, scrolling up or reaching the top opens it. + moves with it.
    private(set) var isMinimized = false
    /// Bumped when a fast is confirmed: Fast home hides its shading, behind the sheet.
    var fastStarts = 0
    /// Bumped as that sheet goes: the timer sounds and the clock's shading sweeps in.
    var fastWindUps = 0

    @ObservationIgnored private var anchor: CGFloat = 0
    @ObservationIgnored private var last: CGFloat = 0
    @ObservationIgnored private var direction: CGFloat = 0
    /// Set when the tab changes: the next offset comes from a different scroll view.
    @ObservationIgnored private var needsSync = true

    /// Fed by every tab's scroll view (`.tucksTabBar`). A direction has to hold for
    /// `travel` points before the bar changes, so a jittery stop doesn't flap it.
    func scrolled(to offset: CGFloat, travel: CGFloat = 24) {
        defer { last = offset }
        if needsSync {
            needsSync = false
            anchor = offset
            direction = 0
            return
        }
        if offset < 8 {
            setMinimized(false)
            anchor = offset
            return
        }
        let step = offset - last
        guard step != 0 else { return }
        let heading: CGFloat = step > 0 ? 1 : -1
        if heading != direction {
            direction = heading
            anchor = last
        }
        let travelled = offset - anchor
        if travelled > travel { setMinimized(true) } else if travelled < -travel { setMinimized(false) }
    }

    func setMinimized(_ value: Bool) {
        if isMinimized != value { isMinimized = value }
    }
}

extension View {
    /// Reports this scroll view's offset so + can move with the tab bar as it tucks
    /// away while reading and comes back on the way up.
    func tucksTabBar(_ app: AppModel) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            app.scrolled(to: offset)
        }
    }
}
