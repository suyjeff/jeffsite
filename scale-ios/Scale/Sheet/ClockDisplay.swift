import SwiftUI

/// The date and time stamp: a small seven-segment display set into the housing,
/// a mini Rowenta time-o-mat (Figma 10:1115), the same height as the unit keys.
///
/// Tapping the date opens the system calendar; tapping the time opens the system
/// time wheel. Until the reading is edited, it shows the live time.
struct ClockDisplay: View {
    @Binding var date: Date
    /// When true the display follows the clock; editing either part freezes it.
    let isLive: Bool
    let onEdit: () -> Void

    @State private var showsDatePicker = false
    @State private var showsTimePicker = false

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let shown = isLive ? timeline.date : date
            VStack(spacing: 7) {
                HStack(spacing: 0) {
                    zone(
                        text: ClockFormat.dateDigits(shown),
                        legend: "date",
                        label: "Date, \(shown.formatted(.dateTime.month(.wide).day()))",
                        hint: "Changes the date",
                        isPresented: $showsDatePicker
                    ) {
                        DatePicker("Date", selection: dateBinding, in: ...Date.now, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .labelsHidden()
                            .frame(width: 320)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                    }

                    zone(
                        text: ClockFormat.timeDigits(shown),
                        legend: "time",
                        suffix: ClockFormat.dayPeriod(shown),
                        label: "Time, \(shown.formatted(date: .omitted, time: .shortened))",
                        hint: "Changes the time",
                        isPresented: $showsTimePicker
                    ) {
                        DatePicker("Time", selection: timeBinding, in: ...Date.now, displayedComponents: .hourAndMinute)
                            .datePickerStyle(.wheel)
                            .labelsHidden()
                            .frame(width: 260)
                            .padding(.horizontal, 8)
                    }
                }
                .padding(.horizontal, 3)
                .frame(height: KeyMetrics.faceHeight)  // same height as the unit keys
                .background { DisplayGlass() }
                .padding(KeyMetrics.trayInset)
                .background {
                    RoundedRectangle(cornerRadius: KeyMetrics.trayRadius, style: .continuous)
                        .fill(Palette.underside.opacity(0.55).recessed())
                }

                // Room for the legends, which hang under each zone (see `zone`).
                Color.clear.frame(height: 15)
            }
            .fixedSize()
        }
    }

    // MARK: Zones

    private func zone<PickerContent: View>(
        text: String,
        legend: String,
        suffix: String? = nil,
        label: String,
        hint: String,
        isPresented: Binding<Bool>,
        @ViewBuilder picker: @escaping () -> PickerContent
    ) -> some View {
        Button {
            isPresented.wrappedValue = true
        } label: {
            HStack(alignment: .lastTextBaseline, spacing: 2.5) {
                SegmentText(text: text, digitSize: CGSize(width: 11, height: 21), spacing: 3)
                if let suffix {
                    Text(suffix)
                        .font(.system(size: 10, weight: .bold).width(.condensed))
                        .foregroundStyle(Palette.lcdSegment.opacity(0.85))
                        .offset(y: 1)
                }
            }
            .padding(.horizontal, 6)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DisplayZoneStyle())
        .overlay(alignment: .bottom) {
            // Silk-screened under its own zone, like the lb / kg legends under the keys.
            Text(legend)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize()
                .alignmentGuide(.bottom) { $0[.top] - (KeyMetrics.trayInset + 7) }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
        .accessibilityLabel(label)
        .accessibilityHint(hint)
        .accessibilityShowsLargeContentViewer {
            Text(label)
        }
        .popover(isPresented: isPresented) {
            picker()
                .presentationCompactAdaptation(.popover)
        }
    }

    // MARK: Bindings

    /// The calendar changes the day and keeps the time of day.
    private var dateBinding: Binding<Date> {
        Binding(
            get: { isLive ? .now : date },
            set: { picked in
                let calendar = Calendar.current
                let base = isLive ? Date.now : date
                let time = calendar.dateComponents([.hour, .minute], from: base)
                let day = calendar.dateComponents([.year, .month, .day], from: picked)
                var merged = DateComponents()
                merged.year = day.year; merged.month = day.month; merged.day = day.day
                merged.hour = time.hour; merged.minute = time.minute
                commit(calendar.date(from: merged) ?? picked)
            }
        )
    }

    /// The wheel changes the time of day and keeps the day.
    private var timeBinding: Binding<Date> {
        Binding(
            get: { isLive ? .now : date },
            set: { picked in
                let calendar = Calendar.current
                let base = isLive ? Date.now : date
                let day = calendar.dateComponents([.year, .month, .day], from: base)
                let time = calendar.dateComponents([.hour, .minute], from: picked)
                var merged = DateComponents()
                merged.year = day.year; merged.month = day.month; merged.day = day.day
                merged.hour = time.hour; merged.minute = time.minute
                commit(calendar.date(from: merged) ?? picked)
            }
        )
    }

    /// A reading can't be logged in the future.
    private func commit(_ newDate: Date) {
        date = min(newDate, .now)
        onEdit()
    }
}

/// Smoked display glass: dark, slightly green, with a reflection across its top.
private struct DisplayGlass: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)
        shape
            .fill(
                Palette.lcdGlass
                    .shadow(.inner(color: .black.opacity(0.7), radius: 1.6, x: 0, y: 1.6))
                    .shadow(.inner(color: .white.opacity(0.10), radius: 0.5, x: 0, y: -0.6))
            )
            .overlay {
                // Smoked acrylic is matte: a soft falloff of room light across the top,
                // no hard gloss edge cutting through the digits.
                LinearGradient(
                    stops: [
                        .init(color: .white.opacity(0.07), location: 0),
                        .init(color: .white.opacity(0), location: 0.55),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .clipShape(shape)
                .allowsHitTesting(false)
            }
    }
}

/// Pressing a part of the display dims it, like a fingertip shading the glass.
private struct DisplayZoneStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Feedback.shared.select() }
            }
    }
}

/// Digits for a seven-segment display, in the reader's own order and clock.
nonisolated enum ClockFormat {
    static var uses12HourClock: Bool {
        (DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "h a").contains("a")
    }

    /// "11.29" (US) or "29.11" (most of the world). Segment displays have no slash.
    static func dateDigits(_ date: Date) -> String {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let template = DateFormatter.dateFormat(fromTemplate: "MMdd", options: 0, locale: .current) ?? "MM/dd"
        let monthFirst = (template.firstIndex(of: "M") ?? template.startIndex) < (template.firstIndex(of: "d") ?? template.endIndex)
        let m = String(format: "%2d", month)
        let d = String(format: "%02d", day)
        return monthFirst ? "\(m).\(d)" : "\(String(format: "%2d", day)).\(String(format: "%02d", month))"
    }

    /// " 7:30" or "19:30". A blank leading cell keeps the display from shifting.
    static func timeDigits(_ date: Date) -> String {
        let calendar = Calendar.current
        var hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        if uses12HourClock {
            hour = hour % 12
            if hour == 0 { hour = 12 }
            return String(format: "%2d:%02d", hour, minute)
        }
        return String(format: "%02d:%02d", hour, minute)
    }

    /// "AM"/"PM" in the reader's language, or nil on a 24-hour clock.
    static func dayPeriod(_ date: Date) -> String? {
        guard uses12HourClock else { return nil }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "a"
        return formatter.string(from: date).uppercased()
    }
}
