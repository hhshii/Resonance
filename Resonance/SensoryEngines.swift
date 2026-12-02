import AVFAudio
import CoreHaptics
import Foundation
import UIKit

/// Hybrid CoreHaptics + UIKit Taptic Engine feedback controller.
/// Configures `playsHapticsOnly = true` so acoustic scrubbing never ducks AirPods/headphone audio,
/// and falls back cleanly to pre-warmed UIKit feedback generators on Simulator or transient interruptions.
@MainActor final class TactileEngine {
    static let shared = TactileEngine()

    private let selectionGen = UISelectionFeedbackGenerator()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let notificationGen = UINotificationFeedbackGenerator()

    private let supportsCoreHaptics: Bool
    private var engine: CHHapticEngine?
    private var scrubTickPlayer: CHHapticPatternPlayer?
    private var thresholdWallPlayer: CHHapticPatternPlayer?

    private var engineNeedsStart = true
    private var playersNeedRebuild = true
    private var lastScrubUptime: TimeInterval = 0
    private let minScrubInterval: TimeInterval = 0.018

    private init() {
        self.supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        registerLifecycleObservers()
        prepare()
    }

    var isEnabled: Bool { true }

    private func registerLifecycleObservers() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.engineNeedsStart = true
                self?.prepare()
            }
        }
        nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.engineNeedsStart = true
            }
        }
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let rawType = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                guard let self else { return }
                self.engineNeedsStart = true
                if rawType == AVAudioSession.InterruptionType.ended.rawValue {
                    self.prepare()
                }
            }
        }
        nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.tearDownCoreHaptics()
                self.prepare()
            }
        }
    }

    private func tearDownCoreHaptics() {
        scrubTickPlayer = nil
        thresholdWallPlayer = nil
        engine = nil
        engineNeedsStart = true
        playersNeedRebuild = true
    }

    func prepare() {
        guard isEnabled else { return }
        selectionGen.prepare()
        lightImpact.prepare()
        mediumImpact.prepare()
        rigidImpact.prepare()
        notificationGen.prepare()
        guard supportsCoreHaptics else { return }
        _ = ensureEngineReady()
    }

    @discardableResult
    private func ensureEngineReady() -> Bool {
        guard supportsCoreHaptics else { return false }
        do {
            if engine == nil {
                let created = try CHHapticEngine()
                created.playsHapticsOnly = true
                created.isAutoShutdownEnabled = true
                created.stoppedHandler = { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.engineNeedsStart = true
                    }
                }
                created.resetHandler = { [weak self] in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.scrubTickPlayer = nil
                        self.thresholdWallPlayer = nil
                        self.playersNeedRebuild = true
                        self.engineNeedsStart = true
                        _ = self.ensureEngineReady()
                    }
                }
                engine = created
                engineNeedsStart = true
                playersNeedRebuild = true
            }

            guard let engine else { return false }
            if engineNeedsStart {
                try engine.start()
                engineNeedsStart = false
            }
            if playersNeedRebuild || scrubTickPlayer == nil || thresholdWallPlayer == nil {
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
        let transient = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.90),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.52)
            ],
            relativeTime: 0
        )
        let grain = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.36),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.48),
                CHHapticEventParameter(parameterID: .attackTime, value: 0.0),
                CHHapticEventParameter(parameterID: .decayTime, value: 0.12),
                CHHapticEventParameter(parameterID: .sustained, value: 0.0)
            ],
            relativeTime: 0,
            duration: 0.022
        )
        scrubTickPlayer = try engine.makePlayer(
            with: CHHapticPattern(events: [transient, grain], parameters: [])
        )

        let wallPrimary = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.96),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.90)
            ],
            relativeTime: 0
        )
        let wallEcho = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.68),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
            ],
            relativeTime: 0.028
        )
        thresholdWallPlayer = try engine.makePlayer(
            with: CHHapticPattern(events: [wallPrimary, wallEcho], parameters: [])
        )
    }

    /// 1:1 watch-crown & scrub tick with pitch/sharpness & texture grain scaled by normalized intensity and optional dB >= 80.
    func dialTick(intensityNormalized: Float = 0.5, decibels: Double? = nil) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastScrubUptime >= minScrubInterval else { return }
        lastScrubUptime = now

        let norm = min(max(intensityNormalized, 0.0), 1.0)
        let isLoud = (decibels ?? 0) >= 80.0
        let intensityMult: Float = isLoud ? min(1.0, 0.84 + 0.16 * norm) : (0.38 + 0.56 * norm)
        let sharpnessShift: Float = isLoud ? (0.34 + 0.14 * norm) : (-0.24 + 0.50 * norm)

        if ensureEngineReady(), let player = scrubTickPlayer {
            do {
                try player.sendParameters([
                    CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: intensityMult, relativeTime: 0),
                    CHHapticDynamicParameter(parameterID: .hapticSharpnessControl, value: sharpnessShift, relativeTime: 0)
                ], atTime: CHHapticTimeImmediate)
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {
                engineNeedsStart = true
                playersNeedRebuild = true
                if ensureEngineReady(),
                   let rebuilt = scrubTickPlayer,
                   (try? rebuilt.sendParameters([
                       CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: intensityMult, relativeTime: 0),
                       CHHapticDynamicParameter(parameterID: .hapticSharpnessControl, value: sharpnessShift, relativeTime: 0)
                   ], atTime: CHHapticTimeImmediate)) != nil,
                   (try? rebuilt.start(atTime: CHHapticTimeImmediate)) != nil {
                    return
                }
            }
        }

        if isLoud {
            rigidImpact.impactOccurred(intensity: CGFloat(intensityMult))
            rigidImpact.prepare()
        } else {
            let clamped = CGFloat(min(max(norm, 0.25), 1.0))
            lightImpact.impactOccurred(intensity: 0.45 + 0.55 * clamped)
            lightImpact.prepare()
        }
    }

    /// Mechanical double-pulse barrier detent when crossing the 80 dB(A) WHO acoustic threshold.
    func boundaryDetent(enteringLoudZone: Bool) {
        guard isEnabled else { return }
        lastScrubUptime = ProcessInfo.processInfo.systemUptime
        if ensureEngineReady(), let wall = thresholdWallPlayer {
            do {
                try wall.sendParameters([
                    CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: enteringLoudZone ? 1.0 : 0.72, relativeTime: 0),
                    CHHapticDynamicParameter(parameterID: .hapticSharpnessControl, value: enteringLoudZone ? 0.08 : -0.18, relativeTime: 0)
                ], atTime: CHHapticTimeImmediate)
                try wall.start(atTime: CHHapticTimeImmediate)
                return
            } catch {
                engineNeedsStart = true
                playersNeedRebuild = true
            }
        }
        rigidImpact.impactOccurred(intensity: enteringLoudZone ? 0.92 : 0.65)
        rigidImpact.prepare()
    }

    /// Warm, tangible thump when opening a hardware detail sheet.
    func shockwavePulse() {
        guard isEnabled else { return }
        mediumImpact.impactOccurred(intensity: 0.85)
        mediumImpact.prepare()
    }

    /// Crisp tactile detent when switching tabs, cards, segments, or timeline bars.
    func faderDetent(accent: Bool = false) {
        guard isEnabled else { return }
        if accent {
            rigidImpact.impactOccurred(intensity: 0.72)
            rigidImpact.prepare()
        } else {
            selectionGen.selectionChanged()
            selectionGen.prepare()
        }
    }

    /// Clear confirmation feedback when saving, resetting, connecting, or enabling haptics.
    func lockConfirm() {
        guard isEnabled else { return }
        notificationGen.notificationOccurred(.success)
        notificationGen.prepare()
    }

    /// Subtle warning haptic when a retry yields no records.
    func warningFeedback() {
        guard isEnabled else { return }
        notificationGen.notificationOccurred(.warning)
        notificationGen.prepare()
    }
}
