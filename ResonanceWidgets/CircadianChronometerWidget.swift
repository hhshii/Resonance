import SwiftUI
import WidgetKit

// MARK: - Proposal C · 24h Circadian Chronometer (Small + Medium) & Lock Screen G (Circular Mini Dial)

struct CircadianChronometerWidget: Widget {
    static let kind = "ResonanceCircadianChronometerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { entry in
            CircadianChronometerWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("widget.dial.display_name"))
        .description(L10n.tr("widget.dial.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

private struct CircadianChronometerWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var palette: WidgetSurfacePalette {
        WidgetSurfacePalette(
            theme: entry.themeColor,
            isDark: scheme == .dark,
            isAccented: renderingMode != .fullColor
        )
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallDial
            case .systemMedium:
                mediumDial
            case .accessoryCircular:
                circularLockDial
            default:
                smallDial
            }
        }
        .widgetURL(URL(string: "resonance://clock"))
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium {
                ResonanceWidgetBackground(theme: entry.themeColor, glowCenter: UnitPoint(x: 0.35, y: 0.45))
            } else {
                Color.clear
            }
        }
    }

    @ViewBuilder
    private var smallDial: some View {
        if let snap = entry.snapshot, snap.allTimeSeconds > 0 {
            ZStack {
                WidgetChronometerDialCanvas(
                    hours: snap.allHours24,
                    peakHour: snap.peakHour,
                    accent: palette.accent,
                    accentBright: palette.accentBright,
                    amber: palette.amber,
                    isDark: palette.isDark,
                    isAccented: palette.isAccented,
                    compact: false
                )
                .widgetAccentable()

                VStack(spacing: 1) {
                    Text(L10n.tr("common.peak"))
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(palette.amber)
                        .widgetAccentable()
                    Text(String(format: "%02d:00", snap.peakHour))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text(L10n.sharePercent(snap.peakHourShare, maxFractionDigits: 0))
                        .font(.system(size: 8.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.muted)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(L10n.tr("widget.dial.display_name")) \(String(format: "%02d:00", snap.peakHour))")
        } else {
            WidgetEmptyStateView(palette: palette, compact: true)
        }
    }

    @ViewBuilder
    private var mediumDial: some View {
        if let snap = entry.snapshot, snap.allTimeSeconds > 0 {
            let maxShare = max(snap.daypartShares.max() ?? 1, 0.01)
            let peakPart = snap.daypartShares.indices.max(by: { snap.daypartShares[$0] < snap.daypartShares[$1] }) ?? 3

            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    WidgetChronometerDialCanvas(
                        hours: snap.allHours24,
                        peakHour: snap.peakHour,
                        accent: palette.accent,
                        accentBright: palette.accentBright,
                        amber: palette.amber,
                        isDark: palette.isDark,
                        isAccented: palette.isAccented,
                        compact: false
                    )
                    .widgetAccentable()

                    VStack(spacing: 0.5) {
                        Text(L10n.tr("common.peak"))
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(palette.amber)
                            .widgetAccentable()
                        Text(String(format: "%02d:00", snap.peakHour))
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Text(L10n.sharePercent(snap.peakHourShare, maxFractionDigits: 0))
                            .font(.system(size: 8, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.muted)
                    }
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Image(systemName: snap.personaSymbol)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.amber)
                            .widgetAccentable()
                        Text(snap.personaTitle)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    Text(snap.personaCode)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.muted)
                        .lineLimit(1)
                        .padding(.top, 1.5)

                    Spacer(minLength: 8)

                    VStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { idx in
                            let share = snap.daypartShares.indices.contains(idx) ? snap.daypartShares[idx] : 0
                            let isPeak = idx == peakPart && share > 0
                            HStack(spacing: 6) {
                                Text(L10n.daypart(idx))
                                    .font(.system(size: 10, weight: isPeak ? .bold : .medium))
                                    .foregroundStyle(isPeak ? Color.primary : palette.muted)
                                    .frame(width: 34, alignment: .leading)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                Canvas { ctx, size in
                                    let r = size.height / 2
                                    ctx.fill(
                                        Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r),
                                        with: .color(palette.innerWell)
                                    )
                                    let frac = min(1, max(0, share / maxShare))
                                    if frac > 0 {
                                        let w = max(size.height, size.width * frac)
                                        ctx.fill(
                                            Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: size.height), cornerRadius: r),
                                            with: .color(isPeak ? palette.amber : palette.accent)
                                        )
                                    }
                                }
                                .frame(height: 5)
                                .widgetAccentable()

                                Text(L10n.sharePercent(share, maxFractionDigits: 0))
                                    .font(.system(size: 10, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundStyle(isPeak ? palette.amber : palette.muted)
                                    .frame(width: 28, alignment: .trailing)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(snap.personaTitle) \(String(format: "%02d:00", snap.peakHour))")
        } else {
            WidgetEmptyStateView(palette: palette, compact: false)
        }
    }

    @ViewBuilder
    private var circularLockDial: some View {
        if let snap = entry.snapshot, snap.allTimeSeconds > 0 {
            ZStack {
                AccessoryWidgetBackground()
                WidgetChronometerDialCanvas(
                    hours: snap.allHours24,
                    peakHour: snap.peakHour,
                    accent: Color.primary,
                    accentBright: Color.primary,
                    amber: Color.primary,
                    isDark: true,
                    isAccented: true,
                    compact: true
                )
                Text(String(format: "%02dh", snap.peakHour))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .widgetAccentable()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "clock.fill")
                    .font(.title3.weight(.semibold))
            }
        }
    }
}

private struct WidgetChronometerDialCanvas: View {
    let hours: [Double]
    let peakHour: Int
    let accent: Color
    let accentBright: Color
    let amber: Color
    let isDark: Bool
    let isAccented: Bool
    let compact: Bool

    var body: some View {
        Canvas { ctx, size in
            guard hours.count == 24 else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let side = min(size.width, size.height)
            let outerR = side * (compact ? 0.44 : 0.37)
            let innerR = outerR * (compact ? 0.56 : 0.64)
            let r0 = innerR + (compact ? 2.2 : 2.8)
            let maxBarLen = max(4, outerR - r0)
            let maxVal = max(hours.max() ?? 1, 1)
            let bezelInk = isAccented ? Color.primary : (isDark ? Color.white : Color(red: 0.04, green: 0.14, blue: 0.34))

            // Inner bezel ring
            let ringRect = CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)
            ctx.stroke(Path(ellipseIn: ringRect), with: .color(bezelInk.opacity(isDark ? 0.16 : 0.12)), lineWidth: compact ? 0.8 : 1.0)

            // 24 radial bars
            for h in 0..<24 {
                let rad = (Double(h) / 24.0) * (.pi * 2.0) - .pi / 2.0
                let c = cos(rad)
                let s = sin(rad)
                let ratio = hours[h] / maxVal
                let isPeak = h == peakHour && hours[h] > 0
                let barLen = ratio > 0 ? max(compact ? 2.5 : 4.0, maxBarLen * ratio) : (compact ? 1.8 : 2.5)
                let p0 = CGPoint(x: center.x + c * r0, y: center.y + s * r0)
                let p1 = CGPoint(x: center.x + c * (r0 + barLen), y: center.y + s * (r0 + barLen))
                var bar = Path()
                bar.move(to: p0)
                bar.addLine(to: p1)

                if isPeak {
                    if !compact {
                        ctx.stroke(bar, with: .color(amber.opacity(0.28)), style: StrokeStyle(lineWidth: 7.5, lineCap: .round))
                    }
                    ctx.stroke(bar, with: .color(amber), style: StrokeStyle(lineWidth: compact ? 2.4 : 4.2, lineCap: .round))
                } else if ratio <= 0.001 {
                    ctx.stroke(bar, with: .color(bezelInk.opacity(0.11)), style: StrokeStyle(lineWidth: compact ? 1.4 : 3.0, lineCap: .round))
                } else {
                    let alpha = 0.32 + 0.66 * ratio
                    let col = (ratio > 0.72 && !isAccented) ? accentBright : accent
                    ctx.stroke(bar, with: .color(col.opacity(alpha)), style: StrokeStyle(lineWidth: compact ? 1.8 : 3.4, lineCap: .round))
                }
            }

            if !compact {
                // Peak jewel bead inside bezel
                let pRad = (Double(peakHour) / 24.0) * (.pi * 2.0) - .pi / 2.0
                let tipR = innerR - 6.0
                let bx = center.x + cos(pRad) * tipR
                let by = center.y + sin(pRad) * tipR
                ctx.fill(Path(ellipseIn: CGRect(x: bx - 4.2, y: by - 4.2, width: 8.4, height: 8.4)), with: .color(amber.opacity(0.26)))
                ctx.fill(Path(ellipseIn: CGRect(x: bx - 2.2, y: by - 2.2, width: 4.4, height: 4.4)), with: .color(amber))

                // Cardinal labels (00 / 06 / 12 / 18)
                let labelR = outerR + max(6.5, side * 0.068)
                let labelColor = bezelInk.opacity(isDark ? 0.56 : 0.58)
                for (hr, text) in [(0, "00"), (6, "06"), (12, "12"), (18, "18")] {
                    let rad = (Double(hr) / 24.0) * (.pi * 2.0) - .pi / 2.0
                    let pt = CGPoint(x: center.x + cos(rad) * labelR, y: center.y + sin(rad) * labelR)
                    let resolved = ctx.resolve(
                        Text(text)
                            .font(.system(size: 8.5, weight: hr == peakHour ? .bold : .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(hr == peakHour ? amber : labelColor)
                    )
                    ctx.draw(resolved, at: pt, anchor: .center)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
