import SwiftUI
import UIKit

/// The scale's home (Figma 10:1121, 20:38): a white plastic housing around the
/// range gauge, the black mat below it carrying low · avg · high and the recent
/// log, History at the top left and the range / units menu at the top right.
/// Weights are logged with + in the tab bar.
struct HomeView: View {
    @Environment(WeightStore.self) private var store
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("range") private var range: StatsRange = .month

    @State private var showsHistory = false
    /// "Now" for the range window. Refreshed when the app comes forward, at
    /// midnight and when a weight is logged, so a week-old reading leaves 1W on time.
    @State private var now = Date.now
    /// The reading the gauge is turned to and labeling, until the next touch.
    @State private var focus: RangeGauge.Readout?

    /// How many readings the home log shows; History has the rest.
    static let recentCount = 8

    var body: some View {
        let stats = WeightStats(entries: store.entries(in: range, now: now))
        // Always newest first: sorting lives with the full log in History.
        let recent = Array(store.entries.prefix(Self.recentCount))

        NavigationStack {
            ScrollView {
                Ledger(stats: stats, unit: unit, entries: recent, now: now, focus: focus, onFocus: turn(to:)) { entry in
                    store.delete(entry)
                }
                .padding(.horizontal, Housing.windowInset - Housing.side)  // flush with the collar's arms
                .padding(.top, 30)
                .padding(.bottom, 24)
                // Scoped here so a new row drops in without animating anything else.
                .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: recent)
            }
            .scrollBounceBehavior(.basedOnSize)
            .tucksTabBar(app, tab: .scale)
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { putFocusAway() }
            }
            // The housing stays put and the ledger slides under it, so the status bar
            // and toolbar always sit on white plastic, never on the dark mat.
            .safeAreaInset(edge: .top, spacing: 0) {
                RangeGauge(
                    stats: stats,
                    unit: unit,
                    range: range,
                    restingWeight: store.latest?.value(in: unit) ?? unit.firstRunWeight,
                    focus: $focus
                )
                .padding(.horizontal, Housing.windowInset)
                .padding(.top, Housing.top)
                .padding(.bottom, Housing.bottom)
                .background {
                    HousingCollar(windowRadius: RangeGauge.outerRadius)
                        .contentShape(Rectangle())
                        .onTapGesture { putFocusAway() }
                }
            }
            .background {
                BlackMat()
                    .onTapGesture { putFocusAway() }
            }
            // Things sit on the plastic itself: no bar backgrounds, no edge effects.
            .scrollEdgeEffectHidden(true, for: .top)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            // History slides up from the bottom like any sheet (owner, round 3).
            .sheet(isPresented: $showsHistory) {
                HistorySheet(kind: .weights)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
        .onChange(of: store.entries.count) { _, _ in
            // A weight was logged or deleted: the window moves to now, and a label
            // describing the old numbers goes away.
            now = .now
            putFocusAway()
        }
        .onChange(of: app.sheet) { _, sheet in if sheet != nil { putFocusAway() } }
        .onChange(of: app.tab) { _, _ in putFocusAway() }
        .onChange(of: range) { _, _ in putFocusAway() }
        .onChange(of: unit) { _, _ in putFocusAway() }
        .sensoryFeedback(.selection, trigger: range)
        // The scale sheet's keys make their own latch click; don't double it.
        .sensoryFeedback(.selection, trigger: unit) { _, _ in app.sheet == nil }
    }

    /// A value in the ledger was tapped: turn the gauge to it, or let go of it.
    private func turn(to readout: RangeGauge.Readout) {
        Feedback.shared.select()
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0)) {
            focus = focus == readout ? nil : readout
        }
    }

    private func putFocusAway() {
        guard focus != nil else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0)) {
            focus = nil
        }
    }

    // MARK: Pieces

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                putFocusAway()
                showsHistory = true
            } label: {
                Label("Weight log", systemImage: "clock.arrow.circlepath")
            }
            .accessibilityHint("Shows every weight you've logged.")
        }

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                // A submenu, so the five ranges read as a plain list with their full
                // names; the row shows the current choice as its subtitle.
                Picker(selection: $range) {
                    ForEach(StatsRange.allCases) { option in
                        Text(option.title).tag(option)
                    }
                } label: {
                    Text("Range")
                    Text(range.title)
                }
                .pickerStyle(.menu)

                Section("Units") {
                    Picker("Units", selection: $unit) {
                        Text("Pounds (lbs)").tag(WeightUnit.pounds)
                        Text("Kilograms (kg)").tag(WeightUnit.kilograms)
                    }
                    .pickerStyle(.inline)
                }
            } label: {
                Label("Options", systemImage: "ellipsis")
            }
        }
    }
}

#Preview {
    HomeView()
        .environment(WeightStore.preview)
        .environment(AppModel())
}

#Preview("Empty") {
    HomeView()
        .environment(WeightStore(previewEntries: []))
        .environment(AppModel())
}
