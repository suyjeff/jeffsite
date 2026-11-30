import SwiftUI

/// The app: three tabs under a Liquid Glass tab bar with +, and the two sheets
/// that zoom out of + (or, to change a running fast, out of Fast home's dial).
struct RootView: View {
    @Environment(WeightStore.self) private var weights
    @Environment(FastStore.self) private var fasts
    @AppStorage("unit") private var unit: WeightUnit = .pounds

    @State private var app = AppModel()
    @State private var flight = DialFlight()
    @Namespace private var zoom
    /// The weight confirmed on the scale, added once the sheet has zoomed away so
    /// the new row, the stats and the gauge animate in view.
    @State private var pendingWeight: (kilograms: Double, date: Date)?

    var body: some View {
        TabView(selection: $app.tab) {
            Tab(AppTab.scale.title, image: AppTab.scale.icon(selected: false), value: AppTab.scale) {
                HomeView().tabContent(.scale)
            }
            Tab(AppTab.fast.title, image: AppTab.fast.icon(selected: false), value: AppTab.fast) {
                FastHome().tabContent(.fast)
            }
            Tab(AppTab.log.title, image: AppTab.log.icon(selected: false), value: AppTab.log) {
                LogView().tabContent(.log)
            }
        }
        .overlay(alignment: .bottom) {
            GlassTabBar(app: app, zoom: zoom)
        }
        .sheet(item: $app.sheet, onDismiss: commitPendingWeight) { sheet in
            content(for: sheet)
                .navigationTransition(.zoom(sourceID: sheet.zoomSource, in: zoom))
        }
        .environment(app)
        .environment(flight)
        .environment(\.zoomNamespace, zoom)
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

    private func commitPendingWeight() {
        guard let pending = pendingWeight else { return }
        pendingWeight = nil
        weights.add(kilograms: pending.kilograms, date: pending.date)
    }
}

private struct TabContent: ViewModifier {
    let tab: AppTab

    func body(content: Content) -> some View {
        content
            // The system bar is replaced by `GlassTabBar`; content keeps clear of it.
            .toolbarVisibility(.hidden, for: .tabBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear.frame(height: TabBarMetrics.contentInset(for: tab)).allowsHitTesting(false)
            }
    }
}

extension View {
    fileprivate func tabContent(_ tab: AppTab) -> some View { modifier(TabContent(tab: tab)) }
}

extension EnvironmentValues {
    /// The namespace sheets zoom out of, shared by + and Fast home's dial.
    @Entry var zoomNamespace: Namespace.ID?
}
