import SwiftUI
import Charts

struct ListeningSignature: Sendable {
    let hours: [Double]
    let total: Double
    let peakHour: Int
    let peakBlock: Int
    let blockSeconds: [Double]

    init(report: ListeningReport) {
        var totals = Array(repeating: 0.0, count: 24)
        for (slot, seconds) in report.hoursByWeekday.enumerated() {
            totals[slot % 24] += seconds
        }
        hours = totals
        total = totals.reduce(0, +)
        peakHour = totals.indices.max { totals[$0] < totals[$1] } ?? 0
        let blocks = (0..<4).map { index in
            totals[(index * 6)..<(index * 6 + 6)].reduce(0, +)
        }
        blockSeconds = blocks
        peakBlock = blocks.indices.max { blocks[$0] < blocks[$1] } ?? 0
    }

    func hourRange(_ hour: Int) -> String {
        String(format: "%02d:00–%02d:00", hour, hour + 1)
    }

    var peakHourShare: Double {
        total > 0 ? hours[peakHour] / total : 0
    }
}

// MARK: - Today Listening Summary Model (Always Reflects Local Calendar Today)

struct TodayOverviewSummary: Sendable {
    let date: Date
    let day: ListeningDay
    let seconds: Double
    let decibels: Double?
    let loudShare: Double
    let sessions: Int
    let hourlySeconds: [Double]
    let topDeviceName: String?
    let referenceAverageSeconds: Double
    var breakdown: ListeningDayBreakdown? = nil

    var hasRecord: Bool { seconds > 0 }

    static func empty(for date: Date, referenceAverageSeconds: Double = 0) -> TodayOverviewSummary {
        TodayOverviewSummary(
            date: date,
            day: ListeningDay(date: date, seconds: 0, decibels: nil, loudShare: 0, byVolume: VolumeBand.zeroDurations),
            seconds: 0,
            decibels: nil,
            loudShare: 0,
            sessions: 0,
            hourlySeconds: Array(repeating: 0.0, count: 24),
            topDeviceName: nil,
            referenceAverageSeconds: referenceAverageSeconds,
            breakdown: nil
        )
    }
}

// MARK: - SPACE 2: Living Hardware-First Acoustic Studio Overview

