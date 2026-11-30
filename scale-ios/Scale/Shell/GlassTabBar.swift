import SwiftUI

enum TabBarMetrics {
    static let height: CGFloat = 62
    static let margin: CGFloat = 20
    /// The bar tucked into the current tab's circle.
    static let collapsed: CGFloat = 54
    static let plus: CGFloat = 56
    /// + floats this far above the open bar.
    static let plusLift: CGFloat = 12
    /// What content keeps clear of above the safe area: the bar's overhang plus air,
    /// and, where + floats above the bar, + too.
    static func contentInset(for tab: AppTab) -> CGFloat {
        tab.compose == nil ? 60 : 60 + plusLift + plus
    }

    /// Distance from the screen's bottom edge to the bar's bottom.
    static func bottom(safeArea: CGFloat) -> CGFloat {
        safeArea > 0 ? max(safeArea - 12, 10) : 12
    }
}

/// The tab bar (owner, round 4): a Liquid Glass bar of three tabs with + floating
/// above its right end, in the current tab's color. Scrolling down tucks the bar
/// into a circle holding the current tab at the left, and + drops into the same
/// row at the right; scrolling up opens it again.
///
/// Dragging across the bar lifts a glass lens that follows the finger and
/// magnifies the icons under it; it drops into the tab it's released over.
struct GlassTabBar: View {
    @Bindable var app: AppModel
    let zoom: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glass

    /// Where the finger is while dragging across the bar, in the bar's space.
    @State private var lensX: CGFloat?
    /// The tab under the lens (or under a pressing finger).
    @State private var hovered: AppTab?
    @State private var pressed: AppTab?
    /// True while a finger is on the bar. A gesture the system cancels (a call,
    /// an alert) never reaches `onEnded`; this resetting is what tidies up then.
    @GestureState private var isTouching = false

