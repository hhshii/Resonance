import SwiftUI
import UIKit

// MARK: - SIGNATURE AUTHORED MOMENT: Clean Horological 24-Hour Listening Chronometer
// Restrained Apple Watch clarity: open uncaged silhouette, vibrant default overview,
// crisp dim-to-focus active state, pure shortest-arc pointer motion & CoreHaptics crown detents.

enum ChronometerLayoutMode {
    case combined
    case dialOnly
    case daypartsOnly
}

struct CircadianChronometerSection: View {
    let signature: ListeningSignature
    let duration: (Double) -> String
    var layoutMode: ChronometerLayoutMode = .combined
    var fillsHeight: Bool = false
    var externalFocusedHour: Binding<Int?>? = nil

    @State private var localFocusedHour: Int?
    @State private var isScrubbing = false
    @State private var entranceProgress: Double = 0
    @State private var dialPosition: Double

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private let blockRanges = ["00–06", "06–12", "12–18", "18–24"]
    private let blockIcons = ["moon.stars.fill", "sunrise.fill", "sun.max.fill", "sunset.fill"]

    init(
        signature: ListeningSignature,
        duration: @escaping (Double) -> String,
        layoutMode: ChronometerLayoutMode = .combined,
        fillsHeight: Bool = false,
        focusedHour: Binding<Int?>? = nil
    ) {
        self.signature = signature
        self.duration = duration
        self.layoutMode = layoutMode
        self.fillsHeight = fillsHeight
        self.externalFocusedHour = focusedHour
        self._dialPosition = State(initialValue: Double(focusedHour?.wrappedValue ?? signature.peakHour))
    }

    private var focusedHour: Int? {
        get { externalFocusedHour?.wrappedValue ?? localFocusedHour }
        nonmutating set {
            if let externalFocusedHour {
                externalFocusedHour.wrappedValue = newValue
            } else {
                localFocusedHour = newValue
            }
        }
    }

    private var activeHour: Int {
        focusedHour ?? signature.peakHour
    }

    private var isInspecting: Bool {
        focusedHour != nil || isScrubbing
    }

    private var canResetPeak: Bool {
        guard let focusedHour else { return false }
        return focusedHour != signature.peakHour
    }

