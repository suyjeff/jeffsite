import Observation
import SwiftUI

/// The tab bar's items: three sections and +.
enum AppTab: Hashable, CaseIterable, Identifiable {
    case scale, fast, log
    /// The + at the bar's trailing end. Never selected: choosing it opens a sheet.
    case compose

    var id: Self { self }

    static var sections: [AppTab] { [.scale, .fast, .log] }

    var title: String {
        switch self {
        case .scale: "Scale"
        case .fast: "Fast"
        case .log: "Log"
        case .compose: "New"
        }
    }

    /// The tab's icon (`Assets.xcassets/tab.*`); filled when it's the current tab.
    func icon(selected: Bool) -> String {
        let name = switch self {
        case .scale: "tab.scale"
        case .fast: "tab.fast"
        case .log: "tab.log"
        case .compose: "tab.plus"
        }
        return selected && self != .compose ? name + ".fill" : name
    }
}

/// The sheets the app presents.
enum AppSheet: Identifiable, Hashable {
    case scale
    /// The timer: a new fast, or the running one to change. `fromDial` when opened
    /// by tapping Fast home's timer, which it then zooms out of.
    case fast(FastSheet.Mode, fromDial: Bool = false)

    var id: String {
        switch self {
        case .scale: "scale"
        case .fast(.new, _): "fast"
        case .fast(.edit, _): "fast-edit"
        }
    }

    /// The `matchedTransitionSource` the sheet zooms out of, if any. Sheets opened
    /// from + slide up: the system tab bar can't be a zoom source.
    var zoomSource: String? {
        switch self {
        case .scale: nil
        case let .fast(_, fromDial): fromDial ? "fastDial" : nil
        }
    }
}

/// App-wide navigation state: the current section and the sheet on screen.
@MainActor
@Observable
final class AppModel {
    var tab: AppTab = .scale
    var sheet: AppSheet?
    /// + on Log asks which log to add to.
    var choosesNewEntry = false
    /// Bumped when a fast is confirmed: Fast home hides its shading, behind the sheet.
    var fastStarts = 0
    /// Bumped as that sheet goes: the timer sounds and the clock's shading sweeps in.
    var fastWindUps = 0
}