    var body: some View {
        // Full screen, down through the home indicator's area, so the bar can sit
        // where the system's does; empty space passes touches through.
        GeometryReader { proxy in
            let width = proxy.size.width
            let barWidth = width - TabBarMetrics.margin * 2
            let minimized = app.isMinimized && lensX == nil

            ZStack(alignment: .bottomLeading) {
                GlassEffectContainer(spacing: 10) {
                    bar(width: barWidth, minimized: minimized)
                }
                .padding(.leading, TabBarMetrics.margin)

                PlusButton(app: app, zoom: zoom)
                    .frame(width: TabBarMetrics.plus, height: TabBarMetrics.plus)
                    .offset(
                        x: width - TabBarMetrics.margin - TabBarMetrics.plus,
                        y: minimized
                            ? -(TabBarMetrics.collapsed - TabBarMetrics.plus) / 2
                            : -(TabBarMetrics.height + TabBarMetrics.plusLift)
                    )
            }
            .padding(.bottom, TabBarMetrics.bottom(safeArea: proxy.safeAreaInsets.bottom))
            .frame(width: width, height: proxy.size.height, alignment: .bottomLeading)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.18), value: app.isMinimized)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.38, bounce: 0.2), value: app.tab)
    }

    // MARK: Bar

    /// The bar, and the lens as a sibling above it in the same glass container, so
    /// the two read as one liquid surface (glass can't sample glass inside it).
    private func bar(width: CGFloat, minimized: Bool) -> some View {
        let slot = width / CGFloat(AppTab.allCases.count)

        return ZStack(alignment: .leading) {
            ZStack(alignment: .leading) {
                if minimized {
                    icon(app.tab, selected: true, scale: 1)
                        .frame(width: TabBarMetrics.collapsed, height: TabBarMetrics.collapsed)
                        .transition(.opacity)
                } else {
                    if lensX == nil {
                        // The current tab's soft pill.
                        Capsule()
                            .fill(Color.primary.opacity(0.075))
                            .frame(width: slot - 10, height: TabBarMetrics.height - 10)
                            .offset(x: slot * CGFloat(index(of: app.tab)) + 5)
                            .transition(.opacity)
                    }
                    HStack(spacing: 0) {
                        ForEach(AppTab.allCases) { tab in
                            icon(tab, selected: (hovered ?? app.tab) == tab, scale: magnification(of: tab, slot: slot))
                                .frame(width: slot, height: TabBarMetrics.height)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .frame(
                width: minimized ? TabBarMetrics.collapsed : width,
                height: minimized ? TabBarMetrics.collapsed : TabBarMetrics.height,
                alignment: .leading
            )
            .glassEffect(.regular.interactive(), in: .capsule)
            .glassEffectID("bar", in: glass)

            if let lensX, !minimized {
                // A drop of glass lifted off the bar, a little bigger than a tab.
                Capsule()
                    .fill(.clear)
                    .frame(width: slot + 10, height: TabBarMetrics.height + 12)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("lens", in: glass)
                    .offset(x: min(max(lensX, slot / 2), width - slot / 2) - (slot + 10) / 2)
                    .allowsHitTesting(false)
            }
        }
        // The bar's own size: the taller lens overflows it evenly, above and below,
        // instead of growing the stack and lifting the bar.
        .frame(
            width: minimized ? TabBarMetrics.collapsed : width,
            height: minimized ? TabBarMetrics.collapsed : TabBarMetrics.height,
            alignment: .leading
        )
        .contentShape(.capsule)
        .gesture(barGesture(slot: slot, width: width, minimized: minimized))
        .onChange(of: isTouching) { _, touching in
            guard !touching, lensX != nil || pressed != nil else { return }
            withAnimation(.spring(duration: 0.3, bounce: 0)) {
                lensX = nil
                hovered = nil
                pressed = nil
            }
        }
        .accessibilityRepresentation {
            HStack {
                ForEach(AppTab.allCases) { tab in
                    Button(tab.title) { select(tab) }
                        .accessibilityAddTraits(app.tab == tab ? [.isSelected] : [])
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Tabs")
        }
    }

    private func icon(_ tab: AppTab, selected: Bool, scale: CGFloat) -> some View {
        Image(tab.icon(selected: selected))
            .resizable()
            .scaledToFit()
            .frame(width: 27, height: 27)
            .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.62))
            .scaleEffect(scale * (pressed == tab ? 0.9 : 1))
            .matchedGeometryEffect(id: tab, in: glass)
            .accessibilityHidden(true)
    }

    /// Icons swell as the lens passes over them, the way glass magnifies.
    private func magnification(of tab: AppTab, slot: CGFloat) -> CGFloat {
        guard let lensX, !reduceMotion else { return 1 }
        let center = slot * (CGFloat(index(of: tab)) + 0.5)
        let nearness = max(0, 1 - abs(lensX - center) / (slot * 0.9))
        return 1 + 0.24 * nearness
    }

    private func index(of tab: AppTab) -> Int {
        AppTab.allCases.firstIndex(of: tab) ?? 0
    }

    private func tab(at x: CGFloat, slot: CGFloat) -> AppTab {
        let i = min(max(Int(x / slot), 0), AppTab.allCases.count - 1)
        return AppTab.allCases[i]
    }

    // MARK: Gesture

    /// One gesture for the whole bar: a tap selects the tab under it; a drag
    /// lifts the lens, which follows the finger and selects where it's let go.
    /// Tucked away, any tap opens the bar again.
    private func barGesture(slot: CGFloat, width: CGFloat, minimized: Bool) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                guard !minimized else { return }
                let under = tab(at: value.location.x, slot: slot)
                if lensX == nil, abs(value.translation.width) < 6 {
                    // Still a press: the icon gives under the finger.
                    if pressed != under {
                        withAnimation(.spring(duration: 0.18, bounce: 0)) { pressed = under }
                    }
                    return
                }
                if lensX == nil {
                    Feedback.shared.engage()
                    withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.25)) {
                        pressed = nil
                        lensX = value.location.x
                        hovered = under
                    }
                    return
                }
                lensX = value.location.x
                if hovered != under {
                    hovered = under
                    Feedback.shared.select()
                }
            }
            .onEnded { value in
                if minimized {
                    app.setMinimized(false)
                    Feedback.shared.select()
                    return
                }
                let target = tab(at: value.location.x, slot: slot)
                // A tap on another tab clicks; a drag already clicked as the lens
                // crossed each tab.
                if lensX == nil, target != app.tab { Feedback.shared.select() }
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.22)) {
                    lensX = nil
                    hovered = nil
                    pressed = nil
                }
                // The bar's own `.animation(value: app.tab)` moves the pill and the +.
                if app.tab != target { app.tab = target }
            }
    }

    private func select(_ tab: AppTab) {
        guard app.tab != tab else { return }
        Feedback.shared.select()
        app.tab = tab
    }
}

// MARK: - Plus

/// + : opens the current tab's sheet, in its color (red-orange on Scale, teal on
/// Fast). Press and hold to choose either: a swell builds under the finger, then
/// the menu blooms out of the button with a firm pop. Slide onto a choice and let
/// go to pick it, or let go and tap one. Not shown on Log.
private struct PlusButton: View {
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
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
            }
        }
        .frame(width: TabBarMetrics.plus, height: TabBarMetrics.plus, alignment: .bottomTrailing)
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
            .frame(width: TabBarMetrics.plus, height: TabBarMetrics.plus)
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
                Text(choice.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .frame(height: Self.rowHeight)
                    .background {
                        Capsule()
                            .fill(Color.primary.opacity(highlighted == choice.sheet ? 0.09 : 0))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { open(choice.sheet) }
                    .accessibilityAddTraits(.isButton)
            }
        }
        .padding(.vertical, 6)
        .frame(width: Self.menuWidth)
        // The rows are measured for slide-to-choose; the largest text sizes would clip.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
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
        let right = TabBarMetrics.plus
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
