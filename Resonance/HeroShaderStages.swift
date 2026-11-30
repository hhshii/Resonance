import SwiftUI
import UIKit

// MARK: - Apple HIG Health-Style Metric Typography (Unified 3-Tier Scale)

enum MetricTypographyStyle {
    /// Tier 1: Primary Hero Figure (Today Listening, Total Listening, Today Full-Screen Stage)
    case hero
    /// Tier 2: Secondary Bento KPI (Daily Average, Streak, Average Session)
    case bento
    /// Tier 3: Compact Architectural Grid Cell (2×2 Hero Sub-metrics)
    case compact

    var baseDigitSize: CGFloat {
        switch self {
        case .hero: 36
        case .bento: 24
        case .compact: 20
        }
    }

    var baseUnitSize: CGFloat {
        switch self {
        case .hero: 16
        case .bento: 13
        case .compact: 12
        }
    }

    var tracking: CGFloat {
        switch self {
        case .hero: -0.8
        case .bento: -0.45
        case .compact: -0.3
        }
    }

    var unitSpacing: CGFloat {
        switch self {
        case .hero: 3
        case .bento: 2.5
        case .compact: 2
        }
    }

    var pairSpacing: CGFloat {
        switch self {
        case .hero: 6
        case .bento: 4.5
        case .compact: 4
        }
    }
}

struct MetricDurationText: View {
    let seconds: Double
    let style: MetricTypographyStyle
    var showMinutes: Bool = true

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title2) private var bentoScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title3) private var compactScale: CGFloat = 1.0

    private var scaleFactor: CGFloat {
        let raw: CGFloat
        switch style {
        case .hero: raw = heroScale
        case .bento: raw = bentoScale
        case .compact: raw = compactScale
        }
        return min(max(raw, 0.88), 1.32)
    }

    private var digitSize: CGFloat { style.baseDigitSize * scaleFactor }
    private var unitSize: CGFloat { style.baseUnitSize * scaleFactor }

    var body: some View {
        let _ = locale
        if typeSize.isAccessibilitySize || seconds < 60 {
            if !typeSize.isAccessibilitySize && seconds >= 1 && seconds < 60 {
                let secInt = Int(seconds)
                let unitStr = L10n.fmt("duration.seconds_fmt", secInt)
                    .replacingOccurrences(of: "\(secInt)", with: "")
                    .trimmingCharacters(in: .whitespaces)
                MetricNumberUnitText(number: secInt.formatted(), unit: unitStr, style: style)
            } else if !typeSize.isAccessibilitySize && seconds <= 0 {
                MetricNumberUnitText(number: "0", unit: L10n.tr("unit.minutes_label"), style: style)
            } else {
                Text(L10n.duration(seconds))
                    .font(.system(size: digitSize * 0.84, weight: .bold, design: .rounded))
                    .tracking(style.tracking)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.74)
                    .contentTransition(.numericText(value: seconds))
                    .animation(reduceMotion ? nil : Motion.snappy, value: seconds)
            }
        } else {
            let totalMinutes = L10n.ceilingMinutes(for: seconds)
            if totalMinutes >= 60 {
                let h = totalMinutes / 60
                let m = totalMinutes % 60
                HStack(alignment: .firstTextBaseline, spacing: style.unitSpacing) {
                    Text(h.formatted())
                        .font(.system(size: digitSize, weight: .bold, design: .rounded))
                        .tracking(style.tracking)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText(value: Double(h)))
                    Text(L10n.tr("unit.hour"))
                        .font(.system(size: unitSize, weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.muted)
                    if showMinutes && m > 0 {
                        Text("\(m)")
                            .font(.system(size: digitSize, weight: .bold, design: .rounded))
                            .tracking(style.tracking)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText(value: Double(m)))
                            .padding(.leading, max(1, style.pairSpacing - style.unitSpacing))
                        Text(L10n.tr("unit.minute_short"))
                            .font(.system(size: unitSize, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.muted)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.70)
                .animation(reduceMotion ? nil : Motion.snappy, value: totalMinutes)
            } else {
                MetricNumberUnitText(
                    number: totalMinutes.formatted(),
                    unit: L10n.tr("unit.minutes_label"),
                    style: style
                )
            }
        }
    }
}

struct MetricNumberUnitText: View {
    let number: String
    let unit: String
    let style: MetricTypographyStyle

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title2) private var bentoScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title3) private var compactScale: CGFloat = 1.0

    private var scaleFactor: CGFloat {
        let raw: CGFloat
        switch style {
        case .hero: raw = heroScale
        case .bento: raw = bentoScale
        case .compact: raw = compactScale
        }
        return min(max(raw, 0.88), 1.32)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: style.unitSpacing) {
            Text(number)
                .font(.system(size: style.baseDigitSize * scaleFactor, weight: .bold, design: .rounded))
                .tracking(style.tracking)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .contentTransition(.numericText())
            if !unit.isEmpty {
                Text(unit)
                    .font(.system(size: style.baseUnitSize * scaleFactor, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
            }
        }
        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
        .minimumScaleFactor(0.72)
        .animation(reduceMotion ? nil : Motion.snappy, value: number)
    }
}

// MARK: - Overview Flat-Metrics Hero Summary Model

private struct OverviewHeroMetrics {
    let activeDays: Int
    let totalDays: Int
    let activeRatio: Double
    let hasVolume: Bool
    let under80Ratio: Double
    let averageDecibels: String?
    let peakDay: ListeningDay?
    let topDeviceName: String?
    let topDeviceShare: Double

