import SwiftUI

// MARK: - SIGNATURE AUTHORED MOMENT: Luminous Apple Watch-Caliber 24-Hour Listening Chronometer
// Built with SwiftUI @Animatable macro, luminous radial glow, 1:1 360° finger scrub & CoreHaptics crown detents.

struct CircadianChronometerSection: View {
    let signature: ListeningSignature
    let duration: (Double) -> String

    @State private var focusedHour: Int?
    @State private var isScrubbing = false
    @State private var entranceProgress: Double = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private let blockRanges = ["00–06", "06–12", "12–18", "18–24"]
    private let blockIcons = ["moon.stars.fill", "sunrise.fill", "sun.max.fill", "sunset.fill"]

    private var activeHour: Int {
        focusedHour ?? signature.peakHour
    }

    var body: some View {
        let _ = locale
        let hourSec = signature.hours.indices.contains(activeHour) ? signature.hours[activeHour] : 0
        let hourShare = signature.total > 0 ? hourSec / signature.total : 0

        VStack(alignment: .leading, spacing: 16) {
            SculptedBentoCard(padding: 20, cornerRadius: 30, spacing: 14) {
                HStack(alignment: .center) {
                    Text(L10n.tr("dial.title"))
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                    Spacer()
                    if focusedHour != nil {
                        Button(L10n.tr("dial.reset_peak")) {
                            TactileEngine.shared.faderDetent()
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                focusedHour = nil
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Palette.accent.opacity(0.12), in: Capsule())
                        .buttonStyle(.plain)
                    }
                }

                if !typeSize.isAccessibilitySize {
                    ZStack {
                        // Subtle radial sapphire studio bloom behind the watch bezel
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Palette.accent.opacity(scheme == .dark ? 0.20 : 0.12),
                                        Palette.accentBright.opacity(scheme == .dark ? 0.06 : 0.04),
                                        .clear
                                    ],
                                    center: .center,
                                    startRadius: 24,
                                    endRadius: 138
                                )
                            )
                            .frame(width: 276, height: 276)
                            .allowsHitTesting(false)

                        ChronometerDialCanvas(
                            hours: signature.hours,
                            activeHour: activeHour,
                            progress: entranceProgress,
                            isDark: scheme == .dark,
                            isScrubbing: isScrubbing
                        )

                        // Center Luminous Horological Readout
                        VStack(spacing: 3) {
                            Text(String(format: "%02d:00–%02d:00", activeHour, activeHour + 1))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.accent)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)

                            Text(hourSec > 0 ? L10n.compactCenterDuration(hourSec) : L10n.tr("common.no_record"))
                                .font(.system(size: 25, weight: .bold, design: .rounded))
                                .tracking(-0.6)
                                .monospacedDigit()
                                .foregroundStyle(hourSec > 0 ? Color.primary : Palette.muted)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .accessibilityIdentifier("chronometer-active-reading")

                            Text(hourSec > 0
                                 ? L10n.fmt("chart.day_share_fmt", L10n.sharePercent(hourShare))
                                 : L10n.tr("dial.no_hour_playback"))
                                .font(.caption2.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                        }
                        .frame(maxWidth: 130)
                        .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 288)
                    .overlay {
                        GeometryReader { geo in
                            Color.clear
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            let cx = geo.size.width / 2.0
                                            let cy = geo.size.height / 2.0
                                            let dx = value.location.x - cx
                                            let dy = value.location.y - cy
                                            guard hypot(dx, dy) > 22 else { return }
                                            var angle = atan2(dy, dx) + .pi / 2.0
                                            if angle < 0 { angle += .pi * 2.0 }
                                            let rawHour = Int(round(angle / (.pi * 2.0) * 24.0)) % 24
                                            if focusedHour != rawHour || !isScrubbing {
                                                if focusedHour != rawHour {
                                                    let peak = max(signature.hours.max() ?? 1, 1)
                                                    let norm = Float(min(max(signature.hours[rawHour] / peak, 0.2), 1.0))
                                                    TactileEngine.shared.dialTick(intensityNormalized: norm)
                                                }
                                                withAnimation(reduceMotion ? nil : Motion.snappy) {
                                                    isScrubbing = true
                                                    focusedHour = rawHour
                                                }
                                            }
                                        }
                                        .onEnded { _ in
                                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                                isScrubbing = false
                                            }
                                        }
                                )
                        }
                    }
                    .onAppear {
                        if reduceMotion {
                            entranceProgress = 1.0
                        } else {
                            withAnimation(.spring(response: 0.55, dampingFraction: 0.90)) {
                                entranceProgress = 1.0
                            }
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
            }

            let activeBlock = activeHour / 6
            let maxBlock = max(signature.blockSeconds.max() ?? 1, 1)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(0..<4, id: \.self) { idx in
                    let sec = signature.blockSeconds[idx]
                    let share = signature.total > 0 ? sec / signature.total : 0
                    let selected = activeBlock == idx
                    Button {
                        let sliceStart = idx * 6
                        let slice = sliceStart..<(sliceStart + 6)
                        let bestInBlock = slice.max(by: { signature.hours[$0] < signature.hours[$1] }) ?? sliceStart
                        TactileEngine.shared.faderDetent(accent: true)
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            focusedHour = bestInBlock
                        }
                    } label: {
                        SculptedBentoCard(padding: 15, cornerRadius: 22, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: blockIcons[idx])
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? Palette.accent : Palette.muted)
                                Text(L10n.daypart(idx))
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(L10n.sharePercent(share, maxFractionDigits: 0))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(selected ? Palette.accent : Palette.muted)
                            }

                            Text(sec > 0 ? duration(sec) : L10n.tr("common.no_record"))
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(sec > 0 ? .primary : Palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.76)

                            AcousticProgressBar(
                                fraction: sec / maxBlock,
                                color: selected ? Palette.accent : Palette.accentBright.opacity(0.65),
                                height: 5
                            )

                            Text(L10n.fmt("daypart.hours_range_fmt", blockRanges[idx]))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Palette.subtleInk)
                        }
                        .overlay {
                            if selected {
                                RoundedRectangle(cornerRadius: 22)
                                    .strokeBorder(Palette.accent.opacity(0.75), lineWidth: 1.5)
                            }
                        }
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                    .accessibilityIdentifier("chronometer-block-\(idx)")
                }
            }
        }
    }
}

