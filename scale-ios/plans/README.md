# Animation plans

Written by `improve-animations` at commit df87376, after the `remove-animations` pass.

| # | Plan | Severity | Status |
|---|---|---|---|
| 001 | [Motion tokens](001-motion-tokens.md) | MEDIUM | DONE |
| 003 | [Gauge swipe carries velocity home](003-scrub-release-velocity.md) | MEDIUM | DONE |
| 002 | [Asymmetric press timing](002-asymmetric-press.md) | LOW | DONE |
| 004 | [Seconds hand overshoot](004-seconds-bounce.md) | LOW | DONE |

**Order:** 001, 003, 002, 004.
- **003 depends on 001:** if 001 is done first, use `Motion.release`'s duration (0.45, bounce 0) for 003's spring, and `Motion.reduced` for Reduce Motion.
- **002 and 004** are independent.