    init(report: ListeningReport, devices: [DeviceListeningTotal], totalDevicesSeconds: Double) {
        self.activeDays = report.insights.activeDays
        self.totalDays = report.insights.totalDays
        self.activeRatio = min(max(report.insights.activeDayRatio, 0), 1)
        self.hasVolume = report.decibels != nil
        self.under80Ratio = report.decibels != nil ? min(max(1.0 - report.loudShare, 0), 1) : 0
        if let db = report.decibels {
            self.averageDecibels = "\(Int(db.rounded())) dB"
        } else {
            self.averageDecibels = nil
        }
        if let peak = report.insights.peak, peak.seconds > 0 {
            self.peakDay = peak
        } else {
            self.peakDay = nil
        }
        if let top = devices.first, totalDevicesSeconds > 0 {
            self.topDeviceName = top.headphone.localizedName
            self.topDeviceShare = min(max(top.seconds / totalDevicesSeconds, 0), 1)
        } else {
            self.topDeviceName = nil
            self.topDeviceShare = 0
        }
    }
}

// MARK: - Unified Flat-Metrics Overview Hero Card

struct AllHeadphonesLiquidHeroCard: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let devices: [DeviceListeningTotal]
    let totalDevicesSeconds: Double
    var fillsHeight: Bool = false
    let duration: (Double) -> String

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }

    private var metrics: OverviewHeroMetrics {
        OverviewHeroMetrics(report: report, devices: devices, totalDevicesSeconds: totalDevicesSeconds)
    }

    private var totalEquivalentHint: String? {
        let totalHours = Int(report.seconds / 3600)
        if totalHours >= 24 {
            let fullDays = totalHours / 24
            let remHours = totalHours % 24
            return remHours > 0
                ? L10n.fmt("hero.equiv_days_hours", fullDays, remHours)
                : L10n.fmt("hero.equiv_full_days", fullDays)
        }
        if report.sessions > 0 {
            return L10n.fmt("hero.total_sessions_fmt", report.sessions.formatted())
        }
        return nil
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let m = metrics

        VStack(alignment: .leading, spacing: 16) {
            // Primary Hero Statement: Direct Label + Bold Duration + Subtle Data-Driven 24h Acoustic Waveform
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Palette.accent)
                            .accessibilityHidden(true)
                        Text(L10n.tr("hero.total_listening"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }

                    MetricDurationText(seconds: report.seconds, style: .hero)

                    if let hint = totalEquivalentHint {
                        Text(hint)
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(heroAccessibilitySummary(m))
                .accessibilityIdentifier("overview-total-duration")

                if !typeSize.isAccessibilitySize && signature.total > 0 {
                    HeroMicroWaveform(hours: signature.hours, peakHour: signature.peakHour)
                        .frame(width: 78, height: 38)
                        .padding(.bottom, 3)
                        .accessibilityHidden(true)
                }
            }

            EditorialRule()

            // Flat Architectural 2×2 Metric Grid (Zero Rings, Zero Nested Cards)
            flatMetricsGrid(m)

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    @ViewBuilder
    private func flatMetricsGrid(_ m: OverviewHeroMetrics) -> some View {
        let daysValue = m.activeDays.formatted()
        let daysValueSuffix = L10n.fmt("hero.of_total_days_fmt", m.totalDays.formatted())
        let daysDetail = "\(L10n.tr("poster.dna.attendance")) \(L10n.sharePercent(m.activeRatio, maxFractionDigits: 0))"

        let volumeNumber = report.decibels.map { "\(Int($0.rounded()))" }
        let volumeDetail: String? = m.hasVolume
            ? "\(L10n.tr("hero.under_80db")) \(L10n.sharePercent(m.under80Ratio, maxFractionDigits: 0))"
            : nil

        let peakDetail = m.peakDay.map { L10n.dateYMAbbrD($0.date) }

        let topValue = m.topDeviceName ?? "—"
        let topDetail: String? = {
            guard m.topDeviceName != nil else { return nil }
            let shareStr = L10n.fmt("hero.share_fmt", L10n.sharePercent(m.topDeviceShare, maxFractionDigits: 0))
            if devices.count > 1 {
                return "\(shareStr) · \(L10n.fmt("hero.swipe_hint_fmt", devices.count))"
            }
            return shareStr
        }()

        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                flatMetricCell(
                    icon: "calendar",
                    tint: Palette.accent,
                    label: L10n.tr("hero.listening_days"),
                    detail: daysDetail
                ) {
                    MetricNumberUnitText(number: daysValue, unit: daysValueSuffix, style: .compact)
                }
                EditorialRule()
                flatMetricCell(
                    icon: "speaker.wave.2.fill",
                    tint: (report.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal,
                    label: L10n.tr("hero.avg_volume"),
                    detail: volumeDetail
                ) {
                    if let volumeNumber {
                        MetricNumberUnitText(number: volumeNumber, unit: "dB", style: .compact)
                    } else {
                        compactTextValue("—")
                    }
                }
                EditorialRule()
                flatMetricCell(
                    icon: "flame.fill",
                    tint: Palette.amber,
                    label: L10n.tr("rhythm.peak_day"),
                    detail: peakDetail
                ) {
                    if let peak = m.peakDay {
                        MetricDurationText(seconds: peak.seconds, style: .compact)
                    } else {
                        compactTextValue("—")
                    }
                }
                EditorialRule()
                flatMetricCell(
                    icon: "headphones",
                    tint: Palette.accentBright,
                    label: L10n.tr("hero.top_headphone"),
                    detail: topDetail
                ) {
                    compactTextValue(topValue)
                }
            }
        } else {
            VStack(spacing: 13) {
                HStack(alignment: .top, spacing: 0) {
                    flatMetricCell(
                        icon: "calendar",
                        tint: Palette.accent,
                        label: L10n.tr("hero.listening_days"),
                        detail: daysDetail
                    ) {
                        MetricNumberUnitText(number: daysValue, unit: daysValueSuffix, style: .compact)
                    }
                    .padding(.trailing, 12)

                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(width: 0.6)
                        .padding(.vertical, 2)

                    flatMetricCell(
                        icon: "speaker.wave.2.fill",
                        tint: (report.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal,
                        label: L10n.tr("hero.avg_volume"),
                        detail: volumeDetail
                    ) {
                        if let volumeNumber {
                            MetricNumberUnitText(number: volumeNumber, unit: "dB", style: .compact)
                        } else {
                            compactTextValue("—")
                        }
                    }
                    .padding(.leading, 14)
                }

                EditorialRule()

                HStack(alignment: .top, spacing: 0) {
                    flatMetricCell(
                        icon: "flame.fill",
                        tint: Palette.amber,
                        label: L10n.tr("rhythm.peak_day"),
                        detail: peakDetail
                    ) {
                        if let peak = m.peakDay {
                            MetricDurationText(seconds: peak.seconds, style: .compact)
                        } else {
                            compactTextValue("—")
                        }
                    }
                    .padding(.trailing, 12)

                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(width: 0.6)
                        .padding(.vertical, 2)

                    flatMetricCell(
                        icon: "headphones",
                        tint: Palette.accentBright,
                        label: L10n.tr("hero.top_headphone"),
                        detail: topDetail
                    ) {
                        compactTextValue(topValue)
                    }
                    .padding(.leading, 14)
                }
            }
        }
    }

    private func compactTextValue(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 19, weight: .bold, design: .rounded))
            .tracking(-0.3)
            .monospacedDigit()
            .foregroundStyle(.primary)
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.74)
    }

    private func flatMetricCell<ValueContent: View>(
        icon: String,
        tint: Color,
        label: String,
        detail: String?,
        @ViewBuilder valueContent: () -> ValueContent
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }

            valueContent()

            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.84)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func heroAccessibilitySummary(_ m: OverviewHeroMetrics) -> String {
        var parts = [L10n.fmt("hero.a11y_total_fmt", duration(report.seconds))]
        if let hint = totalEquivalentHint {
            parts.append(hint)
        }
        parts.append("\(L10n.tr("hero.listening_days")) \(L10n.days(m.activeDays))")
        if let db = m.averageDecibels {
            parts.append("\(L10n.tr("hero.avg_volume")) \(db)")
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Subtle Data-Driven 24h Acoustic Micro Waveform

private struct HeroMicroWaveform: View {
    let hours: [Double]
    let peakHour: Int

    var body: some View {
        Canvas { ctx, size in
            guard hours.count == 24 else { return }
            let ceiling = max(hours.max() ?? 1, 1)
            let count = 24
            let gap: CGFloat = 1.6
            let barW = max(1.5, (size.width - gap * CGFloat(count - 1)) / CGFloat(count))

            for idx in 0..<count {
                let ratio = min(max(hours[idx] / ceiling, 0), 1)
                let barH = max(3.5, size.height * (0.14 + 0.86 * CGFloat(ratio)))
                let x = CGFloat(idx) * (barW + gap)
                let y = size.height - barH
                let rect = CGRect(x: x, y: y, width: barW, height: barH)
                let path = Path(roundedRect: rect, cornerRadius: barW / 2)
                let isPeak = idx == peakHour && hours[idx] > 0
                let opacity = isPeak ? 0.96 : (hours[idx] > 0 ? (0.24 + 0.54 * ratio) : 0.12)
                ctx.fill(path, with: .color(Palette.accent.opacity(opacity)))
            }
        }
    }
}

// MARK: - Hero Card Surface Chrome

private struct HeroCardChrome: ViewModifier {
    let isDark: Bool
    var isWarmAccent: Bool = false
    @Environment(\.appThemeColor) private var themeColor

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight: [Color] = isWarmAccent
            ? (isDark
                ? [Color(red: 0.96, green: 0.52, blue: 0.18).opacity(0.36), Color(red: 0.52, green: 0.24, blue: 0.08).opacity(0.14), .clear]
                : [Color(red: 1.00, green: 0.74, blue: 0.44).opacity(0.38), Color(red: 1.00, green: 0.90, blue: 0.76).opacity(0.16), .clear])
            : themeColor.stageSpotlight(scheme: isDark ? .dark : .light).map { $0.opacity(0.36) }

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight,
                center: UnitPoint(x: 0.82, y: 0.14),
                startRadius: 10,
                endRadius: 240
            )
            .clipShape(shape)

            content
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(isDark ? 0.28 : 0.055),
                    radius: 20,
                    x: 0,
                    y: 8
                )
                .shadow(
                    color: Color.black.opacity(isDark ? 0.16 : 0.028),
                    radius: 4,
                    x: 0,
                    y: 1
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: isDark
                        ? [Color.white.opacity(0.18), Color.white.opacity(0.05)]
                        : [Color.white.opacity(0.96), Color.black.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
        }
    }
}

