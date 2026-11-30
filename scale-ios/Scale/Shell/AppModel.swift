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

    /// The tab's icon (`Assets.xcassets/tab.*`); filled when it's the current tab.
    func icon(selected: Bool) -> String {
        let name = switch self {
        case .scale: "tab.scale"
        case .fast: "tab.fast"
        case .log: "tab.log"
        }
        return selected ? name + ".fill" : name
    }

    /// The sheet + opens on this tab, and its color. Log has no +.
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
    /// Scrolling down tucks the bar into the current tab's circle; scrolling up,
    /// or reaching the top, brings it back.
    var isMinimized = false

    @ObservationIgnored private var anchor: CGFloat = 0
    /// Set when the tab changes: the next offset comes from a different scroll view.
    @ObservationIgnored private var needsSync = true
    @ObservationIgnored private var last: CGFloat = 0
    @ObservationIgnored private var direction: CGFloat = 0

    /// Fed by every tab's scroll view (`.tucksTabBar`). A direction has to hold
    /// for `travel` points before the bar changes, so a jittery stop doesn't flap it.
    func scrolled(to offset: CGFloat, travel: CGFloat = 28) {
        defer { last = offset }
        if needsSync {
            needsSync = false
            anchor = offset
            direction = 0
            return
        }
        if offset < 12 {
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
    /// Reports this scroll view's offset so the tab bar can tuck away while
    /// reading and come back on the way up.
    func tucksTabBar(_ app: AppModel) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            app.scrolled(to: offset)
        }
    }
}
