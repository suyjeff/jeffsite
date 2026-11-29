# Scale

A weight log for iPhone with two screens. The scale sheet is a mechanical dial you swipe to set a weight. Each detent clicks through Core Haptics with a synchronized sound. The home screen has an inset gauge that frames your lowest, average and highest readings over a time range, a low · avg · high strip, and your recent log. Everything is built in SwiftUI, with Liquid Glass for the system controls.

## Run it

- Xcode 26 or later, iOS 26 or later. Open `Scale.xcodeproj`, choose the **Scale** scheme, pick your team under Signing & Capabilities, and run.
- Use a real iPhone. Haptics, the gyroscope tilt and 120 Hz motion only exist on hardware. The simulator plays the tick sounds without haptics and the dial won't tilt.
- Run the tests with ⌘U. They use Swift Testing and cover units, stats, sorting, the store, dial physics, detents and tick intensity.

## Layout

```
Scale.xcodeproj          Folder-synchronized project: add files to Scale/ or ScaleTests/ and they build
Scale/
  App/                   App entry point
  Model/                 WeightUnit, WeightEntry, StatsRange, LogSort, WeightStats, WeightStore (JSON file)
  Design/                Palette, Light (the one light source), Materials (grain, ink wear)
  Shaders/               Materials.metal: plastic grain and printed-ink shaders
  Dial/                  DialPhysics, DetentCounter, TickVoice, the scale dial and shell
  Sheet/                 The scale sheet: readout, lb/kg keys, clock display, swipe hint
  Home/                  Home screen: range gauge, stats strip, recent log, menu, history
  Feedback/              Core Haptics engine with custom audio
  Motion/                FrameDriver (display link), TiltSensor (gyro)
  Resources/Sounds/      Tick, key and confirm sounds (generated)
  Info.plist             120 Hz opt-in, light appearance, portrait
ScaleTests/              Swift Testing suites
Tools/synth_sounds.py    Regenerates Resources/Sounds
SPEC.md                  Every requirement, where it is built and how it is checked
```

## Tuning

Feel is set by a few constants:

| What | Where |
|---|---|
| Points of swipe per unit, deceleration, detent spring, rubber band | `DialPhysics.Configuration` in `Scale/Dial/DialPhysics.swift` |
| Tick strength by long/short tick and how much speed lightens them | `TickVoice` in `Scale/Dial/Detents.swift` |
| Haptic and sound mapping | `Scale/Feedback/` |
| Shadows and highlights | `Light` in `Scale/Design/Light.swift` |
| Colors | `Palette` in `Scale/Design/Palette.swift` |
| The sounds themselves | `Tools/synth_sounds.py`, then rerun it |

## Requirements

`SPEC.md` traces each request from the brief and each Figma annotation to the code that meets it and how it is checked. Rows marked **D** can only be confirmed on a device.

## Notes

- The textures, shadows and proportions were tuned against an HTML render built from these same constants (there was no simulator where this was written). Anything that moves or is felt (springs, haptics, sound, tilt, Liquid Glass) still needs a real iPhone.
- The splash is the system launch screen: `LaunchIcon` (the app icon, squircle-masked) on a white `LaunchBackground`.
- The app icon is generated: `python3 Tools/make_icon.py > icon.svg`, then `node Tools/render_icon.js icon.svg AppIcon.png` (Chromium via Playwright), saved as an opaque 1024 px PNG in `Assets.xcassets/AppIcon.appiconset`. It uses a gentle version of the dial's arc (the next big ticks fall off the edges by geometry, nothing is hidden) and `Palette.index`.
