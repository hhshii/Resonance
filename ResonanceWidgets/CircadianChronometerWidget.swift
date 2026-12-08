import SwiftUI
import WidgetKit

// MARK: - Proposal C · 24h Circadian Chronometer (Small + Medium) & Lock Screen G (Circular Mini Dial)

struct CircadianChronometerWidget: Widget {
    static let kind = "ResonanceCircadianChronometerWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { CircadianChronometerWidgetView(entry: $0) }
            .configurationDisplayName(L10n.tr("widget.dial.display_name"))
            .description(L10n.tr("widget.dial.description"))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular])
    }
}

private struct CircadianChronometerWidgetView: View {
    let entry: ResonanceWidgetEntry

    private func resolvedPersonaTitle(_ snap: ResonanceWidgetSnapshot) -> String {
        if let raw = snap.personaArchetypeRaw, let archetype = AcousticPersona.Archetype(rawValue: raw) {
            return archetype.localizedTitle
        }
        return snap.personaTitle
    }

    var body: some View {
        ResonanceWidgetContainer(
            entry: entry, url: "resonance://clock", glowCenter: UnitPoint(x: 0.35, y: 0.45),
            lockEmptySymbol: "clock.fill", isAvailable: { $0.allTimeSeconds > 0 }
        ) { snap, family, palette in
            switch family {
            case .systemLarge: largeDial(snap, palette: palette)
            case .systemMedium: mediumDial(snap, palette: palette)
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    WidgetChronometerDialCanvas(hours: snap.allHours24, peakHour: snap.peakHour, palette: palette, compact: true)
                    Text(String(format: "%02dh", snap.peakHour)).widgetText(10, .bold, design: .rounded, mono: true)
                }
                .widgetAccentable()
            default:
                dialStage(snap, palette: palette, isMedium: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .widgetAccessible("\(L10n.tr("widget.dial.display_name")) \(String(format: "%02d:00", snap.peakHour))")
            }
        }
    }

    private func largeDial(_ snap: ResonanceWidgetSnapshot, palette: WidgetSurfacePalette) -> some View {
        let title = resolvedPersonaTitle(snap)
        let maxShare = max(snap.daypartShares.max() ?? 1, 0.01)
        let peakPart = snap.daypartShares.indices.max(by: { snap.daypartShares[$0] < snap.daypartShares[$1] }) ?? 3

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 6) {
                Image(systemName: snap.personaSymbol).font(.system(size: 13, weight: .bold)).foregroundStyle(palette.amber).widgetAccentable()
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).widgetText(15, .bold, color: .primary, design: .rounded, minScale: 0.8)
                    Text(snap.personaCode).widgetText(10.5, .medium, color: palette.muted, minScale: 0.8)
                }
                Spacer(minLength: 4)
                Text(WidgetFormat.compactDecimalHours(snap.allTimeSeconds))
                    .widgetText(12, .bold, color: palette.accent, design: .rounded, mono: true)
                    .widgetPill(bg: palette.accent.opacity(palette.isAccented ? 0.16 : 0.12), h: 8, v: 3)
            }

            dialStage(snap, palette: palette, isMedium: false)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 2)

            VStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { idx in
                    let share = snap.daypartShares.indices.contains(idx) ? snap.daypartShares[idx] : 0
                    let isPeak = idx == peakPart && share > 0
                    HStack(spacing: 8) {
                        Text(L10n.daypart(idx)).widgetText(10.5, isPeak ? .bold : .medium, color: isPeak ? .primary : palette.muted, minScale: 0.72).frame(width: 56, alignment: .leading)
                        WidgetProgressBarCanvas(fraction: share / maxShare, track: palette.innerWell, fill: isPeak ? palette.amber : palette.accent).frame(height: 6).widgetAccentable()
                        Text(L10n.sharePercent(share, maxFractionDigits: 0)).widgetText(10.5, .bold, color: isPeak ? palette.amber : palette.muted, mono: true).frame(width: 34, alignment: .trailing)
                    }
                }
            }
        }
        .widgetAccessible("\(title) \(String(format: "%02d:00", snap.peakHour))")
    }

    private func dialStage(_ snap: ResonanceWidgetSnapshot, palette: WidgetSurfacePalette, isMedium: Bool) -> some View {
        ZStack {
            WidgetChronometerDialCanvas(hours: snap.allHours24, peakHour: snap.peakHour, palette: palette, compact: false).widgetAccentable()
            VStack(spacing: isMedium ? 0.5 : 1) {
                Text(L10n.tr("common.peak")).widgetText(isMedium ? 8 : 8.5, .bold, color: palette.amber).widgetAccentable()
                Text(String(format: "%02d:00", snap.peakHour)).widgetText(isMedium ? 13.5 : 14, .bold, color: .primary, design: .rounded, mono: true)
                Text(L10n.sharePercent(snap.peakHourShare, maxFractionDigits: 0)).widgetText(isMedium ? 8 : 8.5, .semibold, color: palette.muted, mono: true)
            }
        }
    }

    private func mediumDial(_ snap: ResonanceWidgetSnapshot, palette: WidgetSurfacePalette) -> some View {
        let maxShare = max(snap.daypartShares.max() ?? 1, 0.01)
        let peakPart = snap.daypartShares.indices.max(by: { snap.daypartShares[$0] < snap.daypartShares[$1] }) ?? 3

        return HStack(alignment: .center, spacing: 14) {
            dialStage(snap, palette: palette, isMedium: true).aspectRatio(1, contentMode: .fit).frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Image(systemName: snap.personaSymbol).font(.system(size: 10, weight: .bold)).foregroundStyle(palette.amber).widgetAccentable()
                    Text(resolvedPersonaTitle(snap)).widgetText(12.5, .bold, color: .primary, design: .rounded, minScale: 0.8)
                }
                Text(snap.personaCode).widgetText(10, .semibold, color: palette.muted).padding(.top, 1.5)
                Spacer(minLength: 8)

                VStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { idx in
                        let share = snap.daypartShares.indices.contains(idx) ? snap.daypartShares[idx] : 0
                        let isPeak = idx == peakPart && share > 0
                        HStack(spacing: 6) {
                            Text(L10n.daypart(idx)).widgetText(10, isPeak ? .bold : .medium, color: isPeak ? .primary : palette.muted, minScale: 0.65).frame(width: 44, alignment: .leading)
                            WidgetProgressBarCanvas(fraction: share / maxShare, track: palette.innerWell, fill: isPeak ? palette.amber : palette.accent).frame(height: 5).widgetAccentable()
                            Text(L10n.sharePercent(share, maxFractionDigits: 0)).widgetText(10, .bold, color: isPeak ? palette.amber : palette.muted, mono: true).frame(width: 28, alignment: .trailing)
                        }
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .widgetAccessible("\(snap.personaTitle) \(String(format: "%02d:00", snap.peakHour))")
    }
}

