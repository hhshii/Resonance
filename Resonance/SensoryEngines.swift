import AVFAudio
import CoreHaptics
import Foundation
import UIKit

/// Hybrid CoreHaptics + UIKit Taptic Engine feedback controller (`playsHapticsOnly = true`).
@MainActor final class TactileEngine {
    static let shared = TactileEngine()

    private let selectionGen = UISelectionFeedbackGenerator(), notificationGen = UINotificationFeedbackGenerator()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light), mediumImpact = UIImpactFeedbackGenerator(style: .medium), rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics, minScrubInterval: TimeInterval = 0.018
    private var engine: CHHapticEngine?, scrubTickPlayer: CHHapticPatternPlayer?
    private var engineNeedsStart = true, playersNeedRebuild = true, lastScrubUptime: TimeInterval = 0

    private init() {
        registerLifecycleObservers()
        prepare()
    }

    private func registerLifecycleObservers() {
        func observe(_ name: Notification.Name, _ action: @escaping @MainActor (TactileEngine, Notification) -> Void) {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                MainActor.assumeIsolated { if let self { action(self, note) } }
            }
        }
        observe(UIApplication.willEnterForegroundNotification) { me, _ in me.prepareAfterReset(tearDown: false) }
        observe(UIApplication.didEnterBackgroundNotification) { me, _ in me.engineNeedsStart = true }
        observe(AVAudioSession.interruptionNotification) { me, note in
            me.engineNeedsStart = true
            if (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue { me.prepare() }
        }
        observe(AVAudioSession.mediaServicesWereResetNotification) { me, _ in me.prepareAfterReset(tearDown: true) }
    }

    private func prepareAfterReset(tearDown: Bool) {
        if tearDown { tearDownCoreHaptics() } else { engineNeedsStart = true }
        prepare()
    }

    private func tearDownCoreHaptics(dropEngine: Bool = true) {
        scrubTickPlayer = nil
        if dropEngine { engine = nil }
        engineNeedsStart = true
        playersNeedRebuild = true
    }

    func prepare() {
        ([selectionGen, lightImpact, mediumImpact, rigidImpact, notificationGen] as [UIFeedbackGenerator]).forEach { $0.prepare() }
        if supportsCoreHaptics { _ = ensureEngineReady() }
    }

    @discardableResult
    private func ensureEngineReady() -> Bool {
        guard supportsCoreHaptics else { return false }
        do {
            if engine == nil {
                let created = try CHHapticEngine()
                created.playsHapticsOnly = true
                created.isAutoShutdownEnabled = true
                created.stoppedHandler = { [weak self] _ in Task { @MainActor [weak self] in self?.engineNeedsStart = true } }
                created.resetHandler = { [weak self] in
                    Task { @MainActor [weak self] in
                        self?.tearDownCoreHaptics(dropEngine: false)
                        _ = self?.ensureEngineReady()
                    }
                }
                engine = created
                tearDownCoreHaptics(dropEngine: false)
            }
            guard let engine else { return false }
            if engineNeedsStart {
                try engine.start()
                engineNeedsStart = false
            }
            if playersNeedRebuild || scrubTickPlayer == nil {
                try buildPlayers(on: engine)
                playersNeedRebuild = false
            }
            return true
        } catch {
            tearDownCoreHaptics()
            return false
        }
    }

    private func buildPlayers(on engine: CHHapticEngine) throws {
        let p = CHHapticEventParameter.init
        let events = [
            CHHapticEvent(eventType: .hapticTransient, parameters: [p(.hapticIntensity, 0.90), p(.hapticSharpness, 0.52)], relativeTime: 0),
            CHHapticEvent(eventType: .hapticContinuous, parameters: [p(.hapticIntensity, 0.36), p(.hapticSharpness, 0.48), p(.attackTime, 0), p(.decayTime, 0.12), p(.sustained, 0)], relativeTime: 0, duration: 0.022),
        ]
        scrubTickPlayer = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
    }

    /// 1:1 watch-crown & scrub tick with pitch/sharpness & texture grain scaled by normalized intensity and optional dB >= 80.
    func dialTick(intensityNormalized: Float = 0.5, decibels: Double? = nil) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastScrubUptime >= minScrubInterval else { return }
        lastScrubUptime = now

        let norm = min(max(intensityNormalized, 0.0), 1.0), isLoud = (decibels ?? 0) >= 80.0
        let intensityMult: Float = isLoud ? min(1.0, 0.84 + 0.16 * norm) : (0.38 + 0.56 * norm)
        let sharpnessShift: Float = isLoud ? (0.34 + 0.14 * norm) : (-0.24 + 0.50 * norm)

        func playTick() -> Bool {
            guard ensureEngineReady(), let player = scrubTickPlayer else { return false }
            do {
                try player.sendParameters([
                    .init(parameterID: .hapticIntensityControl, value: intensityMult, relativeTime: 0),
                    .init(parameterID: .hapticSharpnessControl, value: sharpnessShift, relativeTime: 0),
                ], atTime: CHHapticTimeImmediate)
                try player.start(atTime: CHHapticTimeImmediate)
                return true
            } catch {
                (engineNeedsStart, playersNeedRebuild) = (true, true)
                return false
            }
        }
        if playTick() || (supportsCoreHaptics && playTick()) { return }
        fireImpact(isLoud ? rigidImpact : lightImpact, intensity: isLoud ? CGFloat(intensityMult) : 0.45 + 0.55 * CGFloat(min(max(norm, 0.25), 1.0)))
    }

    private func fireImpact(_ generator: UIImpactFeedbackGenerator, intensity: CGFloat) {
        generator.impactOccurred(intensity: intensity)
        generator.prepare()
    }
    private func fireNotification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notificationGen.notificationOccurred(type)
        notificationGen.prepare()
    }
    func shockwavePulse() { fireImpact(mediumImpact, intensity: 0.85) }
    func faderDetent(accent: Bool = false) {
        if accent {
            fireImpact(rigidImpact, intensity: 0.72)
        } else {
            selectionGen.selectionChanged()
            selectionGen.prepare()
        }
    }
    func lockConfirm() { fireNotification(.success) }
    func warningFeedback() { fireNotification(.warning) }
}