    private func shortestHourDelta(from current: Double, to target: Double) -> Double {
        let modCurrent = ((current.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
        var delta = target - modCurrent
        if delta > 12.0 { delta -= 24.0 }
        if delta < -12.0 { delta += 24.0 }
        return delta
    }

    private func animateDial(to targetHour: Int, duration: Double = 0.32, bounce: Double = 0.08) {
        let delta = shortestHourDelta(from: dialPosition, to: Double(targetHour))
        if reduceMotion {
            dialPosition += delta
        } else {
            withAnimation(.spring(duration: duration, bounce: bounce)) {
                dialPosition += delta
            }
        }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor

        switch layoutMode {
        case .combined:
            VStack(alignment: .leading, spacing: 16) {
                dialCardView
                daypartsGridView
            }
        case .dialOnly:
            dialCardView
        case .daypartsOnly:
            daypartsGridView
        }
    }

    @ViewBuilder
    private var dialCardView: some View {
        let hourSec = signature.hours.indices.contains(activeHour) ? signature.hours[activeHour] : 0
        let hourShare = signature.total > 0 ? hourSec / signature.total : 0
        let isRestingPeak = !isInspecting && activeHour == signature.peakHour && hourSec > 0

        // Dim intensity for non-active bars: 0.0 in vibrant default overview, 0.44 when inspecting, 0.66 while actively dragging
        let dimLevel: Double = isScrubbing ? 0.66 : (focusedHour != nil ? 0.44 : 0.0)
        let activeEmphasis: Double = isScrubbing ? 1.0 : (focusedHour != nil ? 0.65 : 0.0)

        SculptedBentoCard(padding: 20, cornerRadius: 30, spacing: 14, fillsHeight: fillsHeight) {
            let header = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
            header {
                Text(L10n.tr("dial.title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.84)

                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                if canResetPeak || !typeSize.isAccessibilitySize {
                    Button {
                        TactileEngine.shared.faderDetent()
                        let peak = signature.peakHour
                        if reduceMotion {
                            focusedHour = nil
                            dialPosition += shortestHourDelta(from: dialPosition, to: Double(peak))
                        } else {
                            withAnimation(.spring(duration: 0.30, bounce: 0.06)) {
                                focusedHour = nil
                                dialPosition += shortestHourDelta(from: dialPosition, to: Double(peak))
                            }
                        }
                    } label: {
                        Text(L10n.tr("dial.reset_peak"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Palette.accent.opacity(0.12), in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.95))
                    .opacity(canResetPeak ? 1 : 0)
                    .scaleEffect(canResetPeak ? 1 : 0.92)
                    .allowsHitTesting(canResetPeak)
                    .accessibilityHidden(!canResetPeak)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0), value: canResetPeak)

            if fillsHeight {
                Spacer(minLength: 0)
            }

            if !typeSize.isAccessibilitySize {
                ZStack {
                    // Soft, restrained studio bloom behind the open bezel (same calm depth as original, gently breathes on touch)
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Palette.accent.opacity(scheme == .dark ? 0.19 : 0.11),
                                    Palette.accentBright.opacity(scheme == .dark ? 0.055 : 0.035),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 24,
                                endRadius: 138
                            )
                        )
                        .frame(width: 276, height: 276)
                        .scaleEffect(isScrubbing && !reduceMotion ? 1.03 : 1.0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0), value: isScrubbing)
                        .allowsHitTesting(false)

                    ChronometerDialCanvas(
                        hours: signature.hours,
                        activeHour: activeHour,
                        peakHour: signature.peakHour,
                        isDark: scheme == .dark,
                        accent: Palette.accent,
                        accentBright: Palette.accentBright,
                        amber: Palette.amber,
                        dialPosition: dialPosition,
                        progress: entranceProgress,
                        dimProgress: dimLevel,
                        activeProgress: activeEmphasis,
                        scrubProgress: isScrubbing ? 1.0 : 0.0
                    )
                    .animation(
                        reduceMotion ? nil : .spring(duration: isScrubbing ? 0.14 : 0.28, bounce: 0.0),
                        value: dimLevel
                    )
                    .animation(
                        reduceMotion ? nil : .spring(duration: isScrubbing ? 0.14 : 0.26, bounce: isScrubbing ? 0.0 : 0.06),
                        value: isScrubbing
                    )
                    .accessibilityHidden(true)

                    // Center Luminous Horological Readout
                    VStack(spacing: 3) {
                        Text(String(format: "%02d:00–%02d:00", activeHour, activeHour + 1))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.accent)
                            .contentTransition(.numericText(value: Double(activeHour)))
                            .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)

                        if hourSec > 0 {
                            MetricDurationText(seconds: hourSec, style: .bento)
                                .accessibilityIdentifier("chronometer-active-reading")
                        } else {
                            Text(L10n.tr("common.no_record"))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .accessibilityIdentifier("chronometer-active-reading")
                        }

                        Text(
                            hourSec > 0
                                ? (isRestingPeak
                                   ? "\(L10n.tr("common.peak")) · \(L10n.sharePercent(hourShare))"
                                   : L10n.fmt("chart.day_share_fmt", L10n.sharePercent(hourShare)))
                                : L10n.tr("dial.no_hour_playback")
                        )
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .contentTransition(.numericText(value: hourShare))
                        .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)
                    }
                    .frame(maxWidth: 132)
                    .scaleEffect(isScrubbing && !reduceMotion ? 1.025 : 1.0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.16, bounce: 0.0), value: isScrubbing)
                    .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 288)
                .overlay {
                    ChronometerDialGestureOverlay(
                        onTap: { point, size in
                            handleDialPoint(point, in: size, isTap: true, isEntering: true)
                            finishDialScrub()
                        },
                        onScrubChanged: { point, size, began in
                            handleDialPoint(point, in: size, isTap: false, isEntering: began || !isScrubbing)
                        },
                        onScrubEnded: {
                            finishDialScrub()
                        }
                    )
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(L10n.tr("dial.title"))
                .accessibilityValue(
                    "\(String(format: "%02d:00–%02d:00", activeHour, activeHour + 1)), \(hourSec > 0 ? duration(hourSec) : L10n.tr("common.no_record"))"
                )
                .accessibilityAdjustableAction { direction in
                    let step = (direction == .increment) ? 1 : -1
                    let nextHour = (activeHour + step + 24) % 24
                    TactileEngine.shared.dialTick(intensityNormalized: 0.6)
                    focusedHour = nextHour
                    animateDial(to: nextHour, duration: 0.24, bounce: 0.04)
                }
                .studioAudioGraph(lazy: {
                    let slots = (0..<24).map { String(format: "%02d:00–%02d:00", $0, $0 + 1) }
                    return .duration(
                        StudioDurationSeriesAudioGraph(
                            title: L10n.tr("dial.title"),
                            summary: hourSec > 0 ? duration(hourSec) : nil,
                            xAxisTitle: L10n.tr("chart.hourly_title"),
                            seriesName: L10n.tr("lens.duration"),
                            points: (0..<24).map { h in
                                StudioAudioGraphPoint(label: slots[h], value: (signature.hours.indices.contains(h) ? signature.hours[h] : 0) / 60.0)
                            },
                            isContinuous: true
                        )
                    )
                })
                .onAppear {
                    dialPosition = Double(activeHour)
                    if reduceMotion {
                        entranceProgress = 1.0
                    } else if entranceProgress < 1.0 {
                        withAnimation(.spring(duration: 0.44, bounce: 0.06)) {
                            entranceProgress = 1.0
                        }
                    }
                }
                .onChange(of: signature.peakHour) { _, newPeak in
                    if focusedHour == nil {
                        animateDial(to: newPeak, duration: 0.30, bounce: 0.06)
                    }
                }
                .onChange(of: focusedHour) { _, newVal in
                    let target = newVal ?? signature.peakHour
                    if !isScrubbing {
                        animateDial(to: target, duration: 0.32, bounce: 0.08)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.fmt("chart.daily_peak_fmt", signature.hourRange(signature.peakHour)))
                        .font(.headline)
                    Text(duration(hourSec))
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                        .accessibilityIdentifier("chronometer-active-reading")
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private var daypartsGridView: some View {
        let maxBlock = max(signature.blockSeconds.max() ?? 1, 1)
        let activeBlock = activeHour / 6

        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { idx in
                    daypartTileView(idx: idx, maxBlock: maxBlock, activeBlock: activeBlock)
                }
            }
        } else if fillsHeight && layoutMode == .daypartsOnly {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    daypartTileView(idx: 0, maxBlock: maxBlock, activeBlock: activeBlock)
                    daypartTileView(idx: 1, maxBlock: maxBlock, activeBlock: activeBlock)
                }
                HStack(spacing: 12) {
                    daypartTileView(idx: 2, maxBlock: maxBlock, activeBlock: activeBlock)
                    daypartTileView(idx: 3, maxBlock: maxBlock, activeBlock: activeBlock)
                }
            }
            .frame(maxHeight: .infinity)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(0..<4, id: \.self) { idx in
                    daypartTileView(idx: idx, maxBlock: maxBlock, activeBlock: activeBlock)
                }
            }
        }
    }

    @ViewBuilder
    private func daypartTileView(idx: Int, maxBlock: Double, activeBlock: Int) -> some View {
        let sec = signature.blockSeconds[idx]
        let share = signature.total > 0 ? sec / signature.total : 0
        let selected = activeBlock == idx
        let tileColor = Palette.accent

        Button {
            let sliceStart = idx * 6
            let slice = sliceStart..<(sliceStart + 6)
            let bestInBlock = slice.max(by: { signature.hours[$0] < signature.hours[$1] }) ?? sliceStart
            TactileEngine.shared.faderDetent(accent: true)
            if reduceMotion {
                focusedHour = bestInBlock
                dialPosition += shortestHourDelta(from: dialPosition, to: Double(bestInBlock))
            } else {
                withAnimation(.spring(duration: 0.34, bounce: 0.10)) {
                    focusedHour = bestInBlock
                    dialPosition += shortestHourDelta(from: dialPosition, to: Double(bestInBlock))
                }
            }
        } label: {
            SculptedBentoCard(padding: 15, cornerRadius: 22, spacing: 8, fillsHeight: fillsHeight && layoutMode == .daypartsOnly) {
                let heading = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 6))
                heading {
                    Label {
                        Text(L10n.daypart(idx))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: blockIcons[idx])
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? tileColor : Palette.muted)
                            .symbolEffect(.bounce.up.byLayer, value: selected)
                            .symbolEffectsRemoved(reduceMotion)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    Text(L10n.sharePercent(share, maxFractionDigits: 0))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(selected ? Color.primary : Palette.muted)
                        .fixedSize(horizontal: true, vertical: false)
                }

                if fillsHeight && layoutMode == .daypartsOnly {
                    Spacer(minLength: 4)
                }

                Text(sec > 0 ? duration(sec) : L10n.tr("common.no_record"))
                    .font(typeSize.isAccessibilitySize ? .headline.weight(.bold) : .system(size: fillsHeight && layoutMode == .daypartsOnly ? 20 : 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(sec > 0 ? .primary : Palette.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.76)
                    .frame(minHeight: (fillsHeight && layoutMode == .daypartsOnly) ? 26 : 22, alignment: .leading)

                if fillsHeight && layoutMode == .daypartsOnly {
                    Spacer(minLength: 4)
                }

                AcousticProgressBar(
                    fraction: sec / maxBlock,
                    color: selected ? Palette.accent : Palette.accentBright.opacity(0.58),
                    height: 5
                )

                Text(L10n.fmt("daypart.hours_range_fmt", blockRanges[idx]))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(tileColor.opacity(selected ? (scheme == .dark ? 0.09 : 0.04) : 0))
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(tileColor.opacity(selected ? 0.72 : 0), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: selected)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("chronometer-block-\(idx)")
    }

    private func handleDialPoint(_ location: CGPoint, in size: CGSize, isTap: Bool, isEntering: Bool) {
        let cx = size.width / 2.0
        let cy = size.height / 2.0
        let dx = location.x - cx
        let dy = location.y - cy
        guard hypot(dx, dy) > 22 else { return }

        var angle = atan2(dy, dx) + .pi / 2.0
        if angle < 0 { angle += .pi * 2.0 }
        let continuousHour = (angle / (.pi * 2.0)) * 24.0
        let rawHour = Int(round(continuousHour)) % 24
        let peakHourSec = max(signature.hours[signature.peakHour], 1)

        if focusedHour != rawHour {
            let norm = Float(min(max(signature.hours[rawHour] / peakHourSec, 0.22), 1.0))
            TactileEngine.shared.dialTick(intensityNormalized: norm)
        }

        if isTap || isEntering {
            if isScrubbing != !isTap { isScrubbing = !isTap }
            if focusedHour != rawHour { focusedHour = rawHour }
            let delta = shortestHourDelta(from: dialPosition, to: Double(rawHour))
            if reduceMotion {
                dialPosition += delta
            } else {
                withAnimation(.spring(duration: 0.22, bounce: 0.04)) {
                    dialPosition += delta
                }
            }
        } else {
            if focusedHour != rawHour { focusedHour = rawHour }
            let delta = shortestHourDelta(from: dialPosition, to: continuousHour)
            if abs(delta) > 0.002 {
                dialPosition += delta
            }
        }
    }

    private func finishDialScrub() {
        let target = Double(activeHour)
        let delta = shortestHourDelta(from: dialPosition, to: target)
        if reduceMotion {
            isScrubbing = false
            dialPosition += delta
        } else {
            withAnimation(.spring(duration: 0.22, bounce: 0.06)) {
                isScrubbing = false
                dialPosition += delta
            }
        }
    }
}

