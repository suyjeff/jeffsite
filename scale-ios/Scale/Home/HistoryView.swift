import SwiftUI

/// The Logs sheet (owner, round 2): every weight, presented as a sheet that morphs
/// out of the history button, with a grabber and a Liquid Glass close button so the
/// way out is obvious. The sort options live here, next to the list they order.
struct HistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("sort") private var sort: LogSort = .newest

    var body: some View {
        NavigationStack {
            HistoryView()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark", role: .close) {
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Picker("Sort", selection: $sort) {
                                ForEach(LogSort.allCases) { option in
                                    Label(option.title, systemImage: option.systemImage)
                                        .tag(option)
                                }
                            }
                            .pickerStyle(.inline)
                        } label: {
                            Label("Sort", systemImage: "arrow.up.arrow.down")
                        }
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: sort)
    }
}

/// Every reading ever logged (owner's note on the top-left history button).
/// Date orders are grouped by month; weight orders are one flat list, because
/// month headers between a heaviest-first list would just interrupt it.
struct HistoryView: View {
    @Environment(WeightStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("unit") private var unit: WeightUnit = .pounds
    @AppStorage("sort") private var sort: LogSort = .newest

    var body: some View {
        let entries = sort.sorted(store.entries)

        List {
            switch sort {
            case .newest, .oldest:
                ForEach(monthSections(entries), id: \.month) { section in
                    Section {
                        ForEach(section.entries) { entry in
                            row(entry)
                        }
                    } header: {
                        Text(TimestampFormat.month(section.month))
                    }
                }
            case .heaviest, .lightest:
                ForEach(entries) { entry in
                    row(entry)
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
            if entries.isEmpty {
                ContentUnavailableView(
                    "No weights yet",
                    systemImage: "scalemass",
                    description: Text("Tap Log on the home screen to add your first weight.")
                )
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0), value: entries)
        .navigationTitle("History")  // the same name as the button that opens it
        .navigationBarTitleDisplayMode(.large)
    }

    private func row(_ entry: WeightEntry) -> some View {
        LogRow(entry: entry, unit: unit, stamp: .full)
            .listRowBackground(Color.clear)
            .deletesEntry(entry, from: store)
    }

    private struct MonthSection {
        let month: Date
        var entries: [WeightEntry]
    }

    /// Consecutive runs of the same calendar month, keeping the sorted order.
    private func monthSections(_ entries: [WeightEntry]) -> [MonthSection] {
        let calendar = Calendar.current
        var sections: [MonthSection] = []
        for entry in entries {
            let month = calendar.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
            if sections.last?.month == month {
                sections[sections.count - 1].entries.append(entry)
            } else {
                sections.append(MonthSection(month: month, entries: [entry]))
            }
        }
        return sections
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        HistorySheet()
    }
    .environment(WeightStore.preview)
}
