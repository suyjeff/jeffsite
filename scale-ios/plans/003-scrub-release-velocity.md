# 003 — Let the gauge carry the finger's speed home when a swipe lets go

- **Status**: TODO
- **Commit**: df87376
- **Severity**: MEDIUM
- **Category**: Interruptibility (gesture → spring handoff)
- **Estimated scope**: 1 file, ~10 lines

## Problem

The home gauge's short swipe returns home on release with a fixed spring that starts from rest, whatever the finger was doing. A flick back toward home first stalls, then accelerates. A release while moving away snaps into reverse with no sense of the momentum the finger gave it.

```swift
// Scale/Home/RangeGauge.swift:273-282 — current
.onEnded { _ in
    scrubTicks = nil
    scrubbedPastEnd = false
    // Home again, and the touch puts a tapped label away: one motion.
    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0)) {
        scrub = 0
        focus = nil
    }
}
```

## Target

The spring starts with the finger's velocity. `interpolatingSpring`'s `initialVelocity` is relative to the distance to travel: units per second divided by the units still to go.

```swift
.onEnded { value in
    scrubTicks = nil
    scrubbedPastEnd = false
    let target = Target(stats: stats, unit: unit, resting: restingWeight, focus: focus)
    let ppu = RulerFace.pointsPerUnit(width: wellWidth, logSpread: log(target.spread))
    // Finger speed in units/s; dragging right lowers the reading, as in onChanged.
    let unitsPerSecond = -Double(value.velocity.width) / ppu
    // Relative to the distance home, so the spring starts at the finger's speed.
    let relative = abs(scrub) > 0.01 ? -unitsPerSecond / scrub : 0
    withAnimation(reduceMotion
                  ? .easeOut(duration: 0.2)
                  : .interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: min(max(relative, -20), 20))) {
        scrub = 0
        focus = nil
    }
}
```

## Repo conventions to follow

- The same `ppu` computation is already in `onChanged` at `Scale/Home/RangeGauge.swift:244-245`. Mirror it exactly.
- Reduce Motion stays `.easeOut(duration: 0.2)`.

## Steps

1. In `Scale/Home/RangeGauge.swift`, replace the `.onEnded { _ in … }` block shown in Problem with the Target block.

## Boundaries

- Do NOT change `onChanged`, the limits, the rubber band or the ticks.
- `initialVelocity` is clamped to ±20 so a huge flick can't fling the ruler.
- On drift, STOP and report.

## Verification

- **Mechanical**: build clean. `interpolatingSpring(duration:bounce:initialVelocity:)` is iOS 17+; the target is iOS 26.
- **Feel check**, on a device:
  - Drag the ruler 2 lb right and flick it back left: it returns home faster, with no stall at the start.
  - Drag it 2 lb right and let go while still moving right: it keeps going a hair, then comes back smoothly, with no hard reverse.
  - A slow release (finger stopped) behaves as before.
  - Use the simulator's slow animations (Debug ▸ Slow Animations) to watch for a jump at the moment of release; there must be none.
- **Done when**: the release starts at the finger's speed and there is no discontinuity.
