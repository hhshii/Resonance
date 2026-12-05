import SwiftUI
import WidgetKit

// MARK: - Proposal A (Small + Medium) & Proposal G (Inline + Circular + Rectangular Lock Screen)

struct TodayPulseWidget: Widget {
    static let kind = "ResonanceTodayPulseWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { entry in
            TodayPulseWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("widget.today.display_name"))
        .description(L10n.tr("widget.today.description"))
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryInline,
            .accessoryCircular,
            .accessoryRectangular
        ])
    }
}

private struct TodayPulseWidgetView: View {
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
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .accessoryInline:
                inlineLockView
            case .accessoryCircular:
                circularLockView
            case .accessoryRectangular:
                rectangularLockView
            default:
                smallView
            }
        }
        .widgetURL(URL(string: "resonance://today"))
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium {
                ResonanceWidgetBackground(theme: entry.themeColor, glowCenter: UnitPoint(x: 0.85, y: 0.14))
            } else {
                Color.clear
            }
        }
    }

    // MARK: - Small 2x2

    @ViewBuilder
    private var smallView: some View {
        if let snap = entry.snapshot {
            let todaySec = snap.effectiveTodaySeconds(at: entry.date, calendar: calendar)
            let todayDB = snap.effectiveTodayDecibels(at: entry.date, calendar: calendar)
            let todayHours = snap.effectiveTodayHours24(at: entry.date, calendar: calendar)
            let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)
            let peakHr = todayHours.indices.max(by: { todayHours[$0] < todayHours[$1] }).flatMap { todayHours[$0] > 0 ? $0 : nil }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 4) {
                    WidgetKickerHeader(title: L10n.tr("widget.today.title"), palette: palette)
                    Spacer(minLength: 2)
                    if let db = todayDB {
                        let isLoud = db >= 80
                        Text("\(Int(db.rounded())) dB")
                            .font(.system(size: 10.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(isLoud ? palette.volume : palette.teal)
                            .widgetAccentable()
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .leading, spacing: 2) {
                    heroDurationText(seconds: todaySec, size: 28)
                    Text(deltaHint(todaySec: todaySec, avgSec: snap.activeDayAverage))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 6)

                // 24h micro acoustic bars
                Canvas { ctx, size in
                    let count = 24
                    let gap: CGFloat = 1.8
                    let barW = max(1.5, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
                    let ceiling = max(todayHours.max() ?? 1, 1)
                    for i in 0..<count {
                        let val = todayHours[i]
                        let ratio = val > 0 ? min(1, val / ceiling) : 0
                        let barH = val > 0 ? max(4.0, size.height * (0.18 + 0.82 * CGFloat(ratio))) : 3.0
                        let x = CGFloat(i) * (barW + gap)
                        let rect = CGRect(x: x, y: size.height - barH, width: barW, height: barH)
                        let path = Path(roundedRect: rect, cornerRadius: barW / 2)
                        let isPeak = peakHr == i
                        let col: Color = isPeak
                            ? palette.amber
                            : (val > 0 ? palette.accent.opacity(0.35 + 0.65 * ratio) : palette.innerWell)
                        ctx.fill(path, with: .color(col))
                    }
                }
                .frame(height: 28)
                .widgetAccentable()
                .accessibilityHidden(true)

                HStack {
                    Text("00")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(palette.subtle)
                    Spacer()
                    if streak >= 2 {
                        HStack(spacing: 2) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(L10n.fmt("widget.streak_short_fmt", streak))
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .monospacedDigit()
                        .foregroundStyle(palette.amber)
                        .widgetAccentable()
                    }
                    Spacer()
                    Text("24")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(palette.subtle)
                }
                .padding(.top, 4)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(L10n.tr("widget.today.title")) \(L10n.duration(todaySec))")
        } else {
            WidgetEmptyStateView(palette: palette, compact: true)
        }
    }

    // MARK: - Medium 4x2

    @ViewBuilder
    private var mediumView: some View {
        if let snap = entry.snapshot {
            let todaySec = snap.effectiveTodaySeconds(at: entry.date, calendar: calendar)
            let todayDB = snap.effectiveTodayDecibels(at: entry.date, calendar: calendar)
            let todayHours = snap.effectiveTodayHours24(at: entry.date, calendar: calendar)
            let todaySessions = snap.effectiveTodaySessions(at: entry.date, calendar: calendar)
            let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)
            let peakHr = todayHours.indices.max(by: { todayHours[$0] < todayHours[$1] }).flatMap { todayHours[$0] > 0 ? $0 : nil }

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 6) {
                    let hasBothBadges = streak >= 2 && todayDB != nil
                    let headerTitle = hasBothBadges
                        ? L10n.tr("widget.today.title")
                        : "\(L10n.tr("widget.today.title")) · \(L10n.tr("app.title"))"
                    WidgetKickerHeader(title: headerTitle, palette: palette)
                    Spacer(minLength: 4)
                    if streak >= 2 {
                        HStack(spacing: 2.5) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(L10n.days(streak))
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .monospacedDigit()
                        .foregroundStyle(palette.amber)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 3)
                        .background(palette.amber.opacity(palette.isAccented ? 0.16 : 0.14), in: Capsule())
                        .fixedSize()
                        .widgetAccentable()
                    }
                    if let db = todayDB {
                        let isLoud = db >= 80
                        HStack(spacing: 4) {
                            Circle()
                                .fill(isLoud ? palette.volume : palette.teal)
                                .frame(width: 5.5, height: 5.5)
                            Text("\(Int(db.rounded())) dB · \(isLoud ? L10n.tr("widget.today.level_loud") : L10n.tr("widget.today.level_gentle"))")
                                .font(.system(size: 9.5, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(isLoud ? palette.volume : palette.teal)
                        }
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .background(palette.innerWell, in: Capsule())
                        .fixedSize()
                        .widgetAccentable()
                    }
                }

                HStack(alignment: .bottom, spacing: 14) {
                    // Left column: Hero duration + sessions + dedicated full-width device line
                    VStack(alignment: .leading, spacing: 0) {
                        heroDurationText(seconds: todaySec, size: 30)

                        if todaySec > 0 {
                            let peakPart = peakHr.map { String(format: "%02d:00", $0) }
                            let detailText: String = {
                                if todaySessions > 0, let peakPart {
                                    return "\(L10n.sessions(todaySessions)) · \(peakPart)"
                                }
                                return deltaHint(todaySec: todaySec, avgSec: snap.activeDayAverage)
                            }()
                            Text(detailText)
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .padding(.top, 3)
                        } else {
                            Text(L10n.tr("widget.today.no_playback"))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(palette.muted)
                                .lineLimit(1)
                                .padding(.top, 3)
                        }

                        Spacer(minLength: 6)

                        if let dev = snap.effectiveTodayTopDeviceName(at: entry.date, calendar: calendar) ?? snap.topDevices.first?.shortName {
                            HStack(spacing: 4) {
                                Image(systemName: "headphones")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(palette.accent)
                                    .widgetAccentable()
                                Text(dev)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(palette.muted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .truncationMode(.tail)
                            }
                        }
                    }
                    .frame(width: 132, alignment: .leading)
                    .frame(maxHeight: .infinity)

                    // Right column: Smooth 24h continuous waveform curve + peak beacon
                    VStack(spacing: 3) {
                        TodayWaveCurveCanvas(
                            hours: todayHours,
                            peakHour: peakHr,
                            accent: palette.accent,
                            amber: palette.amber,
                            hairline: palette.hairline
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .widgetAccentable()

                        HStack {
                            Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("24")
                        }
                        .font(.system(size: 8.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.subtle)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(L10n.tr("widget.today.title")) \(L10n.duration(todaySec))")
        } else {
            WidgetEmptyStateView(palette: palette, compact: false)
        }
    }

    // MARK: - Lock Screen Accessories (Proposal G)

    @ViewBuilder
    private var inlineLockView: some View {
        if let snap = entry.snapshot {
            let todaySec = snap.effectiveTodaySeconds(at: entry.date, calendar: calendar)
            let todayDB = snap.effectiveTodayDecibels(at: entry.date, calendar: calendar)
            let streak = snap.effectiveCurrentStreak(at: entry.date, calendar: calendar)
            if todaySec > 0 {
                let dbSuffix = todayDB.map { " · \(Int($0.rounded())) dB" } ?? ""
                Label("\(L10n.tr("widget.today.title")) \(WidgetFormat.compactHM(todaySec))\(dbSuffix)", systemImage: "headphones")
            } else if streak >= 2 {
                Label("\(L10n.tr("widget.today.no_playback")) · \(L10n.fmt("widget.streak_short_fmt", streak))", systemImage: "headphones")
            } else {
                Label(L10n.tr("widget.today.no_playback"), systemImage: "headphones")
            }
        } else {
            Label(L10n.tr("app.title"), systemImage: "waveform")
        }
    }

    @ViewBuilder
    private var circularLockView: some View {
        if let snap = entry.snapshot {
            let todaySec = snap.effectiveTodaySeconds(at: entry.date, calendar: calendar)
            let targetSec = max(snap.activeDayAverage, 3600)
            let progress = min(max(todaySec / targetSec, 0), 1)
            Gauge(value: progress) {
                Image(systemName: "waveform")
            } currentValueLabel: {
                VStack(spacing: 0) {
                    Text(WidgetFormat.compactDecimalHours(todaySec))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    Text(L10n.tr("widget.today.title"))
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "waveform")
                    .font(.title3.weight(.semibold))
            }
        }
    }

    @ViewBuilder
    private var rectangularLockView: some View {
        if let snap = entry.snapshot {
            let todaySec = snap.effectiveTodaySeconds(at: entry.date, calendar: calendar)
            let todayDB = snap.effectiveTodayDecibels(at: entry.date, calendar: calendar)
            let bars = snap.week(at: entry.date, calendar: calendar).bars
            let maxBar = max(bars.map(\.seconds).max() ?? 1, 1)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Image(systemName: "headphones")
                        .font(.system(size: 10, weight: .bold))
                        .widgetAccentable()
                    Text("\(L10n.tr("widget.today.title")) \(WidgetFormat.compactHM(todaySec))")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if let db = todayDB {
                        Text("\(Int(db.rounded())) dB")
                            .font(.system(size: 10, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                // Crisp 7-day lock screen micro bars
                Canvas { ctx, size in
                    let count = max(bars.count, 7)
                    let gap: CGFloat = 4
                    let barW = max(3, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))
                    for (idx, bar) in bars.enumerated() {
                        let ratio = bar.seconds / maxBar
                        let h = bar.seconds > 0 ? max(4, size.height * CGFloat(ratio)) : 3
                        let rect = CGRect(x: CGFloat(idx) * (barW + gap), y: size.height - h, width: barW, height: h)
                        let isPeak = bar.seconds > 0 && bar.seconds >= maxBar - 0.5
                        ctx.fill(
                            Path(roundedRect: rect, cornerRadius: 2.5),
                            with: .color(Color.primary.opacity(isPeak ? 1.0 : (bar.seconds > 0 ? 0.52 : 0.20)))
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Label(L10n.tr("app.title"), systemImage: "waveform")
                    .font(.caption.weight(.bold))
                Text(L10n.tr("widget.empty.title"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func heroDurationText(seconds: Double, size: CGFloat) -> some View {
        if let split = WidgetFormat.splitHoursMinutes(seconds) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(split.hours.formatted())
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .tracking(-0.8)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Text("h")
                    .font(.system(size: size * 0.48, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.muted)
                if split.minutes > 0 {
                    Text(String(format: "%02d", split.minutes))
                        .font(.system(size: size * 0.78, weight: .bold, design: .rounded))
                        .tracking(-0.4)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .padding(.leading, 1)
                    Text("m")
                        .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.muted)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        } else {
            Text(WidgetFormat.compactHM(seconds))
                .font(.system(size: size, weight: .bold, design: .rounded))
                .tracking(-0.6)
                .monospacedDigit()
                .foregroundStyle(seconds > 0 ? Color.primary : palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func deltaHint(todaySec: Double, avgSec: Double) -> String {
        guard todaySec > 0 else { return L10n.tr("widget.today.no_playback") }
        guard avgSec > 60 else { return L10n.duration(todaySec) }
        let ratio = (todaySec - avgSec) / avgSec
        let pct = Int(abs(ratio * 100).rounded())
        if pct < 3 {
            return "\(L10n.tr("bento.daily_avg")) \(WidgetFormat.compactHM(avgSec))"
        }
        return ratio >= 0
            ? L10n.fmt("widget.today.vs_avg_up_fmt", "\(pct)%")
            : L10n.fmt("widget.today.vs_avg_down_fmt", "\(pct)%")
    }
}

private struct TodayWaveCurveCanvas: View {
    let hours: [Double]
    let peakHour: Int?
    let accent: Color
    let amber: Color
    let hairline: Color

    var body: some View {
        Canvas { ctx, size in
            guard hours.count == 24, size.width > 4, size.height > 4 else { return }
            let padX: CGFloat = 3
            let padTop: CGFloat = 6
            let padBottom: CGFloat = 4
            let usableW = max(1, size.width - padX * 2)
            let usableH = max(1, size.height - padTop - padBottom)
            let rawMax = hours.max() ?? 0
            let maxVal = max(rawMax, 1)

            // Mid reference dashed line
            var midLine = Path()
            let midY = padTop + usableH * 0.5
            midLine.move(to: CGPoint(x: padX, y: midY))
            midLine.addLine(to: CGPoint(x: size.width - padX, y: midY))
            ctx.stroke(midLine, with: .color(hairline), style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))

            guard rawMax > 0 else {
                var baseLine = Path()
                let baseY = size.height - padBottom
                baseLine.move(to: CGPoint(x: padX, y: baseY))
                baseLine.addLine(to: CGPoint(x: size.width - padX, y: baseY))
                ctx.stroke(baseLine, with: .color(hairline), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                return
            }

            let pts: [CGPoint] = (0..<24).map { i in
                let x = padX + (CGFloat(i) / 23.0) * usableW
                let y = padTop + usableH - CGFloat(hours[i] / maxVal) * usableH
                return CGPoint(x: x, y: y)
            }

            var line = Path()
            line.move(to: pts[0])
            for i in 1..<pts.count {
                let prev = pts[i - 1]
                let curr = pts[i]
                let midX = (prev.x + curr.x) * 0.5
                line.addCurve(
                    to: curr,
                    control1: CGPoint(x: midX, y: prev.y),
                    control2: CGPoint(x: midX, y: curr.y)
                )
            }

            var fill = line
            fill.addLine(to: CGPoint(x: pts[23].x, y: size.height - padBottom))
            fill.addLine(to: CGPoint(x: pts[0].x, y: size.height - padBottom))
            fill.closeSubpath()

            ctx.fill(
                fill,
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.38), accent.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: padTop),
                    endPoint: CGPoint(x: 0, y: size.height - padBottom)
                )
            )

            ctx.stroke(
                line,
                with: .color(accent),
                style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
            )

            if let peakHour, pts.indices.contains(peakHour), hours[peakHour] > 0 {
                let pt = pts[peakHour]
                let halo = Path(ellipseIn: CGRect(x: pt.x - 5.5, y: pt.y - 5.5, width: 11, height: 11))
                let dot = Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6))
                ctx.fill(halo, with: .color(amber.opacity(0.28)))
                ctx.fill(dot, with: .color(amber))
            }
        }
        .accessibilityHidden(true)
    }
}
