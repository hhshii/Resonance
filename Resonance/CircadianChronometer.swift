import SwiftUI
import UIKit

enum ChronometerLayoutMode {
    case combined, dialOnly, daypartsOnly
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
        signature: ListeningSignature, duration: @escaping (Double) -> String,
        layoutMode: ChronometerLayoutMode = .combined, fillsHeight: Bool = false, focusedHour: Binding<Int?>? = nil
    ) {
        self.signature = signature
        self.duration = duration
        self.layoutMode = layoutMode
        self.fillsHeight = fillsHeight
        self.externalFocusedHour = focusedHour
        _dialPosition = State(initialValue: Double(focusedHour?.wrappedValue ?? signature.peakHour))
    }

    private var focusedHour: Int? {
        get { externalFocusedHour?.wrappedValue ?? localFocusedHour }
        nonmutating set {
            if let externalFocusedHour { externalFocusedHour.wrappedValue = newValue } else { localFocusedHour = newValue }
        }
    }

    private var activeHour: Int { focusedHour ?? signature.peakHour }
    private var isInspecting: Bool { focusedHour != nil || isScrubbing }
    private var canResetPeak: Bool { focusedHour.map { $0 != signature.peakHour } ?? false }
    private var fillsDayparts: Bool { fillsHeight && layoutMode == .daypartsOnly }

    private func shortestHourDelta(from current: Double, to target: Double) -> Double {
        let modCurrent = ((current.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
        var delta = target - modCurrent
        if delta > 12.0 { delta -= 24.0 }
        if delta < -12.0 { delta += 24.0 }
        return delta
    }

    private func moveDial(to target: Double, duration: Double = 0.32, bounce: Double = 0.08, updates: (() -> Void)? = nil) {
        let delta = shortestHourDelta(from: dialPosition, to: target)
        let apply = {
            updates?()
            dialPosition += delta
        }
        if reduceMotion { apply() } else { withAnimation(.spring(duration: duration, bounce: bounce), apply) }
    }

    var body: some View {
        let _ = (locale, themeColor)
        switch layoutMode {
        case .combined:
            VStack(alignment: .leading, spacing: 16) {
                dialCardView
                daypartsGridView
            }
        case .dialOnly: dialCardView
        case .daypartsOnly: daypartsGridView
        }
    }

    @ViewBuilder
    private var dialCardView: some View {
        let hourSec = signature.hours.indices.contains(activeHour) ? signature.hours[activeHour] : 0
        let hourShare = signature.total > 0 ? hourSec / signature.total : 0
        let isRestingPeak = !isInspecting && activeHour == signature.peakHour && hourSec > 0
        let dimLevel: Double = isScrubbing ? 0.66 : (focusedHour != nil ? 0.44 : 0.0)
        let activeEmphasis: Double = isScrubbing ? 1.0 : (focusedHour != nil ? 0.65 : 0.0)

        SculptedBentoCard(padding: 20, cornerRadius: 30, spacing: 14, fillsHeight: fillsHeight) {
            AccessibleHStack(alignment: .center, spacing: 8, vAlignment: .leading, vSpacing: 4) {
                Text(L10n.tr("dial.title"))
                    .font(.headline.weight(.semibold)).tracking(-0.2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.84)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                if canResetPeak || !typeSize.isAccessibilitySize {
                    Button {
                        TactileEngine.shared.faderDetent()
                        moveDial(to: Double(signature.peakHour), duration: 0.30, bounce: 0.06) { focusedHour = nil }
                    } label: {
                        Text(L10n.tr("dial.reset_peak"))
                            .font(.caption2.weight(.semibold)).foregroundStyle(.primary)
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(Palette.accent.opacity(0.12), in: Capsule())
                            .frame(minHeight: 44).contentShape(Capsule())
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.95))
                    .opacity(canResetPeak ? 1 : 0).scaleEffect(canResetPeak ? 1 : 0.92)
                    .allowsHitTesting(canResetPeak).accessibilityHidden(!canResetPeak)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0), value: canResetPeak)

            if fillsHeight { Spacer(minLength: 0) }
            if !typeSize.isAccessibilitySize {
                dialOrbitalBody(hourSec: hourSec, hourShare: hourShare, isRestingPeak: isRestingPeak, dimLevel: dimLevel, activeEmphasis: activeEmphasis)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.fmt("chart.daily_peak_fmt", signature.hourRange(signature.peakHour))).font(.headline)
                    Text(duration(hourSec)).font(.largeTitle.bold()).monospacedDigit()
                        .accessibilityIdentifier("chronometer-active-reading")
                }
            }
            if fillsHeight { Spacer(minLength: 0) }
        }
    }

    private func dialOrbitalBody(hourSec: Double, hourShare: Double, isRestingPeak: Bool, dimLevel: Double, activeEmphasis: Double) -> some View {
        let rangeText = signature.hourRange(activeHour)
        let subCaption = hourSec > 0
            ? (isRestingPeak ? "\(L10n.tr("common.peak")) · \(L10n.sharePercent(hourShare))" : L10n.fmt("chart.day_share_fmt", L10n.sharePercent(hourShare)))
            : L10n.tr("dial.no_hour_playback")

        return ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [Palette.accent.opacity(scheme == .dark ? 0.19 : 0.11), Palette.accentBright.opacity(scheme == .dark ? 0.055 : 0.035), .clear],
                    center: .center, startRadius: 24, endRadius: 138
                ))
                .frame(width: 276, height: 276)
                .scaleEffect(isScrubbing && !reduceMotion ? 1.03 : 1.0)
                .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0), value: isScrubbing)
                .allowsHitTesting(false)

            ChronometerDialCanvas(
                hours: signature.hours, activeHour: activeHour, peakHour: signature.peakHour, isDark: scheme == .dark,
                accent: Palette.accent, accentBright: Palette.accentBright, amber: Palette.amber,
                dialPosition: dialPosition, progress: entranceProgress, dimProgress: dimLevel,
                activeProgress: activeEmphasis, scrubProgress: isScrubbing ? 1.0 : 0.0
            )
            .animation(reduceMotion ? nil : .spring(duration: isScrubbing ? 0.14 : 0.28, bounce: 0.0), value: dimLevel)
            .animation(reduceMotion ? nil : .spring(duration: isScrubbing ? 0.14 : 0.26, bounce: isScrubbing ? 0.0 : 0.06), value: isScrubbing)
            .accessibilityHidden(true)

            VStack(spacing: 3) {
                Text(rangeText)
                    .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.accent)
                    .contentTransition(.numericText(value: Double(activeHour)))
                    .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)

                if hourSec > 0 {
                    MetricDurationText(seconds: hourSec, style: .bento)
                        .accessibilityIdentifier("chronometer-active-reading")
                } else {
                    Text(L10n.tr("common.no_record"))
                        .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(Palette.muted)
                        .lineLimit(1).minimumScaleFactor(0.72)
                        .accessibilityIdentifier("chronometer-active-reading")
                }

                Text(subCaption)
                    .font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                    .lineLimit(1).minimumScaleFactor(0.78)
                    .contentTransition(.numericText(value: hourShare))
                    .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)
            }
            .frame(maxWidth: 132)
            .scaleEffect(isScrubbing && !reduceMotion ? 1.025 : 1.0)
            .animation(reduceMotion ? nil : .spring(duration: 0.16, bounce: 0.0), value: isScrubbing)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity).frame(height: 288)
        .overlay {
            TapAndScrubGestureOverlay(
                mode: .longPress(minimumDuration: 0.14, allowableMovement: 12, cancelsTouches: false),
                onTap: { pt, sz in
                    handleDialPoint(pt, in: sz, isTap: true, isEntering: true)
                    finishDialScrub()
                },
                onScrubChanged: { pt, sz, began in handleDialPoint(pt, in: sz, isTap: false, isEntering: began || !isScrubbing) },
                onScrubEnded: finishDialScrub
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.tr("dial.title"))
        .accessibilityValue("\(rangeText), \(hourSec > 0 ? duration(hourSec) : L10n.tr("common.no_record"))")
        .accessibilityAdjustableAction { direction in
            let nextHour = (activeHour + (direction == .increment ? 1 : -1) + 24) % 24
            TactileEngine.shared.dialTick(intensityNormalized: 0.6)
            focusedHour = nextHour
            moveDial(to: Double(nextHour), duration: 0.24, bounce: 0.04)
        }
        .studioAudioGraph(lazy: {
            .duration(StudioDurationSeriesAudioGraph(
                title: L10n.tr("dial.title"), summary: hourSec > 0 ? duration(hourSec) : nil,
                xAxisTitle: L10n.tr("chart.hourly_title"), seriesName: L10n.tr("lens.duration"),
                points: (0..<24).map { StudioAudioGraphPoint(label: signature.hourRange($0), value: (signature.hours.indices.contains($0) ? signature.hours[$0] : 0) / 60.0) },
                isContinuous: true
            ))
        })
        .onAppear {
            dialPosition = Double(activeHour)
            if reduceMotion { entranceProgress = 1.0 }
            else if entranceProgress < 1.0 { withAnimation(.spring(duration: 0.44, bounce: 0.06)) { entranceProgress = 1.0 } }
        }
        .onChange(of: signature.peakHour) { _, newPeak in
            if focusedHour == nil { moveDial(to: Double(newPeak), duration: 0.30, bounce: 0.06) }
        }
        .onChange(of: focusedHour) { _, newVal in
            if !isScrubbing { moveDial(to: Double(newVal ?? signature.peakHour), duration: 0.32, bounce: 0.08) }
        }
    }

    @ViewBuilder
    private var daypartsGridView: some View {
        let maxBlock = max(signature.blockSeconds.max() ?? 1, 1)
        let activeBlock = activeHour / 6
        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) { ForEach(0..<4, id: \.self) { daypartTileView(idx: $0, maxBlock: maxBlock, activeBlock: activeBlock) } }
        } else if fillsDayparts {
            VStack(spacing: 12) {
                ForEach([0, 2], id: \.self) { start in
                    HStack(spacing: 12) {
                        daypartTileView(idx: start, maxBlock: maxBlock, activeBlock: activeBlock)
                        daypartTileView(idx: start + 1, maxBlock: maxBlock, activeBlock: activeBlock)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(0..<4, id: \.self) { daypartTileView(idx: $0, maxBlock: maxBlock, activeBlock: activeBlock) }
            }
        }
    }

    private func daypartTileView(idx: Int, maxBlock: Double, activeBlock: Int) -> some View {
        let sec = signature.blockSeconds[idx], share = signature.total > 0 ? sec / signature.total : 0
        let selected = activeBlock == idx, tileColor = Palette.accent

        return Button {
            let sliceStart = idx * 6
            let bestInBlock = (sliceStart..<(sliceStart + 6)).max { signature.hours[$0] < signature.hours[$1] } ?? sliceStart
            TactileEngine.shared.faderDetent(accent: true)
            moveDial(to: Double(bestInBlock), duration: 0.34, bounce: 0.10) { focusedHour = bestInBlock }
        } label: {
            SculptedBentoCard(padding: 15, cornerRadius: 22, spacing: 8, fillsHeight: fillsDayparts) {
                AccessibleHStack(alignment: .center, spacing: 6, vAlignment: .leading, vSpacing: 4) {
                    Label {
                        Text(L10n.daypart(idx)).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                    } icon: {
                        Image(systemName: blockIcons[idx]).font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? tileColor : Palette.muted)
                            .symbolEffect(.bounce.up.byLayer, value: selected).symbolEffectsRemoved(reduceMotion)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    Text(L10n.sharePercent(share, maxFractionDigits: 0))
                        .font(.caption.weight(.bold)).monospacedDigit()
                        .foregroundStyle(selected ? Color.primary : Palette.muted).fixedSize(horizontal: true, vertical: false)
                }

                if fillsDayparts { Spacer(minLength: 4) }
                Text(sec > 0 ? duration(sec) : L10n.tr("common.no_record"))
                    .font(typeSize.isAccessibilitySize ? .headline.weight(.bold) : .system(size: fillsDayparts ? 20 : 17, weight: .bold, design: .rounded))
                    .monospacedDigit().foregroundStyle(sec > 0 ? .primary : Palette.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.76)
                    .frame(minHeight: fillsDayparts ? 26 : 22, alignment: .leading)
                if fillsDayparts { Spacer(minLength: 4) }

                AcousticProgressBar(fraction: sec / maxBlock, color: selected ? Palette.accent : Palette.accentBright.opacity(0.58), height: 5)
                Text(L10n.fmt("daypart.hours_range_fmt", blockRanges[idx]))
                    .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
            }
            .overlay {
                let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
                shape.fill(tileColor.opacity(selected ? (scheme == .dark ? 0.09 : 0.04) : 0))
                    .overlay { shape.strokeBorder(tileColor.opacity(selected ? 0.72 : 0), lineWidth: 1.5) }
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: selected)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("chronometer-block-\(idx)")
    }

    private func handleDialPoint(_ location: CGPoint, in size: CGSize, isTap: Bool, isEntering: Bool) {
        let dx = location.x - size.width / 2.0, dy = location.y - size.height / 2.0
        guard hypot(dx, dy) > 22 else { return }
        var angle = atan2(dy, dx) + .pi / 2.0
        if angle < 0 { angle += .pi * 2.0 }
        let continuousHour = (angle / (.pi * 2.0)) * 24.0
        let rawHour = Int(round(continuousHour)) % 24
        if focusedHour != rawHour {
            let peakHourSec = max(signature.hours[signature.peakHour], 1)
            TactileEngine.shared.dialTick(intensityNormalized: Float(min(max(signature.hours[rawHour] / peakHourSec, 0.22), 1.0)))
        }
        if isTap || isEntering {
            if isScrubbing != !isTap { isScrubbing = !isTap }
            if focusedHour != rawHour { focusedHour = rawHour }
            moveDial(to: Double(rawHour), duration: 0.22, bounce: 0.04)
        } else {
            if focusedHour != rawHour { focusedHour = rawHour }
            let delta = shortestHourDelta(from: dialPosition, to: continuousHour)
            if abs(delta) > 0.002 { dialPosition += delta }
        }
    }

    private func finishDialScrub() {
        moveDial(to: Double(activeHour), duration: 0.22, bounce: 0.06) { isScrubbing = false }
    }
}

private struct ChronometerDialCanvas: View, Animatable {
    let hours: [Double]
    let activeHour, peakHour: Int
    let isDark: Bool
    let accent, accentBright, amber: Color
    var dialPosition, progress, dimProgress, activeProgress, scrubProgress: Double

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, AnimatablePair<Double, Double>>> {
        get { AnimatablePair(AnimatablePair(dialPosition, progress), AnimatablePair(dimProgress, AnimatablePair(activeProgress, scrubProgress))) }
        set {
            dialPosition = newValue.first.first
            progress = newValue.first.second
            dimProgress = newValue.second.first
            activeProgress = newValue.second.second.first
            scrubProgress = newValue.second.second.second
        }
    }

    private static func unitCircle(_ count: Int) -> [(cos: Double, sin: Double)] {
        (0..<count).map {
            let rad = (Double($0) / Double(count)) * (.pi * 2.0) - .pi / 2.0
            return (cos(rad), sin(rad))
        }
    }

    private static let unit48 = unitCircle(48)
    private static let unit24 = unitCircle(24)
    private static let cardinals: [(hour: Int, text: String)] = [(0, "00"), (6, "06"), (12, "12"), (18, "18")]

    var body: some View {
        let maxVal = max(hours.max() ?? 1, 1)
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = min(size.width, size.height) * 0.382, innerR = outerR * 0.67
            let maxBarLen = outerR - innerR - 4.0, r0 = innerR + 4.5
            func pt(_ u: (cos: Double, sin: Double), _ r: Double) -> CGPoint { CGPoint(x: center.x + u.cos * r, y: center.y + u.sin * r) }
            func dotPath(_ c: CGPoint, r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }

            let wrappedDial = ((dialPosition.truncatingRemainder(dividingBy: 24.0)) + 24.0).truncatingRemainder(dividingBy: 24.0)
            let dialRad = (wrappedDial / 24.0) * (.pi * 2.0) - .pi / 2.0
            let bezelInk = isDark ? Color.white : Color(red: 0.04, green: 0.14, blue: 0.34)
            let activeTone = isDark ? accentBright : accent

            context.stroke(dotPath(center, r: innerR), with: .color(bezelInk.opacity(isDark ? (0.14 + 0.07 * scrubProgress) : (0.10 + 0.06 * scrubProgress))), lineWidth: 1.0)

            var minorTicks = Path(), cardinalTicks = Path()
            for t in 0..<48 {
                let u = Self.unit48[t], isCardinal = t.isMultiple(of: 12)
                let seg = [pt(u, innerR - (isCardinal ? 7.5 : 3.5)), pt(u, innerR)]
                if isCardinal { cardinalTicks.addLines(seg) } else { minorTicks.addLines(seg) }
            }
            context.stroke(minorTicks, with: .color(bezelInk.opacity(isDark ? 0.18 : 0.14)), lineWidth: 0.85)
            context.stroke(cardinalTicks, with: .color(bezelInk.opacity(isDark ? 0.55 : 0.45)), lineWidth: 1.6)

            let emptyBarColor = bezelInk.opacity(isDark ? 0.11 : 0.09)
            let peakVal = hours.indices.contains(peakHour) ? hours[peakHour] : 0
            for h in 0..<24 {
                let u = Self.unit24[h]
                let localP = min(max((progress * 1.24) - (Double(h) / 24.0) * 0.24, 0.0), 1.0)
                let easedP = 1.0 - pow(1.0 - localP, 3.0)
                let rawRatio = hours.indices.contains(h) ? hours[h] / maxVal : 0.0
                let isActive = h == activeHour, isPeakRef = h == peakHour && peakVal > 0 && !isActive
                let barLen = rawRatio > 0 ? max(6.0, maxBarLen * rawRatio * easedP) : (isActive ? 5.5 : 3.5)
                let r1 = r0 + barLen + (isActive ? (2.4 * activeProgress + 1.4 * scrubProgress) : 0.0)
                let pStart = pt(u, r0), pEnd = pt(u, r1)
                let bar = Path { $0.addLines([pStart, pEnd]) }

                if isActive {
                    let haloAlpha = (isDark ? 0.28 : 0.20) + 0.14 * activeProgress + 0.08 * scrubProgress
                    context.stroke(bar, with: .color(activeTone.opacity(haloAlpha)), style: StrokeStyle(lineWidth: 10.5 + 3.0 * activeProgress + 2.0 * scrubProgress, lineCap: .round))
                    context.stroke(bar, with: .color(activeTone), style: StrokeStyle(lineWidth: 6.4 + 1.0 * activeProgress + 0.5 * scrubProgress, lineCap: .round))
                } else if rawRatio <= 0.001 {
                    context.stroke(bar, with: .color(emptyBarColor), style: StrokeStyle(lineWidth: 5.2, lineCap: .round))
                } else {
                    let dist = min(abs(Double(h) - wrappedDial), 24.0 - abs(Double(h) - wrappedDial))
                    let neighborBoost = max(0.0, 1.0 - dist / 2.0) * 0.18 * dimProgress
                    let baseAlpha = 0.38 + 0.62 * rawRatio
                    let dimmedAlpha = isPeakRef ? max(0.55, baseAlpha * (1.0 - 0.30 * dimProgress)) : baseAlpha * (1.0 - dimProgress)
                    let finalAlpha = min(1.0, max(0.20, dimmedAlpha + neighborBoost))
                    let barColor = (rawRatio > 0.72 || isPeakRef) ? accentBright : accent
                    context.stroke(bar, with: .linearGradient(Gradient(colors: [accent.opacity(finalAlpha * 0.85), barColor.opacity(finalAlpha)]), startPoint: pStart, endPoint: pEnd), style: StrokeStyle(lineWidth: 5.6, lineCap: .round))
                }
            }

            let tip = pt((cos(dialRad), sin(dialRad)), innerR - 12.0)
            context.fill(dotPath(tip, r: 5.6 + 1.4 * activeProgress + 1.6 * scrubProgress), with: .color(amber.opacity(0.24 + 0.12 * activeProgress + 0.12 * scrubProgress)))
            context.fill(dotPath(tip, r: 3.5 + 0.5 * activeProgress + 0.5 * scrubProgress), with: .color(amber))

            let labelR = outerR + 17.5
            let mutedLabel = isDark ? Color.white.opacity(0.52) : Color(red: 0.22, green: 0.27, blue: 0.36).opacity(0.65)
            for item in Self.cardinals {
                let active = activeHour == item.hour
                let resolved = context.resolve(Text(item.text).font(.system(size: 11, weight: active ? .bold : .semibold, design: .rounded)).monospacedDigit().foregroundStyle(active ? activeTone : mutedLabel))
                context.draw(resolved, at: pt(Self.unit24[item.hour], labelR), anchor: .center)
            }
        }
    }
}
