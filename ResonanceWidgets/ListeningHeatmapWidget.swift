import SwiftUI
import WidgetKit

// MARK: - Proposal B · Listening Heatmap Wall (Small 9×7 & Medium 20×7)

struct ListeningHeatmapWidget: Widget {
    static let kind = "ResonanceListeningHeatmapWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { ListeningHeatmapWidgetView(entry: $0) }
            .configurationDisplayName(L10n.tr("widget.heatmap.display_name"))
            .description(L10n.tr("widget.heatmap.description"))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

private struct ListeningHeatmapWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.calendar) private var calendar

    var body: some View {
        ResonanceWidgetContainer(
            entry: entry, url: "resonance://calendar", glowCenter: UnitPoint(x: 0.18, y: 0.88),
            isAvailable: { !$0.recent140Days.isEmpty }
        ) { snap, family, palette in
            if family == .systemLarge {
                largeHeatmapView(snap, palette: palette)
            } else {
                heatmapView(snap, isMedium: family == .systemMedium, palette: palette)
            }
        }
    }

    private func largeHeatmapView(_ snap: ResonanceWidgetSnapshot, palette: WidgetSurfacePalette) -> some View {
        let entries = snap.recent140Days
        let colors = (0..<5).map { entry.themeColor.heatmapColor(level: $0, isDark: palette.isDark, isAccented: palette.isAccented) }
        let title = L10n.tr("widget.heatmap.last_20w")
        let rate = L10n.sharePercent(Double(snap.activeDays140) / Double(max(1, entries.count)), maxFractionDigits: 0)
        let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)
        let week = snap.week(at: entry.date, calendar: calendar)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                WidgetKickerHeader(title: title, palette: palette)
                Spacer(minLength: 4)
                if streak >= 2 {
                    HStack(spacing: 2.5) {
                        Image(systemName: "flame.fill").font(.system(size: 9, weight: .bold))
                        Text(L10n.days(streak)).widgetText(10, .bold, color: palette.amber, mono: true)
                    }
                    .foregroundStyle(palette.amber)
                    .widgetPill(bg: palette.amber.opacity(palette.isAccented ? 0.16 : 0.13), h: 7, v: 2.5)
                }
                Text("\(snap.activeDays140)/\(entries.count) · \(rate)").widgetText(11, .bold, color: palette.accent, mono: true).widgetAccentable()
            }

            HStack(spacing: 8) {
                largeMetricWell(label: L10n.tr("bento.total_time"), value: WidgetFormat.compactHM(snap.totalSeconds140), tint: palette.accent, palette: palette)
                largeMetricWell(label: L10n.tr("bento.daily_avg"), value: WidgetFormat.compactHM(snap.activeDayAverage), tint: .primary, palette: palette)
                largeMetricWell(label: L10n.tr("bento.longest_streak"), value: L10n.days(snap.longestStreak), tint: palette.amber, palette: palette)
            }

            HeatmapMatrixCanvas(entries: entries, targetWeeks: 20, colors: colors, calendar: calendar, gap: 3.2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .widgetAccentable()

            HStack(spacing: 8) {
                Text("\(L10n.tr("widget.weekly.title")) \(WidgetFormat.compactHM(week.totalSeconds))")
                    .widgetText(10.5, .semibold, color: palette.muted, mono: true, minScale: 0.8)
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    Text(L10n.tr("common.less"))
                    ForEach(0..<5, id: \.self) { RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(colors[$0]).frame(width: 9, height: 9) }
                    Text(L10n.tr("common.more"))
                }
                .font(.system(size: 9.5, weight: .medium)).foregroundStyle(palette.subtle).widgetAccentable()
            }
        }
        .widgetAccessible("\(title) \(snap.activeDays140) / \(entries.count)")
    }

    private func largeMetricWell(label: String, value: String, tint: Color, palette: WidgetSurfacePalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).widgetText(9.5, .medium, color: palette.muted, minScale: 0.78)
            Text(value).widgetText(15, .bold, color: tint, design: .rounded, mono: true, minScale: 0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(palette.innerWell, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func heatmapView(_ snap: ResonanceWidgetSnapshot, isMedium: Bool, palette: WidgetSurfacePalette) -> some View {
        let entries = isMedium ? snap.recent140Days : Array(snap.recent140Days.suffix(63))
        let colors = (0..<5).map { entry.themeColor.heatmapColor(level: $0, isDark: palette.isDark, isAccented: palette.isAccented) }
        let title = isMedium ? L10n.tr("widget.heatmap.last_20w") : L10n.tr("widget.heatmap.last_9w")

        return VStack(alignment: .leading, spacing: isMedium ? 7 : 6) {
            HStack(alignment: .center, spacing: isMedium ? 6 : 2) {
                WidgetKickerHeader(title: title, palette: palette)
                Spacer(minLength: isMedium ? 4 : 2)
                if isMedium {
                    let rate = L10n.sharePercent(Double(snap.activeDays140) / Double(max(1, entries.count)), maxFractionDigits: 0)
                    HStack(spacing: 4) {
                        Text("\(snap.activeDays140)/\(entries.count)").widgetText(11, .bold, color: .primary, mono: true)
                        Text(rate).widgetText(10.5, .bold, color: palette.accent, mono: true).widgetAccentable()
                    }
                } else {
                    Text(L10n.days(snap.activeDays63)).widgetText(10.5, .bold, color: palette.accent, mono: true).widgetAccentable()
                }
            }

            HeatmapMatrixCanvas(entries: entries, targetWeeks: isMedium ? 20 : 9, colors: colors, calendar: calendar, gap: 2.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .widgetAccentable()

            if isMedium {
                HStack(spacing: 6) {
                    Text("\(L10n.fmt("widget.total_short_fmt", WidgetFormat.compactHM(snap.totalSeconds140))) · \(L10n.fmt("bento.best_streak_fmt", L10n.days(snap.longestStreak)))")
                        .widgetText(9.5, .medium, color: palette.muted, mono: true, minScale: 0.8)
                    Spacer(minLength: 4)
                    HStack(spacing: 2.5) {
                        Text(L10n.tr("common.less"))
                        ForEach(0..<5, id: \.self) { RoundedRectangle(cornerRadius: 2, style: .continuous).fill(colors[$0]).frame(width: 7.5, height: 7.5) }
                        Text(L10n.tr("common.more"))
                    }.font(.system(size: 8.5, weight: .medium)).foregroundStyle(palette.subtle).widgetAccentable()
                }
            } else {
                let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)
                HStack {
                    Text(L10n.fmt("widget.total_short_fmt", WidgetFormat.compactDecimalHours(snap.totalSeconds63))).widgetText(9.5, .semibold, color: palette.muted, mono: true)
                    Spacer(minLength: 2)
                    if streak >= 2 { Text(L10n.fmt("widget.streak_short_fmt", streak)).widgetText(9.5, .bold, color: palette.amber, mono: true).widgetAccentable() }
                }
            }
        }
        .widgetAccessible(isMedium ? "\(title) \(snap.activeDays140) / \(entries.count)" : "\(title) \(L10n.days(snap.activeDays63))")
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
            let padded: [WidgetDayEntry?] = Array(repeating: nil, count: leadingPad) + entries.map(Optional.some)
            let rawWeeks = max(1, Int(ceil(Double(padded.count) / 7.0)))
            let visibleWeeks = min(rawWeeks, targetWeeks), startWeek = max(0, rawWeeks - visibleWeeks)
            let side = max(2.0, min((size.width - gap * CGFloat(visibleWeeks - 1)) / CGFloat(visibleWeeks), (size.height - gap * 6.0) / 7.0))
            let offsetX = (size.width - (side * CGFloat(visibleWeeks) + gap * CGFloat(visibleWeeks - 1))) * 0.5
            let offsetY = (size.height - (side * 7.0 + gap * 6.0)) * 0.5
            let cornerR = min(max(2.0, side * 0.26), side * 0.5)

            var buckets = Array(repeating: Path(), count: 5)
            for col in 0..<visibleWeeks {
                let week = startWeek + col, x = offsetX + CGFloat(col) * (side + gap)
                for row in 0..<7 {
                    let idx = week * 7 + row
                    guard padded.indices.contains(idx), let day = padded[idx] else { continue }
                    buckets[min(4, max(0, Int(day.level)))].addRoundedRect(in: CGRect(x: x, y: offsetY + CGFloat(row) * (side + gap), width: side, height: side), cornerSize: CGSize(width: cornerR, height: cornerR))
                }
            }
            for lvl in 0..<5 where !buckets[lvl].isEmpty { ctx.fill(buckets[lvl], with: .color(colors[lvl])) }
        }
        .accessibilityHidden(true)
    }
}