struct OverviewStage: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let duration: (Double) -> String
    let onRefresh: () async -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var totalDevicesSeconds: Double {
        devices.reduce(0) { $0 + $1.seconds }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
                if ctx.isWideUnfolded {
                    // Row 1: Primary Hero ↔ 24-Hour Listening Curve (identical natural ~295pt heights,
                    // matching Today tab grammar with zero forced stretching or empty card voids).
                    AllHeadphonesLiquidHeroCard(
                        report: report,
                        signature: signature,
                        devices: devices,
                        totalDevicesSeconds: totalDevicesSeconds,
                        fillsHeight: true,
                        duration: duration
                    )
                    .dashboardColumn(.rowLeading)

                    OperableHourlyChart(
                        hours: signature.hours,
                        duration: duration,
                        title: L10n.tr("chart.hourly_wave_title"),
                        fillsHeight: true
                    )
                    .dashboardColumn(.rowTrailing)

                    // Row 2: 3-column horizontal KPI strip — balanced landscape aspect ratios,
                    // wide 14-day sparkline, and rhythmic visual density across all three tiles.
                    tactileMetricBento(isHorizontalStrip: true, isCompactHeight: ctx.isCompactHeight)
                        .dashboardColumn(.fullWidth)

                    // Row 3: Full-width editorial 3×2 Acoustic Persona
                    AcousticPersonaCard(
                        persona: persona,
                        duration: duration
                    )
                    .dashboardColumn(.fullWidth)
                } else {
                    AllHeadphonesLiquidHeroCard(
                        report: report,
                        signature: signature,
                        devices: devices,
                        totalDevicesSeconds: totalDevicesSeconds,
                        fillsHeight: false,
                        duration: duration
                    )
                    .dashboardColumn(.leading)

                    tactileMetricBento(isHorizontalStrip: false, isCompactHeight: ctx.isCompactHeight)
                        .dashboardColumn(.trailing)

                    OperableHourlyChart(
                        hours: signature.hours,
                        duration: duration,
                        title: L10n.tr("chart.hourly_wave_title")
                    )
                    .dashboardColumn(.trailing)

                    AcousticPersonaCard(
                        persona: persona,
                        duration: duration
                    )
                    .dashboardColumn(.leading)
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 34)
        }
        .adaptiveSoftScrollEdgeEffect(for: .bottom)
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
    }

    // MARK: - Adaptive KPI Bento (Asymmetric 2-Col on Compact / Balanced 3-Col Strip on Wide)

    private func tactileMetricBento(isHorizontalStrip: Bool, isCompactHeight: Bool) -> some View {
        let days = report.insights.activeDays
        let hasCurrentStreak = report.insights.currentStreak >= 2
        let streakVal = hasCurrentStreak ? report.insights.currentStreak : report.insights.longestStreak
        let recent14 = Array(report.days.suffix(14))

        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    dailyAverageTile(days: days, recentDays: recent14, fillsHeight: false, isHorizontalStrip: false)
                    streakTile(hasCurrent: hasCurrentStreak, streakVal: streakVal, fillsHeight: false, isHorizontalStrip: false)
                    sessionTile(fillsHeight: false, isHorizontalStrip: false)
                }
            } else if isHorizontalStrip {
                HStack(alignment: .top, spacing: isCompactHeight ? 12 : 14) {
                    dailyAverageTile(days: days, recentDays: recent14, fillsHeight: true, isHorizontalStrip: true)
                    streakTile(hasCurrent: hasCurrentStreak, streakVal: streakVal, fillsHeight: true, isHorizontalStrip: true)
                    sessionTile(fillsHeight: true, isHorizontalStrip: true)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 12) {
                    dailyAverageTile(days: days, recentDays: recent14, fillsHeight: true, isHorizontalStrip: false)
                    VStack(spacing: 12) {
                        streakTile(hasCurrent: hasCurrentStreak, streakVal: streakVal, fillsHeight: false, isHorizontalStrip: false)
                        sessionTile(fillsHeight: false, isHorizontalStrip: false)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func dailyAverageTile(days: Int, recentDays: [ListeningDay], fillsHeight: Bool, isHorizontalStrip: Bool) -> some View {
        SculptedBentoCard(padding: 16, cornerRadius: isHorizontalStrip ? 24 : 26, spacing: 10, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.accent)
                Text(L10n.tr("bento.daily_avg"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.muted)
            }

            MetricDurationText(
                seconds: days > 1 ? report.insights.activeDayAverage : report.seconds,
                style: .bento
            )

            if !recentDays.isEmpty {
                let ceiling = max(recentDays.map(\.seconds).max() ?? 1, 1)
                let values = recentDays.map { $0.seconds / ceiling }
                Canvas { ctx, size in
                    guard values.count >= 2 else { return }
                    let padX: CGFloat = 2
                    let padY: CGFloat = 5
                    let usableW = max(1, size.width - padX * 2)
                    let usableH = max(1, size.height - padY * 2)
                    let stepX = usableW / CGFloat(values.count - 1)
                    let pts = values.enumerated().map { idx, v in
                        CGPoint(x: padX + CGFloat(idx) * stepX, y: size.height - padY - CGFloat(v) * usableH)
                    }
                    var line = Path()
                    line.move(to: pts[0])
                    for i in 1..<pts.count {
                        let prev = pts[i - 1]
                        let curr = pts[i]
                        let midX = (prev.x + curr.x) / 2
                        line.addCurve(
                            to: curr,
                            control1: CGPoint(x: midX, y: prev.y),
                            control2: CGPoint(x: midX, y: curr.y)
                        )
                    }
                    var fill = line
                    fill.addLine(to: CGPoint(x: pts.last!.x, y: size.height))
                    fill.addLine(to: CGPoint(x: pts[0].x, y: size.height))
                    fill.closeSubpath()
                    ctx.fill(
                        fill,
                        with: .linearGradient(
                            Gradient(colors: [Palette.accent.opacity(0.30), .clear]),
                            startPoint: CGPoint(x: 0, y: 0),
                            endPoint: CGPoint(x: 0, y: size.height)
                        )
                    )
                    ctx.stroke(
                        line,
                        with: .color(Palette.accent),
                        style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round)
                    )
                }
                .frame(minHeight: isHorizontalStrip ? 40 : 52, maxHeight: .infinity)
                .accessibilityHidden(true)
            } else if fillsHeight {
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let delta = report.periodDelta, let ratio = delta.durationChangeRatio {
                    let pct = Int((ratio * 100).rounded())
                    let sign = pct > 0 ? "+" : ""
                    Text("\(L10n.fmt("delta.vs_prev_days_fmt", delta.windowDays)) \(sign)\(pct)%")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(pct >= 0 ? Palette.accent : Palette.teal)
                        .lineLimit(1)
                }

                Text(L10n.fmt("bento.active_rate_days_fmt",
                              L10n.sharePercent(report.insights.activeDayRatio, maxFractionDigits: 0),
                              days))
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(1)
            }
        }
    }

    private func streakTile(hasCurrent: Bool, streakVal: Int, fillsHeight: Bool, isHorizontalStrip: Bool) -> some View {
        let recent7 = Array(report.days.suffix(7))
        let longest = max(1, report.insights.longestStreak)
        let streakRatio = min(1.0, Double(streakVal) / Double(longest))
        return SculptedBentoCard(padding: isHorizontalStrip ? 16 : 15, cornerRadius: 24, spacing: isHorizontalStrip ? 10 : 7, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Palette.amber)
                Text(hasCurrent ? L10n.tr("bento.current_streak") : L10n.tr("bento.longest_streak"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.muted)
            }

            let streakFormatted = streakVal.formatted()
            let streakUnit = L10n.days(streakVal)
                .replacingOccurrences(of: streakFormatted, with: "")
                .trimmingCharacters(in: .whitespaces)
            let dots = HStack(spacing: isHorizontalStrip ? 5 : 3.5) {
                ForEach(recent7.indices, id: \.self) { idx in
                    Circle()
                        .fill(recent7[idx].seconds > 0 ? Palette.amber : Palette.innerWell)
                        .frame(width: isHorizontalStrip ? 7 : 6, height: isHorizontalStrip ? 7 : 6)
                }
            }

            if isHorizontalStrip {
                MetricNumberUnitText(number: streakFormatted, unit: streakUnit, style: .bento)

                Spacer(minLength: 2)

                VStack(alignment: .leading, spacing: 7) {
                    dots
                    AcousticProgressBar(fraction: streakRatio, color: Palette.accent, height: 4.5)
                }

                Spacer(minLength: 2)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        MetricNumberUnitText(number: streakFormatted, unit: streakUnit, style: .bento)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 4)
                        dots
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        MetricNumberUnitText(number: streakFormatted, unit: streakUnit, style: .bento)
                        dots
                    }
                }
            }

            Text(hasCurrent
                 ? L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak))
                 : L10n.tr("bento.keep_rhythm"))
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(Palette.subtleInk)
                .lineLimit(1)
        }
    }

    private func sessionTile(fillsHeight: Bool, isHorizontalStrip: Bool) -> some View {
        let sessionRatio = report.longest > 0 ? min(1.0, max(0.06, report.averageSessionSeconds / report.longest)) : 0
        return SculptedBentoCard(padding: isHorizontalStrip ? 16 : 15, cornerRadius: 24, spacing: isHorizontalStrip ? 10 : 7, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "waveform.path")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Palette.teal)
                Text(L10n.tr("bento.avg_session"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.muted)
            }

            MetricDurationText(seconds: report.averageSessionSeconds, style: .bento)

            if isHorizontalStrip {
                Spacer(minLength: 2)

                AcousticProgressBar(fraction: sessionRatio, color: Palette.teal, height: 4.5)

                Spacer(minLength: 2)

                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.sessions(report.sessions))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.teal)
                        .lineLimit(1)
                    Text("\(L10n.tr("rhythm.longest_session")) \(duration(report.longest))")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.subtleInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            } else {
                Text(L10n.fmt("bento.sessions_longest_fmt", L10n.sessions(report.sessions), duration(report.longest)))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }
}


