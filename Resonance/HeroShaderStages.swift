import SwiftUI
import UIKit
import QuartzCore

// MARK: - Inline Interactive Skeuomorphic Vinyl Turntable Hero Card ("All Headphones")
// Zero-clutter Braun / Apple industrial turntable integrated directly on the Overview stage:
// - Direct 1:1 circular finger scrubbing on the vinyl record (never hijacked by outer ScrollViews)
// - 120Hz CADisplayLink heavy-platter inertia physics & intensity-scaled groove tick haptics
// - Articulated brushed-aluminum tonearm that lifts/drops with spring physics on tap

struct AllHeadphonesVinylHeroCard: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let totalDevicesSeconds: Double
    let isActiveSlide: Bool
    let duration: (Double) -> String
    let onOpenHourly: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var engine = TurntableDeckEngine()

    private var normalized24h: [Double] {
        let ceiling = max(signature.hours.max() ?? 0, 1)
        if signature.total <= 0 {
            return (0..<24).map { i in 0.25 + 0.15 * sin(Double(i) * .pi / 6.0) }
        }
        return signature.hours.map { max(0.08, $0 / ceiling) }
    }

    private var deviceShares: [(share: Double, color: Color)] {
        let top = Array(devices.prefix(4))
        guard !top.isEmpty else {
            return [(1.0, Palette.accent)]
        }
        let denom = max(top.reduce(0) { $0 + $1.seconds }, 1)
        return top.enumerated().map { idx, item in
            (max(0.04, item.seconds / denom), stageAccent(for: idx))
        }
    }

    private func stageAccent(for rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.amber
        case 2: Palette.teal
        default: Palette.accentBright
        }
    }

    private var activeHour: Int { engine.activeHour }

    private var activeIntensity: Double {
        normalized24h.indices.contains(activeHour) ? normalized24h[activeHour] : 0.25
    }

    private var activeHourRange: String {
        String(format: "%02d:00 – %02d:00", activeHour, (activeHour + 1) % 24)
    }

    private var activeBlockTitle: String {
        switch activeHour {
        case 0..<6: L10n.tr("persona.night")
        case 6..<12: L10n.tr("persona.morning")
        case 12..<18: L10n.tr("persona.afternoon")
        default: L10n.tr("persona.evening")
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = Palette.stageSpotlight(for: nil, scheme: scheme)
        let isDark = scheme == .dark

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.62) },
                center: UnitPoint(x: 0.45, y: 0.28),
                startRadius: 10,
                endRadius: 235
            )
            .clipShape(shape)

            VStack(spacing: 0) {
                // Top Header: All Headphones + Persona Pill (opens 24h breakdown)
                HStack(alignment: .center, spacing: 8) {
                    Text(L10n.tr("common.all_headphones"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Button {
                        TactileEngine.shared.faderDetent()
                        onOpenHourly()
                    } label: {
                        HStack(spacing: 4.5) {
                            Image(systemName: persona.symbol)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Palette.accent)
                            Text(persona.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Palette.innerWell, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(isActiveSlide ? "overview-persona-button" : "overview-persona-button-all")
                }

                Spacer(minLength: 4)

                // Direct-Manipulation Skeuomorphic Vinyl Turntable Deck
                ZStack {
                    // Rotatable Machined Platter + Black Vinyl Disc
                    ZStack {
                        SkeuomorphicTurntablePlatter(
                            rotation: engine.angle,
                            hours: normalized24h,
                            deviceShares: deviceShares,
                            isPlaying: engine.isPlaying || engine.isActivelyScrubbing,
                            showStrobeLamp: true,
                            isDark: isDark
                        )

                        // Native UIKit circular touch interceptor: 1:1 rotation with zero ScrollView conflict
                        VinylTouchPadOverlay(
                            onBegin: { point, center in
                                engine.beginDrag(point: point, center: center)
                            },
                            onMove: { point, center in
                                engine.updateDrag(point: point, center: center, hours: normalized24h)
                            },
                            onEnd: {
                                engine.endDrag()
                            },
                            onTap: {
                                engine.togglePlay()
                            }
                        )
                    }
                    .frame(width: 230, height: 230)
                    .offset(x: -20)

                    // Articulated Brushed-Aluminum Tonearm (tap directly to lift/drop needle)
                    ArticulatedTonearm(
                        isEngaged: engine.isPlaying || engine.isDragging,
                        grooveJitter: (engine.isPlaying || engine.isDragging)
                            ? sin(engine.angle * 5.5) * (0.28 + activeIntensity * 0.55)
                            : 0,
                        isDark: isDark,
                        scale: 0.78
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        engine.togglePlay()
                    }
                    .offset(x: 104, y: -6)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 244)

                Spacer(minLength: 4)

                // Ultra-Clean Footer: Zero-number persona lockup (morphs subtly to active groove when spinning by hand) + Twin Hardware Micro-Controls
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(engine.isDragging ? Palette.accent : (engine.isPlaying ? Palette.amber : Palette.muted))
                            .frame(width: 6, height: 6)
                            .shadow(
                                color: (engine.isDragging ? Palette.accent : (engine.isPlaying ? Palette.amber : .clear)).opacity(0.65),
                                radius: 3
                            )

                        if engine.isActivelyScrubbing {
                            HStack(spacing: 6) {
                                Text(activeHourRange)
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                                Text(activeBlockTitle)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            .transition(.opacity)
                        } else {
                            Text(persona.levelTag)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .transition(.opacity)
                        }
                    }
                    .lineLimit(1)
                    .animation(.easeInOut(duration: 0.18), value: engine.isActivelyScrubbing)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                    .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                    Spacer(minLength: 6)

                    // Minimalist Braun-style twin micro-controls: 33/45 RPM + Play/Pause needle drop
                    HStack(spacing: 2) {
                        Button {
                            engine.toggleSpeed()
                        } label: {
                            Text(engine.is45RPM ? "45" : "33")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(engine.is45RPM ? Palette.accent : .secondary)
                                .frame(width: 32, height: 26)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(engine.is45RPM ? "45 RPM" : "33⅓ RPM")

                        Rectangle()
                            .fill(Palette.hairline)
                            .frame(width: 0.75, height: 13)

                        Button {
                            engine.togglePlay()
                        } label: {
                            Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(engine.isPlaying ? .primary : Palette.accent)
                                .frame(width: 32, height: 26)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(engine.isPlaying ? L10n.tr("turntable.pause") : L10n.tr("turntable.play"))
                    }
                    .background(Palette.innerWell, in: Capsule())
                }
            }
            .padding(20)
            .frame(minHeight: 378)
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.34 : 0.065),
                    radius: 18,
                    x: 0,
                    y: 8
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color.white.opacity(0.18), Color.white.opacity(0.05)]
                        : [Color.white.opacity(0.96), Color.black.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
        }
        .onAppear {
            engine.start(initialHour: signature.peakHour, reduceMotion: reduceMotion)
            engine.setSlideActive(isActiveSlide)
        }
        .onDisappear {
            engine.stop()
        }
        .onChange(of: isActiveSlide) { _, active in
            engine.setSlideActive(active)
        }
        .onChange(of: reduceMotion) { _, reduced in
            engine.setReduceMotion(reduced)
        }
    }
}

// MARK: - Native UIKit Circular Touchpad Overlay (Prevents Outer ScrollView Gesture Theft)

private struct VinylTouchPadOverlay: UIViewRepresentable {
    let onBegin: (CGPoint, CGPoint) -> Void
    let onMove: (CGPoint, CGPoint) -> Void
    let onEnd: () -> Void
    let onTap: () -> Void

    func makeUIView(context: Context) -> VinylTouchCaptureView {
        let view = VinylTouchCaptureView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = false
        view.onBegin = onBegin
        view.onMove = onMove
        view.onEnd = onEnd
        view.onTap = onTap
        return view
    }

    func updateUIView(_ uiView: VinylTouchCaptureView, context: Context) {
        uiView.onBegin = onBegin
        uiView.onMove = onMove
        uiView.onEnd = onEnd
        uiView.onTap = onTap
    }
}

private final class VinylTouchCaptureView: UIView {
    var onBegin: ((CGPoint, CGPoint) -> Void)?
    var onMove: ((CGPoint, CGPoint) -> Void)?
    var onEnd: (() -> Void)?
    var onTap: (() -> Void)?

    private lazy var rotaryGesture: VinylRotaryGestureRecognizer = {
        let g = VinylRotaryGestureRecognizer(target: self, action: #selector(handleRotary(_:)))
        g.cancelsTouchesInView = true
        return g
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addGestureRecognizer(rotaryGesture)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Only capture touches strictly inside the circular vinyl disc; outer card margins remain free for swiping/scrolling.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let radius = min(bounds.width, bounds.height) * 0.48
        return hypot(point.x - center.x, point.y - center.y) <= radius
    }

    @objc private func handleRotary(_ gesture: VinylRotaryGestureRecognizer) {
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let loc = gesture.location(in: self)
        switch gesture.state {
        case .began:
            onBegin?(loc, center)
        case .changed:
            onMove?(loc, center)
        case .ended:
            if gesture.wasQuickTap {
                onEnd?()
                onTap?()
            } else {
                onEnd?()
            }
        case .cancelled, .failed:
            onEnd?()
        default:
            break
        }
    }
}

private final class VinylRotaryGestureRecognizer: UIGestureRecognizer {
    private var startPoint: CGPoint = .zero
    private var startTime: CFTimeInterval = 0
    private var maxTravel: CGFloat = 0

    var wasQuickTap: Bool {
        maxTravel < 6.0 && (CACurrentMediaTime() - startTime) < 0.28
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        // Never allow outer horizontal pager or vertical ScrollView pan recognizers to steal vinyl scrubbing
        false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first, touches.count == 1 else {
            state = .failed
            return
        }
        startPoint = touch.location(in: view)
        startTime = CACurrentMediaTime()
        maxTravel = 0
        state = .began
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first else { return }
        let loc = touch.location(in: view)
        maxTravel = max(maxTravel, hypot(loc.x - startPoint.x, loc.y - startPoint.y))
        state = .changed
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .cancelled
    }
}

// MARK: - Skeuomorphic Vinyl Platter & Articulated Tonearm Hardware Components

private struct SkeuomorphicTurntablePlatter: View {
    let rotation: Double
    let hours: [Double]
    let deviceShares: [(share: Double, color: Color)]
    let isPlaying: Bool
    let showStrobeLamp: Bool
    let isDark: Bool

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let platterR = min(size.width, size.height) * 0.47
            let vinylR = platterR * 0.915
            let platterRect = CGRect(x: center.x - platterR, y: center.y - platterR, width: platterR * 2, height: platterR * 2)
            let vinylRect = CGRect(x: center.x - vinylR, y: center.y - vinylR, width: vinylR * 2, height: vinylR * 2)

            // 1. Machined aluminum platter casting soft studio shadow onto deck
            ctx.drawLayer { layer in
                layer.addFilter(.shadow(color: Color.black.opacity(isDark ? 0.62 : 0.24), radius: 14, x: 0, y: 8))
                layer.fill(
                    Path(ellipseIn: platterRect),
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color(red: 0.34, green: 0.36, blue: 0.41), Color(red: 0.14, green: 0.15, blue: 0.18)]
                            : [Color(red: 0.90, green: 0.91, blue: 0.94), Color(red: 0.68, green: 0.70, blue: 0.74)]
                        ),
                        startPoint: CGPoint(x: center.x - platterR, y: center.y - platterR),
                        endPoint: CGPoint(x: center.x + platterR, y: center.y + platterR)
                    )
                )
            }

            // 2. Machined chamfered aluminum edge + 54 rotating strobe dots
            ctx.stroke(
                Path(ellipseIn: platterRect.insetBy(dx: 0.8, dy: 0.8)),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.42 : 0.92), Color.black.opacity(0.20)]),
                    startPoint: CGPoint(x: center.x - platterR, y: center.y - platterR),
                    endPoint: CGPoint(x: center.x + platterR, y: center.y + platterR)
                ),
                lineWidth: 1.1
            )

            let strobeCount = 54
            let strobeR = platterR * 0.958
            for i in 0..<strobeCount {
                let a = rotation + (Double(i) / Double(strobeCount)) * (.pi * 2.0)
                let pt = CGPoint(x: center.x + cos(a) * strobeR, y: center.y + sin(a) * strobeR)
                let dotR: CGFloat = i % 3 == 0 ? 1.45 : 0.95
                let lampProximity = showStrobeLamp ? pow(max(0, cos(a - 2.35)), 8.0) : 0.0
                let dotColor: Color = lampProximity > 0.25
                    ? Palette.amber.opacity(0.65 + lampProximity * 0.35)
                    : (isDark ? Color.white.opacity(0.28) : Color.black.opacity(0.26))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(dotColor)
                )
            }

            // 3. Deep obsidian PVC vinyl record body
            ctx.fill(
                Path(ellipseIn: vinylRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 0.11, green: 0.115, blue: 0.135),
                        Color(red: 0.055, green: 0.058, blue: 0.072),
                        Color(red: 0.035, green: 0.038, blue: 0.048)
                    ]),
                    center: CGPoint(x: center.x - vinylR * 0.14, y: center.y - vinylR * 0.18),
                    startRadius: 4,
                    endRadius: vinylR * 1.12
                )
            )

            // 4. Authentic opposing bowtie anisotropic vinyl sheen cones
            ctx.fill(
                Path(ellipseIn: vinylRect),
                with: .conicGradient(
                    Gradient(stops: [
                        .init(color: Color.white.opacity(0.00), location: 0.00),
                        .init(color: Color.white.opacity(0.03), location: 0.06),
                        .init(color: Color.white.opacity(0.16), location: 0.115),
                        .init(color: Color.white.opacity(0.04), location: 0.17),
                        .init(color: Color.white.opacity(0.00), location: 0.25),
                        .init(color: Color.white.opacity(0.00), location: 0.50),
                        .init(color: Color.white.opacity(0.03), location: 0.56),
                        .init(color: Color.white.opacity(0.13), location: 0.615),
                        .init(color: Color.white.opacity(0.03), location: 0.67),
                        .init(color: Color.white.opacity(0.00), location: 0.75),
                        .init(color: Color.white.opacity(0.00), location: 1.00)
                    ]),
                    center: center,
                    angle: .radians(-0.62 + sin(rotation * 2.0) * 0.015)
                )
            )

            // 5. 22 concentric micro-grooves modulated by your real 24-hour listening rhythm
            let grooveCount = 22
            let innerGrooveR = vinylR * 0.42
            let outerGrooveR = vinylR * 0.945
            let stepR = (outerGrooveR - innerGrooveR) / CGFloat(grooveCount)

            for g in 0..<grooveCount {
                let r = innerGrooveR + CGFloat(g) * stepR
                let hIdx = Int((Double(g) / Double(grooveCount)) * 24.0) % 24
                let strength = hours.indices.contains(hIdx) ? hours[hIdx] : 0.35
                let isTrackGap = (g == 6 || g == 13)
                let baseAlpha = isTrackGap ? 0.025 : (0.045 + strength * 0.085)

                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                ctx.stroke(
                    Path(ellipseIn: rect),
                    with: .color(Color.white.opacity(baseAlpha)),
                    lineWidth: isTrackGap ? 1.1 : 0.58
                )

                if !isTrackGap && strength > 0.32 {
                    let arcStart = rotation + (Double(hIdx) / 24.0) * (.pi * 2.0)
                    let arcSpan = 0.25 + strength * 0.85
                    var highlight = Path()
                    highlight.addArc(
                        center: center,
                        radius: r,
                        startAngle: .radians(arcStart),
                        endAngle: .radians(arcStart + arcSpan),
                        clockwise: false
                    )
                    let tint = (g % 6 == 0) ? Palette.accentBright : Color.white
                    ctx.stroke(
                        highlight,
                        with: .color(tint.opacity(0.09 + strength * 0.22)),
                        style: StrokeStyle(lineWidth: 0.85, lineCap: .round)
                    )
                }
            }

            // Glossy dead-wax runout groove
            let deadWaxR = vinylR * 0.375
            ctx.stroke(
                Path(ellipseIn: CGRect(x: center.x - deadWaxR, y: center.y - deadWaxR, width: deadWaxR * 2, height: deadWaxR * 2)),
                with: .color(Color.white.opacity(0.11)),
                lineWidth: 0.7
            )

            // Crisp outer vinyl rim highlight
            ctx.stroke(
                Path(ellipseIn: vinylRect.insetBy(dx: 0.5, dy: 0.5)),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.03), Color.white.opacity(0.14)]),
                    startPoint: CGPoint(x: center.x - vinylR, y: center.y - vinylR),
                    endPoint: CGPoint(x: center.x + vinylR, y: center.y + vinylR)
                ),
                lineWidth: 0.9
            )

            // 6. Tactile matte vinyl record center label (rotates 1:1 with disc)
            let labelR = vinylR * 0.335
            let labelRect = CGRect(x: center.x - labelR, y: center.y - labelR, width: labelR * 2, height: labelR * 2)
            ctx.fill(
                Path(ellipseIn: labelRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 0.16, green: 0.175, blue: 0.215),
                        Color(red: 0.095, green: 0.105, blue: 0.135)
                    ]),
                    center: CGPoint(x: center.x - labelR * 0.2, y: center.y - labelR * 0.2),
                    startRadius: 2,
                    endRadius: labelR * 1.15
                )
            )

            let paperRingR = labelR * 0.91
            ctx.stroke(
                Path(ellipseIn: CGRect(x: center.x - paperRingR, y: center.y - paperRingR, width: paperRingR * 2, height: paperRingR * 2)),
                with: .color(Color.white.opacity(0.12)),
                lineWidth: 0.6
            )

            // Segmented headphone color proportion ring on rotating label
            var arcCursor = rotation - .pi / 2.0
            let shareRingR = labelR * 0.74
            for item in deviceShares {
                let gap = deviceShares.count > 1 ? 0.14 : 0.0
                let span = max(0.24, item.share * (.pi * 2.0) - gap)
                var seg = Path()
                seg.addArc(
                    center: center,
                    radius: shareRingR,
                    startAngle: .radians(arcCursor),
                    endAngle: .radians(arcCursor + span),
                    clockwise: false
                )
                ctx.stroke(
                    seg,
                    with: .color(item.color.opacity(0.92)),
                    style: StrokeStyle(lineWidth: max(2.8, labelR * 0.088), lineCap: .round)
                )
                arcCursor += span + gap
            }

            // Rotating orientation index notch on the label
            let markAngle = rotation - .pi / 2.0
            let m0 = CGPoint(x: center.x + cos(markAngle) * (labelR * 0.34), y: center.y + sin(markAngle) * (labelR * 0.34))
            let m1 = CGPoint(x: center.x + cos(markAngle) * (labelR * 0.56), y: center.y + sin(markAngle) * (labelR * 0.56))
            var mark = Path()
            mark.move(to: m0)
            mark.addLine(to: m1)
            ctx.stroke(mark, with: .color(Color.white.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

            // 7. Machined chrome center spindle
            let collarR = max(7.5, labelR * 0.21)
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - collarR, y: center.y - collarR, width: collarR * 2, height: collarR * 2)),
                with: .color(Color.black.opacity(0.55))
            )
            let spindleR = max(5.2, labelR * 0.145)
            let spindleRect = CGRect(x: center.x - spindleR, y: center.y - spindleR, width: spindleR * 2, height: spindleR * 2)
            ctx.fill(
                Path(ellipseIn: spindleRect),
                with: .linearGradient(
                    Gradient(colors: [Color.white, Color(red: 0.62, green: 0.66, blue: 0.72), Color(red: 0.30, green: 0.33, blue: 0.38)]),
                    startPoint: CGPoint(x: center.x - spindleR, y: center.y - spindleR),
                    endPoint: CGPoint(x: center.x + spindleR, y: center.y + spindleR)
                )
            )

            // 8. Warm optical strobe prism glow at bottom-left rim
            if showStrobeLamp {
                let lampAngle = 2.35
                let lampPos = CGPoint(x: center.x + cos(lampAngle) * (platterR + 5), y: center.y + sin(lampAngle) * (platterR + 5))
                if isPlaying {
                    let glowR: CGFloat = 15
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: lampPos.x - glowR, y: lampPos.y - glowR, width: glowR * 2, height: glowR * 2)),
                        with: .radialGradient(
                            Gradient(colors: [Palette.amber.opacity(0.45), Palette.amber.opacity(0.08), .clear]),
                            center: lampPos,
                            startRadius: 1,
                            endRadius: glowR
                        )
                    )
                }
                let ledR: CGFloat = 2.6
                ctx.fill(
                    Path(ellipseIn: CGRect(x: lampPos.x - ledR, y: lampPos.y - ledR, width: ledR * 2, height: ledR * 2)),
                    with: .color(isPlaying ? Palette.amber : Color.gray.opacity(0.4))
                )
            }
        }
        .drawingGroup()
    }
}

