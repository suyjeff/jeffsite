# Scale — requirements

Every line below comes from the brief, the Figma annotations (file `qyEyEk1KJ6SggUyNRsvbPb`, pages *Inspo* and *Screens*), or the owner's answers. Nothing here is invented. Each row says where it is built and how it is checked. Reviewers fail the work if any row is unmet.

Legend for **Check**: `T` unit test · `L` lookdev render · `R` code review against this file · `D` needs a device (haptics, sound, gyro, 120 Hz).

## Global

| # | Requirement | Source | Where | Check |
|---|---|---|---|---|
| G1 | Dieter Rams, retro, tactile aesthetic; consult the Figma inspo and annotations throughout | Brief | All | R, L |
| G2 | Haptics, gestures and textures are paramount | Brief | Feedback/, Dial/, Design/ | R, D |
| G3 | Tasteful skeuomorphism anchored by well-applied shadows and real interaction; textures heavily scrutinized | Brief | Design/Light, Materials | L, R |
| G4 | All iOS inputs and menus fluid, iOS 27 Liquid Glass feel; menus move up/down/around with the finger | Brief | Native `Menu`, glass toolbar items | R, D |
| G5 | Delight and ease of animation; you can *feel* every input — scale ticks and system elements alike | Brief | Feedback/, all controls | R, D |
| G6 | Fluidity and seamless transitions in the spirit of Family (benji.org/family-values): elements fly instead of teleport, components morph between states | Brief | Zoom transitions from source buttons, numeric text, springs | R, D |
| G7 | Don't add features that weren't asked for | Brief | — | R |
| G8 | Design skills applied; deep skill-based assessment at the end; subagent critique and interaction testing; diligent code review | Brief | Process | Process |

## Scale sheet (Figma 10:1037)

| # | Requirement | Source | Where | Check |
|---|---|---|---|---|
| S1 | Spawned by tapping Log on the main view | Brief, Figma "this button spawns the scale sheet" | Home → `ScaleSheet` | R |
| S2 | iOS sheet, large detent, grabber; toolbar with Liquid Glass close (xmark) and red-orange prominent check | Figma 2:344 | `ScaleSheet` toolbar | R |
| S3 | Scale gauge is the most important component: rectangular-ish shape, nice border, texture, plastic cover, gauge with nice ticks underneath | Brief, Figma 8:1023 | `ScaleShell`, `ScaleDial`, `DialCover` | L, R |
| S4 | Shell geometry and shadows match Figma "Scale shell · thin raised lip" exactly (paths and effects in `Dial/ScaleShellShapes.swift`) | Figma 8:1024–8:1027 | `ScaleShellShapes` | L, R |
| S5 | Sterile white, not amber, with good textures and matching shadows | Figma annotation | Palette, Materials | L |
| S6 | Viewport shape never shifts or moves; the scale underneath rotates | Figma annotation | Shell static; dial rotates | R |
| S7 | The scale rotates as the user ticks between weights | Figma annotation | `DialModel` → `ScaleDial` | R, D |
| S8 | The scale also rotates with the device gyroscope, VERY slightly: a huge tilt only barely shifts it | Figma annotation | `TiltSensor` → dial offset (≤ ~3 pt) | R, D |
| S9 | Two layers: the shape with a clear cover (never moves) and the rotating scale beneath | Figma annotation | `ScaleGauge` layer order | R, L |
| S10 | Thick red line marks the selected weight; it never moves (part of the top layer) | Figma annotation | `DialCover` | R, L |
| S11 | Weight is selected with a side-swipe | Brief | `ScrubRecognizer` | R, D |
| S12 | Swipe ideally anywhere on screen; a slight long press initiates, then motion is locked to the horizontal axis | Figma annotation | `ScrubRecognizer` (hold anywhere; immediate on the dial and the hint/reading band below it; a touch on a spinning dial stops it) | R, D |
| S13 | Helper in small text, e.g. a toast: "Swipe to select weight" with a finger icon moving left to right; it can disappear | Brief | `SwipeHint` (a toast set into the housing; the finger acts out press → slide right → lift) | R |
| S14 | Haptic per tick; intensity and feel depend on long vs short tick | Figma haptic chart | `TickVoice`, `Feedback.tick` | T, D |
| S15 | At steady speed ticks follow the chart; going faster reduces the intensity | Figma haptic chart | `TickVoice.intensity` | T, D |
| S16 | A nice ticking sound accompanies the interaction | Figma annotation | `Feedback` audio, `Tools/synth_sounds.py` | D |
| S17 | Date and time stamp, changeable; tapping shows the iOS system date and time pickers | Brief | `ClockDisplay` + popovers | R, D |
| S18 | Date/time shown as an inset digital clock: a mini version of the Rowenta time-o-mat display, the same size as the unit switches | Figma annotation + inspo | `ClockDisplay` (seven-segment) | L |
| S19 | Units switch, very textured, like the Braun push-button bank in the inspo | Brief, Figma | `UnitKeys` | L |
| S20 | One unit key is always active and appears recessed | Figma annotation | `UnitKeys` | R, L |
| S21 | Good haptic click and sound when selecting a unit | Figma annotation | `Feedback.key*` | D |
| S22 | Default unit is lb | Figma annotation | `@AppStorage` default | R |
| S23 | Unit keys' shadows and textures match the light source and feel of the scale | Figma annotation | `Light`, `UnitKeys` | L |
| S24 | The weight reading sits in the middle and is the most readable thing; the most standard, non-textured element on screen; shows the unit (e.g. "160.3 lb") | Brief, Figma annotation | `WeightReadout` | L, R |
| S25 | Tapping the red-orange check logs the weight | Brief | `ScaleSheet` confirm | R |
| S26 | Iterate heavily until the interaction is super tactile and playful | Brief | Lookdev + critique loops | Process |