private struct WidgetChronometerDialCanvas: View {
    let hours: [Double]
    let peakHour: Int
    let palette: WidgetSurfacePalette
    let compact: Bool

    var body: some View {
        Canvas { ctx, size in
            guard hours.count == 24 else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2), side = min(size.width, size.height)
            let outerR = side * (compact ? 0.44 : 0.37), innerR = outerR * (compact ? 0.56 : 0.64)
            let r0 = innerR + (compact ? 2.2 : 2.8), maxBarLen = max(4, outerR - r0), maxVal = max(hours.max() ?? 1, 1)
            let isDark = compact || palette.isDark, isAccented = compact || palette.isAccented
            let accent = compact ? Color.primary : palette.accent, accentBright = compact ? Color.primary : palette.accentBright
            let amber = compact ? Color.primary : palette.amber
            let bezelInk = isAccented ? Color.primary : (isDark ? Color.white : WidgetThemeColor.rgb((0.04, 0.14, 0.34)))
            let pt = { (h: Int, r: CGFloat) -> CGPoint in
                let rad = (Double(h) / 24.0) * (.pi * 2.0) - .pi / 2.0
                return CGPoint(x: center.x + cos(rad) * r, y: center.y + sin(rad) * r)
            }

            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - innerR, y: center.y - innerR, width: innerR * 2, height: innerR * 2)),
                       with: .color(bezelInk.opacity(isDark ? 0.16 : 0.12)), lineWidth: compact ? 0.8 : 1.0)

            for h in 0..<24 {
                let ratio = hours[h] / maxVal, isPeak = h == peakHour && hours[h] > 0
                let barLen: CGFloat = ratio > 0 ? max(compact ? 2.5 : 4.0, maxBarLen * CGFloat(ratio)) : (compact ? 1.8 : 2.5)
                var bar = Path()
                bar.move(to: pt(h, r0))
                bar.addLine(to: pt(h, r0 + barLen))
                if isPeak {
                    if !compact { ctx.stroke(bar, with: .color(amber.opacity(0.28)), style: StrokeStyle(lineWidth: 7.5, lineCap: .round)) }
                    ctx.stroke(bar, with: .color(amber), style: StrokeStyle(lineWidth: compact ? 2.4 : 4.2, lineCap: .round))
                } else if ratio <= 0.001 {
                    ctx.stroke(bar, with: .color(bezelInk.opacity(0.11)), style: StrokeStyle(lineWidth: compact ? 1.4 : 3.0, lineCap: .round))
                } else {
                    let col = (ratio > 0.72 && !isAccented) ? accentBright : accent
                    ctx.stroke(bar, with: .color(col.opacity(0.32 + 0.66 * ratio)), style: StrokeStyle(lineWidth: compact ? 1.8 : 3.4, lineCap: .round))
                }
            }

            if !compact {
                let bead = pt(peakHour, innerR - 6.0)
                ctx.fill(Path(ellipseIn: CGRect(x: bead.x - 4.2, y: bead.y - 4.2, width: 8.4, height: 8.4)), with: .color(amber.opacity(0.26)))
                ctx.fill(Path(ellipseIn: CGRect(x: bead.x - 2.2, y: bead.y - 2.2, width: 4.4, height: 4.4)), with: .color(amber))

                let labelR = outerR + max(6.5, side * 0.068), labelColor = bezelInk.opacity(isDark ? 0.56 : 0.58)
                for (hr, text) in [(0, "00"), (6, "06"), (12, "12"), (18, "18")] {
                    let resolved = ctx.resolve(Text(text).font(.system(size: 8.5, weight: hr == peakHour ? .bold : .semibold, design: .rounded))
                        .monospacedDigit().foregroundStyle(hr == peakHour ? amber : labelColor))
                    ctx.draw(resolved, at: pt(hr, labelR), anchor: .center)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
