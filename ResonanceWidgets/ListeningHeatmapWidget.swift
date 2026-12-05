import SwiftUI
import WidgetKit

// MARK: - Proposal B · Listening Heatmap Wall (Small 9×7 & Medium 20×7)

struct ListeningHeatmapWidget: Widget {
    static let kind = "ResonanceListeningHeatmapWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { entry in
            ListeningHeatmapWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("widget.heatmap.display_name"))
        .description(L10n.tr("widget.heatmap.description"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct ListeningHeatmapWidgetView: View {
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
            if let snap = entry.snapshot, !snap.recent140Days.isEmpty {
                if family == .systemMedium {
                    mediumHeatmap(snap)
                } else {
                    smallHeatmap(snap)
                }
            } else {
                WidgetEmptyStateView(palette: palette, compact: family == .systemSmall)
            }
        }
        .widgetURL(URL(string: "resonance://calendar"))
        .containerBackground(for: .widget) {
            ResonanceWidgetBackground(theme: entry.themeColor, glowCenter: UnitPoint(x: 0.18, y: 0.88))
        }
    }

    private func smallHeatmap(_ snap: ResonanceWidgetSnapshot) -> some View {
        let entries = Array(snap.recent140Days.suffix(63))
        let colors = (0..<5).map { entry.themeColor.heatmapColor(level: $0, isDark: palette.isDark, isAccented: palette.isAccented) }
        let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                WidgetKickerHeader(title: L10n.tr("widget.heatmap.last_9w"), palette: palette)
                Spacer(minLength: 2)
                Text(L10n.days(snap.activeDays63))
                    .font(.system(size: 10.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
            }

            HeatmapMatrixCanvas(
                entries: entries,
                targetWeeks: 9,
                colors: colors,
                calendar: calendar,
                gap: 2.6
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .widgetAccentable()

            HStack {
                Text(L10n.fmt("widget.total_short_fmt", WidgetFormat.compactDecimalHours(snap.totalSeconds63)))
                    .font(.system(size: 9.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if streak >= 2 {
                    Text(L10n.fmt("widget.streak_short_fmt", streak))
                        .font(.system(size: 9.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.amber)
                        .lineLimit(1)
                        .widgetAccentable()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.tr("widget.heatmap.last_9w")) \(L10n.days(snap.activeDays63))")
    }

    private func mediumHeatmap(_ snap: ResonanceWidgetSnapshot) -> some View {
        let entries = snap.recent140Days
        let totalDays = max(1, entries.count)
        let activeRate = L10n.sharePercent(Double(snap.activeDays140) / Double(totalDays), maxFractionDigits: 0)
        let colors = (0..<5).map { entry.themeColor.heatmapColor(level: $0, isDark: palette.isDark, isAccented: palette.isAccented) }

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 6) {
                WidgetKickerHeader(title: L10n.tr("widget.heatmap.last_20w"), palette: palette)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Text("\(snap.activeDays140)/\(entries.count)")
                        .font(.system(size: 11, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text(activeRate)
                        .font(.system(size: 10.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .widgetAccentable()
                }
            }

            HeatmapMatrixCanvas(
                entries: entries,
                targetWeeks: 20,
                colors: colors,
                calendar: calendar,
                gap: 2.6
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .widgetAccentable()

            HStack(spacing: 6) {
                Text("\(L10n.fmt("widget.total_short_fmt", WidgetFormat.compactHM(snap.totalSeconds140))) · \(L10n.fmt("bento.best_streak_fmt", L10n.days(snap.longestStreak)))")
                    .font(.system(size: 9.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 4)

                HStack(spacing: 2.5) {
                    Text(L10n.tr("common.less"))
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(colors[lvl])
                            .frame(width: 7.5, height: 7.5)
                    }
                    Text(L10n.tr("common.more"))
                }
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(palette.subtle)
                .widgetAccentable()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.tr("widget.heatmap.last_20w")) \(snap.activeDays140) / \(entries.count)")
    }
}

/// Single-pass batched Canvas heatmap matrix (5 fills total, zero SwiftUI Grid overhead).
private struct HeatmapMatrixCanvas: View {
    let entries: [WidgetDayEntry]
    let targetWeeks: Int
    let colors: [Color]
    let calendar: Calendar
    let gap: CGFloat

    var body: some View {
        Canvas { ctx, size in
            guard !entries.isEmpty, size.width > 4, size.height > 4 else { return }

            let leadingPad = entries.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
            let padded: [WidgetDayEntry?] = Array(repeating: nil, count: leadingPad) + entries.map { Optional($0) }
            let rawWeeks = max(1, Int(ceil(Double(padded.count) / 7.0)))
            let visibleWeeks = min(rawWeeks, targetWeeks)
            let startWeek = max(0, rawWeeks - visibleWeeks)

            let cellW = (size.width - gap * CGFloat(visibleWeeks - 1)) / CGFloat(visibleWeeks)
            let cellH = (size.height - gap * 6.0) / 7.0
            let side = max(2.0, min(cellW, cellH))
            let totalW = side * CGFloat(visibleWeeks) + gap * CGFloat(visibleWeeks - 1)
            let totalH = side * 7.0 + gap * 6.0
            let offsetX = (size.width - totalW) * 0.5
            let offsetY = (size.height - totalH) * 0.5
            let cornerR = min(max(2.0, side * 0.26), side * 0.5)

            var buckets = Array(repeating: Path(), count: 5)
            for col in 0..<visibleWeeks {
                let week = startWeek + col
                let x = offsetX + CGFloat(col) * (side + gap)
                for row in 0..<7 {
                    let idx = week * 7 + row
                    guard padded.indices.contains(idx), let day = padded[idx] else { continue }
                    let lvl = min(4, max(0, Int(day.level)))
                    let rect = CGRect(x: x, y: offsetY + CGFloat(row) * (side + gap), width: side, height: side)
                    buckets[lvl].addRoundedRect(in: rect, cornerSize: CGSize(width: cornerR, height: cornerR))
                }
            }

            for lvl in 0..<5 where !buckets[lvl].isEmpty {
                ctx.fill(buckets[lvl], with: .color(colors[lvl]))
            }
        }
        .accessibilityHidden(true)
    }
}
