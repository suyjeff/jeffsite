# 001 — Put the app's springs and eases into shared Motion tokens

- **Status**: DONE
- **Commit**: df87376
- **Severity**: MEDIUM
- **Category**: Cohesion & tokens
- **Estimated scope**: 1 new file, ~12 edited call sites in 9 files, small

## Problem

Every animation hand-types its own curve. The same intent is spelled several slightly different ways, so related motions don't match. For example, a stat roll, its gauge re-frame and its log row each use separate literals, and the "settle" spring alone has four durations:

```swift
// Scale/Home/RangeGauge.swift:68 — current
.animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0), value: target)
// Scale/Home/Ledger.swift:31 — current
.animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0), value: stats)
// Scale/Home/HomeView.swift:105 — current
withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0)) {
// Scale/Sheet/ScaleSheet.swift:123 — current
withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0)) {
```

The app already keeps lighting and color as tokens (`Scale/Design/Light.swift`, `Scale/Design/Palette.swift`); motion is the only design dimension without them.

## Target

A `Motion` enum in `Scale/Design/Motion.swift` holding the curves the app actually uses, each with its Reduce Motion fallback:

```swift
import SwiftUI

/// Every curve the app animates with. Springs carry velocity when interrupted;
/// bounce stays at 0 except where something physical overshoots.
nonisolated enum Motion {
    /// Data and state settling into place: ruler re-framing, numbers rolling, rows arriving.
    static let settle = Animation.spring(duration: 0.25, bounce: 0)
    /// A label or hint appearing or going.
    static let reveal = Animation.spring(duration: 0.3, bounce: 0)
    /// Something following a gesture home (the gauge's swipe, a seat).
    static let release = Animation.spring(duration: 0.45, bounce: 0)
    /// What Reduce Motion gets instead of movement: a short fade-like settle.
    static let reduced = Animation.easeOut(duration: 0.2)

    /// `settle` or nothing, under Reduce Motion (for implicit `.animation`).
    static func settle(_ reduceMotion: Bool) -> Animation? { reduceMotion ? nil : settle }
    /// `reveal`, or `reduced` under Reduce Motion (for `withAnimation`).
    static func reveal(_ reduceMotion: Bool) -> Animation { reduceMotion ? reduced : reveal }
}
```

## Repo conventions to follow

- Design tokens are `nonisolated enum`s under `Scale/Design/` with short doc comments; exemplar `Scale/Design/Light.swift:7`.
- Reduce Motion is read as `@Environment(\.accessibilityReduceMotion) private var reduceMotion` in each view. Keep that; the token functions take the Bool.

## Steps

1. Create `Scale/Design/Motion.swift` with exactly the Target code.
2. Replace these call sites. Keep the value or trigger each one animates; change only the curve expression:
   - **`.animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0), value: …)` → `.animation(Motion.settling(reduceMotion), value: …)`.** Sites:
     - `Scale/Home/RangeGauge.swift:68`
     - `Scale/Home/Ledger.swift:31` and `:32`
     - `Scale/Home/HomeView.swift:41`
     - `Scale/Fast/FastHome.swift:51`
     - `Scale/Log/LogLists.swift:160` and `:161`
   - **`withAnimation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0))` → `withAnimation(Motion.settling(reduceMotion))`.** Site: `Scale/Fast/FastHome.swift:93`.
   - **`withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.3, bounce: 0))` → `withAnimation(Motion.revealing(reduceMotion))`.** Sites:
     - `Scale/Home/HomeView.swift:105` and `:112`
     - `Scale/Home/RangeGauge.swift:92` and `:230`
   - **`withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.35, bounce: 0))` → `withAnimation(Motion.revealing(reduceMotion))`.** These are the hint exits, 0.35 → 0.3, unified. Sites:
     - `Scale/Sheet/ScaleSheet.swift:123`
     - `Scale/Fast/FastSheet.swift:121`
   - **`withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0))` → `withAnimation(reduceMotion ? Motion.reduced : Motion.release)`.** Site: `Scale/Home/RangeGauge.swift:278`.
3. Leave every other animation as it is. These have their own deliberate values:
   - press styles
   - the dial flight
   - the + glide and menu
   - the seconds hand
   - the wind-up sweep
   - the unit swap

## Boundaries

- Do NOT change any duration except the two hint exits (0.35 → 0.3).
- Do NOT touch `Scale/Shell/*`, `Scale/Fast/WallClock.swift`, press `ButtonStyle`s, or `DialPhysics`.
- Do NOT add dependencies.
- If a call site's text doesn't match the excerpt (drift since df87376), STOP and report.

## Verification

- **Mechanical**: build the `Scale` scheme in Xcode (iOS 26 simulator) with zero errors or warnings from these files. `grep -rn "spring(duration: 0.25, bounce: 0)" Scale` returns only `Scale/Design/Motion.swift`.
- **Feel check**, on a device or simulator:
  - Log a weight: the row, the stats and the gauge settle together in one motion, with no part finishing noticeably later.
  - Tap a gauge bead and a ledger value: the label appears with the same timing both ways.
  - Turn the scale and timer dials until their hints leave: both exits match.
  - With Settings ▸ Accessibility ▸ Motion ▸ Reduce Motion on, nothing slides, and labels still fade.
- **Done when**: every site listed is replaced and the build is clean.