// MARK: - Scroll-Friendly Orbital Dial Gesture Overlay (Never Blocks Vertical ScrollView, Always Resets on Cancel)

private struct ChronometerDialGestureOverlay: UIViewRepresentable {
    let onTap: (CGPoint, CGSize) -> Void
    let onScrubChanged: (CGPoint, CGSize, Bool) -> Void
    let onScrubEnded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap, onScrubChanged: onScrubChanged, onScrubEnded: onScrubEnded)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)

        let longPress = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        longPress.minimumPressDuration = 0.14
        longPress.allowableMovement = 12
        longPress.cancelsTouchesInView = false
        view.addGestureRecognizer(longPress)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onScrubChanged = onScrubChanged
        context.coordinator.onScrubEnded = onScrubEnded
    }

    final class Coordinator: NSObject {
        var onTap: (CGPoint, CGSize) -> Void
        var onScrubChanged: (CGPoint, CGSize, Bool) -> Void
        var onScrubEnded: () -> Void

        init(
            onTap: @escaping (CGPoint, CGSize) -> Void,
            onScrubChanged: @escaping (CGPoint, CGSize, Bool) -> Void,
            onScrubEnded: @escaping () -> Void
        ) {
            self.onTap = onTap
            self.onScrubChanged = onScrubChanged
            self.onScrubEnded = onScrubEnded
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended, let view = recognizer.view else { return }
            onTap(recognizer.location(in: view), view.bounds.size)
        }

        @objc func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let loc = recognizer.location(in: view)
            switch recognizer.state {
            case .began:
                onScrubChanged(loc, view.bounds.size, true)
            case .changed:
                onScrubChanged(loc, view.bounds.size, false)
            case .ended, .cancelled, .failed:
                onScrubEnded()
            default:
                break
            }
        }
    }
}

