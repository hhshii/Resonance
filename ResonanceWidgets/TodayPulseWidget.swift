import SwiftUI
import WidgetKit

// MARK: - Proposal A (Small + Medium) & Proposal G (Inline + Circular + Rectangular Lock Screen)

struct TodayPulseWidget: Widget {
    static let kind = "ResonanceTodayPulseWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { TodayPulseWidgetView(entry: $0) }
            .configurationDisplayName(L10n.tr("widget.today.display_name"))
            .description(L10n.tr("widget.today.description"))
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

private struct TodayMetrics {
    let seconds, activeDayAverage: Double
    let decibels: Double?
    let hours: [Double]
    let sessions, streak: Int
    let peakHour: Int?
    let topDevice: String?

    init(_ snap: ResonanceWidgetSnapshot, at date: Date, calendar: Calendar) {
        seconds = snap.effectiveTodaySeconds(at: date, calendar: calendar)
        decibels = snap.effectiveTodayDecibels(at: date, calendar: calendar)
        let h = snap.effectiveTodayHours24(at: date, calendar: calendar)
        hours = h
        sessions = snap.effectiveTodaySessions(at: date, calendar: calendar)
        streak = snap.effectiveCurrentStreak(at: date, calendar: calendar)
        peakHour = h.indices.max(by: { h[$0] < h[$1] }).flatMap { h[$0] > 0 ? $0 : nil }
        activeDayAverage = snap.activeDayAverage
        topDevice = snap.effectiveTodayTopDeviceName(at: date, calendar: calendar) ?? snap.topDevices.first?.shortName
    }
}

private struct TodayPulseWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.calendar) private var calendar

    var body: some View {
        ResonanceWidgetContainer(entry: entry, url: "resonance://today", glowCenter: UnitPoint(x: 0.85, y: 0.14)) { snap, family, palette in
            let m = TodayMetrics(snap, at: entry.date, calendar: calendar)
            switch family {
            case .systemMedium: mediumView(m, palette: palette)
            case .accessoryInline: inlineLockView(m)
            case .accessoryCircular: circularLockView(m)
            case .accessoryRectangular: rectangularLockView(snap, m)
            default: smallView(m, palette: palette)
            }
        }
    }

    private func smallView(_ m: TodayMetrics, palette: WidgetSurfacePalette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 4) {
                WidgetKickerHeader(title: L10n.tr("widget.today.title"), palette: palette)
                Spacer(minLength: 2)
                if let db = m.decibels { decibelBadge(db, palette: palette, pill: false) }
            }
            Spacer(minLength: 4)
            VStack(alignment: .leading, spacing: 2) {
                heroDurationText(seconds: m.seconds, size: 28, palette: palette)
                Text(deltaHint(todaySec: m.seconds, avgSec: m.activeDayAverage)).widgetText(10.5, .medium, color: palette.muted, mono: true, minScale: 0.8)
            }
            Spacer(minLength: 6)
            MicroBarsCanvas(values: m.hours, minCount: 24, gap: 1.8, minWidth: 1.5, baseFraction: 0.18, cornerRadius: nil) { i, val, ceiling in
                m.peakHour == i ? palette.amber : (val > 0 ? palette.accent.opacity(0.35 + 0.65 * min(1, val / ceiling)) : palette.innerWell)
            }.frame(height: 28).widgetAccentable()

            HStack {
                Text("00").widgetText(9, .medium, color: palette.subtle)
                Spacer()
                if m.streak >= 2 { streakBadge(L10n.fmt("widget.streak_short_fmt", m.streak), palette: palette, pill: false) }
                Spacer()
                Text("24").widgetText(9, .medium, color: palette.subtle)
            }.environment(\.layoutDirection, .leftToRight).padding(.top, 4)
        }
        .widgetAccessible("\(L10n.tr("widget.today.title")) \(L10n.duration(m.seconds))")
    }

    private func mediumView(_ m: TodayMetrics, palette: WidgetSurfacePalette) -> some View {
        let headerTitle = (m.streak >= 2 && m.decibels != nil) ? L10n.tr("widget.today.title") : "\(L10n.tr("widget.today.title")) · \(L10n.tr("app.title"))"
        let detailText: String = {
            guard m.seconds > 0 else { return L10n.tr("widget.today.no_playback") }
            if m.sessions > 0, let peak = m.peakHour { return "\(L10n.sessions(m.sessions)) · \(String(format: "%02d:00", peak))" }
            return deltaHint(todaySec: m.seconds, avgSec: m.activeDayAverage)
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                WidgetKickerHeader(title: headerTitle, palette: palette)
                Spacer(minLength: 4)
                if m.streak >= 2 { streakBadge(L10n.days(m.streak), palette: palette, pill: true) }
                if let db = m.decibels { decibelBadge(db, palette: palette, pill: true) }
            }
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    heroDurationText(seconds: m.seconds, size: 30, palette: palette)
                    Text(detailText).widgetText(10.5, .medium, color: palette.muted, mono: true, minScale: 0.8).padding(.top, 3)
                    Spacer(minLength: 6)
                    if let dev = m.topDevice {
                        HStack(spacing: 4) {
                            Image(systemName: "headphones").font(.system(size: 9, weight: .semibold)).foregroundStyle(palette.accent).widgetAccentable()
                            Text(dev).widgetText(10.5, .medium, color: palette.muted, minScale: 0.8).truncationMode(.tail)
                        }
                    }
                }.frame(width: 132, alignment: .leading).frame(maxHeight: .infinity)

                VStack(spacing: 3) {
                    TodayWaveCurveCanvas(hours: m.hours, peakHour: m.peakHour, palette: palette).frame(maxWidth: .infinity, maxHeight: .infinity).widgetAccentable()
                    HStack {
                        ForEach(["00", "06", "12", "18", "24"], id: \.self) { tick in
                            if tick != "00" { Spacer() }
                            Text(tick)
                        }
                    }.environment(\.layoutDirection, .leftToRight).widgetText(8.5, .medium, color: palette.subtle, mono: true)
                }
            }
        }
        .widgetAccessible("\(L10n.tr("widget.today.title")) \(L10n.duration(m.seconds))")
    }

    private func inlineLockView(_ m: TodayMetrics) -> some View {
        let title = if m.seconds > 0 {
            "\(L10n.tr("widget.today.title")) \(WidgetFormat.compactHM(m.seconds))\(m.decibels.map { " · \(Int($0.rounded())) dB" } ?? "")"
        } else if m.streak >= 2 {
            "\(L10n.tr("widget.today.no_playback")) · \(L10n.fmt("widget.streak_short_fmt", m.streak))"
        } else {
            L10n.tr("widget.today.no_playback")
        }
        return Label(title, systemImage: "headphones")
    }

    private func circularLockView(_ m: TodayMetrics) -> some View {
        Gauge(value: min(max(m.seconds / max(m.activeDayAverage, 3600), 0), 1)) {
            Image(systemName: "waveform")
        } currentValueLabel: {
            VStack(spacing: 0) {
                Text(WidgetFormat.compactDecimalHours(m.seconds)).widgetText(13, .bold, design: .rounded, mono: true, minScale: 0.75)
                Text(L10n.tr("widget.today.title")).widgetText(8, .semibold).foregroundStyle(.secondary)
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private func rectangularLockView(_ snap: ResonanceWidgetSnapshot, _ m: TodayMetrics) -> some View {
        let bars = snap.week(at: entry.date, calendar: calendar).bars
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Image(systemName: "headphones").font(.system(size: 10, weight: .bold)).widgetAccentable()
                Text("\(L10n.tr("widget.today.title")) \(WidgetFormat.compactHM(m.seconds))").widgetText(11.5, .bold, design: .rounded, mono: true)
                Spacer(minLength: 2)
                if let db = m.decibels { Text("\(Int(db.rounded())) dB").widgetText(10, .semibold, mono: true).foregroundStyle(.secondary) }
            }
            MicroBarsCanvas(values: bars.map(\.seconds), minCount: 7, gap: 4, minWidth: 3, baseFraction: 0, cornerRadius: 2.5) { _, val, ceiling in
                Color.primary.opacity(val > 0 && val >= ceiling - 0.5 ? 1.0 : (val > 0 ? 0.52 : 0.20))
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func streakBadge(_ text: String, palette: WidgetSurfacePalette, pill: Bool) -> some View {
        let row = HStack(spacing: pill ? 2.5 : 2) {
            Image(systemName: "flame.fill").font(.system(size: 8.5, weight: .bold))
            Text(text).font(.system(size: 9.5, weight: .bold))
        }.monospacedDigit().foregroundStyle(palette.amber)
        if pill { row.widgetPill(bg: palette.amber.opacity(palette.isAccented ? 0.16 : 0.14), h: 6.5).fixedSize() } else { row.widgetAccentable() }
    }

    @ViewBuilder
    private func decibelBadge(_ db: Double, palette: WidgetSurfacePalette, pill: Bool) -> some View {
        let isLoud = db >= 80, color = isLoud ? palette.volume : palette.teal
        if pill {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text("\(Int(db.rounded())) dB · \(isLoud ? L10n.tr("widget.today.level_loud") : L10n.tr("widget.today.level_gentle"))").widgetText(9.5, .bold, color: color, mono: true)
            }.widgetPill(bg: palette.innerWell).fixedSize()
        } else {
            Text("\(Int(db.rounded())) dB").widgetText(10.5, .bold, color: color, mono: true).widgetAccentable()
        }
    }

    @ViewBuilder
    private func heroDurationText(seconds: Double, size: CGFloat, palette: WidgetSurfacePalette) -> some View {
        if let split = WidgetFormat.splitHoursMinutes(seconds) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(split.hours.formatted()).widgetText(size, .bold, color: .primary, design: .rounded, mono: true).tracking(-0.8)
                Text(L10n.tr("unit.short_h")).widgetText(size * 0.48, .bold, color: palette.muted, design: .rounded)
                if split.minutes > 0 {
                    Text(String(format: "%02d", split.minutes)).widgetText(size * 0.78, .bold, color: .primary, design: .rounded, mono: true).tracking(-0.4).padding(.leading, 1)
                    Text(L10n.tr("unit.short_m")).widgetText(size * 0.45, .bold, color: palette.muted, design: .rounded)
                }
            }.lineLimit(1).minimumScaleFactor(0.68)
        } else {
            Text(WidgetFormat.compactHM(seconds)).widgetText(size, .bold, color: seconds > 0 ? .primary : palette.muted, design: .rounded, mono: true, minScale: 0.72).tracking(-0.6)
        }
    }

    private func deltaHint(todaySec: Double, avgSec: Double) -> String {
        guard todaySec > 0 else { return L10n.tr("widget.today.no_playback") }
        guard avgSec > 60 else { return L10n.duration(todaySec) }
        let ratio = (todaySec - avgSec) / avgSec, pct = Int(abs(ratio * 100).rounded())
        if pct < 3 { return "\(L10n.tr("bento.daily_avg")) \(WidgetFormat.compactHM(avgSec))" }
        return ratio >= 0 ? L10n.fmt("widget.today.vs_avg_up_fmt", "\(pct)%") : L10n.fmt("widget.today.vs_avg_down_fmt", "\(pct)%")
    }
}