private struct ArticulatedTonearm: View {
    let isEngaged: Bool
    let grooveJitter: Double
    let isDark: Bool
    var scale: CGFloat = 1.0

    var body: some View {
        let armAngle = (isEngaged ? 23.0 + grooveJitter : -11.0)
        let width = 104 * scale
        let height = 212 * scale
        let pivotXFraction = 0.56
        let pivotY = 34 * scale
        let pivotYFraction = Double(pivotY / height)

        ZStack(alignment: .top) {
            // Subtle tonearm rest post where arm parks when lifted
            Circle()
                .fill(isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.14))
                .frame(width: 8 * scale, height: 8 * scale)
                .offset(x: 10 * scale, y: 126 * scale)

            // Gimbal pivot base mount (stationary)
            Circle()
                .fill(
                    RadialGradient(
                        colors: isDark
                            ? [Color(red: 0.28, green: 0.30, blue: 0.35), Color(red: 0.12, green: 0.13, blue: 0.16)]
                            : [Color(red: 0.94, green: 0.95, blue: 0.97), Color(red: 0.74, green: 0.76, blue: 0.80)],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 28 * scale
                    )
                )
                .frame(width: 44 * scale, height: 44 * scale)
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(isDark ? 0.24 : 0.85), lineWidth: 1)
                }
                .shadow(color: .black.opacity(isDark ? 0.45 : 0.16), radius: 7, x: 0, y: 4)
                .position(x: width * pivotXFraction, y: pivotY)

            // Rotating brushed-aluminum tonearm assembly
            Canvas { ctx, size in
                let pivot = CGPoint(x: size.width * pivotXFraction, y: pivotY)

                let cwRect = CGRect(x: pivot.x - 8 * scale, y: pivot.y - 24 * scale, width: 16 * scale, height: 15 * scale)
                let cwPath = Path(roundedRect: cwRect, cornerRadius: 3.5 * scale)
                ctx.fill(
                    cwPath,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 0.76, green: 0.78, blue: 0.82), Color(red: 0.36, green: 0.38, blue: 0.42)]),
                        startPoint: CGPoint(x: cwRect.minX, y: cwRect.midY),
                        endPoint: CGPoint(x: cwRect.maxX, y: cwRect.midY)
                    )
                )

                let capR = 11 * scale
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pivot.x - capR, y: pivot.y - capR, width: capR * 2, height: capR * 2)),
                    with: .radialGradient(
                        Gradient(colors: [Color(red: 0.86, green: 0.88, blue: 0.92), Color(red: 0.34, green: 0.36, blue: 0.42)]),
                        center: CGPoint(x: pivot.x - 3 * scale, y: pivot.y - 3 * scale),
                        startRadius: 1,
                        endRadius: capR * 1.2
                    )
                )

                let elbow = CGPoint(x: pivot.x - 2 * scale, y: pivot.y + 108 * scale)
                let tip = CGPoint(x: pivot.x - 24 * scale, y: pivot.y + 150 * scale)

                var tube = Path()
                tube.move(to: CGPoint(x: pivot.x, y: pivot.y + 8 * scale))
                tube.addLine(to: elbow)
                tube.addQuadCurve(to: tip, control: CGPoint(x: elbow.x - 2 * scale, y: elbow.y + 24 * scale))

                ctx.drawLayer { shadowLayer in
                    shadowLayer.addFilter(.shadow(color: .black.opacity(isDark ? 0.55 : 0.25), radius: 5, x: -3, y: 5))
                    shadowLayer.stroke(
                        tube,
                        with: .linearGradient(
                            Gradient(colors: [Color(red: 0.92, green: 0.93, blue: 0.96), Color(red: 0.62, green: 0.65, blue: 0.70)]),
                            startPoint: CGPoint(x: pivot.x - 10, y: pivot.y),
                            endPoint: CGPoint(x: pivot.x + 10, y: pivot.y + 150 * scale)
                        ),
                        style: StrokeStyle(lineWidth: 4.2 * scale, lineCap: .round, lineJoin: .round)
                    )
                }

                let hsCenter = CGPoint(x: tip.x - 3 * scale, y: tip.y + 6 * scale)
                var headshellCtx = ctx
                headshellCtx.translateBy(x: hsCenter.x, y: hsCenter.y)
                headshellCtx.rotate(by: .degrees(30))
                let hsRect = CGRect(x: -5.5 * scale, y: -11 * scale, width: 11 * scale, height: 22 * scale)
                headshellCtx.fill(
                    Path(roundedRect: hsRect, cornerRadius: 2.5 * scale),
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 0.22, green: 0.24, blue: 0.28), Color(red: 0.08, green: 0.09, blue: 0.11)]),
                        startPoint: CGPoint(x: hsRect.minX, y: hsRect.minY),
                        endPoint: CGPoint(x: hsRect.maxX, y: hsRect.maxY)
                    )
                )
                var lift = Path()
                lift.move(to: CGPoint(x: 5 * scale, y: -2 * scale))
                lift.addLine(to: CGPoint(x: 11 * scale, y: 2 * scale))
                headshellCtx.stroke(lift, with: .color(Color.white.opacity(0.70)), style: StrokeStyle(lineWidth: 1.2 * scale, lineCap: .round))

                if isEngaged {
                    let glowR = 2.6 * scale
                    headshellCtx.fill(
                        Path(ellipseIn: CGRect(x: -glowR, y: 8 * scale - glowR, width: glowR * 2, height: glowR * 2)),
                        with: .color(Palette.accentBright.opacity(0.92))
                    )
                }
            }
            .rotationEffect(
                .degrees(armAngle),
                anchor: UnitPoint(x: pivotXFraction, y: pivotYFraction)
            )
            .animation(.spring(response: 0.58, dampingFraction: 0.78), value: isEngaged)
        }
        .frame(width: width, height: height)
    }
}

