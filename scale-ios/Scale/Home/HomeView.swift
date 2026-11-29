import Combine
import SwiftUI
import UIKit

/// The main view (Figma 10:1121): the range gauge, low · avg · high, the most
/// recent readings, and three Liquid Glass controls — History (top left), the
/// range / units menu (top right) and Log (bottom right, the only red-orange
/// control on the screen).
struct HomeView: View {
    @Environment(WeightStore.self) private var store

    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("range") private var range: StatsRange = .month
    @AppStorage("sort") private var sort: LogSort = .newest

    @State private var isLogging = false
    @State private var showsHistory = false
    /// "Now" for the range window. Refreshed when the app comes forward, at midnight
    /// and when a weight is logged, so a week-old reading leaves the 1W range on time.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    /// The weight confirmed on the scale, added once the sheet has morphed away.
    @State private var pending: (kilograms: Double, date: Date)?
    @Namespace private var transitions

    /// How many readings the home log shows; History has the rest.
    static let recentCount = 8

    private enum TransitionID: Hashable {
        case history, log
    }

    var body: some View {
        let stats = WeightStats(entries: store.entries(in: range, now: now))
        // Always newest first: the sort now lives with the full log in the Logs sheet.
        let recent = Array(store.entries.prefix(Self.recentCount))

        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    RangeGauge(
                        stats: stats,
                        unit: unit,
                        range: range,
                        restingWeight: store.latest?.value(in: unit) ?? unit.firstRunWeight
                    )

                    StatsStrip(stats: stats, unit: unit)
                        .padding(.top, 28)

                    LogWell(entries: recent, unit: unit, now: now) { entry in
                        withAnimation(.spring(duration: 0.35, bounce: 0)) {
                            store.delete(entry)
                        }
                    }
                        .padding(.top, 22)
                        // Scoped here so a new row drops in without animating anything else.
                        .animation(.spring(duration: 0.45, bounce: 0), value: recent)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background { surround }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(isPresented: $showsHistory) {
                HistorySheet()
                    .navigationTransition(.zoom(sourceID: TransitionID.history, in: transitions))
            }
            .sheet(isPresented: $isLogging, onDismiss: commitPending) {
                ScaleSheet(latest: store.latest, unit: unit) { kilograms, date in
                    pending = (kilograms, date)
                }
                .navigationTransition(.zoom(sourceID: TransitionID.log, in: transitions))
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
        withAnimation(.spring(duration: 0.5, bounce: 0)) {
            now = .now
            store.add(kilograms: pending.kilograms, date: pending.date)
        }
    }

    // MARK: Pieces

    private var surround: some View {
        Rectangle()
            .fill(Palette.surround)
            .plasticGrain(0.03)
            .ignoresSafeArea()
    }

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
        .matchedTransitionSource(id: TransitionID.history, in: transitions)

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                // A submenu, so the five ranges read as a plain list with their full
                // names; the row shows the current choice as its subtitle.
                Picker(selection: $range) {
                    ForEach(StatsRange.allCases) { option in
                        Text(option.title).tag(option)
                    }
                } label: {
                    Label("Range", systemImage: "calendar")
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
        // into, the glass button natively. Inside a custom `safeAreaBar` the button was
        // clipped by the bar during the zoom and re-laid out at another size.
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
        .matchedTransitionSource(id: TransitionID.log, in: transitions)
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