// MARK: - Full-Screen Today Listening Stage ("今日" Dedicated Tab)

struct TodayFullScreenStage: View {
    let summary: TodayOverviewSummary
    let allHeadphones: [Headphones]
    let calendar: Calendar
    let duration: (Double) -> String
    var isDetailsLoading: Bool = false
    var isSyncingLive: Bool = false

    @State private var selectedDeviceID: String?
    @State private var shimmerPhase: CGFloat = -0.8

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }

    private var hourlyPlotHeight: CGFloat {
        if verticalSizeClass == .compact { return 124 }
        if horizontalSizeClass == .regular && verticalSizeClass == .regular { return 188 }
        return 148
    }

    private var todayHours: [Double] {
        summary.hourlySeconds.count == 24 ? summary.hourlySeconds : Array(repeating: 0.0, count: 24)
    }

    private var hasHourlyData: Bool {
        todayHours.contains(where: { $0 > 0 })
    }

    private var skeletonBaseColor: Color {
        isDark ? Color.white.opacity(0.14) : Color(uiColor: .label).opacity(0.11)
    }

    private var skeletonSoftColor: Color {
        isDark ? Color.white.opacity(0.09) : Color(uiColor: .label).opacity(0.075)
    }

    private var skeletonHighlightColor: Color {
        isDark ? Color.white.opacity(0.20) : Color.white.opacity(0.78)
    }

    private func skeletonRect(width: CGFloat? = nil, height: CGFloat, cornerRadius: CGFloat = 6, soft: Bool = false) -> some View {
        SkeletonShimmerBox(
            base: soft ? skeletonSoftColor : skeletonBaseColor,
            highlight: skeletonHighlightColor,
            phase: shimmerPhase,
            animated: isDetailsLoading && !reduceMotion,
            cornerRadius: cornerRadius
        )
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }

    private func skeletonCapsule(width: CGFloat, height: CGFloat, soft: Bool = false) -> some View {
        skeletonRect(width: width, height: height, cornerRadius: height / 2, soft: soft)
    }

    private func skeletonCircle(size: CGFloat) -> some View {
        skeletonRect(width: size, height: size, cornerRadius: size / 2)
    }

    private var peakHourIndex: Int? {
        let hours = todayHours
        return hours.indices.max(by: { hours[$0] < hours[$1] }).flatMap { hours[$0] > 0 ? $0 : nil }
    }

    private func resolvedHeadphone(id: String, fallbackName: String) -> Headphones {
        if let match = allHeadphones.first(where: { $0.id == id }) {
            return match
        }
        return Headphones(id: id, name: fallbackName, visualKind: .unknown)
    }

    private func deviceColor(at rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.teal
        case 2: Palette.accentBright
        case 3: Palette.accentDeep
        default: Palette.subtleInk
        }
    }

    private func colorForDevice(_ deviceID: String, in devices: [ListeningDayDeviceUsage]) -> Color {
        let idx = devices.firstIndex(where: { $0.deviceID == deviceID }) ?? 0
        return deviceColor(at: idx)
    }

    private func formatTimeLabel(_ date: Date, dayInterval: DateInterval) -> String {
        if abs(date.timeIntervalSince(dayInterval.end)) < 1 {
            return "24:00"
        }
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        if let h = comps.hour, let m = comps.minute {
            return String(format: "%02d:%02d", h, m)
        }
        return L10n.timeHM(date)
    }

    private func formatSessionRange(_ start: Date, _ end: Date, dayInterval: DateInterval) -> String {
        "\(formatTimeLabel(start, dayInterval: dayInterval))–\(formatTimeLabel(end, dayInterval: dayInterval))"
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let devices = summary.breakdown?.devices ?? []
        let activeFilterID: String? = {
            guard let sel = selectedDeviceID, devices.contains(where: { $0.deviceID == sel }) else {
                return nil
            }
            return sel
        }()
        let allSessions = summary.breakdown?.sessions ?? []
        let filteredSessions = activeFilterID.map { id in
            allSessions.filter { $0.deviceID == id }
        } ?? allSessions

        let dayInterval = summary.breakdown?.dayInterval
            ?? calendar.dateInterval(of: .day, for: summary.date)
            ?? DateInterval(start: summary.date, duration: 86400)
        let deviceSum = summary.breakdown?.deviceSumSeconds ?? 0

        AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
            todayHeroCard(fillsHeight: ctx.isWideUnfolded)
                .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .leading)

            if isDetailsLoading && !hasHourlyData {
                todayHourlyLoadingCard(fillsHeight: ctx.isWideUnfolded)
                    .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)
            } else {
                OperableHourlyChart(
                    hours: todayHours,
                    duration: duration,
                    title: L10n.tr("chart.hourly_wave_title"),
                    fillsHeight: ctx.isWideUnfolded
                )
                .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)
            }

            // Variable-height list cards (devices vs session timeline) stay naturally sized in
            // independent top-aligned columns so a 1-device card never stretches into a hollow box.
            todayDevicesCard(
                devices: devices,
                dayInterval: dayInterval,
                deviceSum: deviceSum,
                fillsHeight: false
            )
            .dashboardColumn(.leading)

            todayTimelineCard(
                allSessions: allSessions,
                displayedSessions: filteredSessions,
                devices: devices,
                dayInterval: dayInterval,
                fillsHeight: false
            )
            .dashboardColumn(.trailing)
        }
        .onAppear {
            if isDetailsLoading && !reduceMotion {
                shimmerPhase = -0.8
                withAnimation(.linear(duration: 1.45).repeatForever(autoreverses: false)) {
                    shimmerPhase = 1.8
                }
            }
        }
        .onChange(of: isDetailsLoading) { _, loading in
            guard !reduceMotion else { return }
            if loading {
                shimmerPhase = -0.8
                withAnimation(.linear(duration: 1.45).repeatForever(autoreverses: false)) {
                    shimmerPhase = 1.8
                }
            } else {
                shimmerPhase = -0.8
            }
        }
        .onChange(of: summary.date) { _, _ in
            selectedDeviceID = nil
        }
        .onChange(of: devices.map(\.deviceID)) { _, ids in
            if let sel = selectedDeviceID, !ids.contains(sel) {
                selectedDeviceID = nil
            }
        }
    }

    // MARK: - Today Hero Card

    private func todayHeroCard(fillsHeight: Bool) -> some View {
        let peak = peakHourIndex
        let dayDuration = max(1.0, calendar.dateInterval(of: .day, for: summary.date)?.duration ?? 86400.0)
        let dayShare = min(1.0, summary.seconds / dayDuration)
        let peakRangeText = peak.map { String(format: "%02d:00–%02d:00", $0, $0 + 1) } ?? "—"
        let topDeviceText = summary.topDeviceName ?? "—"
        let showHeroSkeleton = isDetailsLoading && !summary.hasRecord

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 6) {
                Image(systemName: "sun.max.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(summary.hasRecord ? Palette.amber : (isDetailsLoading ? Palette.amber.opacity(0.65) : Palette.muted))
                    .accessibilityHidden(true)
                Text(L10n.tr("widget.today.title"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("·")
                    .font(.caption)
                    .foregroundStyle(Palette.subtleInk)
                Text(L10n.dateMDWeekday(summary.date))
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if isDetailsLoading {
                    Text(L10n.sessions(2))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .hidden()
                        .overlay {
                            skeletonCapsule(width: 44, height: 22)
                        }
                        .accessibilityIdentifier("today-loading-badge")
                } else {
                    HStack(spacing: 6) {
                        if isSyncingLive {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(Palette.muted)
                                .accessibilityLabel(L10n.tr("onboarding.loading"))
                        }
                        if summary.hasRecord && summary.sessions > 0 {
                            Text(L10n.sessions(summary.sessions))
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.accent)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Palette.accent.opacity(isDark ? 0.18 : 0.11), in: Capsule())
                        }
                    }
                }
            }
            .frame(minHeight: 22)

            if showHeroSkeleton {
                MetricDurationText(seconds: 5400, style: .hero)
                    .hidden()
                    .overlay(alignment: .leading) {
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            skeletonRect(width: 44, height: 34, cornerRadius: 9)
                            skeletonRect(width: 26, height: 15, cornerRadius: 5, soft: true)
                            skeletonRect(width: 58, height: 34, cornerRadius: 9)
                            skeletonRect(width: 22, height: 15, cornerRadius: 5, soft: true)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.tr("onboarding.loading"))
                    .accessibilityIdentifier("today-loading-duration")
            } else if summary.hasRecord {
                MetricDurationText(seconds: summary.seconds, style: .hero)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(duration(summary.seconds))
                    .accessibilityIdentifier("today-total-duration")
            } else {
                Text(L10n.tr("today.card.empty_title"))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .tracking(-0.5)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityIdentifier("today-total-duration")
            }

            EditorialRule()

            VStack(spacing: 13) {
                HStack(alignment: .top, spacing: 0) {
                    todayMetricCell(
                        icon: "clock.fill",
                        tint: Palette.accent,
                        label: L10n.tr("calendar.share_of_24h"),
                        value: summary.hasRecord ? L10n.sharePercent(dayShare) : "0%",
                        isSkeleton: showHeroSkeleton,
                        skeletonWidth: 66
                    )
                    .padding(.trailing, 12)

                    Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)

                    todayMetricCell(
                        icon: "speaker.wave.2.fill",
                        tint: (summary.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal,
                        label: L10n.tr("hero.avg_volume"),
                        value: summary.decibels.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB" } ?? "—",
                        isSkeleton: showHeroSkeleton,
                        skeletonWidth: 82
                    )
                    .padding(.leading, 14)
                }

                EditorialRule()

                HStack(alignment: .top, spacing: 0) {
                    todayMetricCell(
                        icon: "flame.fill",
                        tint: Palette.accent,
                        label: L10n.tr("today.peak_hour"),
                        value: peakRangeText,
                        isSkeleton: isDetailsLoading && peak == nil,
                        skeletonWidth: 102
                    )
                    .padding(.trailing, 12)

                    Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)

                    todayMetricCell(
                        icon: "headphones",
                        tint: Palette.accent,
                        label: L10n.tr("hero.top_headphone"),
                        value: topDeviceText,
                        isSkeleton: isDetailsLoading && summary.topDeviceName == nil,
                        skeletonWidth: 118
                    )
                    .padding(.leading, 14)
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .modifier(HeroCardChrome(isDark: isDark, isWarmAccent: false))
    }

    private func todayMetricCell(
        icon: String,
        tint: Color,
        label: String,
        value: String,
        isSkeleton: Bool = false,
        skeletonWidth: CGFloat = 78
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isSkeleton ? tint.opacity(0.45) : tint)
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            if isSkeleton {
                Text("12:00–13:00")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .monospacedDigit()
                    .lineLimit(1)
                    .hidden()
                    .overlay(alignment: .leading) {
                        skeletonRect(width: skeletonWidth, height: 19, cornerRadius: 6)
                    }
            } else {
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .monospacedDigit()
                    .foregroundStyle(value == "—" ? Palette.muted : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func todayHourlyLoadingCard(fillsHeight: Bool) -> some View {
        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.tr("chart.hourly_wave_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.duration(3600))
                        .font(.title2.weight(.bold))
                        .fontDesign(.rounded)
                        .tracking(-0.5)
                        .lineLimit(1)
                        .hidden()
                        .overlay(alignment: .leading) {
                            skeletonRect(width: 82, height: 22, cornerRadius: 7)
                        }
                    Text("00:00–24:00")
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .hidden()
                        .overlay(alignment: .leading) {
                            skeletonRect(width: 144, height: 12, cornerRadius: 5, soft: true)
                        }
                }
                Spacer()
                Text(L10n.fmt("chart.day_share_fmt", L10n.sharePercent(0.5)))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .hidden()
                    .overlay {
                        skeletonCapsule(width: 82, height: 22)
                    }
            }

            if !typeSize.isAccessibilitySize {
                VStack(spacing: 6) {
                    TodayHourlyWaveSkeletonShape()
                        .fill(
                            LinearGradient(
                                colors: [skeletonBaseColor, skeletonSoftColor.opacity(0.2)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay {
                            TodayHourlyWaveSkeletonLine()
                                .stroke(skeletonBaseColor.opacity(1.35), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        }
                        .overlay {
                            if isDetailsLoading && !reduceMotion {
                                SkeletonShimmerOverlay(highlight: skeletonHighlightColor, phase: shimmerPhase)
                                    .mask(TodayHourlyWaveSkeletonShape())
                            }
                        }
                        .frame(maxHeight: .infinity)

                    HStack {
                        Text(L10n.hourAxis(0))
                        Spacer()
                        Text(L10n.hourAxis(6))
                        Spacer()
                        Text(L10n.hourAxis(12))
                        Spacer()
                        Text(L10n.hourAxis(18))
                    }
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                }
                .frame(minHeight: hourlyPlotHeight, maxHeight: fillsHeight ? .infinity : hourlyPlotHeight)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L10n.tr("chart.hourly_wave_title")), \(L10n.tr("onboarding.loading"))")
    }

    private func todaySkeletonDeviceRows() -> some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { idx in
                HStack(spacing: 11) {
                    skeletonCircle(size: 42)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("AirPods Max")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .hidden()
                                .overlay(alignment: .leading) {
                                    skeletonRect(width: idx == 0 ? 136 : 104, height: 14, cornerRadius: 5)
                                }
                            Spacer(minLength: 4)
                            Text("1h 54m")
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .hidden()
                                .overlay(alignment: .trailing) {
                                    skeletonRect(width: idx == 0 ? 64 : 52, height: 14, cornerRadius: 5)
                                }
                        }
                        skeletonRect(height: 4.5, cornerRadius: 2.25, soft: true)
                        HStack(spacing: 6) {
                            Text("11:14–13:08 · 1")
                                .font(.caption2)
                                .lineLimit(1)
                                .hidden()
                                .overlay(alignment: .leading) {
                                    skeletonRect(width: idx == 0 ? 116 : 92, height: 10, cornerRadius: 4, soft: true)
                                }
                            Spacer(minLength: 4)
                            Text("86.4%")
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .hidden()
                                .overlay(alignment: .trailing) {
                                    skeletonRect(width: 38, height: 10, cornerRadius: 4, soft: true)
                                }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .padding(.vertical, 3)

                if idx == 0 {
                    EditorialRule()
                        .padding(.horizontal, 10)
                }
            }
        }
        .padding(.horizontal, -10)
        .padding(.vertical, -2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("onboarding.loading"))
    }

    private func todaySkeletonSessionRows() -> some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { idx in
                HStack(spacing: 11) {
                    skeletonCapsule(width: 4, height: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("11:14–13:08")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .hidden()
                            .overlay(alignment: .leading) {
                                skeletonRect(width: idx == 0 ? 102 : 88, height: 14, cornerRadius: 5)
                            }
                        Text("AirPods Max · 58 dB")
                            .font(.caption)
                            .lineLimit(1)
                            .hidden()
                            .overlay(alignment: .leading) {
                                skeletonRect(width: idx == 0 ? 136 : 102, height: 11, cornerRadius: 4, soft: true)
                            }
                    }
                    Spacer(minLength: 6)
                    Text("1h 54m")
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .hidden()
                        .overlay(alignment: .trailing) {
                            skeletonRect(width: idx == 0 ? 58 : 48, height: 14, cornerRadius: 5)
                        }
                }
                .padding(.vertical, 9)

                if idx == 0 {
                    EditorialRule()
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("onboarding.loading"))
    }

    private func todayEmptyRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.subtleInk)
                .frame(width: 30, height: 30)
                .background(Palette.innerWell, in: Circle())
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Palette.muted)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Today Used Headphones Card

    private func todayDevicesCard(
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval,
        deviceSum: Double,
        fillsHeight: Bool = false
    ) -> some View {
        let canFilter = devices.count >= 2
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 12, fillsHeight: fillsHeight) {
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("calendar.day_devices_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                Spacer(minLength: 4)
                if isDetailsLoading && devices.isEmpty {
                    Text(L10n.fmt("calendar.day_devices_count_fmt", 2))
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .hidden()
                        .overlay {
                            skeletonCapsule(width: 38, height: 20)
                        }
                } else if canFilter {
                    let isFiltering = selectedDeviceID != nil
                    Button {
                        guard isFiltering else { return }
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            selectedDeviceID = nil
                        }
                    } label: {
                        Text(isFiltering
                             ? L10n.tr("calendar.day_filter_all")
                             : L10n.fmt("calendar.day_devices_count_fmt", devices.count))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isFiltering ? Palette.accent : Palette.muted)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(isFiltering ? Palette.accent.opacity(0.11) : Palette.innerWell, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(isFiltering)
                }
            }
            .frame(minHeight: 22)

            if devices.isEmpty {
                if isDetailsLoading {
                    todaySkeletonDeviceRows()
                } else {
                    todayEmptyRow(icon: "headphones", text: L10n.tr("common.no_record"))
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(devices.enumerated()), id: \.element.id) { idx, usage in
                        let headphone = resolvedHeadphone(id: usage.deviceID, fallbackName: usage.deviceName)
                        let segColor = deviceColor(at: idx)
                        let share = deviceSum > 0 ? usage.seconds / deviceSum : 1.0
                        let isSelected = selectedDeviceID == usage.deviceID
                        let isDimmed = selectedDeviceID != nil && !isSelected
                        let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                        let spanLabel = formatSessionRange(usage.firstStart, usage.lastEnd, dayInterval: dayInterval)

                        Button {
                            guard canFilter else { return }
                            TactileEngine.shared.faderDetent(accent: !isSelected)
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                selectedDeviceID = isSelected ? nil : usage.deviceID
                            }
                        } label: {
                            HStack(spacing: 11) {
                                HardwareProductView(
                                    kind: headphone.visualKind,
                                    assetName: headphone.productAssetName,
                                    size: 42
                                )
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Circle()
                                            .fill(segColor)
                                            .frame(width: 7, height: 7)
                                        Text(headphone.disambiguatedName(among: allHeadphones))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(duration(usage.seconds))
                                            .font(.subheadline.weight(.bold))
                                            .monospacedDigit()
                                            .foregroundStyle(isSelected ? segColor : Color.primary)
                                            .fixedSize()
                                    }

                                    if canFilter {
                                        Canvas { ctx, size in
                                            let r = size.height / 2
                                            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(Palette.innerWell))
                                            let fillW = min(size.width, max(4, size.width * share))
                                            if fillW > 0 {
                                                ctx.fill(
                                                    Path(roundedRect: CGRect(x: 0, y: 0, width: fillW, height: size.height), cornerRadius: r),
                                                    with: .color(segColor.opacity(isSelected ? 0.96 : 0.72))
                                                )
                                            }
                                        }
                                        .frame(height: 4.5)
                                        .accessibilityHidden(true)
                                    }

                                    HStack(spacing: 6) {
                                        Text("\(spanLabel) · \(L10n.fmt("calendar.day_sessions_count_fmt", usage.sessionCount))")
                                            .font(.caption2)
                                            .monospacedDigit()
                                            .foregroundStyle(Palette.muted)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        if canFilter {
                                            Text(L10n.sharePercent(share))
                                                .font(.caption2.weight(.semibold))
                                                .monospacedDigit()
                                                .foregroundStyle(Palette.subtleInk)
                                        } else if let db = usage.decibels {
                                            Text("\(Int(db.rounded())) dB")
                                                .font(.caption2)
                                                .monospacedDigit()
                                                .foregroundStyle(Palette.subtleInk)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background {
                                if isSelected {
                                    rowShape
                                        .fill(segColor.opacity(isDark ? 0.14 : 0.08))
                                        .overlay {
                                            rowShape.strokeBorder(
                                                segColor.opacity(isDark ? 0.28 : 0.18),
                                                lineWidth: 0.75
                                            )
                                        }
                                }
                            }
                            .opacity(isDimmed ? 0.48 : 1.0)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(canFilter)
                        .padding(.vertical, 3)

                        if idx + 1 < devices.count {
                            let touchesSelected = selectedDeviceID == usage.deviceID
                                || selectedDeviceID == devices[idx + 1].deviceID
                            EditorialRule()
                                .opacity(touchesSelected ? 0 : 1)
                                .padding(.horizontal, 10)
                        }
                    }
                }
                .padding(.horizontal, -10)
                .padding(.vertical, -2)
                .animation(reduceMotion ? nil : Motion.fluid, value: selectedDeviceID)
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Today 24h Listening Timeline & Chronological Sessions

    private func todayTimelineCard(
        allSessions: [ListeningDaySession],
        displayedSessions: [ListeningDaySession],
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval,
        fillsHeight: Bool = false
    ) -> some View {
        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14, fillsHeight: fillsHeight) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.tr("calendar.day_timeline_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityIdentifier("today-detail-timeline-title")
                Spacer(minLength: 4)
                if isDetailsLoading && displayedSessions.isEmpty {
                    Text(L10n.fmt("calendar.day_sessions_count_fmt", 2))
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .hidden()
                        .overlay {
                            skeletonCapsule(width: 42, height: 20)
                        }
                } else if !displayedSessions.isEmpty {
                    Text(L10n.fmt("calendar.day_sessions_count_fmt", displayedSessions.count))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Palette.accent.opacity(isDark ? 0.18 : 0.11), in: Capsule())
                }
            }
            .frame(minHeight: 22)

            if isDetailsLoading && allSessions.isEmpty {
                todayTimelineSkeletonStrip()
            } else {
                todayTimelineStrip(sessions: allSessions, devices: devices, dayInterval: dayInterval)
            }

            EditorialRule()

            if displayedSessions.isEmpty {
                if isDetailsLoading {
                    todaySkeletonSessionRows()
                } else {
                    todayEmptyRow(icon: "clock", text: L10n.tr("common.no_record"))
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedSessions.enumerated()), id: \.element.id) { idx, session in
                        todaySessionRow(session, index: idx, devices: devices, dayInterval: dayInterval)
                        if idx + 1 < displayedSessions.count {
                            EditorialRule()
                        }
                    }
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    private func todaySessionRow(
        _ session: ListeningDaySession,
        index: Int,
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval
    ) -> some View {
        let headphone = resolvedHeadphone(id: session.deviceID, fallbackName: session.deviceName)
        let segColor = colorForDevice(session.deviceID, in: devices)
        let timeRange = formatSessionRange(session.start, session.end, dayInterval: dayInterval)

        return HStack(spacing: 11) {
            Capsule()
                .fill(segColor)
                .frame(width: 4, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(timeRange)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                HStack(spacing: 5) {
                    Text(headphone.shortDisambiguatedName(among: allHeadphones))
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                    if let db = session.decibels {
                        Text("· \(Int(db.rounded())) dB")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Palette.subtleInk)
                            .fixedSize()
                    }
                }
            }

            Spacer(minLength: 6)

            Text(duration(session.seconds))
                .font(.subheadline.weight(.bold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .fixedSize()
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today-detail-session-\(index)")
    }

    private func todayTimelineSkeletonStrip() -> some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Palette.innerWell)
                    skeletonRect(width: w * 0.18, height: 18, cornerRadius: 4)
                        .offset(x: w * 0.34)
                    skeletonRect(width: w * 0.11, height: 18, cornerRadius: 4)
                        .offset(x: w * 0.62)
                }
            }
            .frame(height: 26)
            .accessibilityHidden(true)

            HStack {
                Text("00:00")
                Spacer()
                Text("06:00")
                Spacer()
                Text("12:00")
                Spacer()
                Text("18:00")
                Spacer()
                Text("24:00")
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(Palette.subtleInk)
            .accessibilityHidden(true)
        }
    }

    private func todayTimelineStrip(
        sessions: [ListeningDaySession],
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval
    ) -> some View {
        let totalSpan = max(1.0, dayInterval.duration)
        let activeFilterID = selectedDeviceID
        return VStack(spacing: 6) {
            Canvas { ctx, size in
                let width = max(1, size.width)
                let height = size.height
                ctx.fill(
                    Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 8),
                    with: .color(Palette.innerWell)
                )

                let guideY = (height - 22) / 2
                for frac in [0.25, 0.5, 0.75] {
                    ctx.fill(
                        Path(CGRect(x: width * frac, y: guideY, width: 0.5, height: 22)),
                        with: .color(Palette.hairline)
                    )
                }

                let blockY = (height - 18) / 2
                for session in sessions {
                    let startFrac = max(0, min(1, session.start.timeIntervalSince(dayInterval.start) / totalSpan))
                    let endFrac = max(startFrac, min(1, session.end.timeIntervalSince(dayInterval.start) / totalSpan))
                    let blockW = max(3.5, (endFrac - startFrac) * width)
                    let clampedX = min(width - blockW, startFrac * width)
                    let color = colorForDevice(session.deviceID, in: devices)
                    let dimmed = activeFilterID != nil && activeFilterID != session.deviceID
                    let rect = CGRect(x: clampedX, y: blockY, width: blockW, height: 18)
                    ctx.fill(
                        Path(roundedRect: rect, cornerRadius: 4),
                        with: .color(color.opacity(dimmed ? 0.20 : 0.92))
                    )
                }
            }
            .frame(height: 26)
            .accessibilityHidden(true)

            HStack {
                Text("00:00")
                Spacer()
                Text("06:00")
                Spacer()
                Text("12:00")
                Spacer()
                Text("18:00")
                Spacer()
                Text("24:00")
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(Palette.subtleInk)
            .accessibilityHidden(true)
        }
    }
}

struct TodayLoadingStage: View {
    let date: Date
    let calendar: Calendar

    var body: some View {
        TodayFullScreenStage(
            summary: .empty(for: date),
            allHeadphones: [],
            calendar: calendar,
            duration: L10n.duration,
            isDetailsLoading: true,
            isSyncingLive: true
        )
    }
}

// MARK: - Diagonal Shimmer Skeleton Primitives

private struct SkeletonShimmerOverlay: View {
    let highlight: Color
    let phase: CGFloat

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let bandW = max(72, w * 0.55)
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: highlight.opacity(0.65), location: 0.42),
                    .init(color: highlight, location: 0.50),
                    .init(color: highlight.opacity(0.65), location: 0.58),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .frame(width: bandW, height: geo.size.height * 2.2)
            .offset(x: (w + bandW) * phase - bandW, y: -geo.size.height * 0.6)
        }
        .allowsHitTesting(false)
    }
}

