import SwiftUI

/// Which log a list shows.
enum LogKind: String, CaseIterable, Identifiable {
    case weights, fasts

    var id: Self { self }

    var title: String {
        switch self {
        case .weights: "Weights"
        case .fasts: "Fasts"
        }
    }

    /// The name of the full list, also on the button that opens it.
    var logTitle: String {
        switch self {
        case .weights: "Weight log"
        case .fasts: "Fast log"
        }
    }
}

/// The Log tab (owner, round 4): both histories in one place, a system segmented
/// control at the top to move between weights and fasts, and a simple sort.
struct LogView: View {
    @Environment(AppModel.self) private var app
    @AppStorage("logKind") private var kind: LogKind = .weights

    var body: some View {
        NavigationStack {
            LogList(kind: kind)
                // Each log keeps its own list (and scroll position starts fresh).
                .id(kind)
                .tucksTabBar(app, tab: .log)
                .navigationTitle("Log")
                .navigationBarTitleDisplayMode(.large)
                .safeAreaBar(edge: .top) {
                    Picker("Log", selection: $kind) {
                        ForEach(LogKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { SortMenu(kind: kind) }
                }
        }
        .sensoryFeedback(.selection, trigger: kind)
    }
}

/// A home screen's history button opens its own log as a sheet that slides up,
/// with a grabber and a Liquid Glass close button.
struct HistorySheet: View {
    let kind: LogKind
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LogList(kind: kind)
                .navigationTitle(kind.logTitle)
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark", role: .close) {
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) { SortMenu(kind: kind) }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

/// The sort options for a log, next to the list they order.
private struct SortMenu: View {
    let kind: LogKind
    @AppStorage("sort") private var weightSort: LogSort = .newest
    @AppStorage("fastSort") private var fastSort: FastSort = .newest

    var body: some View {
        Menu {
            switch kind {
            case .weights:
                Picker("Sort", selection: $weightSort) {
                    ForEach(LogSort.allCases) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                }
                .pickerStyle(.inline)
            case .fasts:
                Picker("Sort", selection: $fastSort) {
                    ForEach(FastSort.allCases) { Label($0.title, systemImage: $0.systemImage).tag($0) }
                }
                .pickerStyle(.inline)
            }
        } label: {
            Label("Sort", systemImage: "arrow.up.arrow.down")
        }
        .sensoryFeedback(.selection, trigger: weightSort)
        .sensoryFeedback(.selection, trigger: fastSort)
    }
}

/// Every weight or every finished fast. Date orders are grouped by month; value
/// orders are one flat list, because month headers between a heaviest-first list
/// would just interrupt it.
struct LogList: View {
    let kind: LogKind

    @Environment(WeightStore.self) private var weights
    @Environment(FastStore.self) private var fasts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("sort") private var weightSort: LogSort = .newest
    @AppStorage("fastSort") private var fastSort: FastSort = .newest

    var body: some View {
        List {
            switch kind {
            case .weights:
                let entries = weightSort.sorted(weights.entries)
                sections(entries, byMonth: weightSort == .newest || weightSort == .oldest, date: \.date) { entry in
                    LogRow(entry: entry, unit: unit, stamp: .full)
                        .deletesEntry { weights.delete(entry) }
                }
            case .fasts:
                let entries = fastSort.sorted(fasts.finished)
                sections(entries, byMonth: fastSort == .newest || fastSort == .oldest, date: \.start) { fast in
                    LogRow(fast: fast, stamp: .full)
                        .deletesEntry { fasts.delete(fast) }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background {
            Rectangle()
                .fill(Palette.surround)
                .plasticGrain(0.03)
                .ignoresSafeArea()
        }
        .overlay {
            if isEmpty {
                switch kind {
                case .weights:
                    ContentUnavailableView("No weights yet", systemImage: "scalemass",
                                           description: Text("Tap + on Scale to log your first weight."))
                case .fasts:
                    ContentUnavailableView("No fasts yet", systemImage: "stopwatch",
                                           description: Text("Tap + on Fast to start your first fast."))
                }
            }
        }
        .animation(Motion.settling(reduceMotion), value: weights.entries)
        .animation(Motion.settling(reduceMotion), value: fasts.entries)
        // A new sort moves the rows to their places instead of reprinting the list.
        .animation(Motion.settling(reduceMotion), value: weightSort)
        .animation(Motion.settling(reduceMotion), value: fastSort)
    }

    private var isEmpty: Bool {
        switch kind {
        case .weights: weights.entries.isEmpty
        case .fasts: fasts.finished.isEmpty
        }
    }

    @ViewBuilder
    private func sections<Item: Identifiable, Row: View>(
        _ items: [Item], byMonth: Bool, date: KeyPath<Item, Date>, @ViewBuilder row: @escaping (Item) -> Row
    ) -> some View {
        if byMonth {
            ForEach(Self.months(items, date: date)) { section in
                Section {
                    ForEach(section.items) { item in
                        row(item).listRowBackground(Color.clear)
                    }
                } header: {
                    Text(TimestampFormat.month(section.month))
                }
            }
        } else {
            ForEach(items) { item in
                row(item).listRowBackground(Color.clear)
            }
        }
    }

    private struct MonthSection<Item>: Identifiable {
        let month: Date
        var items: [Item]
        var id: Date { month }
    }

    /// Consecutive runs of the same calendar month, keeping the sorted order.
    private static func months<Item>(_ items: [Item], date: KeyPath<Item, Date>) -> [MonthSection<Item>] {
        let calendar = Calendar.current
        var sections: [MonthSection<Item>] = []
        for item in items {
            let day = item[keyPath: date]
            let month = calendar.dateInterval(of: .month, for: day)?.start ?? day
            if sections.last?.month == month {
                sections[sections.count - 1].items.append(item)
            } else {
                sections.append(MonthSection(month: month, items: [item]))
            }
        }
        return sections
    }
}

#Preview("Log") {
    LogView()
        .environment(WeightStore.preview)
        .environment(FastStore.preview)
        .environment(AppModel())
}