## Main view (Figma 10:1121)

| # | Requirement | Source | Where | Check |
|---|---|---|---|---|
| M1 | Main graphic is a gauge: a horizontal version of the inset radio-dial gauge in the inspo, with only one ruler line | Figma annotation | `RangeGauge` | L |
| M2 | Edge to edge; the viewport shows the range of lowest, average and highest readings over the user-selected time range | Figma annotation | `RangeGauge`. Interpreted as: the single ruler line runs edge to edge across the viewport | R, L |
| M3 | Thick red line, like the scale's, always aligned with the average over the range | Figma annotation | `RangeGauge` center line | R, L |
| M4 | Inset shadow is very important | Figma annotation | `InnerShadow` over the well in `RangeGauge` | L |
| M5 | Good texture; similar to the inspo; inset gauge with the viewport on top | Brief | `RangeGauge` | L |
| M6 | Corners more curved than in the sketch | Brief | `RangeGauge` radius | L |
| M7 | Tap the low and high ticks to see what they are, shown in a small label inside the gauge | Figma annotation | `RangeGauge` markers + label | R, D |
| M8 | "lbs"/unit label inside the gauge (sketch, bottom-left) | Figma sketch | `RangeGauge` | L |
| M9 | Under the gauge, a small section with low, avg and high; three columns ordered low · avg · high (owner's answer) | Brief, owner | `Ledger` stats row | L, R |
| M10 | Below that, a log of the most recent weights; each entry is weight and timestamp | Brief, Figma | `HomeView` log section (8 newest, newest first; sorting lives in the History sheet) + `LogRow` | R |
| M11 | Gyro interaction on the inset gauge (the scale, not the viewport), same as the scale sheet | Brief | `TiltSensor` → `RangeGauge` | R, D |
| M12 | All system inputs on this screen use Liquid Glass; only Log is red-orange | Brief, Figma | Toolbar glass, `.glassProminent` on Log | R |
| M13 | Top-right button switches ranges (1W/1M/3M/6M/1Y), changes units, sorts the log | Figma annotation | `HomeView` toolbar `Menu` | R |
| M14 | That menu opens fluidly like the reference, morphs slightly in x and y as the user moves between options, very responsive, good haptics while moving between options | Figma annotation | Native iOS 26+ `Menu` (glass morph, drag-to-select, selection haptics) + `.sensoryFeedback` | R, D |
| M15 | Top-left Liquid Glass button with the history icon opens a view showing the entire log of weights (owner's answer) | Figma sketch, owner | `HistoryView` | R |
| M16 | "+ Log" button (Liquid Glass, red-orange) spawns the scale sheet | Figma annotation | `HomeView` | R |

## Engineering bar (how the above is made right, not new features)

| # | Bar | Where | Check |
|---|---|---|---|
| E1 | Tick sound and haptic fire on the same frame (Core Haptics custom audio on the haptic clock) | `Feedback`; clicks are timed to each detent passing the index line, heavier on printed ticks (`TickCrossings`) | R, D |
| E2 | Dial tracks the finger directly (geared: 6 pt of swipe per tenth while the printed dial creeps), hands off release velocity, projects momentum, settles onto a 0.1 detent, rubber-bands at the ends. A slow lift is a placement: no coasting, and the dial drops back into its notch if it lacks the energy to clear the next one. Toggling lb ↔ kg never drifts | `DialPhysics`, `DialModel` | T |
| E3 | 120 Hz on ProMotion; no per-frame allocations in the tick path | `FrameDriver` (runs while the finger tracks, too), `TickCrossings`, Info.plist | R, D |
| E4 | Units round-trip exactly at 0.1 | `WeightUnit` | T |
| E5 | Reduce Motion stops the gyro movement and turns scale/blur transitions into crossfades; silent switch mutes ticks; VoiceOver and Switch Control can set any weight (±0.1 adjustable, ±1 / ±10 actions); a tap left or right of the index nudges a tenth, so the weight can be set without dragging (WCAG 2.5.7) | Feedback, TiltSensor, dial accessibility | R, D |

## Owner decisions (asked during the build)

| # | Question | Answer | Where |
|---|---|---|---|
| D1 | What is the top-left round button on the main view? | The history icon; it opens a view with the entire log of weights | `HistoryView` (M15) |
| D2 | Low / avg / high: stacked rows or three columns? | Three columns, ordered low · avg · high like the gauge | `Ledger` (M9) |

## Added for robustness (owner to confirm)

| # | Behavior | Why | Where |
|---|---|---|---|
| A1 | Remove a mistaken entry: long-press a home log row → Delete; swipe left in the Logs sheet (two-step, no full swipe) | A mistaken entry otherwise lives in low/avg/high forever | `Ledger` row context menu; `LogRow.deletesEntry` in History |

## Round 2 (owner's review after the first device build) — home side

| # | Request | Where | Check |
|---|---|---|---|
| H1 | History/Log is a sheet, not a pushed page, with an obvious way out (grabber + Liquid Glass close) | `HistorySheet` in `Home/HistoryView.swift`, presented from the history toolbar item with a zoom morph | R, D |
| H2 | Sort options live in the Logs sheet, not the main menu | `HistorySheet` toolbar `Menu` (`@AppStorage("sort")`) | R |
| H3 | Range options stashed in a submenu instead of the palette row (more taps are fine) | `HomeView` menu: `Picker(...).pickerStyle(.menu)` showing the current range | R, D |
| H4 | Units read "Pounds (lbs)" and "Kilograms (kg)" | `HomeView` menu | R |
| H5 | Log items containerized in an inset, darker, light-gray, slightly leathery well with slight shadow and slightly rounded corners; "Log" header inside at the top | Superseded in round 3 by the flat dark `Ledger` (owner, Figma 20:38) | L, R |
| H6 | Low · avg · high in an inset brushed-metal plate, lighter than the reference's dark gray; values in the scale's numeral face; a color dot on each | Superseded in round 3 by the `Ledger` stats row (`Numerals.font`, `ColorDot`) | L, R |
| H7 | Shiny spheres on the gauge for low (blue) and high (green); none for the average; the dots below match | `GlassBead` on the ruler line in `RangeGauge`; `Palette.lowMarker` / `highMarker` / `averageMarker` | L, R |
| H8 | Gyroscope motion of the gauge slightly more pronounced | `RangeGauge` `TiltShift(distance: 5)` (was 3) | D |
| H9 | Red line sits flush at the top and bottom of the viewport | `RangeGauge.averageLine` drawn past both edges and clipped by the well; bezel shadow drawn over it | L |
| H10 | Gauge ~1.25× taller; more space between it and the weights | `RangeGauge.height` 220 (was 176); 28 pt gap | L |
| H11 | The scale sheet shrinks back into the Log button fluidly, without the button resizing or being cut off | Log moved from a custom `safeAreaBar` to a bottom `ToolbarItem` with `matchedTransitionSource`; the new row is added in `onDismiss`, after the morph | D |

## Round 3 — home (owner, Figma 20:38)

| # | Request | Where |
|---|---|---|
| R3-H1 | Top section is white plastic with sheen, shaped like the amber scale's body around its display: a top band that comes down as a U collar around the gauge, with raised concave fillets that catch a sheen; slightly stronger plastic texture | `Home/Housing.swift` (`HousingCollarShape`, `HousingCollar`, `Housing.grain`) |
| R3-H2 | Everything below is black with a slight black leather texture, like the Braun scale's mat | `BlackMat` in `Home/Housing.swift`, `Palette.mat` |
| R3-H3 | Low · avg · high: no metal texture, normal UI, combined with the log into one section; larger, taller, narrower numbers in the scale's numeral face; full-height dividers; color dots kept | `Home/Ledger.swift` (stats row) |
| R3-H4 | Log: flat, no texture, a normal dark gray background | `Home/Ledger.swift` (log), `Palette.ledger*` (contrast 11.7:1 / 5.3:1) |
| R3-H5 | Same deeper shadows as the scale; the gauge sits further back in its surface | `Light.well*`, `RangeGauge` (face falloff, inner shadow) |
| R3-H6 | Range submenu without the calendar icon | `HomeView` menu |
| R3-H7 | History slides up from the bottom instead of spawning from its button | `HomeView` (plain `.sheet`, no zoom) |
| R3-H8 | Splash: the app icon on white, simple and fast | `Info.plist` `UILaunchScreen` + `LaunchIcon` image set |

## Round 4 — scale changes, fasting, tab bar (owner, Figma 23:162, 23:232, 23:234, 23:236)

| # | Request | Where |
|---|---|---|
| R4-S1 | Scale sheet: tick-to-tick a bit faster than round 3, slower than the original | `DialGeometry.fingerPointsPerUnit` 90 → 60 (6 pt a tenth); `flickSpeed` kept at ~270 pt/s |
| R4-H1 | Bring back the plastic lip around the gauge, rising naturally out of the housing | `RangeGauge` `Lip` (no outline; shade at its foot, light on its crest, the housing's grain) |
| R4-H2 | Swipe within the gauge to move ~3 lb either way, tight and limited, with good haptics | `RangeGauge.scrubGesture` (±3 lb / ±1.5 kg, ticks every tenth via `TickCrossings`, rubber band + boundary bump, springs home) |
| R4-H3 | Unit in an outlined box, range (lower case) in a soft fill, same height; no dot separator | `GaugeChip` `.outlined` / `.filled` |
| R4-H4 | A tapped bead's label stays until the next interaction, as two flat soft-fill containers | `HomeView.focus` (cleared on scroll, touch, sheet, tab, range, unit), `GaugeChip` |
| R4-H5 | Even plastic margin around the whole gauge | `Housing.side` = `top` = `bottom` = 16 |
| R4-H6 | No dots on low · avg · high; larger numbers | `Ledger` (48 pt, scaled) |
| R4-H7 | Weights and log separate again, with a small gap showing the mat | `Ledger` (two `ledgerCard`s, 8 pt) |
| R4-H8 | Tapping a bead, or a value under the gauge, turns the gauge to it | `RangeGauge.Target(focus:)`, `Ledger.onFocus` |
| R4-H9 | History says "Weight log" | `LogKind.logTitle`, `HomeView` toolbar |
| R4-F1 | Fast sheet: the scale sheet's anatomy around a kitchen timer (0–24 h, numerals at intervals, plastic texture, sheen on the knob, the scale's haptics); same swipe hint, same reading in hours; "notify" key latched by default; teal accent | `Fast/FastSheet.swift`, `Fast/TimerDial.swift` (`TimerBody`, `TimerDisc`, `Knob`), `Fast/TimerDialModel.swift` (`DialPhysics` at 0.25 h, `TickCrossings` 4/h), `LatchKey`, `DialReadout`, `Palette.teal` |
| R4-F2 | Finishing condenses the sheet into its button while the dial itself moves to become Fast home's | `Shell/DialFlight.swift` (a copy flies in an overlay window between UIKit-measured frames) |
| R4-F3 | Fast home: white plastic coming down from the top into a teardrop like the reference clock; a 12/24-hour clock (3-dot setting) with metal trim, shadows and textured hands; the fast shaded faint teal (done) and darker teal (left) | `Fast/FastHome.swift` (`FastHousing`, `TeardropShape`), `Fast/WallClock.swift` |
| R4-F4 | Below the clock, the sheet's timer, read only; tapping it reopens the sheet to edit the running fast | `FastHome.timer`, `AppSheet.fast(.edit)` (zooms from the dial); turning it to 0 ends the fast |
| R4-F5 | History and 3-dot work like the scale's; log of past fasts in the scale's log treatment; dark mat below | `HistorySheet(kind: .fasts)`, `LogCard`, `BlackMat` |
| R4-T1 | Tab bar: Liquid Glass, three tabs (scale, fast, log), simple icons whose filled states hold up | `Shell/GlassTabBar.swift`; icons `Assets.xcassets/tab.*` from `Tools/make_tab_icons.py` |
| R4-T2 | Dragging across the bar lifts a magnifying glass lens | `GlassTabBar` lens (glass sibling in one `GlassEffectContainer`, icon magnification, selection ticks) |
| R4-T3 | +: red-orange on Scale, teal on Fast, absent on Log; tap opens the current tab's sheet | `PlusButton`, `AppTab.compose` |
| R4-T4 | Scrolling: the bar tucks into the current tab at the left and + drops into the row at the right (the owner's video) | `AppModel.scrolled`, `.tucksTabBar` |
| R4-T5 | Long press +: a great haptic, then a menu (Scale / Fast, no icons) | `PlusButton.pressGesture`, `Feedback.charge` / `bloom` |
| R4-L1 | Log tab: both histories, a system segmented control, simple sorts | `Log/LogLists.swift` (`LogView`, `LogList`, `SortMenu`) |
| R4-P1 | Speed and fluidity tune-up | Shorter housing band, static housing outside the clock's timeline, quarter ticks dropped at small sizes |

## Round 5 — owner's review on device

| # | Request | Where |
|---|---|---|
| R5-1 | No "Log" header on the home screens' logs; only the Log page has it | `LogCard` (no header) |
| R5-2 | System tab bar, not custom; one color (red-orange); + either offers both options on Log or isn't there | `RootView` (`TabView`, `Tab(role: .search)` as +, `.tint(Palette.signal)`, `.tabBarMinimizeBehavior(.onScrollDown)`); on Log, + asks "Log a weight / Start a fast" |
| R5-3 | Tab bar darker, as if always dark mode | `.toolbarColorScheme(.dark, for: .tabBar)` |
| R5-4 | Icons: more playful, rounded, polished, a bit larger | `Assets.xcassets/tab.*` (28 pt grid) from `Tools/make_tab_icons.py`; `tab.plus` in red-orange |
| R5-5 | Clock: a red-orange seconds hand that ticks (no haptics or sound) | `WallClock.SecondsHand` (spring step each second) |
| R5-6 | Chrome, not aluminum: more sheen; a more pronounced lip | `ChromeBezel` (sharp mirror bands, rounded profile, crown highlight, face set in with an inner shadow) |
| R5-7 | No gray bar at the top of either home: controls sit on the plastic | `InnerShadow` hole now covers the shape's own bounds; no grain shader on housings; `scrollEdgeEffectHidden`, hidden bar backgrounds; Fast home's housing pinned |
| R5-8 | Plastic needs much more sheen and polish | `Design/Plastic.swift` (`GlossyPlastic`, `PlasticSurface`) on both housings and the fast sheet |
| R5-9 | Clock print in the timer's color and style | `ClockFace` (timer green, rounded numerals) |
| R5-10 | A fast starting: a fast ticking sound, the clock animates, the timer ticks down | `Feedback.windUp`, `WallClock.reveal` sweep, the home timer's per-second escapement kick |
| R5-11 | Timer redone after the photo, without the teal border: face, center disc, knob with its split; only the disc and knob turn | `Fast/TimerDial.swift` (`TimerFace` fixed and upright, `CenterDisc`, `Knob` with spine and lit faces) |
| R5-12 | Turning: by dragging on the dial, not stiff, doesn't close the sheet | `Fast/RotaryGesture.swift` (angle tracking, momentum, pull-down waits) |
| R5-13 | Units: "16 [hr] 00 [min]" | `TimeReadout`, `UnitBox` |
| R5-14 | Notify right-aligned; timer bigger; glossy neutral plastic behind | `FastSheet` |
| R5-15 | Same timer on Fast home | `TimerDial` in the housing's well |
| R5-16 | Logs: full-width dividers; a very slight inset shadow on the log and weight cards | `LogCard`, `ledgerCard()` |