private struct MicroBarsCanvas: View {
    let values: [Double]
    let minCount: Int
    let gap, minWidth, baseFraction: CGFloat
    let cornerRadius: CGFloat?
    let color: (Int, Double, Double) -> Color

    var body: some View {
        Canvas { ctx, size in
            let count = max(values.count, minCount)
            let barW = max(minWidth, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
            let ceiling = max(values.max() ?? 1, 1), radius = cornerRadius ?? (barW / 2)
            for (i, val) in values.enumerated() {
                let ratio = val > 0 ? min(1, val / ceiling) : 0
                let h = val > 0 ? max(4.0, size.height * (baseFraction + (1 - baseFraction) * CGFloat(ratio))) : 3.0
                ctx.fill(Path(roundedRect: CGRect(x: CGFloat(i) * (barW + gap), y: size.height - h, width: barW, height: h), cornerRadius: radius), with: .color(color(i, val, ceiling)))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct TodayWaveCurveCanvas: View {
    let hours: [Double]
    let peakHour: Int?
    let palette: WidgetSurfacePalette

    var body: some View {
        Canvas { ctx, size in
            guard hours.count == 24, size.width > 4, size.height > 4 else { return }
            let padX: CGFloat = 3, padTop: CGFloat = 6, padBottom: CGFloat = 4
            let usableW = max(1, size.width - padX * 2), usableH = max(1, size.height - padTop - padBottom)
            let rawMax = hours.max() ?? 0, maxVal = max(rawMax, 1), baseY = size.height - padBottom

            ctx.stroke(Path.horizontalLine(y: padTop + usableH * 0.5, from: padX, to: size.width - padX), with: .color(palette.hairline), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
            guard rawMax > 0 else {
                ctx.stroke(Path.horizontalLine(y: baseY, from: padX, to: size.width - padX), with: .color(palette.hairline), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                return
            }

            let pts = (0..<24).map { CGPoint(x: padX + (CGFloat($0) / 23.0) * usableW, y: padTop + usableH - CGFloat(hours[$0] / maxVal) * usableH) }
            let line = Path.smoothCurve(through: pts)
            var fill = line
            fill.addLine(to: CGPoint(x: pts[23].x, y: baseY))
            fill.addLine(to: CGPoint(x: pts[0].x, y: baseY))
            fill.closeSubpath()

            ctx.fill(fill, with: .linearGradient(Gradient(colors: [palette.accent.opacity(0.38), palette.accent.opacity(0.02)]), startPoint: CGPoint(x: 0, y: padTop), endPoint: CGPoint(x: 0, y: baseY)))
            ctx.stroke(line, with: .color(palette.accent), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))

            if let peakHour, pts.indices.contains(peakHour), hours[peakHour] > 0 {
                let pt = pts[peakHour]
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 5.5, y: pt.y - 5.5, width: 11, height: 11)), with: .color(palette.amber.opacity(0.28)))
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)), with: .color(palette.amber))
            }
        }
        .accessibilityHidden(true)
    }
}