// MARK: - @Animatable Clean 360° 24-Hour Chronometer Dial Canvas

private struct ChronometerDialCanvas: View, Animatable {
    let hours: [Double]
    let activeHour: Int
    let peakHour: Int
    let isDark: Bool
    let accent: Color
    let accentBright: Color
    let amber: Color

    var dialPosition: Double
    var progress: Double
    var dimProgress: Double
    var activeProgress: Double
    var scrubProgress: Double

    var animatableData: AnimatablePair<
        AnimatablePair<Double, Double>,
        AnimatablePair<Double, AnimatablePair<Double, Double>>
    > {
        get {
            AnimatablePair(
                AnimatablePair(dialPosition, progress),
                AnimatablePair(dimProgress, AnimatablePair(activeProgress, scrubProgress))
            )
        }
        set {
            dialPosition = newValue.first.first
            progress = newValue.first.second
            dimProgress = newValue.second.first
            activeProgress = newValue.second.second.first
            scrubProgress = newValue.second.second.second
        }
    }

    private static let unit48: [(cos: Double, sin: Double)] = (0..<48).map { t in
        let rad = (Double(t) / 48.0) * (.pi * 2.0) - .pi / 2.0
        return (cos(rad), sin(rad))
    }

    private static let unit24: [(cos: Double, sin: Double)] = (0..<24).map { h in
        let rad = (Double(h) / 24.0) * (.pi * 2.0) - .pi / 2.0
        return (cos(rad), sin(rad))
    }

