import SwiftUI
import WidgetKit

// MARK: - Proposal E · Weekly 7-Day Rhythm Bars + Rolling Average (Small + Medium)

struct WeeklyRhythmWidget: Widget {
    static let kind = "ResonanceWeeklyRhythmWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { WeeklyRhythmWidgetView(entry: $0) }
            .configurationDisplayName(L10n.tr("widget.weekly.display_name"))
            .description(L10n.tr("widget.weekly.description"))
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct WeeklyRhythmWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.calendar) private var calendar

    var body: some View {
        ResonanceWidgetContainer(entry: entry, url: "resonance://trend", glowCenter: UnitPoint(x: 0.78, y: 0.14)) { snap, family, palette in
            weeklyView(snap.week(at: entry.date, calendar: calendar), isMedium: family == .systemMedium, palette: palette)
        }
    }

    private func weeklyView(_ week: WidgetWeekSummary, isMedium: Bool, palette: WidgetSurfacePalette) -> some View {
        let labels = week.bars.map {
            isMedium ? L10n.weekdayShort($0.weekdayIndex, calendar: calendar) : L10n.weekdayNarrow($0.weekdayIndex, calendar: calendar)
        }
        let title = isMedium ? L10n.tr("widget.weekly.display_name") : L10n.tr("widget.weekly.title")

        return VStack(alignment: .leading, spacing: isMedium ? 6 : 4) {
            if isMedium {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        WidgetKickerHeader(title: title, palette: palette)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(WidgetFormat.compactHM(week.totalSeconds)).widgetText(22, .bold, color: .primary, design: .rounded, mono: true).tracking(-0.5)
                            if week.dailyAverage > 0 {
                                Text("\(L10n.tr("bento.daily_avg")) \(WidgetFormat.compactHM(week.dailyAverage))")
                                    .widgetText(10.5, .medium, color: palette.muted, mono: true, minScale: 0.8)
                            }
                        }
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 4) {
                        Circle().fill(palette.amber).frame(width: 5.5, height: 5.5)
                        Text(L10n.tr("chart.ma7")).widgetText(9.5, .bold, color: palette.amber)
                    }.widgetPill(bg: palette.amber.opacity(palette.isAccented ? 0.16 : 0.13))
                }
            } else {
                HStack {
                    WidgetKickerHeader(title: title, palette: palette)
                    Spacer(minLength: 2)
                    if week.dailyAverage > 0 { Text(WidgetFormat.compactDecimalHours(week.dailyAverage)).widgetText(10, .semibold, color: palette.muted, mono: true) }
                }
                Text(WidgetFormat.compactHM(week.totalSeconds)).widgetText(21, .bold, color: .primary, design: .rounded, mono: true, minScale: 0.76).tracking(-0.5)
            }

            WeeklyBarsCanvas(bars: week.bars, labels: labels, palette: palette, showMA: isMedium)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, isMedium ? 0 : 2)
                .widgetAccentable()
        }
        .widgetAccessible("\(title) \(L10n.duration(week.totalSeconds))")
    }
}

private struct WeeklyBarsCanvas: View {
    let bars: [WidgetWeekdayBar]
    let labels: [String]
    let palette: WidgetSurfacePalette
    let showMA: Bool

    var body: some View {
        Canvas { ctx, size in
            guard !bars.isEmpty, size.width > 10, size.height > (showMA ? 20 : 18) else { return }
            let count = bars.count, labelH: CGFloat = showMA ? 15 : 14, topPad: CGFloat = showMA ? 5 : 2
            let plotH = max(8, size.height - labelH - topPad), baselineY = topPad + plotH
            let maxBar = bars.map(\.seconds).max() ?? 0, maxMA = bars.map(\.rollingAverage).max() ?? 0
            let ceiling = showMA ? max(maxBar, maxMA, 1) * 1.12 : max(maxBar, 1)
            let peakIdx = bars.indices.max(by: { bars[$0].seconds < bars[$1].seconds }).flatMap { bars[$0].seconds > 0 ? $0 : nil }

            if showMA {
                ctx.stroke(Path.horizontalLine(y: topPad + plotH * 0.5, from: 2, to: size.width - 2),
                           with: .color(palette.hairline), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
            }

            let slotW = size.width / CGFloat(count), gap: CGFloat = 5
            let barW = showMA ? min(24, slotW * 0.52) : max(4, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
            let cornerR = min(showMA ? 5.5 : 4.5, barW / 2)
            var maPts: [CGPoint] = []
            if showMA { maPts.reserveCapacity(count) }

            for i in 0..<count {
                let sec = bars[i].seconds, isPeak = i == peakIdx
                let barH = sec > 0 ? max(4.5, CGFloat(sec / ceiling) * plotH) : 3.5
                let cx = showMA ? (CGFloat(i) + 0.5) * slotW : CGFloat(i) * (barW + gap) + barW / 2
                let rect = CGRect(x: cx - barW / 2, y: baselineY - barH, width: barW, height: barH)
                let path = Path(roundedRect: rect, cornerRadius: cornerR)

                if sec <= 0 {
                    ctx.fill(path, with: .color(palette.innerWell))
                } else if showMA {
                    let colors = isPeak ? [palette.accentBright, palette.accent] : [palette.accent.opacity(0.58), palette.accent.opacity(0.32)]
                    ctx.fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)))
                } else {
                    ctx.fill(path, with: .color(isPeak ? palette.accent : palette.accent.opacity(0.42)))
                }

                if showMA { maPts.append(CGPoint(x: cx, y: baselineY - CGFloat(bars[i].rollingAverage / ceiling) * plotH)) }
                if labels.indices.contains(i) {
                    let txt = ctx.resolve(Text(labels[i]).font(.system(size: showMA ? 9.5 : 9, weight: isPeak ? .bold : .medium)).foregroundStyle(isPeak ? palette.accent : palette.subtle))
                    ctx.draw(txt, at: CGPoint(x: cx, y: baselineY + labelH * (showMA ? 0.58 : 0.56)), anchor: .center)
                }
            }
            if showMA, maPts.count >= 2, maxMA > 0 {
                ctx.stroke(Path.smoothCurve(through: maPts), with: .color(palette.amber), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
