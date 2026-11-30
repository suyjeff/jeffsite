import SwiftUI

/// The app: three sections in the system's Liquid Glass tab bar (icons only, dark
/// glass over the black mat), with the floating + over it: red-orange on Scale,
/// teal on Fast, not on Log. Scrolling down tucks the bar into the current tab at
/// the left and + drops into its row at the right (the owner's video).
struct RootView: View {
    @Environment(WeightStore.self) private var weights
    @Environment(FastStore.self) private var fasts
    @AppStorage("unit") private var unit: WeightUnit = .pounds

    @State private var app = AppModel()
    @State private var flight = DialFlight()
    @Namespace private var zoom
    /// The weight confirmed on the scale, added once the sheet has gone so the new
    /// row, the stats and the gauge animate in view.
    @State private var pendingWeight: (kilograms: Double, date: Date)?
    /// A fast was started in the sheet now closing.
    @State private var startedFast = false

    var body: some View {
        TabView(selection: $app.tab) {
            ForEach(AppTab.allCases) { section in
                Tab(value: section) {
                    content(for: section)
                        // The bar sits over the black mat on every screen: dark glass.
                        .toolbarColorScheme(.dark, for: .tabBar)
                        // Whether the system has tucked the bar, where it can be seen.
                        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { inset in
                            app.barInsetChanged(inset)
                        }
                } label: {
                    // Icons only (owner); the title stays for VoiceOver and the Large
                    // Content Viewer. The bar fills every symbol by default; this keeps
                    // the outline until the name itself says .fill.
                    Label(section.title, systemImage: section.symbol(selected: app.tab == section))
                        .labelStyle(.iconOnly)
                        .environment(\.symbolVariants, .none)
                }
            }
        }
        // The un-darkened red-orange: the darker one is for white text on it, and
        // on dark glass this one reads better.
        .tint(Palette.signalOnDark)
        .tabBarMinimizeBehavior(.onScrollDown)
        .sensoryFeedback(.selection, trigger: app.tab)
        .overlay {
            FloatingPlusLayer(app: app, zoom: zoom)
        }
        .sheet(item: $app.sheet, onDismiss: sheetDismissed) { sheet in
            content(for: sheet)
                .navigationTransition(.zoom(sourceID: sheet.zoomSource, in: zoom))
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

    @ViewBuilder
    private func content(for section: AppTab) -> some View {
        switch section {
        case .scale: HomeView()
        case .fast: FastHome()
        case .log: LogView()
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
