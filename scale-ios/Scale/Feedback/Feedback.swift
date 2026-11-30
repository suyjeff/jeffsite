import AVFoundation
import CoreHaptics
import QuartzCore
#if DEBUG
import os
#endif

/// Every haptic and sound in the app. Each moment is one Core Haptics pattern
/// holding both the haptic and its sound (WAVs from `Tools/synth_sounds.py`), so
/// what you hear and feel come off the same clock. The `.ambient` session mixes
/// with music and respects the silent switch. Players are prebuilt, so the tick
/// path never allocates. Without a Taptic Engine, `AVAudioPlayer` pools play the sounds.
@MainActor
final class Feedback {
    static let shared = Feedback()

    // MARK: State

    private let supportsHaptics: Bool
    private var engine: CHHapticEngine?
    private var engineRunning = false
    private var engineStarting = false
    private var wantsRunning = false
    private var sessionConfigured = false

    private var resources: [Sound: CHHapticAudioResourceID] = [:]
    /// `[TickWeight.rawValue][level][variant]`.
    private var tickPlayers: [[[(any CHHapticPatternPlayer)?]]] = []
    private var shotPlayers: [Shot: any CHHapticPatternPlayer] = [:]
    /// The long press on +: a swell that builds under the finger until the menu blooms.
    private var chargePlayer: (any CHHapticAdvancedPatternPlayer)?
    private var fallback: [Sound: AudioPool] = [:]

    private var tickGate = TickGate(minimumInterval: FeedbackTuning.tickMinimumInterval)
    private var boundaryGate = TickGate(minimumInterval: FeedbackTuning.boundaryMinimumInterval)
    private var pitchVariant = 0

    private init() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    // MARK: Lifecycle

    /// Idempotent; call when the app becomes active.
    func start() {
        wantsRunning = true
        configureAudioSession()
        guard supportsHaptics else {
            buildFallbackIfNeeded()
            return
        }
        if engine == nil {
            buildEngine()
        }
        startEngine()
    }

    func stop() {
        wantsRunning = false
        guard let engine, engineRunning || engineStarting else { return }
        engineRunning = false
        engineStarting = false
        engine.stop(completionHandler: nil)
    }

    // MARK: Moments

    /// Heavier ticks land harder; faster swipes land lighter (Figma haptic chart).
    func tick(_ weight: TickWeight, ticksPerSecond: Double) {
        guard tickGate.admit(weight, at: CACurrentMediaTime()) else { return }
        let level = FeedbackTuning.level(forSpeedFactor: TickVoice.speedFactor(ticksPerSecond: ticksPerSecond))
        pitchVariant ^= 1
        if prepareEngine() {
            let players = tickPlayers
            guard players.indices.contains(weight.rawValue),
                  players[weight.rawValue].indices.contains(level),
                  players[weight.rawValue][level].indices.contains(pitchVariant),
                  let player = players[weight.rawValue][level][pitchVariant]
            else { return }
            play(player)
        } else if !supportsHaptics || engine == nil {
            // Ticks are too frequent to route through the fallback while a
            // working engine is merely (re)starting; skip this one instead.
            let factor = FeedbackTuning.speedFactor(forLevel: level)
            fallbackPlay(Sound.tick(weight), volume: FeedbackTuning.tickVolume(speedFactor: factor))
        }
    }

    func engage() { playShot(.engage) }
    /// A unit key latches and the other springs up, as one pattern.
    func keyLatch() { playShot(.keyLatch) }
    func keyPress() { playShot(.keyPress) }
    /// Pressing the key that's already down.
    func keyBottom() { playShot(.keyBottom) }
    func commit() { playShot(.commit) }
    func select() { playShot(.select) }

    /// A long press is building: a soft swell rises under the finger for as long
    /// as the press takes to arm (`FeedbackTuning.chargeDuration`).
    func charge() {
        guard prepareEngine(), let chargePlayer else { return }
        try? chargePlayer.stop(atTime: CHHapticTimeImmediate)
        try? chargePlayer.start(atTime: CHHapticTimeImmediate)
    }

    /// The press lifted early (a tap): the swell stops at once.
    func cancelCharge() {
        try? chargePlayer?.stop(atTime: CHHapticTimeImmediate)
    }

    /// The press armed and the menu bloomed: the swell snaps into a firm,
    /// round pop with a crisp catch behind it.
    func bloom() {
        try? chargePlayer?.stop(atTime: CHHapticTimeImmediate)
        playShot(.bloom)
    }