// MARK: - NetEase-Inspired Editorial Acoustic Persona Card (Data-Woven Archetype + 4 Bipolar Axes)

struct AcousticPersonaCard: View {
    let persona: AcousticPersona
    let duration: (Double) -> String

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    /// Strict 4-role color spec: card glow, badge, and bipolar axes always follow the active theme;
    /// warm amber is reserved strictly for tiny kicker icons on dawn/dusk archetypes (<1% area).
    private var kickerIconColor: Color {
        switch persona.archetype {
        case .dawnListener, .duskPoet, .eveningResonator: Palette.amber
        case .velvetGuardian: Palette.teal
        case .stageIgniter: Palette.volume
        default: Palette.accent
        }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        let cols: [GridItem] = {
            if typeSize.isAccessibilitySize {
                return [GridItem(.flexible())]
            }
            if horizontalSizeClass == .regular {
                return Array(repeating: GridItem(.flexible(), spacing: 18), count: 3)
            }
            return [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
        }()

        ZStack(alignment: .topTrailing) {
            RadialGradient(
                colors: [
                    Palette.accent.opacity(scheme == .dark ? 0.20 : 0.10),
                    Palette.accentBright.opacity(scheme == .dark ? 0.06 : 0.03),
                    .clear
                ],
                center: UnitPoint(x: 0.90, y: 0.08),
                startRadius: 8,
                endRadius: 240
            )
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 14) {
                // Header: Kicker + Poetic Archetype Title + 3-Trait Code Capsule
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: persona.symbol)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(kickerIconColor)
                            Text(L10n.tr("persona.card.kicker"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Palette.accent)
                        }

                        Text(persona.title)
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .accessibilityIdentifier("overview-persona-title")
                    }

                    Spacer(minLength: 6)

                    Text(persona.code)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Palette.accent.opacity(scheme == .dark ? 0.18 : 0.10), in: Capsule())
                        .lineLimit(1)
                }

                // Poetic NetEase-style motto + concrete data-woven portrait sentence
                VStack(alignment: .leading, spacing: 6) {
                    Text(ReportLocalizationCache.usesCJKPunctuation ? "「\(persona.motto)」" : "“\(persona.motto)”")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(persona.narrative(duration: duration))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Dynamic #hashtags (wraps cleanly on compact widths for 3–4 tags)
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(persona.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.primary.opacity(0.84))
                                .padding(.horizontal, 9.5)
                                .padding(.vertical, 4.5)
                                .background(Palette.innerWell, in: Capsule())
                        }
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(persona.tags, id: \.self) { tag in
                                Text(tag)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.primary.opacity(0.84))
                                    .padding(.horizontal, 9.5)
                                    .padding(.vertical, 4.5)
                                    .background(Palette.innerWell, in: Capsule())
                                    .lineLimit(1)
                            }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                }

                EditorialRule()

                // 6 Bipolar Acoustic Trait Dimensions (2×3 Grid)
                LazyVGrid(columns: cols, spacing: 11) {
                    ForEach(persona.axes) { axis in
                        bipolarAxisRow(axis)
                    }
                }
            }
            .padding(20)
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.30 : 0.055),
                    radius: 16,
                    x: 0,
                    y: 6
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color.white.opacity(0.15), Color.white.opacity(0.04)]
                        : [Color.white.opacity(0.95), Color.black.opacity(0.055)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        }
        .accessibilityIdentifier("overview-persona-card")
    }

    private func bipolarAxisRow(_ axis: AcousticPersona.TraitAxis) -> some View {
        let clamped = min(max(axis.value, 0.06), 0.94)
        let rightDominant = clamped >= 0.5
        return VStack(spacing: 5) {
            HStack {
                Text(axis.leftLabel)
                    .font(.caption2.weight(rightDominant ? .medium : .bold))
                    .foregroundStyle(rightDominant ? Palette.muted : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Spacer(minLength: 4)
                Text(axis.rightLabel)
                    .font(.caption2.weight(rightDominant ? .bold : .medium))
                    .foregroundStyle(rightDominant ? .primary : Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Canvas { ctx, size in
                let w = size.width
                let midY = size.height / 2
                let knobX = w * clamped
                let trackRect = CGRect(x: 0, y: midY - 2.5, width: w, height: 5)
                ctx.fill(Path(roundedRect: trackRect, cornerRadius: 2.5), with: .color(Palette.innerWell))

                let startX = min(w * 0.5, knobX)
                let segW = max(6, abs(knobX - w * 0.5))
                let segRect = CGRect(x: startX, y: midY - 2.5, width: segW, height: 5)
                ctx.fill(
                    Path(roundedRect: segRect, cornerRadius: 2.5),
                    with: .linearGradient(
                        Gradient(colors: [Palette.accent.opacity(0.65), Palette.accent]),
                        startPoint: CGPoint(x: startX, y: midY),
                        endPoint: CGPoint(x: startX + segW, y: midY)
                    )
                )

                let radius: CGFloat = 5.5
                let strokeWidth: CGFloat = 2.2
                let outerRadius = radius + strokeWidth / 2
                let cx = min(max(outerRadius, knobX), max(outerRadius, w - outerRadius))
                let knobRect = CGRect(x: cx - radius, y: midY - radius, width: radius * 2, height: radius * 2)
                let knobPath = Path(ellipseIn: knobRect)
                ctx.fill(knobPath, with: .color(Palette.surface))
                ctx.stroke(knobPath, with: .color(Palette.accent), lineWidth: strokeWidth)
            }
            .frame(height: 16)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Centered Apple-Style Dynamic Carousel Page Indicator (Scales Outer Dots Gracefully for Many Devices)

struct AcousticPageIndicator: View {
    let ids: [String]
    let activeID: String
    var identifierPrefix: String = "hero-stage-dot"
    let labelForID: (String) -> String
    let onSelect: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pillWidth: CGFloat = 0
    @State private var isScrubbing = false
    @State private var lastScrubIndex: Int?

    private let maxVisible = 7

    private var activeIndex: Int {
        ids.firstIndex(of: activeID) ?? 0
    }

    private var visibleRange: Range<Int> {
        guard ids.count > maxVisible else { return 0..<ids.count }
        let half = maxVisible / 2
        let clampedStart = min(max(0, activeIndex - half), ids.count - maxVisible)
        return clampedStart..<(clampedStart + maxVisible)
    }

    private func dotScale(for index: Int, in range: Range<Int>) -> CGFloat {
        guard ids.count > maxVisible else { return index == activeIndex ? 1.0 : 0.86 }
        let hasMoreLeft = range.lowerBound > 0
        let hasMoreRight = range.upperBound < ids.count
        if hasMoreLeft && index == range.lowerBound { return 0.52 }
        if hasMoreLeft && index == range.lowerBound + 1 { return 0.76 }
        if hasMoreRight && index == range.upperBound - 1 { return 0.52 }
        if hasMoreRight && index == range.upperBound - 2 { return 0.76 }
        return index == activeIndex ? 1.0 : 0.86
    }

    private func indexForLocation(_ x: CGFloat) -> Int {
        guard ids.count > 1, pillWidth > 0 else { return 0 }
        let inset: CGFloat = 10
        let usable = max(1, pillWidth - inset * 2)
        let frac = min(max((x - inset) / usable, 0), 1)
        return min(ids.count - 1, max(0, Int((frac * CGFloat(ids.count - 1)).rounded())))
    }

    var body: some View {
        let range = visibleRange
        HStack {
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                ForEach(Array(range), id: \.self) { idx in
                    let id = ids[idx]
                    let active = idx == activeIndex
                    let scale = dotScale(for: idx, in: range)
                    Button {
                        onSelect(id)
                    } label: {
                        Circle()
                            .fill(active ? Palette.accent : (scheme == .dark ? Color.white.opacity(0.28) : Color.black.opacity(0.20)))
                            .frame(width: 7.5, height: 7.5)
                            .scaleEffect(scale)
                            .frame(width: 14, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(labelForID(id))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityIdentifier("\(identifierPrefix)-\(id)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 3)
            .background(
                (scheme == .dark
                 ? Color.white.opacity(isScrubbing ? 0.14 : 0.08)
                 : Color.black.opacity(isScrubbing ? 0.08 : 0.045)),
                in: Capsule()
            )
            .scaleEffect(isScrubbing ? 1.07 : 1.0)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                pillWidth = newWidth
            }
            .contentShape(Capsule())
            .highPriorityGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .local)
                    .onChanged { value in
                        if !isScrubbing {
                            isScrubbing = true
                            lastScrubIndex = activeIndex
                        }
                        let target = indexForLocation(value.location.x)
                        if target != lastScrubIndex, ids.indices.contains(target) {
                            lastScrubIndex = target
                            TactileEngine.shared.dialTick(intensityNormalized: 0.55)
                            onSelect(ids[target])
                        }
                    }
                    .onEnded { _ in
                        isScrubbing = false
                        lastScrubIndex = nil
                    }
            )
            .animation(reduceMotion ? nil : Motion.snappy, value: activeIndex)
            .animation(reduceMotion ? nil : Motion.tactile, value: isScrubbing)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}