private struct SkeletonShimmerBox: View {
    let base: Color
    let highlight: Color
    let phase: CGFloat
    let animated: Bool
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(base)
            .overlay {
                if animated {
                    SkeletonShimmerOverlay(highlight: highlight, phase: phase)
                        .clipShape(shape)
                }
            }
    }
}

private enum TodayWaveSkeletonGeometry {
    static let normalizedPoints: [(CGFloat, CGFloat)] = [
        (0.00, 0.96),
        (0.24, 0.95),
        (0.36, 0.88),
        (0.50, 0.18),
        (0.64, 0.84),
        (0.74, 0.54),
        (0.84, 0.94),
        (1.00, 0.96)
    ]

    static func curvePath(in rect: CGRect, closeToBottom: Bool) -> Path {
        let pts = normalizedPoints.map { CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height) }
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        for idx in 1..<pts.count {
            let prev = pts[idx - 1]
            let curr = pts[idx]
            let midX = (prev.x + curr.x) * 0.5
            path.addCurve(
                to: curr,
                control1: CGPoint(x: midX, y: prev.y),
                control2: CGPoint(x: midX, y: curr.y)
            )
        }
        if closeToBottom, let last = pts.last {
            path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
            path.addLine(to: CGPoint(x: first.x, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

private struct TodayHourlyWaveSkeletonShape: Shape {
    func path(in rect: CGRect) -> Path {
        TodayWaveSkeletonGeometry.curvePath(in: rect, closeToBottom: true)
    }
}

private struct TodayHourlyWaveSkeletonLine: Shape {
    func path(in rect: CGRect) -> Path {
        TodayWaveSkeletonGeometry.curvePath(in: rect, closeToBottom: false)
    }
}