    /// A fast has started: a run of quick ticks that slows as it goes.
    func windUp() { playShot(.windUp) }

    func boundary() {
        guard boundaryGate.admit(.major, at: CACurrentMediaTime()) else { return }
        playShot(.boundary)
    }

    // MARK: Engine

    private func configureAudioSession() {
        guard !sessionConfigured else { return }
        sessionConfigured = true
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        } catch {
            debugLog("audio session: \(error)")
        }
        // Activation can block while the audio server spins up (Xcode flags it as a
        // hang risk on the main thread), so it happens off the main actor. Nothing
        // waits on it: Core Haptics activates the session itself if it gets there first.
        Task.detached(priority: .userInitiated) {
            try? AVAudioSession.sharedInstance().setActive(true)
        }
    }

    private func buildEngine() {
        do {
            let engine = try CHHapticEngine(audioSession: AVAudioSession.sharedInstance())
            engine.playsHapticsOnly = false
            engine.isAutoShutdownEnabled = false
            // Core Haptics calls these on its own queue. They are explicitly
            // @Sendable and only hop to the main actor: formed inside this
            // @MainActor class, an unannotated closure would be inferred
            // main-actor-isolated and trap when the engine calls it off the main thread.
            engine.stoppedHandler = { @Sendable reason in
                Task { @MainActor in Feedback.shared.engineDidStop(reason) }
            }
            engine.resetHandler = { @Sendable in
                Task { @MainActor in Feedback.shared.engineDidReset() }
            }
            self.engine = engine
            buildPlayers(on: engine)
        } catch {
            debugLog("engine: \(error)")
            engine = nil
            buildFallbackIfNeeded()
        }
    }

    private func startEngine() {
        guard let engine, !engineRunning, !engineStarting else { return }
        engineStarting = true
        engine.start(completionHandler: { @Sendable error in
            Task { @MainActor in Feedback.shared.engineDidStart(error: error) }
        })
    }

    private func engineDidStart(error: (any Error)?) {
        engineStarting = false
        if let error {
            debugLog("start: \(error)")
            return
        }
        engineRunning = true
        if !wantsRunning {
            stop()
        }
    }

    private func engineDidStop(_ reason: CHHapticEngine.StoppedReason) {
        debugLog("stopped: \(reason.rawValue)")
        engineRunning = false
        engineStarting = false
        // Restarted lazily by the next moment that needs it (`prepareEngine`).
    }

    /// The haptic server restarted. Players and audio resources belong to the
    /// old server and must be rebuilt before the engine starts again.
    private func engineDidReset() {
        debugLog("reset")
        engineRunning = false
        engineStarting = false
        guard let engine else { return }
        buildPlayers(on: engine)
        if wantsRunning {
            startEngine()
        }
    }

    /// `true` when the engine can play now; otherwise kicks off a (re)start.
    private func prepareEngine() -> Bool {
        guard supportsHaptics, engine != nil else { return false }
        if engineRunning { return true }
        if !wantsRunning {
            start()
        } else {
            startEngine()
        }
        return false
    }

    private func play(_ player: any CHHapticPatternPlayer) {
        do {
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            debugLog("play: \(error)")
            // Most often the server stopped under us; the next call restarts it.
            engineRunning = false
        }
    }

    // MARK: Patterns

    private func buildPlayers(on engine: CHHapticEngine) {
        resources.removeAll()
        for sound in Sound.allCases {
            guard let url = sound.url else {
                debugLog("missing sound \(sound.rawValue).wav")
                continue
            }
            do {
                resources[sound] = try engine.registerAudioResource(url, options: [:])
            } catch {
                debugLog("register \(sound.rawValue): \(error)")
            }
        }

        let weights: [TickWeight] = [.minor, .mid, .major]
        tickPlayers = weights.map { weight in
            (0..<FeedbackTuning.tickLevels).map { level in
                (0..<2).map { variant in
                    makePlayer(on: engine, events: tickEvents(weight: weight, level: level, variant: variant))
                }
            }
        }

        shotPlayers.removeAll()
        for shot in Shot.allCases {
            if let player = makePlayer(on: engine, events: events(for: shot)) {
                shotPlayers[shot] = player
            }
        }
        chargePlayer = makeChargePlayer(on: engine)
    }

    private func makePlayer(on engine: CHHapticEngine, events: [CHHapticEvent]) -> (any CHHapticPatternPlayer)? {
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            return try engine.makePlayer(with: pattern)
        } catch {
            debugLog("pattern: \(error)")
            return nil
        }
    }

    /// A continuous rumble whose intensity ramps up over the hold, then stops: the
    /// spring in a button being pressed toward its catch.
    private func makeChargePlayer(on engine: CHHapticEngine) -> (any CHHapticAdvancedPatternPlayer)? {
        let duration = FeedbackTuning.chargeDuration
        let swell = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.18),
            ],
            relativeTime: 0,
            duration: duration
        )
        let ramp = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                .init(relativeTime: 0, value: 0.04),
                .init(relativeTime: duration * 0.6, value: 0.16),
                .init(relativeTime: duration, value: 0.38),
            ],
            relativeTime: 0
        )
        do {
            let pattern = try CHHapticPattern(events: [swell], parameterCurves: [ramp])
            return try engine.makeAdvancedPlayer(with: pattern)
        } catch {
            debugLog("charge: \(error)")
            return nil
        }
    }

    private func tickEvents(weight: TickWeight, level: Int, variant: Int) -> [CHHapticEvent] {
        let factor = FeedbackTuning.speedFactor(forLevel: level)
        var events = [
            transient(
                at: 0,
                intensity: TickVoice.baseIntensity(weight) * factor,
                sharpness: TickVoice.sharpness(weight)
            ),
        ]
        if let resource = resources[Sound.tick(weight)] {
            let pitch = variant == 0 ? -FeedbackTuning.pitchSpread : FeedbackTuning.pitchSpread
            events.append(CHHapticEvent(
                audioResourceID: resource,
                parameters: [
                    CHHapticEventParameter(parameterID: .audioVolume, value: Float(FeedbackTuning.tickVolume(speedFactor: factor))),
                    CHHapticEventParameter(parameterID: .audioPitch, value: pitch),
                ],
                relativeTime: 0
            ))
        }
        return events
    }

    /// The authored moments. Hit times match the sound files: the key latch
    /// clacks at 0 ms, catches at 18 ms and the other key pops at 35 ms; the
    /// commit lever settles at 22 ms.
    private func events(for shot: Shot) -> [CHHapticEvent] {
        var events: [CHHapticEvent] = []
        switch shot {
        case .engage:
            events.append(transient(at: 0, intensity: 0.55, sharpness: 0.18))
        case .keyPress:
            events.append(transient(at: 0, intensity: 0.32, sharpness: 0.22))
        case .keyLatch:
            events.append(transient(at: 0, intensity: 0.95, sharpness: 0.60))
            events.append(transient(at: 0.018, intensity: 0.50, sharpness: 0.85))
            events.append(transient(at: 0.035, intensity: 0.30, sharpness: 0.92))
        case .keyBottom:
            events.append(transient(at: 0, intensity: 0.55, sharpness: 0.12))
            events.append(body(at: 0.002, intensity: 0.22, sharpness: 0.05, duration: 0.035))
        case .commit:
            events.append(transient(at: 0, intensity: 1.0, sharpness: 0.42))
            events.append(body(at: 0.004, intensity: 0.50, sharpness: 0.08, duration: 0.085))
            events.append(transient(at: 0.022, intensity: 0.42, sharpness: 0.72))
        case .select:
            events.append(transient(at: 0, intensity: 0.42, sharpness: 0.68))
        case .boundary:
            events.append(transient(at: 0, intensity: 0.60, sharpness: 0.10))
            events.append(body(at: 0.002, intensity: 0.18, sharpness: 0.04, duration: 0.04))
        case .bloom:
            events.append(transient(at: 0, intensity: 0.95, sharpness: 0.34))
            events.append(body(at: 0.003, intensity: 0.42, sharpness: 0.10, duration: 0.07))
            events.append(transient(at: 0.032, intensity: 0.45, sharpness: 0.80))
        case .windUp:
            // Each tick its own light click and its own sound, fading as it slows.
            let times = FeedbackTuning.windUpTimes()
            for (i, time) in times.enumerated() {
                let fade = 1 - Double(i) / Double(times.count) * 0.55
                events.append(transient(at: time, intensity: 0.32 * fade, sharpness: 0.82))
                if let resource = resources[.tickMinor] {
                    events.append(CHHapticEvent(
                        audioResourceID: resource,
                        parameters: [
                            CHHapticEventParameter(parameterID: .audioVolume, value: Float(0.6 * fade)),
                            CHHapticEventParameter(parameterID: .audioPitch, value: i.isMultiple(of: 2) ? -0.04 : 0.04),
                        ],
                        relativeTime: time
                    ))
                }
            }
            return events
        }
        if let resource = resources[shot.sound] {
            events.append(CHHapticEvent(
                audioResourceID: resource,
                parameters: [CHHapticEventParameter(parameterID: .audioVolume, value: shot.volume)],
                relativeTime: 0
            ))
        }
        return events
    }

    private func transient(at time: TimeInterval, intensity: Double, sharpness: Double) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
            ],
            relativeTime: time
        )
    }

    /// A short continuous rumble that decays: the mass of the thing, after the hit.
    private func body(at time: TimeInterval, intensity: Double, sharpness: Double, duration: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
                CHHapticEventParameter(parameterID: .sustained, value: 0),
                CHHapticEventParameter(parameterID: .decayTime, value: Float(duration)),
            ],
            relativeTime: time,
            duration: duration
        )
    }

    private func playShot(_ shot: Shot) {
        if prepareEngine() {
            guard let player = shotPlayers[shot] else { return }
            play(player)
        } else {
            fallbackPlay(shot.sound, volume: Double(shot.volume))
        }
    }

    // MARK: Fallback (no Taptic Engine)

    private func buildFallbackIfNeeded() {
        guard fallback.isEmpty else { return }
        for sound in Sound.allCases {
            guard let url = sound.url else { continue }
            // Ticks overlap during a fast spin; one-shots rarely do.
            let voices = sound.isTick ? 3 : 2
            fallback[sound] = AudioPool(url: url, voices: voices)
        }
    }

    private func fallbackPlay(_ sound: Sound, volume: Double) {
        if fallback.isEmpty {
            configureAudioSession()
            buildFallbackIfNeeded()
        }
        fallback[sound]?.play(volume: Float(volume))
    }

    private func debugLog(_ message: @autoclosure () -> String) {
        #if DEBUG
        let text = message()
        Self.logger.debug("\(text, privacy: .public)")
        #endif
    }

    #if DEBUG
    private static let logger = Logger(subsystem: "Scale", category: "Feedback")
    #endif
}

