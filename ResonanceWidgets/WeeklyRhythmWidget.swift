import SwiftUI
import WidgetKit

// MARK: - Proposal E · Weekly 7-Day Rhythm Bars + Rolling Average (Small + Medium)

struct WeeklyRhythmWidget: Widget {
    static let kind = "ResonanceWeeklyRhythmWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { entry in
            WeeklyRhythmWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("widget.weekly.display_name"))
        .description(L10n.tr("widget.weekly.description"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct WeeklyRhythmWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.calendar) private var calendar

    private var palette: WidgetSurfacePalette {
        WidgetSurfacePalette(
            theme: entry.themeColor,
            isDark: scheme == .dark,
            isAccented: renderingMode != .fullColor
        )
    }

    var body: some View {
        Group {
            if let snap = entry.snapshot, !snap.last7Days.isEmpty {
                if family == .systemMedium {
                    mediumWeekly(snap)
                } else {
                    smallWeekly(snap)
                }
            } else {
                WidgetEmptyStateView(palette: palette, compact: family == .systemSmall)
            }
        }
        .widgetURL(URL(string: "resonance://trend"))
        .containerBackground(for: .widget) {
            ResonanceWidgetBackground(theme: entry.themeColor, glowCenter: UnitPoint(x: 0.78, y: 0.14))
        }
    }

    // MARK: - Small 2x2

    private func smallWeekly(_ snap: ResonanceWidgetSnapshot) -> some View {
        let bars = snap.last7Days
        let labels = bars.map { L10n.weekdayNarrow($0.weekdayIndex, calendar: calendar) }

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                WidgetKickerHeader(title: L10n.tr("widget.weekly.title"), palette: palette)
                Spacer(minLength: 2)
                if snap.last7DailyAverage > 0 {
                    Text(WidgetFormat.compactDecimalHours(snap.last7DailyAverage))
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.muted)
                }
            }

            Text(WidgetFormat.compactHM(snap.last7TotalSeconds))
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .tracking(-0.5)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.76)

            SmallWeeklyBarsCanvas(
                bars: bars,
                labels: labels,
                accent: palette.accent,
                innerWell: palette.innerWell,
                subtle: palette.subtle
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, 2)
            .widgetAccentable()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.tr("widget.weekly.title")) \(L10n.duration(snap.last7TotalSeconds))")
    }

    // MARK: - Medium 4x2

    private func mediumWeekly(_ snap: ResonanceWidgetSnapshot) -> some View {
        let bars = snap.last7Days
        let labels = bars.map { L10n.weekdayShort($0.weekdayIndex, calendar: calendar) }

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    WidgetKickerHeader(title: L10n.tr("widget.weekly.display_name"), palette: palette)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(WidgetFormat.compactHM(snap.last7TotalSeconds))
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if snap.last7DailyAverage > 0 {
                            Text("\(L10n.tr("bento.daily_avg")) \(WidgetFormat.compactHM(snap.last7DailyAverage))")
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Circle().fill(palette.amber).frame(width: 5.5, height: 5.5)
                    Text(L10n.tr("chart.ma7"))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(palette.amber)
                }
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(palette.amber.opacity(palette.isAccented ? 0.16 : 0.13), in: Capsule())
                .widgetAccentable()
            }

            WeeklyBarAndMACanvas(
                bars: bars,
                labels: labels,
                accent: palette.accent,
                accentBright: palette.accentBright,
                amber: palette.amber,
                innerWell: palette.innerWell,
                hairline: palette.hairline,
                subtle: palette.subtle
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .widgetAccentable()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.tr("widget.weekly.display_name")) \(L10n.duration(snap.last7TotalSeconds))")
    }
}

private struct SmallWeeklyBarsCanvas: View {
    let bars: [WidgetWeekdayBar]
    let labels: [String]
    let accent: Color
    let innerWell: Color
    let subtle: Color