// MARK: - 120Hz Display-Synchronized Turntable Physics Engine

@MainActor
@Observable
private final class TurntableDeckEngine {
    var angle: Double = 0
    var angularVelocity: Double = 0
    var isPlaying: Bool = true
    var is45RPM: Bool = false
    var isDragging: Bool = false

    private var displayLink: CADisplayLink?
    private var lastFrameTime: CFTimeInterval = 0
    private var lastTouchAngle: Double?
    private var lastTouchTime: CFTimeInterval = 0
    private var lastHapticSector: Int?
    private var reduceMotion: Bool = false
    private var slideActive: Bool = true
    private var hasInitialized = false

    var targetAutoVelocity: Double {
        guard isPlaying && !reduceMotion && slideActive else { return 0 }
        return is45RPM ? 0.82 : 0.42
    }

    var activeHour: Int {
        let twoPi = Double.pi * 2.0
        var wrapped = (-angle).truncatingRemainder(dividingBy: twoPi)
        if wrapped < 0 { wrapped += twoPi }
        return Int(floor((wrapped / twoPi) * 24.0)) % 24
    }

    var isActivelyScrubbing: Bool {
        isDragging || abs(angularVelocity - targetAutoVelocity) > 0.35
    }

    func start(initialHour: Int, reduceMotion: Bool) {
        self.reduceMotion = reduceMotion
        if !hasInitialized {
            hasInitialized = true
            let twoPi = Double.pi * 2.0
            self.angle = -(Double(initialHour) + 0.5) / 24.0 * twoPi
            self.angularVelocity = targetAutoVelocity
            self.lastHapticSector = initialHour
        }

        guard displayLink == nil else { return }
        let proxy = DisplayLinkProxy { [weak self] link in
            self?.step(timestamp: link.timestamp)
        }
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastFrameTime = 0
    }

