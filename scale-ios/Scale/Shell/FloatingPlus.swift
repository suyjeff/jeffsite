import SwiftUI

/// Where the floating + sits relative to the system tab bar (owner's video): above
/// the bar's right end while the bar is open; dropped into the bar's row, at the
/// right, once scrolling has tucked the bar into its current tab at the left.
///
/// The system doesn't publish its bar's frame or its tucked state, so the bar's
/// metrics here are the iOS 26 iPhone bar's, and `AppModel.isMinimized` follows the
/// same rule the bar's `.onScrollDown` does (down tucks, up or the top opens).
enum FloatingPlus {
    static let size: CGFloat = 56
    /// The system bar on iPhone, open and tucked.
    static let barHeight: CGFloat = 62
    static let tuckedBar: CGFloat = 48
    static let margin: CGFloat = 25
    /// + floats this far above the open bar.
    static let lift: CGFloat = 14

    /// From the screen's bottom edge to the bar's bottom.
    static func barBottom(safeArea: CGFloat) -> CGFloat {
        safeArea > 0 ? safeArea - 9 : 12
    }

    /// From the screen's bottom edge to +'s bottom.
    static func bottom(safeArea: CGFloat, minimized: Bool) -> CGFloat {
        let bar = barBottom(safeArea: safeArea)
        return minimized ? bar + (tuckedBar - size) / 2 : bar + barHeight + lift
    }
}

/// The floating + over the tab bar, moving with it as it tucks and opens.
struct FloatingPlusLayer: View {
    @Bindable var app: AppModel
    let zoom: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            PlusButton(app: app, zoom: zoom)
                .padding(.trailing, FloatingPlus.margin)
                .padding(.bottom, FloatingPlus.bottom(safeArea: proxy.safeAreaInsets.bottom, minimized: app.isMinimized))
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottomTrailing)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        // The bar tucks with a quick, slightly springy glide; + rides with it. A tab
        // switch doesn't animate: the system swaps the page at once, and so does +.
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.18), value: app.isMinimized)
    }
}

/// + : opens the current tab's sheet, in its color (red-orange on Scale, teal on
/// Fast). Press and hold to choose either: a swell builds under the finger, then
/// the menu blooms out of the button with a firm pop. Slide onto a choice and let
/// go to pick it, or let go and tap one. Not shown on Log.
struct PlusButton: View {
    @Bindable var app: AppModel
    let zoom: Namespace.ID

    @Environment(FastStore.self) private var fasts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glass
    @State private var isPressing = false
    @State private var isMenuOpen = false
    @State private var highlighted: AppSheet?
    /// The finger slid off before the press armed: it's not a tap any more.
    @State private var slidOff = false
    @State private var armTask: Task<Void, Never>?
    /// Resets when the system cancels the touch, so a hold can't bloom with no finger down.
    @GestureState private var isTouching = false

    private struct Choice: Identifiable {
        let title: String
        let sheet: AppSheet
        var id: String { title }
    }

    private var choices: [Choice] {
        [Choice(title: "Scale", sheet: .scale),
         Choice(title: fasts.active == nil ? "Fast" : "Change fast", sheet: .fast(.new))]
    }

    private static let menuWidth: CGFloat = 168
    private static let rowHeight: CGFloat = 50
    private static let menuGap: CGFloat = 10