    var body: some View {
        Canvas { ctx, size in
            guard !bars.isEmpty, size.width > 10, size.height > 18 else { return }
            let count = bars.count
            let labelH: CGFloat = 14
            let topPad: CGFloat = 2
            let plotH = max(8, size.height - labelH - topPad)
            let baselineY = topPad + plotH
            let maxSec = max(bars.map(\.seconds).max() ?? 1, 1)
            let peakIdx = bars.indices.max(by: { bars[$0].seconds < bars[$1].seconds }).flatMap { bars[$0].seconds > 0 ? $0 : nil }

            let gap: CGFloat = 5
            let barW = max(4, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
            let cornerR = min(4.5, barW / 2)

            for i in 0..<count {
                let sec = bars[i].seconds
                let isPeak = i == peakIdx
                let barH = sec > 0 ? max(4.5, CGFloat(sec / maxSec) * plotH) : 3.5
                let x = CGFloat(i) * (barW + gap)
                let rect = CGRect(x: x, y: baselineY - barH, width: barW, height: barH)
                let col = isPeak ? accent : (sec > 0 ? accent.opacity(0.42) : innerWell)
                ctx.fill(Path(roundedRect: rect, cornerRadius: cornerR), with: .color(col))

                if labels.indices.contains(i) {
                    let txt = ctx.resolve(
                        Text(labels[i])
                            .font(.system(size: 9, weight: isPeak ? .bold : .medium))
                            .foregroundStyle(isPeak ? accent : subtle)
                    )
                    ctx.draw(txt, at: CGPoint(x: x + barW / 2, y: baselineY + labelH * 0.56), anchor: .center)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct WeeklyBarAndMACanvas: View {
    let bars: [WidgetWeekdayBar]
    let labels: [String]
    let accent: Color
    let accentBright: Color
    let amber: Color
    let innerWell: Color
    let hairline: Color
    let subtle: Color

    var body: some View {
        Canvas { ctx, size in
            guard !bars.isEmpty, size.width > 10, size.height > 20 else { return }
            let count = bars.count
            let labelH: CGFloat = 15
            let topPad: CGFloat = 5
            let plotH = max(8, size.height - labelH - topPad)
            let baselineY = topPad + plotH

            let maxBar = bars.map(\.seconds).max() ?? 0
            let maxMA = bars.map(\.rollingAverage).max() ?? 0
            let ceiling = max(maxBar, maxMA, 1) * 1.12
            let peakIdx = bars.indices.max(by: { bars[$0].seconds < bars[$1].seconds }).flatMap { bars[$0].seconds > 0 ? $0 : nil }

            // Mid dashed reference line
            var midLine = Path()
            let midY = topPad + plotH * 0.5
            midLine.move(to: CGPoint(x: 2, y: midY))
            midLine.addLine(to: CGPoint(x: size.width - 2, y: midY))
            ctx.stroke(midLine, with: .color(hairline), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))

            let slotW = size.width / CGFloat(count)
            let barW = min(24, slotW * 0.52)
            let cornerR = min(5.5, barW / 2)
            var maPts: [CGPoint] = []
            maPts.reserveCapacity(count)

            for i in 0..<count {
                let cx = (CGFloat(i) + 0.5) * slotW
                let sec = bars[i].seconds
                let isPeak = i == peakIdx
                let barH = sec > 0 ? max(4.5, CGFloat(sec / ceiling) * plotH) : 3.5
                let rect = CGRect(x: cx - barW / 2, y: baselineY - barH, width: barW, height: barH)
                let path = Path(roundedRect: rect, cornerRadius: cornerR)

                if sec > 0 {
                    let colors = isPeak ? [accentBright, accent] : [accent.opacity(0.58), accent.opacity(0.32)]
                    ctx.fill(
                        path,
                        with: .linearGradient(
                            Gradient(colors: colors),
                            startPoint: CGPoint(x: cx, y: rect.minY),
                            endPoint: CGPoint(x: cx, y: rect.maxY)
                        )
                    )
                } else {
                    ctx.fill(path, with: .color(innerWell))
                }

                let maY = baselineY - CGFloat(bars[i].rollingAverage / ceiling) * plotH
                maPts.append(CGPoint(x: cx, y: maY))

                if labels.indices.contains(i) {
                    let txt = ctx.resolve(
                        Text(labels[i])
                            .font(.system(size: 9.5, weight: isPeak ? .bold : .medium))
                            .foregroundStyle(isPeak ? accent : subtle)
                    )
                    ctx.draw(txt, at: CGPoint(x: cx, y: baselineY + labelH * 0.58), anchor: .center)
                }
            }

            if maPts.count >= 2 && maxMA > 0 {
                var maLine = Path()
                maLine.move(to: maPts[0])
                for i in 1..<maPts.count {
                    let prev = maPts[i - 1]
                    let curr = maPts[i]
                    let midX = (prev.x + curr.x) * 0.5
                    maLine.addCurve(
                        to: curr,
                        control1: CGPoint(x: midX, y: prev.y),
                        control2: CGPoint(x: midX, y: curr.y)
                    )
                }
                ctx.stroke(
                    maLine,
                    with: .color(amber),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                )
            }
        }
        .accessibilityHidden(true)
    }
}
