# 002 — Press quickly, release gently, on the remaining symmetric press styles

- **Status**: DONE
- **Commit**: df87376
- **Severity**: LOW
- **Category**: Interruptibility (asymmetric timing)
- **Estimated scope**: 3 files, 3 one-line edits

## Problem

Three press styles use the same timing for press and release. A press should land at once, because the finger is waiting on it; the release can ease back.

```swift
// Scale/Sheet/ClockDisplay.swift:183 — current
.animation(.easeOut(duration: 0.1), value: configuration.isPressed)
// Scale/Fast/FastHome.swift:220 — current
.animation(.spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
// Scale/Home/RangeGauge.swift:562 — current
.animation(.spring(duration: 0.15, bounce: 0), value: configuration.isPressed)
```

## Target

80 ms in, 160 ms out, matching the app's own keys:

```swift
.animation(.easeOut(duration: configuration.isPressed ? 0.08 : 0.16), value: configuration.isPressed)
```

## Repo conventions to follow

- Exemplar: `Scale/Sheet/UnitKeys.swift:221`, `.animation(.easeOut(duration: isPressed ? 0.08 : 0.16), value: isPressed)`. `Scale/Home/Ledger.swift:111` does the same.

## Steps

1. `Scale/Sheet/ClockDisplay.swift:183`: replace the line with the Target line.
2. `Scale/Fast/FastHome.swift:220`: replace the line with the Target line.
3. `Scale/Home/RangeGauge.swift:562`: replace the line with the Target line.

## Boundaries

- Do NOT change the press visuals: opacity 0.72, scale 0.97, scale 0.96 and brightness −0.06 stay.
- Do NOT touch any other file.
- On drift, STOP and report.

## Verification

- **Mechanical**: build clean.
- **Feel check**:
  - Tap the clock display's date, Fast home's timer and a gauge bead. Each dims or dips immediately under the finger and eases back on release.
  - Press and hold, then slide off: it returns smoothly.
  - Rapid taps never stutter.
- **Done when**: the three lines read as the Target.