// MARK: - Catalog

private extension Feedback {
    /// The files in `Resources/Sounds`.
    enum Sound: String, CaseIterable {
        case tickMinor = "tick_minor"
        case tickMid = "tick_mid"
        case tickMajor = "tick_major"
        case engage = "engage"
        case keyPress = "key_press"
        case keyLatch = "key_latch"
        case keyBottom = "key_bottom"
        case commit = "commit"
        case select = "select"

        static func tick(_ weight: TickWeight) -> Sound {
            switch weight {
            case .minor: .tickMinor
            case .mid: .tickMid
            case .major: .tickMajor
            }
        }

        var isTick: Bool {
            self == .tickMinor || self == .tickMid || self == .tickMajor
        }

        /// Synchronized folders copy resources flat into the bundle; the
        /// subdirectory lookup covers a folder-reference setup too.
        var url: URL? {
            Bundle.main.url(forResource: rawValue, withExtension: "wav")
                ?? Bundle.main.url(forResource: rawValue, withExtension: "wav", subdirectory: "Sounds")
        }
    }

    /// The non-tick moments.
    enum Shot: CaseIterable {
        case engage, keyPress, keyLatch, keyBottom, commit, select, boundary, bloom, windUp

        var sound: Sound {
            switch self {
            case .engage: .engage
            case .keyPress: .keyPress
            case .keyLatch: .keyLatch
            case .keyBottom, .boundary: .keyBottom
            case .commit: .commit
            case .select: .select
            case .bloom: .engage
            case .windUp: .tickMinor
            }
        }

        /// Relative to the file's own level, which already sets the hierarchy.
        var volume: Float {
            switch self {
            case .engage: 0.85
            case .keyPress: 0.8
            case .keyLatch: 1.0
            case .keyBottom: 0.9
            case .commit: 1.0
            case .select: 0.8
            case .boundary: 0.4
            case .bloom: 0.7
            case .windUp: 0.6
            }
        }
    }

    /// A few preloaded players per sound, played round robin so quick repeats overlap.
    @MainActor
    final class AudioPool {
        private let players: [AVAudioPlayer]
        private var next = 0

        init?(url: URL, voices: Int) {
            let players = (0..<voices).compactMap { _ in try? AVAudioPlayer(contentsOf: url) }
            guard !players.isEmpty else { return nil }
            for player in players {
                player.prepareToPlay()
            }
            self.players = players
        }

        func play(volume: Float) {
            let player = players[next]
            next = (next + 1) % players.count
            player.volume = volume
            player.currentTime = 0
            player.play()
        }
    }
}
