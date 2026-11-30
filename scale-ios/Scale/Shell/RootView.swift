import SwiftUI

/// The app: three sections in the system's Liquid Glass tab bar, with + at its
/// trailing end in the app's red-orange. On Scale and Fast, + opens that
/// section's sheet; on Log it asks which. Scrolling down tucks the bar into the
/// current tab at the left, with + at the right (the system's minimize).
struct RootView: View {
    @Environment(WeightStore.self) private var weights
    @Environment(FastStore.self) private var fasts
    @AppStorage("unit") private var unit: WeightUnit = .pounds

    @State private var app = AppModel()
    /// What the tab bar shows as selected. + is snapped back off at once, so the
    /// bar never rests on it.
    @State private var selected: AppTab = .scale
    @State private var flight = DialFlight()
    @Namespace private var zoom
    /// The weight confirmed on the scale, added once the sheet has gone so the new
    /// row, the stats and the gauge animate in view.
    @State private var pendingWeight: (kilograms: Double, date: Date)?
    /// A fast was started in the sheet now closing.
    @State private var startedFast = false

    var body: some View {
        TabView(selection: $selected) {
            ForEach(AppTab.sections) { section in
                Tab(value: section) {
                    content(for: section)
                        // The bar sits over the black mat on every screen: dark glass.
                        .toolbarColorScheme(.dark, for: .tabBar)
                } label: {
                    Label(section.title, image: section.icon(selected: app.tab == section))
                }
            }
            Tab(value: AppTab.compose, role: .search) {
                Color.clear
            } label: {
                Label(newEntryTitle, image: AppTab.compose.icon(selected: false))
            }
        }
        // The un-darkened red-orange: the darker one is for white text on it, and
        // on dark glass this reads better (4.7:1 for the selected label).
        .tint(Palette.signalOnDark)
        .onChange(of: selected) { old, new in
            guard new == .compose else { return app.tab = new }
            selected = old
            Feedback.shared.select()
            switch old {
            case .scale: open(.scale)
            case .fast: open(.fast(.new))
            case .log, .compose: app.choosesNewEntry = true
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sensoryFeedback(.selection, trigger: app.tab)
        .confirmationDialog("New", isPresented: $app.choosesNewEntry, titleVisibility: .hidden) {
            Button("Log a weight") { app.sheet = .scale }
            Button(fasts.active == nil ? "Start a fast" : "Change fast") { open(.fast(.new)) }
        }
        .sheet(item: $app.sheet, onDismiss: sheetDismissed) { sheet in
            if let source = sheet.zoomSource {
                content(for: sheet).navigationTransition(.zoom(sourceID: source, in: zoom))
            } else {
                content(for: sheet)
            }
        }
        // A fast was started: as its sheet goes, the timer sounds its run of ticks
        // (wherever + was pressed) and Fast home sweeps its shading in.
        .onChange(of: app.sheet) { _, sheet in
            guard sheet == nil, startedFast else { return }
            startedFast = false
            Task { @MainActor in
                // After the confirm's thunk, as the clock is uncovered.
                try? await Task.sleep(for: .milliseconds(110))
                Feedback.shared.windUp()
                app.fastWindUps += 1
            }
        }
        .environment(app)
        .environment(flight)
        .environment(\.zoomNamespace, zoom)
    }

    private var newEntryTitle: String {
        switch app.tab {
        case .scale: "Log a weight"
        case .fast: fasts.active == nil ? "Start a fast" : "Change fast"
        case .log, .compose: "New"
        }
    }

    /// The timer opens on the running fast, if there is one, so + never quietly
    /// replaces it.
    private func open(_ sheet: AppSheet) {
        guard app.sheet == nil else { return }
        if case .fast(.new, let fromDial) = sheet, fasts.active != nil {
            app.sheet = .fast(.edit, fromDial: fromDial)
        } else {
            app.sheet = sheet
        }
    }

    @ViewBuilder
    private func content(for section: AppTab) -> some View {
        switch section {
        case .scale: HomeView()
        case .fast: FastHome()
        case .log, .compose: LogView()
        }
    }

    @ViewBuilder
    private func content(for sheet: AppSheet) -> some View {
        switch sheet {
        case .scale:
            ScaleSheet(latest: weights.latest, unit: unit) { kilograms, date in
                pendingWeight = (kilograms, date)
            }
        case .fast(.new, _):
            FastSheet(mode: .new, hours: fasts.suggestedHours, notifies: true) { hours, notifies in
                guard hours > 0 else { return }
                fasts.start(hours: hours, notifies: notifies)
                startedFast = true
                app.fastStarts += 1
            }
        case .fast(.edit, _):
            FastSheet(
                mode: .edit,
                hours: fasts.active?.remainingHours(at: .now) ?? 0,
                notifies: fasts.active?.notifies ?? true
            ) { hours, notifies in
                fasts.setRemaining(hours: hours, notifies: notifies)
            }
        }
    }

    private func sheetDismissed() {
        guard let pending = pendingWeight else { return }
        pendingWeight = nil
        weights.add(kilograms: pending.kilograms, date: pending.date)
    }
}

extension EnvironmentValues {
    /// The namespace the timer sheet zooms out of Fast home's dial in.
    @Entry var zoomNamespace: Namespace.ID?
}
