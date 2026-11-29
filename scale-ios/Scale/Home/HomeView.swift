import Combine
import SwiftUI
import UIKit

/// The main view (Figma 10:1121, 20:38): a white plastic housing around the range
/// gauge, the black mat below it carrying low · avg · high and the recent log, and
/// three Liquid Glass controls — History, the range / units menu, and Log (the only
/// red-orange control on the screen).
struct HomeView: View {
    @Environment(WeightStore.self) private var store

    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("range") private var range: StatsRange = .month

    @State private var isLogging = false
    @State private var showsHistory = false
    /// "Now" for the range window. Refreshed when the app comes forward, at midnight
    /// and when a weight is logged, so a week-old reading leaves the 1W range on time.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The weight confirmed on the scale, added once the sheet has morphed away.
    @State private var pending: (kilograms: Double, date: Date)?
    @Namespace private var logTransition

    /// How many readings the home log shows; History has the rest.
    static let recentCount = 8

    var body: some View {
        let stats = WeightStats(entries: store.entries(in: range, now: now))
        // Always newest first: sorting lives with the full log in History.
        let recent = Array(store.entries.prefix(Self.recentCount))

        NavigationStack {
            ScrollView {
                Ledger(stats: stats, unit: unit, entries: recent, now: now) { entry in
                    store.delete(entry)
                }
                .padding(.horizontal, Housing.windowInset - Housing.side)  // flush with the collar's arms
                .padding(.top, 30)
                .padding(.bottom, 24)
                // Scoped here so a new row drops in without animating anything else.
                .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0), value: recent)
            }
            .scrollBounceBehavior(.basedOnSize)
            // The housing stays put and the ledger slides under it, so the status bar
            // and toolbar always sit on white plastic, never on the dark mat.
            .safeAreaInset(edge: .top, spacing: 0) {
                RangeGauge(
                    stats: stats,
                    unit: unit,
                    range: range,
                    restingWeight: store.latest?.value(in: unit) ?? unit.firstRunWeight
                )
                .padding(.horizontal, Housing.windowInset)
                .padding(.top, Housing.top)
                .padding(.bottom, Housing.bottom)
                .background { HousingCollar(windowRadius: RangeGauge.wellRadius) }
            }
            .background { BlackMat() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            // History slides up from the bottom like any sheet (owner, round 3);
            // only Log morphs out of its button.
            .sheet(isPresented: $showsHistory) {
                HistorySheet()
            }
            .sheet(isPresented: $isLogging, onDismiss: commitPending) {
                ScaleSheet(latest: store.latest, unit: unit) { kilograms, date in
                    pending = (kilograms, date)
                }
                .navigationTransition(.zoom(sourceID: "log", in: logTransition))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
        .sensoryFeedback(.selection, trigger: range)
        // The scale sheet's keys make their own latch click; don't double it.
        .sensoryFeedback(.selection, trigger: unit) { _, _ in !isLogging }
    }

    /// Adds the logged weight in view: the row drops into the log, the stats roll
    /// and the red line glides to the new average, after the sheet has landed back
    /// in the Log button (`onDismiss` runs once the morph has finished).
    private func commitPending() {
        guard let pending else { return }
        self.pending = nil
        // The ledger and gauge animate it with their own scoped, Reduce Motion aware springs.
        now = .now
        store.add(kilograms: pending.kilograms, date: pending.date)
    }

    // MARK: Pieces

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                showsHistory = true
            } label: {
                Label("History", systemImage: "clock.arrow.circlepath")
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

        // Log lives in the bottom toolbar so the scale sheet morphs out of, and back
        // into, the glass button natively (a custom bar clipped it mid-zoom).
        ToolbarSpacer(.flexible, placement: .bottomBar)
        ToolbarItem(placement: .bottomBar) {
            Button {
                pending = nil  // never carry a weight over from an earlier sheet
                isLogging = true
            } label: {
                Label("Log", systemImage: "plus")
                    .labelStyle(.titleAndIcon)
                    .fontWeight(.semibold)
            }
            .buttonStyle(.glassProminent)
            .tint(Palette.signal)
            .accessibilityHint("Opens the scale to log a weight.")
        }
        .matchedTransitionSource(id: "log", in: logTransition)
    }
}

#Preview {
    HomeView()
        .environment(WeightStore.preview)
}

#Preview("Empty") {
    HomeView()
        .environment(WeightStore(previewEntries: []))
}
