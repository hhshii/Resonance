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
            let totalMinutes = Int(seconds / 60)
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

    @State private var selectedDeviceID: String?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }

    private var todayHours: [Double] {
        summary.hourlySeconds.count == 24 ? summary.hourlySeconds : Array(repeating: 0.0, count: 24)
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

            OperableHourlyChart(
                hours: todayHours,
                duration: duration,
                title: L10n.tr("chart.hourly_wave_title")
            )
            .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)

            todayDevicesCard(
                devices: devices,
                dayInterval: dayInterval,
                deviceSum: deviceSum
            )
            .dashboardColumn(ctx.isWideUnfolded ? .leading : .leading)

            todayTimelineCard(
                allSessions: allSessions,
                displayedSessions: filteredSessions,
                devices: devices,
                dayInterval: dayInterval
            )
            .dashboardColumn(ctx.isWideUnfolded ? .trailing : .trailing)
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

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 6) {
                Image(systemName: "sun.max.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(summary.hasRecord ? Palette.amber : Palette.muted)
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

            if summary.hasRecord {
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
                        value: summary.hasRecord ? L10n.sharePercent(dayShare) : "0%"
                    )
                    .padding(.trailing, 12)

                    Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)

                    todayMetricCell(
                        icon: "speaker.wave.2.fill",
                        tint: (summary.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal,
                        label: L10n.tr("hero.avg_volume"),
                        value: summary.decibels.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB" } ?? "—"
                    )
                    .padding(.leading, 14)
                }

                EditorialRule()

                HStack(alignment: .top, spacing: 0) {
                    todayMetricCell(
                        icon: "flame.fill",
                        tint: Palette.accent,
                        label: L10n.tr("today.peak_hour"),
                        value: peakRangeText
                    )
                    .padding(.trailing, 12)

                    Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)

                    todayMetricCell(
                        icon: "headphones",
                        tint: Palette.accent,
                        label: L10n.tr("hero.top_headphone"),
                        value: topDeviceText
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
        value: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .tracking(-0.3)
                .monospacedDigit()
                .foregroundStyle(value == "—" ? Palette.muted : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        deviceSum: Double
    ) -> some View {
        let canFilter = devices.count >= 2
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("calendar.day_devices_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                Spacer(minLength: 4)
                if canFilter {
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

            if devices.isEmpty {
                todayEmptyRow(icon: "headphones", text: L10n.tr("common.no_record"))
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
        }
    }

    // MARK: - Today 24h Listening Timeline & Chronological Sessions

    private func todayTimelineCard(
        allSessions: [ListeningDaySession],
        displayedSessions: [ListeningDaySession],
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval
    ) -> some View {
        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.tr("calendar.day_timeline_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityIdentifier("today-detail-timeline-title")
                Spacer(minLength: 4)
                if !displayedSessions.isEmpty {
                    Text(L10n.fmt("calendar.day_sessions_count_fmt", displayedSessions.count))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Palette.accent.opacity(isDark ? 0.18 : 0.11), in: Capsule())
                }
            }

            todayTimelineStrip(sessions: allSessions, devices: devices, dayInterval: dayInterval)

            EditorialRule()

            if displayedSessions.isEmpty {
                todayEmptyRow(icon: "clock", text: L10n.tr("common.no_record"))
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
