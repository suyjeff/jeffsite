import SwiftUI

/// Home's recent log, set into the housing as an inset well of light-gray leather
/// (owner, round 2): slightly rounded, shaded along its top inside edge by the same
/// single key light as everything else, with the "Log" header printed inside it.
/// Rows are separated by engraved grooves (a dark hairline over a light one).
struct LogWell: View {
    let entries: [WeightEntry]
    let unit: WeightUnit
    /// "Now" from Home, so "Today" / "Yesterday" turn over at midnight.
    let now: Date
    /// Removes a mistaken entry (long-press a row → Delete; History also swipes).
    let onDelete: (WeightEntry) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let cornerRadius: CGFloat = 18

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            Text("Log")
                .font(.headline)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 16)
                .padding(.top, 15)
                .padding(.bottom, 4)

            if entries.isEmpty {
                Text("No weights yet. Tap Log to add your first.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkOnWell)
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        VStack(spacing: 0) {
                            if index > 0 { Groove() }
                            LogRow(entry: entry, unit: unit, now: now, secondary: Palette.inkOnWell)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        onDelete(entry)
                                    }
                                }
                        }
                        // A new row drops in; a deleted one just fades (exits are smaller than enters).
                        .transition(
                            .asymmetric(
                                insertion: reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -6)),
                                removal: .opacity
                            )
                        )
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            shape
                .fill(Palette.logWell)
                .leatherTexture(0.03, cellSize: 2.8)
        }
        // The housing's edge shades the top of the recess; light bounces off its floor.
        .innerShadow(shape, color: .black.opacity(0.22), radius: 3, y: 3)
        .innerShadow(shape, color: .white.opacity(0.7), radius: 0.8, y: -1)
        .overlay {
            // The housing's lip just below the recess catches the light.
            shape
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.75)],
                        startPoint: UnitPoint(x: 0.5, y: 0.6), endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .padding(-0.5)
                .allowsHitTesting(false)
        }
    }
}

/// An engraved separator: a dark hairline with a light one right below it.
private struct Groove: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(.black.opacity(0.09)).frame(height: 0.5)
            Rectangle().fill(.white.opacity(0.45)).frame(height: 0.5)
        }
        .padding(.horizontal, 16)  // inset evenly, so grooves stop short of both walls
        .accessibilityHidden(true)
    }
}

#Preview {
    LogWell(entries: Array(WeightStore.preview.entries.prefix(5)), unit: .pounds, now: .now) { _ in }
        .padding()
        .background(Palette.surround)
}