    var body: some View {
        // The menu and + share one glass container, so the menu blooms out of the
        // button as one liquid shape and sinks back into it.
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .trailing, spacing: Self.menuGap) {
                if isMenuOpen {
                    menu
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .glassEffectID("menu", in: glass)
                }
                if let compose = app.tab.compose {
                    button(tint: compose.tint)
                }
            }
        }
        .frame(width: FloatingPlus.size, height: FloatingPlus.size, alignment: .bottomTrailing)
        .background {
            // While the menu is open, a tap anywhere else closes it.
            if isMenuOpen {
                Color.black.opacity(0.001)
                    .frame(width: 4000, height: 4000)
                    .onTapGesture { close() }
            }
        }
        .onChange(of: app.tab) { _, _ in if isMenuOpen { close() } }
        .onChange(of: isTouching) { _, touching in
            guard !touching, isPressing else { return }
            armTask?.cancel()
            isPressing = false
            Feedback.shared.cancelCharge()
        }
    }

    private func button(tint: Color) -> some View {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: FloatingPlus.size, height: FloatingPlus.size)
            .contentShape(.circle)
            // Interactive glass gives the press its own response; nothing else shrinks it.
            .glassEffect(.regular.tint(tint).interactive(), in: .circle)
            .glassEffectID("plus", in: glass)
            .matchedTransitionSource(id: "plus", in: zoom)
            .gesture(pressGesture)
            .accessibilityLabel(app.tab == .fast ? (fasts.active == nil ? "Start a fast" : "Change this fast") : "Log a weight")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(app.tab.compose) }
            .accessibilityAction(named: "Log a weight") { open(.scale) }
            .accessibilityAction(named: fasts.active == nil ? "Start a fast" : "Change this fast") { open(.fast(.new)) }
    }

    private var menu: some View {
        VStack(spacing: 0) {
            ForEach(choices) { choice in
                Button {
                    open(choice.sheet)
                } label: {
                    Text(choice.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18)
                        .frame(height: Self.rowHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowStyle(isHighlighted: highlighted == choice.sheet))
            }
        }
        .padding(.vertical, 6)
        .frame(width: Self.menuWidth)
        // The rows are measured for slide-to-choose; the largest text sizes would clip.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
    }

    /// A row lights under the finger, whether pressed or slid onto: in at once,
    /// out gently.
    private struct MenuRowStyle: ButtonStyle {
        let isHighlighted: Bool

        func makeBody(configuration: Configuration) -> some View {
            let lit = configuration.isPressed || isHighlighted
            configuration.label
                .background {
                    Capsule()
                        .fill(Color.primary.opacity(lit ? 0.09 : 0))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                }
                .animation(.easeOut(duration: lit ? 0.08 : 0.16), value: lit)
        }
    }

    /// One gesture for tap, hold and slide-to-choose.
    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                if !isPressing {
                    isPressing = true
                    slidOff = false
                    if isMenuOpen {
                        // Pressing + again puts the menu away.
                        slidOff = true
                        close()
                        return
                    }
                    Feedback.shared.charge()
                    armTask = Task { @MainActor in
                        try? await Task.sleep(for: .seconds(FeedbackTuning.chargeDuration))
                        guard !Task.isCancelled, isPressing, !slidOff else { return }
                        bloom()
                    }
                    return
                }
                if isMenuOpen {
                    let choice = self.choice(at: value.location)
                    if choice != highlighted {
                        highlighted = choice
                        if choice != nil { Feedback.shared.select() }
                    }
                } else if !slidOff, hypot(value.translation.width, value.translation.height) > 16 {
                    slidOff = true
                    armTask?.cancel()
                    Feedback.shared.cancelCharge()
                }
            }
            .onEnded { _ in
                armTask?.cancel()
                isPressing = false
                if isMenuOpen {
                    // Released on a choice: take it. Elsewhere: the menu stays for a tap.
                    if let highlighted { open(highlighted) }
                } else if !slidOff {
                    Feedback.shared.cancelCharge()
                    Feedback.shared.select()
                    open(app.tab.compose)
                }
            }
    }

    /// Which menu row a point (in the button's space) is over. The menu sits
    /// above the button, right edges aligned.
    private func choice(at point: CGPoint) -> AppSheet? {
        let right = FloatingPlus.size
        guard point.x <= right + 12, point.x >= right - Self.menuWidth - 12 else { return nil }
        let menuBottom = -Self.menuGap - 6
        let rows = choices
        let rowsTop = menuBottom - Self.rowHeight * CGFloat(rows.count)
        guard point.y < menuBottom, point.y >= rowsTop else { return nil }
        let row = Int((point.y - rowsTop) / Self.rowHeight)
        return rows.indices.contains(row) ? rows[row].sheet : nil
    }

    private func bloom() {
        Feedback.shared.bloom()
        highlighted = nil
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.38, bounce: 0.28)) {
            isMenuOpen = true
        }
    }

    private func close() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.28, bounce: 0)) {
            isMenuOpen = false
            highlighted = nil
        }
    }

    /// Opens a sheet. The timer opens on the running fast, if there is one, so +
    /// never quietly replaces it.
    private func open(_ sheet: AppSheet?) {
        if isMenuOpen { close() }
        guard var sheet, app.sheet == nil else { return }
        if case .fast(.new, _) = sheet, fasts.active != nil { sheet = .fast(.edit) }
        app.sheet = sheet
    }
}
