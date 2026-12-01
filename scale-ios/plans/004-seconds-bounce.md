# 004 — Calm the seconds hand's overshoot to a quartz tick

- **Status**: TODO
- **Commit**: df87376
- **Severity**: LOW
- **Category**: Easing & duration (bounce)
- **Estimated scope**: 1 line

## Problem

The red seconds hand steps every second with a 0.45 bounce, above the 0.1–0.3 that reads as a subtle, physical settle. On a hand that ticks 60 times a minute, a visible wobble reads as jitter, the thing the owner asked to be removed from the timer.

```swift
// Scale/Fast/WallClock.swift:75 — current
withAnimation(.spring(duration: 0.2, bounce: 0.45)) { shown = new }
```

## Target

```swift
withAnimation(.spring(duration: 0.18, bounce: 0.3)) { shown = new }
```

## Repo conventions to follow

- The owner asked for the seconds hand to tick, so keep a small overshoot. Only its size changes.

## Steps

1. Replace `Scale/Fast/WallClock.swift:75` with the Target line.

## Boundaries

- Do NOT change the gap logic around it (`(1...2).contains(new - old)`), Reduce Motion, or the hand's geometry.

## Verification

- **Mechanical**: build clean.
- **Feel check**: watch the hand for 10 s on a device. Each step lands crisp with a barely visible settle, like a quartz wall clock, not a wobble. Slow Animations shows one small overshoot, then rest.
- **Done when**: the line reads as the Target.