// MARK: - @Animatable Luminous 360° 24-Hour Chronometer Dial Canvas

@Animatable
private struct ChronometerDialCanvas: View {
    @AnimatableIgnored let hours: [Double]
    @AnimatableIgnored let activeHour: Int
    var progress: Double
    @AnimatableIgnored let isDark: Bool
    @AnimatableIgnored let isScrubbing: Bool

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = min(size.width, size.height) * 0.405
            let innerR = outerR * 0.67
            let maxBarLen = outerR - innerR - 4
            let maxVal = max(hours.max() ?? 1, 1)

            // Crisp translucent sapphire watch bezel ring
            let baseRingRect = CGRect(
                x: center.x - innerR, y: center.y - innerR,
                width: innerR * 2, height: innerR * 2
            )
            context.stroke(
                Path(ellipseIn: baseRingRect),
                with: .color(isDark ? Color.white.opacity(0.14) : Color(red: 0.04, green: 0.14, blue: 0.34).opacity(0.10)),
                lineWidth: 1.0
            )

            // 48 horological half-hour ticks inside the dial bezel
            for t in 0..<48 {
                let rad = (Double(t) / 48.0) * (.pi * 2.0) - .pi / 2.0
                let isCardinal = t.isMultiple(of: 12)
                let tickStart = innerR - (isCardinal ? 7.5 : 3.5)
                var p = Path()
                p.move(to: CGPoint(x: center.x + cos(rad) * tickStart, y: center.y + sin(rad) * tickStart))
                p.addLine(to: CGPoint(x: center.x + cos(rad) * innerR, y: center.y + sin(rad) * innerR))
                context.stroke(
                    p,
                    with: .color(isDark
                        ? Color.white.opacity(isCardinal ? 0.55 : 0.18)
                        : Color(red: 0.04, green: 0.14, blue: 0.34).opacity(isCardinal ? 0.45 : 0.14)),
                    lineWidth: isCardinal ? 1.6 : 0.85
                )
            }

            // 24 luminous graduated radial time capsules around the bezel
            for h in 0..<24 {
                let rad = (Double(h) / 24.0) * (.pi * 2.0) - .pi / 2.0
                let ratio = (hours.indices.contains(h) ? hours[h] / maxVal : 0) * progress
                let isActive = h == activeHour
                let barLen = ratio > 0 ? max(6.0, maxBarLen * ratio) : 3.5
                let r0 = innerR + 4.5
                let r1 = r0 + barLen

                var bar = Path()
                bar.move(to: CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0))
                bar.addLine(to: CGPoint(x: center.x + cos(rad) * r1, y: center.y + sin(rad) * r1))

                let color: Color = {
                    if isActive { return Palette.amber }
                    if ratio <= 0.001 {
                        return isDark ? Color.white.opacity(0.11) : Color(red: 0.04, green: 0.14, blue: 0.34).opacity(0.09)
                    }
                    let baseAlpha = isScrubbing ? 0.30 : (0.34 + 0.66 * ratio)
                    return (ratio > 0.72 ? Palette.accentBright : Palette.accent).opacity(baseAlpha)
                }()

                if isActive {
                    // Subtle optical glow around the active hour capsule
                    context.stroke(
                        bar,
                        with: .color(Palette.amber.opacity(0.32)),
                        style: StrokeStyle(lineWidth: 13.0, lineCap: .round)
                    )
                }

                context.stroke(
                    bar,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: isActive ? 7.2 : 5.6, lineCap: .round)
                )

                // Precision glowing indicator bead inside the bezel for the selected hour
                if isActive {
                    let tipR = innerR - 12.5
                    let tx = center.x + cos(rad) * tipR
                    let ty = center.y + sin(rad) * tipR
                    let halo = CGRect(x: tx - 6.5, y: ty - 6.5, width: 13, height: 13)
                    context.fill(Path(ellipseIn: halo), with: .color(Palette.amber.opacity(0.28)))
                    let bead = CGRect(x: tx - 4.0, y: ty - 4.0, width: 8.0, height: 8.0)
                    context.fill(Path(ellipseIn: bead), with: .color(Palette.amber))
                }
            }

            // Cardinal 24h horology labels (00 / 06 / 12 / 18) with generous margin
            let cardinals: [(Int, String)] = [(0, "00"), (6, "06"), (12, "12"), (18, "18")]
            let labelR = outerR + 15.0
            for (hr, text) in cardinals {
                let rad = (Double(hr) / 24.0) * (.pi * 2.0) - .pi / 2.0
                let pt = CGPoint(x: center.x + cos(rad) * labelR, y: center.y + sin(rad) * labelR)
                let labelColor = (activeHour == hr)
                    ? Palette.amber
                    : (isDark ? Color.white.opacity(0.52) : Color(red: 0.22, green: 0.27, blue: 0.36).opacity(0.65))
                let resolved = context.resolve(
                    Text(text)
                        .font(.system(size: 11, weight: activeHour == hr ? .bold : .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(labelColor)
                )
                context.draw(resolved, at: pt, anchor: .center)
            }
        }
    }
}
