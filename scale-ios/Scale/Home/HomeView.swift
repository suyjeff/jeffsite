import Combine
import SwiftUI
import UIKit

/// The main view (Figma 10:1121): the range gauge, low · avg · high, the most
/// recent readings, and three Liquid Glass controls — History (top left), the
/// range / units / sort menu (top right) and Log (bottom right, the only
/// red-orange control on the screen).
struct HomeView: View {
    @Environment(WeightStore.self) private var store

    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("range") private var range: StatsRange = .month
    @AppStorage("sort") private var sort: LogSort = .newest

    @State private var path: [Route] = []
    @State private var isLogging = false
    /// "Now" for the range window. Refreshed when the app comes forward, at midnight
    /// and when a weight is logged, so a week-old reading leaves the 1W range on time.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    /// The weight confirmed on the scale, added once the sheet has zoomed away.
    @State private var pending: (kilograms: Double, date: Date)?
    @Namespace private var transitions

    /// How many readings the home log shows; History has the rest.
    static let recentCount = 8

    enum Route: Hashable {
        case history
    }

    private enum TransitionID: Hashable {
        case history, log
    }

    var body: some View {
        let stats = WeightStats(entries: store.entries(in: range, now: now))
        let recent = sort.sorted(Array(store.entries.prefix(Self.recentCount)))

        NavigationStack(path: $path) {
            List {
                Section {
                    RangeGauge(
                        stats: stats,
                        unit: unit,
                        range: range,
                        restingWeight: store.latest?.value(in: unit) ?? unit.firstRunWeight
                    )
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 6, trailing: 16))

                    StatsStrip(stats: stats, unit: unit)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 18, trailing: 16))
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listSectionSeparator(.hidden)

                Section {
                    if recent.isEmpty {
                        Text("No weights yet. Tap Log to add your first.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.inkSecondary)
                            .listRowSeparator(.hidden)
                    } else {
                        ForEach(recent) { entry in
                            LogRow(entry: entry, unit: unit)
                                .deletesEntry(entry, from: store)
                        }
                    }
                } header: {
                    Text("Log")
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                        .textCase(nil)
                }
                .listRowBackground(Color.clear)
                .listSectionSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background { surround }
            .animation(.spring(duration: 0.45, bounce: 0), value: recent)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .safeAreaBar(edge: .bottom) { logButton }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .history:
                    HistoryView()
                        .navigationTransition(.zoom(sourceID: TransitionID.history, in: transitions))
                }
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
        .sensoryFeedback(.selection, trigger: sort)
    }

    /// Adds the logged weight in view: the row drops into the log, the stats roll
    /// and the red line glides to the new average, after the sheet has landed.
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
                path.append(.history)
            } label: {
                Label("History", systemImage: "clock.arrow.circlepath")
            }
        }
        .matchedTransitionSource(id: TransitionID.history, in: transitions)

        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Section("Range") {
                    Picker("Range", selection: $range) {
                        ForEach(StatsRange.allCases) { option in
                            Text(option.shortTitle)
                                .accessibilityLabel(option.title)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.palette)
                }

                Section("Units") {
                    Picker("Units", selection: $unit) {
                        Text("Pounds").tag(WeightUnit.pounds)
                        Text("Kilograms").tag(WeightUnit.kilograms)
                    }
                    .pickerStyle(.inline)
                }

                Section("Sort log") {
                    Picker("Sort log", selection: $sort) {
                        ForEach(LogSort.allCases) { option in
                            Label(option.title, systemImage: option.systemImage)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                }
            } label: {
                Label("Options", systemImage: "ellipsis")
            }
        }
    }

    private var logButton: some View {
        HStack {
            Spacer()
            Button {
                isLogging = true
            } label: {
                Label("Log", systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 4)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .tint(Palette.signal)
            .matchedTransitionSource(id: TransitionID.log, in: transitions)
            .accessibilityHint("Opens the scale to log a weight.")
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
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