    func setSlideActive(_ active: Bool) {
        slideActive = active
        displayLink?.isPaused = !active && !isDragging
        if active {
            lastFrameTime = 0
        }
    }

    func setReduceMotion(_ reduced: Bool) {
        reduceMotion = reduced
    }

    func beginDrag(point: CGPoint, center: CGPoint) {
        displayLink?.isPaused = false
        isDragging = true
        let a = atan2(Double(point.y - center.y), Double(point.x - center.x))
        lastTouchAngle = a
        lastTouchTime = CACurrentMediaTime()
        angularVelocity = 0
        lastHapticSector = activeHour
    }

    func updateDrag(point: CGPoint, center: CGPoint, hours: [Double]) {
        let dx = Double(point.x - center.x)
        let dy = Double(point.y - center.y)
        guard hypot(dx, dy) > 12 else { return }

        let now = CACurrentMediaTime()
        let current = atan2(dy, dx)
        if let prev = lastTouchAngle {
            let delta = atan2(sin(current - prev), cos(current - prev))
            angle += delta

            let dt = max(now - lastTouchTime, 1.0 / 240.0)
            let instantVel = max(-16.0, min(16.0, delta / dt))
            angularVelocity = angularVelocity * 0.58 + instantVel * 0.42

            let sector = activeHour
            if sector != lastHapticSector {
                lastHapticSector = sector
                let intensity = hours.indices.contains(sector) ? Float(hours[sector]) : 0.45
                TactileEngine.shared.dialTick(intensityNormalized: intensity)
            }
        }
        lastTouchAngle = current
        lastTouchTime = now
    }

    func endDrag() {
        isDragging = false
        lastTouchAngle = nil
    }

    func togglePlay() {
        isPlaying.toggle()
        TactileEngine.shared.faderDetent(accent: isPlaying)
    }

    func toggleSpeed() {
        is45RPM.toggle()
        TactileEngine.shared.faderDetent()
    }

    private func step(timestamp: CFTimeInterval) {
        if lastFrameTime == 0 {
            lastFrameTime = timestamp
            return
        }
        let dt = min(max(timestamp - lastFrameTime, 1.0 / 240.0), 0.05)
        lastFrameTime = timestamp

        guard !isDragging else { return }

        let target = targetAutoVelocity
        let damping = isPlaying ? 2.6 : 2.2
        angularVelocity += (target - angularVelocity) * min(1.0, dt * damping)
        if !isPlaying && abs(angularVelocity) < 0.003 {
            angularVelocity = 0
        }
        angle += angularVelocity * dt
    }

    private final class DisplayLinkProxy: NSObject {
        let callback: (CADisplayLink) -> Void
        init(callback: @escaping (CADisplayLink) -> Void) {
            self.callback = callback
        }
        @objc func tick(_ link: CADisplayLink) {
            callback(link)
        }
    }
}