    private static let cardinals: [(hour: Int, text: String, cos: Double, sin: Double)] = [(0, "00"), (6, "06"), (12, "12"), (18, "18")].map { hr, txt in
        let rad = (Double(hr) / 24.0) * (.pi * 2.0) - .pi / 2.0
        return (hr, txt, cos(rad), sin(rad))
    }

    var body: some View {
        let maxVal = max(hours.max() ?? 1, 1)

        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = min(size.width, size.height) * 0.382
            let innerR = outerR * 0.67
            let maxBarLen = outerR - innerR - 4.0
            let r0 = innerR + 4.5

            let wrappedDial = ((dialPosition.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
            let dialRad = (wrappedDial / 24.0) * (.pi * 2.0) - .pi / 2.0
            let dialCos = cos(dialRad)
            let dialSin = sin(dialRad)
            let bezelInk = isDark ? Color.white : Color(red: 0.04, green: 0.14, blue: 0.34)

            // 1. Crisp, open single watch bezel ring
            let baseRingRect = CGRect(
                x: center.x - innerR, y: center.y - innerR,
                width: innerR * 2, height: innerR * 2
            )
            context.stroke(
                Path(ellipseIn: baseRingRect),
                with: .color(bezelInk.opacity(isDark ? (0.14 + 0.07 * scrubProgress) : (0.10 + 0.06 * scrubProgress))),
                lineWidth: 1.0
            )

            // 2. Batched 48 half-hour bezel ticks
            var minorTicks = Path()
            var cardinalTicks = Path()
            for t in 0..<48 {
                let u = Self.unit48[t]
                let isCardinal = t.isMultiple(of: 12)
                let tickStart = innerR - (isCardinal ? 7.5 : 3.5)
                let p0 = CGPoint(x: center.x + u.cos * tickStart, y: center.y + u.sin * tickStart)
                let p1 = CGPoint(x: center.x + u.cos * innerR, y: center.y + u.sin * innerR)
                if isCardinal {
                    cardinalTicks.move(to: p0)
                    cardinalTicks.addLine(to: p1)
                } else {
                    minorTicks.move(to: p0)
                    minorTicks.addLine(to: p1)
                }
            }
            context.stroke(
                minorTicks,
                with: .color(bezelInk.opacity(isDark ? 0.18 : 0.14)),
                lineWidth: 0.85
            )
            context.stroke(
                cardinalTicks,
                with: .color(bezelInk.opacity(isDark ? 0.55 : 0.45)),
                lineWidth: 1.6
            )

            // 3. 24 crisp luminous radial bars
            let emptyBarColor = bezelInk.opacity(isDark ? 0.11 : 0.09)
            let peakVal = hours.indices.contains(peakHour) ? hours[peakHour] : 0

            for h in 0..<24 {
                let u = Self.unit24[h]
                let localP = min(max((progress * 1.24) - (Double(h) / 24.0) * 0.24, 0.0), 1.0)
                let easedP = 1.0 - pow(1.0 - localP, 3.0)

                let rawRatio = hours.indices.contains(h) ? hours[h] / maxVal : 0.0
                let ratio = rawRatio * easedP
                let isActive = (h == activeHour)
                let isPeakRef = (h == peakHour && peakVal > 0 && !isActive)

                let extraLift = isActive ? (2.4 * activeProgress + 1.4 * scrubProgress) : 0.0
                let barLen = rawRatio > 0 ? max(6.0, maxBarLen * ratio) : (isActive ? 5.5 : 3.5)
                let r1 = r0 + barLen + extraLift

                let pStart = CGPoint(x: center.x + u.cos * r0, y: center.y + u.sin * r0)
                let pEnd = CGPoint(x: center.x + u.cos * r1, y: center.y + u.sin * r1)
                var bar = Path()
                bar.move(to: pStart)
                bar.addLine(to: pEnd)

                let activeBaseTone: Color = isDark ? accentBright : accent

                if isActive {
                    let haloWidth = 10.5 + 3.0 * activeProgress + 2.0 * scrubProgress
                    let haloAlpha = (isDark ? 0.28 : 0.20) + 0.14 * activeProgress + 0.08 * scrubProgress
                    context.stroke(
                        bar,
                        with: .color(activeBaseTone.opacity(haloAlpha)),
                        style: StrokeStyle(lineWidth: haloWidth, lineCap: .round)
                    )
                    context.stroke(
                        bar,
                        with: .color(activeBaseTone),
                        style: StrokeStyle(lineWidth: 6.4 + 1.0 * activeProgress + 0.5 * scrubProgress, lineCap: .round)
                    )
                } else if rawRatio <= 0.001 {
                    context.stroke(
                        bar,
                        with: .color(emptyBarColor),
                        style: StrokeStyle(lineWidth: 5.2, lineCap: .round)
                    )
                } else {
                    let dist = min(abs(Double(h) - wrappedDial), 24.0 - abs(Double(h) - wrappedDial))
                    let neighborBoost = max(0.0, 1.0 - dist / 2.0) * 0.18 * dimProgress
                    let baseAlpha = 0.38 + 0.62 * rawRatio
                    let dimmedAlpha = isPeakRef ? max(0.55, baseAlpha * (1.0 - 0.30 * dimProgress)) : baseAlpha * (1.0 - dimProgress)
                    let finalAlpha = min(1.0, max(0.20, dimmedAlpha + neighborBoost))

                    let barColor = (rawRatio > 0.72 || isPeakRef) ? accentBright : accent
                    context.stroke(
                        bar,
                        with: .linearGradient(
                            Gradient(colors: [accent.opacity(finalAlpha * 0.85), barColor.opacity(finalAlpha)]),
                            startPoint: pStart,
                            endPoint: pEnd
                        ),
                        style: StrokeStyle(lineWidth: 5.6, lineCap: .round)
                    )
                }
            }

            // 4. Smoothly orbiting inner horological jewel bead
            let tipR = innerR - 12.0
            let tx = center.x + dialCos * tipR
            let ty = center.y + dialSin * tipR

            let haloR = 5.6 + 1.4 * activeProgress + 1.6 * scrubProgress
            let beadR = 3.5 + 0.5 * activeProgress + 0.5 * scrubProgress

            let activeTone = isDark ? accentBright : accent
            context.fill(
                Path(ellipseIn: CGRect(x: tx - haloR, y: ty - haloR, width: haloR * 2, height: haloR * 2)),
                with: .color(amber.opacity(0.24 + 0.12 * activeProgress + 0.12 * scrubProgress))
            )
            context.fill(
                Path(ellipseIn: CGRect(x: tx - beadR, y: ty - beadR, width: beadR * 2, height: beadR * 2)),
                with: .color(amber)
            )

            // 5. Crisp cardinal 24h horology labels (00 / 06 / 12 / 18)
            let labelR = outerR + 17.5
            let mutedLabel = isDark ? Color.white.opacity(0.52) : Color(red: 0.22, green: 0.27, blue: 0.36).opacity(0.65)
            for item in Self.cardinals {
                let pt = CGPoint(x: center.x + item.cos * labelR, y: center.y + item.sin * labelR)
                let isCardinalActive = (activeHour == item.hour)
                let resolved = context.resolve(
                    Text(item.text)
                        .font(.system(size: 11, weight: isCardinalActive ? .bold : .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isCardinalActive ? activeTone : mutedLabel)
                )
                context.draw(resolved, at: pt, anchor: .center)
            }
        }
    }
}
