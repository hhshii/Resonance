import Foundation
import UIKit

/// Crisp, zero-latency iOS Taptic Engine feedback controller.
/// Uses UIKit feedback generators directly so haptics never silently drop after audio playback or auto-shutdown.
@MainActor final class TactileEngine {
    static let shared = TactileEngine()

    private let selectionGen = UISelectionFeedbackGenerator()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let notificationGen = UINotificationFeedbackGenerator()

    private init() {
        prepare()
    }

    var isEnabled: Bool { true }

    func prepare() {
        guard isEnabled else { return }
        selectionGen.prepare()
        lightImpact.prepare()
        mediumImpact.prepare()
        rigidImpact.prepare()
        notificationGen.prepare()
    }

    /// Crisp watch-crown tick for 24-hour chronometer dial & calendar scrubbing.
    func dialTick(intensityNormalized: Float = 0.5) {
        guard isEnabled else { return }
        let clamped = CGFloat(min(max(intensityNormalized, 0.25), 1.0))
        lightImpact.impactOccurred(intensity: 0.45 + 0.55 * clamped)
        lightImpact.prepare()
    }

    /// Noticeable tactile thump when opening a hardware detail sheet.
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
