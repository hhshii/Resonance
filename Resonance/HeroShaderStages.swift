import SwiftUI
import UIKit

// MARK: - Apple HIG Health-Style Metric Typography (Unified 4-Tier Scale)

enum MetricTypographyStyle {
    /// Tier 1: Primary Hero Figure (Today Listening, Total Listening, Today Full-Screen Stage)
    case hero
    /// Tier 1.5: Prominent Chart Readout & Gear Keynote Display
    case display
    /// Tier 2: Secondary Bento KPI (Daily Average, Streak, Average Session)
    case bento
    /// Tier 3: Compact Architectural Grid Cell (2×2 Hero Sub-metrics)
    case compact

    var baseDigitSize: CGFloat {
        switch self {
        case .hero: 36
        case .display: 28
        case .bento: 24
        case .compact: 20
        }
    }

    var baseUnitSize: CGFloat {
        switch self {
        case .hero: 16
        case .display: 14
        case .bento: 13
        case .compact: 12
        }
    }

    var tracking: CGFloat {
        switch self {
        case .hero: -0.8
        case .display: -0.6
        case .bento: -0.45
        case .compact: -0.3
        }
    }

    var unitSpacing: CGFloat {
        switch self {
        case .hero: 3
        case .display: 2.5
        case .bento: 2.5
        case .compact: 2
        }
    }

    var pairSpacing: CGFloat {
        switch self {
        case .hero: 6
        case .display: 5
        case .bento: 4.5
        case .compact: 4
        }
    }
}

struct MetricDurationText: View {
    let seconds: Double
    let style: MetricTypographyStyle
    var showMinutes: Bool = true
    var digitColor: Color = .primary

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title) private var displayScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title2) private var bentoScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title3) private var compactScale: CGFloat = 1.0

    private var scaleFactor: CGFloat {
        let raw: CGFloat
        switch style {
        case .hero: raw = heroScale
        case .display: raw = displayScale
        case .bento: raw = bentoScale
        case .compact: raw = compactScale
        }
        return min(max(raw, 0.88), 1.32)
    }

    private var digitSize: CGFloat { style.baseDigitSize * scaleFactor }
    private var unitSize: CGFloat { style.baseUnitSize * scaleFactor }

    var body: some View {
        let _ = locale
        Group {
            if typeSize.isAccessibilitySize || seconds < 60 {
                if !typeSize.isAccessibilitySize && seconds >= 1 && seconds < 60 {
                    let secInt = Int(seconds)
                    let unitStr = L10n.fmt("duration.seconds_fmt", secInt)
                        .replacingOccurrences(of: "\(secInt)", with: "")
                        .trimmingCharacters(in: .whitespaces)
                    MetricNumberUnitText(number: secInt.formatted(), unit: unitStr, style: style, digitColor: digitColor)
                } else if !typeSize.isAccessibilitySize && seconds <= 0 {
                    MetricNumberUnitText(number: "0", unit: L10n.tr("unit.minutes_label"), style: style, digitColor: digitColor)
                } else {
                    Text(L10n.duration(seconds))
                        .font(.system(size: digitSize * 0.84, weight: .bold, design: .rounded))
                        .tracking(style.tracking)
                        .monospacedDigit()
                        .foregroundStyle(digitColor)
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
                            .foregroundStyle(digitColor)
                            .contentTransition(.numericText(value: Double(h)))
                        Text(L10n.tr("unit.hour"))
                            .font(.system(size: unitSize, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.muted)
                        if showMinutes && m > 0 {
                            Text("\(m)")
                                .font(.system(size: digitSize, weight: .bold, design: .rounded))
                                .tracking(style.tracking)
                                .monospacedDigit()
                                .foregroundStyle(digitColor)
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
                        style: style,
                        digitColor: digitColor
                    )
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.duration(seconds))
    }
}

struct MetricNumberUnitText: View {
    let number: String
    let unit: String
    let style: MetricTypographyStyle
    var digitColor: Color = .primary

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title) private var displayScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title2) private var bentoScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title3) private var compactScale: CGFloat = 1.0

    private var scaleFactor: CGFloat {
        let raw: CGFloat
        switch style {
        case .hero: raw = heroScale
        case .display: raw = displayScale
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
                .foregroundStyle(digitColor)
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unit.isEmpty ? number : "\(number) \(unit)")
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
    var selectedHeadphone: Headphones? = nil
    var scopedDevice: DeviceListeningTotal? = nil
    var deviceZoomNamespace: Namespace.ID? = nil
    var fillsHeight: Bool = false
    let duration: (Double) -> String
    var onInspectScopedDevice: ((DeviceListeningTotal, DeviceZoomOrigin) -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    if let hp = selectedHeadphone {
                        let allCatalog = devices.map(\.headphone)
                        let hpName = allCatalog.isEmpty ? hp.localizedName : hp.shortDisambiguatedName(among: allCatalog)
                        let headerContent = HStack(spacing: 10) {
                            HardwareProductView(
                                kind: hp.visualKind,
                                assetName: hp.productAssetName,
                                size: 42
                            )
                            VStack(alignment: .leading, spacing: 1) {
                                Text(hpName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Text(hp.displaySubtitle ?? L10n.tr("hero.total_listening"))
                                    .font(.caption2.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                    .lineLimit(1)
                            }
                            if scopedDevice != nil, onInspectScopedDevice != nil {
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Palette.accent)
                            }
                        }
                        if let targetDevice = scopedDevice, let inspect = onInspectScopedDevice {
                            Button {
                                TactileEngine.shared.shockwavePulse()
                                inspect(targetDevice, .overviewScoped(targetDevice.id))
                            } label: {
                                headerContent
                                    .padding(.trailing, 4)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
                            .matchedDeviceZoomSource(
                                origin: .overviewScoped(targetDevice.id),
                                cornerRadius: 16,
                                namespace: deviceZoomNamespace,
                                surfaceColor: Palette.surface
                            )
                        } else {
                            headerContent
                        }
                    } else {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Palette.accent)
                                .accessibilityHidden(true)
                            Text(L10n.tr("hero.total_listening"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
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
        .modifier(HeroCardChrome(isDark: isDark, spotlightKind: selectedHeadphone?.visualKind))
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
        let isScopedSingle = selectedHeadphone != nil
        let scopedDetail: String = {
            let shareStr = L10n.fmt("hero.share_fmt", L10n.sharePercent(m.topDeviceShare, maxFractionDigits: 0))
            return report.sessions > 0
                ? "\(shareStr) · \(L10n.sessions(report.sessions))"
                : shareStr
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
                if isScopedSingle {
                    flatMetricCell(
                        icon: "waveform.path",
                        tint: Palette.accentBright,
                        label: L10n.tr("rhythm.longest_session"),
                        detail: scopedDetail
                    ) {
                        if report.longest > 0 {
                            MetricDurationText(seconds: report.longest, style: .compact)
                        } else {
                            compactTextValue("—")
                        }
                    }
                } else {
                    flatMetricCell(
                        icon: "headphones",
                        tint: Palette.accentBright,
                        label: L10n.tr("hero.top_headphone"),
                        detail: topDetail
                    ) {
                        compactTextValue(topValue)
                    }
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

                    if isScopedSingle {
                        flatMetricCell(
                            icon: "waveform.path",
                            tint: Palette.accentBright,
                            label: L10n.tr("rhythm.longest_session"),
                            detail: scopedDetail
                        ) {
                            if report.longest > 0 {
                                MetricDurationText(seconds: report.longest, style: .compact)
                            } else {
                                compactTextValue("—")
                            }
                        }
                        .padding(.leading, 14)
                    } else {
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
    var spotlightKind: HeadphoneVisualKind? = nil
    @Environment(\.appThemeColor) private var themeColor

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let resolvedScheme: ColorScheme = isDark ? .dark : .light
        let spotlight: [Color] = {
            if isWarmAccent {
                return isDark
                    ? [Color(red: 0.96, green: 0.52, blue: 0.18).opacity(0.36), Color(red: 0.52, green: 0.24, blue: 0.08).opacity(0.14), .clear]
                    : [Color(red: 1.00, green: 0.74, blue: 0.44).opacity(0.38), Color(red: 1.00, green: 0.90, blue: 0.76).opacity(0.16), .clear]
            }
            if let spotlightKind {
                return Palette.stageSpotlight(for: spotlightKind, scheme: resolvedScheme).map { $0.opacity(0.55) }
            }
            return themeColor.stageSpotlight(scheme: resolvedScheme).map { $0.opacity(0.36) }
        }()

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
                    color: Color.black.opacity(isDark ? 0.30 : 0.065),
                    radius: 18,
                    x: 0,
                    y: 7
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
    var allDevices: [DeviceListeningTotal] = []
    var deviceZoomNamespace: Namespace.ID? = nil
    let calendar: Calendar
    let duration: (Double) -> String
    var isDetailsLoading: Bool = false
    var isSyncingLive: Bool = false
    var onInspectDevice: ((DeviceListeningTotal, DeviceZoomOrigin) -> Void)? = nil

    @State private var selectedDeviceID: String?
    @State private var highlightedSessionID: String?
    @State private var focusedHourlyHour: Int?
    @State private var shimmerPhase: CGFloat = -0.8

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }

    private var hourlyPlotHeight: CGFloat {
        if verticalSizeClass == .compact { return 108 }
        if horizontalSizeClass == .regular && verticalSizeClass == .regular { return 146 }
        return 118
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
                let currentTodayHour = calendar.isDateInToday(summary.date)
                    ? calendar.component(.hour, from: .now)
                    : nil
                OperableHourlyChart(
                    hours: todayHours,
                    duration: duration,
                    title: L10n.tr("chart.hourly_wave_title"),
                    fillsHeight: ctx.isWideUnfolded,
                    fixedCeilingSeconds: 3600,
                    currentHour: currentTodayHour,
                    externalFocusedHour: $focusedHourlyHour
                )
                .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)
            }

            TodayPaceTrajectoryCard(
                date: summary.date,
                pace: summary.pace,
                duration: duration,
                fillsHeight: false,
                onScrubStart: { clearSessionFocus() }
            )
            .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : .leading)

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
        .contentShape(Rectangle())
        .onTapGesture {
            clearSessionFocus()
        }
        .onAppear {
            syncShimmerAnimation()
        }
        .onDisappear {
            stopShimmerAnimation()
        }
        .onChange(of: isDetailsLoading) { _, _ in
            syncShimmerAnimation()
        }
        .onChange(of: scenePhase) { _, _ in
            syncShimmerAnimation()
        }
        .onChange(of: summary.date) { _, _ in
            selectedDeviceID = nil
            highlightedSessionID = nil
            focusedHourlyHour = nil
        }
        .onChange(of: focusedHourlyHour) { _, newHour in
            if newHour != nil, highlightedSessionID != nil {
                withAnimation(reduceMotion ? nil : Motion.snappy) {
                    highlightedSessionID = nil
                }
            }
        }
        .onChange(of: highlightedSessionID) { _, newID in
            if newID != nil, focusedHourlyHour != nil {
                withAnimation(reduceMotion ? nil : Motion.snappy) {
                    focusedHourlyHour = nil
                }
            }
        }
        .onChange(of: devices.map(\.deviceID)) { _, ids in
            if let sel = selectedDeviceID, !ids.contains(sel) {
                selectedDeviceID = nil
            }
        }
    }

    private func syncShimmerAnimation() {
        if isDetailsLoading && !reduceMotion && scenePhase == .active {
            var resetTx = Transaction()
            resetTx.disablesAnimations = true
            withTransaction(resetTx) { shimmerPhase = -0.8 }
            withAnimation(.linear(duration: 1.45).repeatForever(autoreverses: false)) {
                shimmerPhase = 1.8
            }
        } else {
            stopShimmerAnimation()
        }
    }

    private func stopShimmerAnimation() {
        var resetTx = Transaction()
        resetTx.disablesAnimations = true
        withTransaction(resetTx) { shimmerPhase = -0.8 }
    }

    private func clearSessionFocus() {
        guard highlightedSessionID != nil || focusedHourlyHour != nil else { return }
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            highlightedSessionID = nil
            focusedHourlyHour = nil
        }
    }

    private func paceStateColor(_ state: PaceState) -> Color {
        switch state {
        case .quieter, .steady: Palette.teal
        case .busier: Palette.accent
        case .noBaseline: Palette.muted
        }
    }

    private func paceDeltaText(_ pace: TodayPaceComparison) -> String {
        if pace.state == .steady {
            return L10n.tr("today.pace.in_range")
        }
        let delta = pace.deltaFromRangeSeconds
        if abs(delta) < 60 { return L10n.tr("today.pace.in_range") }
        let prefix = delta > 0 ? "+" : "-"
        return "\(prefix)\(duration(abs(delta)))"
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
                    let hasPaceMetric = summary.pace.baselineKind != .none && summary.pace.baselineFullDayHighSeconds > 0
                    let paceColor = paceStateColor(summary.pace.state)
                    todayMetricCell(
                        icon: hasPaceMetric ? "chart.line.uptrend.xyaxis" : "clock.fill",
                        tint: hasPaceMetric ? paceColor : Palette.accent,
                        label: hasPaceMetric ? L10n.tr("today.pace.metric_label") : L10n.tr("calendar.share_of_24h"),
                        value: hasPaceMetric
                            ? paceDeltaText(summary.pace)
                            : (summary.hasRecord ? L10n.sharePercent(dayShare) : "0%"),
                        isSkeleton: showHeroSkeleton,
                        skeletonWidth: 74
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
                    Canvas { ctx, size in
                        let rows = 6
                        let rightAxisW: CGFloat = 38
                        let gridW = max(1, size.width - rightAxisW - 6)
                        let colStep = gridW / 24.0
                        let hGap = max(1.6, min(2.6, colStep * 0.21))
                        let cellW = max(3.0, colStep - hGap)
                        let vGap = max(2.0, min(3.2, hGap + 0.4))
                        let rawCellH = max(3.0, (size.height - vGap * CGFloat(rows - 1)) / CGFloat(rows))
                        let cellH = min(rawCellH, cellW * 1.24)
                        let totalGridH = cellH * CGFloat(rows) + vGap * CGFloat(rows - 1)
                        let gridBottom = max(0, (size.height - totalGridH) * 0.5) + totalGridH
                        let cornerR = max(1.6, min(3.0, min(cellW, cellH) * 0.27))
                        let litHeights = [0, 0, 0, 0, 0, 0, 0, 1, 2, 4, 3, 2, 3, 4, 2, 1, 2, 3, 2, 1, 2, 1, 0, 0]
                        for h in 0..<24 {
                            let x = CGFloat(h) * colStep
                            let lit = litHeights[h]
                            for r in 0..<rows {
                                let y = gridBottom - CGFloat(r + 1) * cellH - CGFloat(r) * vGap
                                let rect = CGRect(x: x, y: y, width: cellW, height: cellH)
                                ctx.fill(
                                    Path(roundedRect: rect, cornerRadius: cornerR),
                                    with: .color(r < lit ? skeletonBaseColor : skeletonSoftColor)
                                )
                            }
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
                        Spacer()
                        Text(L10n.hourAxis(23))
                    }
                    .padding(.trailing, 44)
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
                        clearSessionFocus()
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
                        let matchedDevice = allDevices.first(where: { $0.id == usage.deviceID })
                        let segColor = deviceColor(at: idx)
                        let share = deviceSum > 0 ? usage.seconds / deviceSum : 1.0
                        let isSelected = selectedDeviceID == usage.deviceID
                        let isDimmed = selectedDeviceID != nil && !isSelected
                        let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                        let spanLabel = formatSessionRange(usage.firstStart, usage.lastEnd, dayInterval: dayInterval)
                        let canInspectSingle = !canFilter && matchedDevice != nil && onInspectDevice != nil

                        HStack(spacing: 6) {
                            Button {
                                clearSessionFocus()
                                if canFilter {
                                    TactileEngine.shared.faderDetent(accent: !isSelected)
                                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                                        selectedDeviceID = isSelected ? nil : usage.deviceID
                                    }
                                } else if let target = matchedDevice, let inspect = onInspectDevice {
                                    TactileEngine.shared.shockwavePulse()
                                    inspect(target, .todayRow(target.id))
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
                                            if canFilter {
                                                Circle()
                                                    .fill(segColor)
                                                    .frame(width: 7, height: 7)
                                            }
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
                                            if canInspectSingle {
                                                Image(systemName: "chevron.right")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle(Palette.subtleInk)
                                            }
                                        }

                                        if canFilter {
                                            AcousticProgressBar(
                                                fraction: share,
                                                color: segColor.opacity(isSelected ? 0.96 : 0.72),
                                                height: 4.5
                                            )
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
                                                    .foregroundStyle(db >= 80 ? Palette.volume : Palette.subtleInk)
                                            }
                                        }
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.985))
                            .allowsHitTesting(canFilter || canInspectSingle)

                            if canFilter, let target = matchedDevice, let inspect = onInspectDevice {
                                Button {
                                    TactileEngine.shared.shockwavePulse()
                                    inspect(target, .todayRow(target.id))
                                } label: {
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(isSelected ? segColor : Palette.subtleInk)
                                        .frame(width: 26, height: 26)
                                        .background(Palette.innerWell, in: Circle())
                                        .frame(width: 34, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.90))
                                .accessibilityLabel(L10n.tr("gear.open_profile"))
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
                        .matchedDeviceZoomSource(
                            origin: matchedDevice.map { .todayRow($0.id) },
                            cornerRadius: 16,
                            namespace: deviceZoomNamespace,
                            surfaceColor: Palette.surface
                        )
                        .opacity(isDimmed ? 0.48 : 1.0)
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
        let focusedSession = highlightedSessionID.flatMap { id in allSessions.first(where: { $0.id == id }) }
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14, fillsHeight: fillsHeight) {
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
                    if let focused = focusedSession {
                        let focusedColor = (focused.decibels ?? 0) >= 80
                            ? Palette.volume
                            : colorForDevice(focused.deviceID, in: devices)
                        let dbSuffix = focused.decibels.map { " · \(Int($0.rounded())) dB" } ?? ""
                        HStack(spacing: 5) {
                            Circle()
                                .fill(focusedColor)
                                .frame(width: 6, height: 6)
                            Text("\(formatSessionRange(focused.start, focused.end, dayInterval: dayInterval))\(dbSuffix)")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(focusedColor)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(focusedColor.opacity(isDark ? 0.18 : 0.11), in: Capsule())
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    } else {
                        Text(L10n.fmt("calendar.day_sessions_count_fmt", displayedSessions.count))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Palette.accent.opacity(isDark ? 0.18 : 0.11), in: Capsule())
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    }
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: highlightedSessionID)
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
        let isHighlighted = highlightedSessionID == session.id

        return Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Motion.snappy) {
                highlightedSessionID = isHighlighted ? nil : session.id
            }
        } label: {
            HStack(spacing: 11) {
                Capsule()
                    .fill((session.decibels ?? 0) >= 80 ? Palette.volume : segColor)
                    .frame(width: isHighlighted ? 5 : 4, height: 28)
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
                                .foregroundStyle(db >= 80 ? Palette.volume : Palette.subtleInk)
                                .fixedSize()
                        }
                    }
                }

                Spacer(minLength: 6)

                Text(duration(session.seconds))
                    .font(.subheadline.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(isHighlighted ? Palette.accent : .primary)
                    .fixedSize()
            }
            .padding(.horizontal, isHighlighted ? 8 : 0)
            .padding(.vertical, 9)
            .background(
                isHighlighted ? segColor.opacity(isDark ? 0.14 : 0.08) : Color.clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
        .accessibilityIdentifier("today-detail-session-\(index)")
    }

    private func todayTimelineSkeletonStrip() -> some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = max(1, geo.size.width)
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Palette.innerWell)
                    skeletonRect(width: w * 0.18, height: 18, cornerRadius: 5)
                        .offset(x: w * 0.34)
                    skeletonRect(width: w * 0.11, height: 18, cornerRadius: 5)
                        .offset(x: w * 0.62)
                }
            }
            .frame(height: 28)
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

        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)

                Canvas { ctx, size in
                    let w = max(1, size.width)
                    let h = size.height
                    ctx.fill(
                        Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 9),
                        with: .color(Palette.innerWell)
                    )

                    // Subtle quarter-day vertical dividers (06:00, 12:00, 18:00)
                    let guideH = h - 8
                    let guideY = (h - guideH) * 0.5
                    for frac in [0.25, 0.5, 0.75] {
                        ctx.fill(
                            Path(CGRect(x: w * frac, y: guideY, width: 0.6, height: guideH)),
                            with: .color(Palette.hairline)
                        )
                    }

                    // Clean full-height centered session capsules
                    let blockH: CGFloat = 18
                    let blockY = (h - blockH) * 0.5
                    for session in sessions {
                        let startFrac = max(0, min(1, session.start.timeIntervalSince(dayInterval.start) / totalSpan))
                        let endFrac = max(startFrac, min(1, session.end.timeIntervalSince(dayInterval.start) / totalSpan))
                        let blockW = max(5.0, (endFrac - startFrac) * w)
                        let clampedX = min(w - blockW, startFrac * w)
                        let baseColor = colorForDevice(session.deviceID, in: devices)
                        let isLoud = (session.decibels ?? 0) >= 80
                        let isFocused = highlightedSessionID == session.id
                        let rect = CGRect(x: clampedX, y: blockY, width: blockW, height: blockH)
                        let dimmed = (activeFilterID != nil && activeFilterID != session.deviceID)
                            || (highlightedSessionID != nil && !isFocused)
                        let blockPath = Path(roundedRect: rect, cornerRadius: min(5.0, blockW * 0.45))
                        ctx.fill(
                            blockPath,
                            with: .color((isLoud ? Palette.volume : baseColor).opacity(dimmed ? 0.22 : (isFocused ? 1.0 : 0.92)))
                        )
                        if isFocused {
                            ctx.stroke(
                                blockPath,
                                with: .color(Color.primary.opacity(isDark ? 0.88 : 0.72)),
                                lineWidth: 1.4
                            )
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    let tapX = location.x
                    let hitPadding: CGFloat = 10.0
                    let candidates = sessions.filter { activeFilterID == nil || $0.deviceID == activeFilterID }
                    let matched = candidates.compactMap { session -> (session: ListeningDaySession, distance: CGFloat)? in
                        let startFrac = max(0, min(1, session.start.timeIntervalSince(dayInterval.start) / totalSpan))
                        let endFrac = max(startFrac, min(1, session.end.timeIntervalSince(dayInterval.start) / totalSpan))
                        let blockW = max(5.0, (endFrac - startFrac) * width)
                        let x0 = min(width - blockW, startFrac * width)
                        let x1 = x0 + blockW
                        let dist: CGFloat
                        if tapX < x0 {
                            dist = x0 - tapX
                        } else if tapX > x1 {
                            dist = tapX - x1
                        } else {
                            dist = 0
                        }
                        guard dist <= hitPadding else { return nil }
                        return (session, dist)
                    }.min { a, b in
                        if a.distance == b.distance {
                            let aMid = a.session.start.timeIntervalSince(dayInterval.start) + a.session.seconds * 0.5
                            let bMid = b.session.start.timeIntervalSince(dayInterval.start) + b.session.seconds * 0.5
                            let tapTime = Double(tapX / width) * totalSpan
                            return abs(aMid - tapTime) < abs(bMid - tapTime)
                        }
                        return a.distance < b.distance
                    }

                    if let target = matched?.session {
                        let isAlreadyFocused = highlightedSessionID == target.id
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                            highlightedSessionID = isAlreadyFocused ? nil : target.id
                        }
                    } else {
                        clearSessionFocus()
                    }
                }
            }
            .frame(height: 28)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.tr("calendar.day_timeline_title"))
            .accessibilityHint(L10n.tr("today.ribbon.hint"))
            .accessibilityIdentifier("today-session-ribbon")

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

// MARK: - Isolated Today Pace Trajectory Card (Zero Sibling Invalidation on Scrub/Reveal)

private struct TodayPaceTrajectoryCard: View {
    let date: Date
    let pace: TodayPaceComparison
    let duration: (Double) -> String
    let fillsHeight: Bool
    let onScrubStart: () -> Void

    @State private var scrubbedPaceHour: Double?
    @State private var isScrubbingPace = false
    @State private var paceRevealProgress: Double = 0

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }

    private func paceStateColor(_ state: PaceState) -> Color {
        switch state {
        case .quieter, .steady: Palette.teal
        case .busier: Palette.accent
        case .noBaseline: Palette.muted
        }
    }

    private func formatPaceRange(low: Double, high: Double, median: Double) -> String {
        if high - low >= 60 {
            return "\(L10n.compactLoupeDuration(low))–\(L10n.compactLoupeDuration(high))"
        }
        return duration(median)
    }

    private func formatDecimalHour(_ hourPos: Double) -> String {
        let totalMinutes = max(0, min(1440, Int((hourPos * 60.0).rounded())))
        if totalMinutes >= 1440 { return "24:00" }
        return String(format: "%02d:%02d", totalMinutes / 60, totalMinutes % 60)
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let hasBaseline = pace.baselineKind != .none && pace.baselineFullDayHighSeconds > 0
        let inspectHour = min(24.0, max(0.0, scrubbedPaceHour ?? pace.nowHourPosition))
        let inspectTodaySec = pace.interpolatedTodaySeconds(atHourPosition: inspectHour)
        let inspectBaseSec = pace.interpolatedBaselineSeconds(atHourPosition: inspectHour)
        let inspectLowSec = pace.interpolatedBaselineLowSeconds(atHourPosition: inspectHour)
        let inspectHighSec = pace.interpolatedBaselineHighSeconds(atHourPosition: inspectHour)
        let inspectRangeText = formatPaceRange(low: inspectLowSec, high: inspectHighSec, median: inspectBaseSec)
        let baselineSubtitle: String = {
            switch pace.baselineKind {
            case .weekday: L10n.tr("today.pace.baseline.weekday")
            case .weekend: L10n.tr("today.pace.baseline.weekend")
            case .allActive: L10n.tr("today.pace.baseline.all")
            case .none: L10n.tr("today.pace.baseline.none")
            }
        }()
        let stateLabel: String? = {
            switch pace.state {
            case .busier: L10n.tr("today.pace.state.busier")
            case .quieter: L10n.tr("today.pace.state.quieter")
            case .steady: L10n.tr("today.pace.state.steady")
            case .noBaseline: nil
            }
        }()

        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 12, fillsHeight: fillsHeight) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("today.pace.title"))
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                        .accessibilityAddTraits(.isHeader)
                    Text(baselineSubtitle)
                        .font(.caption)
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                }

                Spacer(minLength: 4)

                if let stateLabel {
                    Text(stateLabel)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(paceStateColor(pace.state))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(paceStateColor(pace.state).opacity(isDark ? 0.16 : 0.10), in: Capsule())
                }
            }

            if hasBaseline {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("today.pace.today_cum"))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Palette.muted)
                        Text(inspectTodaySec.map(duration) ?? "—")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(inspectTodaySec == nil ? Palette.muted : Palette.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("today.pace.typical_range"))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Palette.muted)
                        Text(inspectRangeText)
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Palette.teal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(formatDecimalHour(inspectHour))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isScrubbingPace ? Palette.amber : Palette.muted)
                        if let tSec = inspectTodaySec {
                            let above = tSec - inspectHighSec
                            let below = inspectLowSec - tSec
                            if above >= 60 {
                                Text("+\(duration(above))")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.accent)
                            } else if below >= 60 {
                                Text("-\(duration(below))")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.teal)
                            } else {
                                Text(L10n.tr("today.pace.in_range"))
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Palette.teal)
                            }
                        }
                    }
                }

                if !typeSize.isAccessibilitySize {
                    let nowRangeText = formatPaceRange(
                        low: pace.baselineLowAtNowSeconds,
                        high: pace.baselineHighAtNowSeconds,
                        median: pace.baselineAtNowSeconds
                    )

                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let h = max(1, geo.size.height)
                        ZStack(alignment: .topLeading) {
                            TodayPaceTrajectoryCanvas(
                                pace: pace,
                                scrubbedHour: isScrubbingPace ? inspectHour : nil,
                                revealProgress: reduceMotion ? 1.0 : paceRevealProgress,
                                isDark: isDark,
                                accent: Palette.accent,
                                accentBright: Palette.accentBright,
                                teal: Palette.teal,
                                amber: Palette.amber,
                                hairline: Palette.hairline
                            )

                            if isScrubbingPace {
                                let clampedX = min(max(66, CGFloat(inspectHour / 24.0) * w), w - 66)
                                HStack(spacing: 6) {
                                    Text(formatDecimalHour(inspectHour))
                                        .font(.caption2.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.muted)
                                    Text(inspectTodaySec.map(duration) ?? inspectRangeText)
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(.primary)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .studioFloatingLoupe()
                                .position(x: clampedX, y: max(18, h * 0.16))
                                .allowsHitTesting(false)
                            }

                            HorizontalPlotScrubber(
                                onChange: { x in
                                    if !isScrubbingPace {
                                        onScrubStart()
                                    }
                                    let hr = min(24.0, max(0.0, Double(x / w) * 24.0))
                                    let snappedHalfHour = (hr * 2.0).rounded() / 2.0
                                    let changed = !isScrubbingPace || scrubbedPaceHour == nil || abs((scrubbedPaceHour ?? 0) - snappedHalfHour) >= 0.49
                                    guard changed else { return }
                                    TactileEngine.shared.dialTick(intensityNormalized: 0.45)
                                    isScrubbingPace = true
                                    scrubbedPaceHour = snappedHalfHour
                                },
                                onEnd: {
                                    guard isScrubbingPace || scrubbedPaceHour != nil else { return }
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        isScrubbingPace = false
                                        scrubbedPaceHour = nil
                                    }
                                }
                            )
                        }
                    }
                    .frame(height: verticalSizeClass == .compact ? 112 : 142)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.tr("today.pace.title"))
                    .accessibilityValue("\(duration(pace.todayElapsedSeconds)), \(L10n.tr("today.pace.typical_range")) \(nowRangeText)")
                    .studioAudioGraph(lazy: {
                        let todaySeriesPoints: [StudioAudioGraphPoint] = pace.points.map { pt in
                            StudioAudioGraphPoint(
                                label: String(format: "%02d:00", pt.id),
                                value: pt.todayCumulativeSeconds.map { $0 / 60.0 }
                            )
                        }
                        let baseSeriesPoints: [StudioAudioGraphPoint] = pace.points.map { pt in
                            StudioAudioGraphPoint(
                                label: String(format: "%02d:00", pt.id),
                                value: pt.baselineCumulativeSeconds / 60.0
                            )
                        }
                        return .duration(
                            StudioDurationSeriesAudioGraph(
                                title: L10n.tr("today.pace.title"),
                                summary: "\(duration(pace.todayElapsedSeconds)), \(L10n.tr("today.pace.typical_range")) \(nowRangeText)",
                                xAxisTitle: L10n.tr("dial.title"),
                                seriesName: L10n.tr("today.pace.today_cum"),
                                points: todaySeriesPoints,
                                secondarySeriesName: L10n.tr("today.pace.typical_range"),
                                secondaryPoints: baseSeriesPoints,
                                isContinuous: true
                            )
                        )
                    })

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

                    HStack(spacing: 14) {
                        HStack(spacing: 5) {
                            Capsule()
                                .fill(isDark ? Palette.accentBright : Palette.accent)
                                .frame(width: 14, height: 2.5)
                            Text(L10n.tr("today.pace.today_cum"))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Palette.muted)
                        }
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(Palette.teal.opacity(isDark ? 0.34 : 0.24))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .strokeBorder(Palette.teal.opacity(0.65), lineWidth: 0.7)
                                }
                                .frame(width: 14, height: 8)
                            Text(L10n.tr("today.pace.typical_range"))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Palette.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityHidden(true)
                }
            } else {
                Text(L10n.tr("today.pace.baseline.none"))
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .padding(.vertical, 6)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today-pace-card")
        .onChange(of: date) { _, _ in
            scrubbedPaceHour = nil
            isScrubbingPace = false
        }
        .task(id: date) {
            if reduceMotion {
                paceRevealProgress = 1
            } else {
                paceRevealProgress = 0
                withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 0.72)) {
                    paceRevealProgress = 1
                }
            }
        }
    }
}

// MARK: - Today Circadian Cumulative Trajectory Canvas

private struct TodayPaceTrajectoryCanvas: View, Animatable {
    let pace: TodayPaceComparison
    let scrubbedHour: Double?
    var revealProgress: Double
    let isDark: Bool
    let accent: Color
    let accentBright: Color
    let teal: Color
    let amber: Color
    let hairline: Color

    var animatableData: Double {
        get { revealProgress }
        set { revealProgress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let left: CGFloat = 4
            let right: CGFloat = 4
            let top: CGFloat = 10
            let bottom: CGFloat = 8
            let plotW = max(1, size.width - left - right)
            let plotH = max(1, size.height - top - bottom)
            let clampedReveal = min(max(revealProgress, 0), 1)

            let maxToday = pace.todayElapsedSeconds
            let maxBase = max(pace.baselineFullDayHighSeconds, pace.baselineFullDaySeconds)
            let peakY = max(max(maxToday, maxBase) * 1.08, 600.0)

            func pointAt(hourX: Double, seconds: Double) -> CGPoint {
                let x = left + CGFloat(min(max(hourX / 24.0, 0), 1)) * plotW
                let yFrac = CGFloat(min(max(seconds / peakY, 0), 1))
                let y = top + plotH * (1.0 - yFrac)
                return CGPoint(x: x, y: y)
            }

            // 1. Subtle 6h vertical guides & baseline hairline (grounded from Frame 0)
            var guides = Path()
            for hr in [0.0, 6.0, 12.0, 18.0, 24.0] {
                let gx = left + CGFloat(hr / 24.0) * plotW
                guides.move(to: CGPoint(x: gx, y: top))
                guides.addLine(to: CGPoint(x: gx, y: top + plotH))
            }
            guides.move(to: CGPoint(x: left, y: top + plotH))
            guides.addLine(to: CGPoint(x: left + plotW, y: top + plotH))
            context.stroke(guides, with: .color(hairline), lineWidth: 0.6)

            // 2 & 3. Typical Baseline Band + Today Cumulative Curve swept left-to-right
            var lastPoint = pointAt(hourX: 0, seconds: 0)
            if clampedReveal > 0.001 {
                let revealMaxX = left + plotW * CGFloat(clampedReveal) + (clampedReveal >= 0.999 ? right : 2)
                let revealClip = Path(CGRect(x: 0, y: 0, width: revealMaxX, height: size.height))

                // Typical Baseline Range Band (P25–P75) + P50 Median Dashed Guide
                let hasSpread = pace.points.contains {
                    $0.baselineHighCumulativeSeconds - $0.baselineLowCumulativeSeconds >= 1.0
                }
                var upperLine = Path()
                var lowerLine = Path()
                var medianLine = Path()
                var bandFill = Path()

                for (idx, pt) in pace.points.enumerated() {
                    let pHigh = pointAt(hourX: Double(pt.id), seconds: pt.baselineHighCumulativeSeconds)
                    let pMed = pointAt(hourX: Double(pt.id), seconds: pt.baselineCumulativeSeconds)
                    let pLow = pointAt(hourX: Double(pt.id), seconds: pt.baselineLowCumulativeSeconds)
                    if idx == 0 {
                        upperLine.move(to: pHigh)
                        lowerLine.move(to: pLow)
                        medianLine.move(to: pMed)
                        bandFill.move(to: pHigh)
                    } else {
                        upperLine.addLine(to: pHigh)
                        lowerLine.addLine(to: pLow)
                        medianLine.addLine(to: pMed)
                        bandFill.addLine(to: pHigh)
                    }
                }

                // Today Cumulative Curve strictly up to nowHourPosition
                var todayLine = Path()
                var todayArea = Path()
                todayLine.move(to: lastPoint)
                todayArea.move(to: CGPoint(x: lastPoint.x, y: top + plotH))
                todayArea.addLine(to: lastPoint)

                for pt in pace.points where pt.id > 0 {
                    if Double(pt.id) <= pace.nowHourPosition + 0.0001, let cum = pt.todayCumulativeSeconds {
                        let p = pointAt(hourX: Double(pt.id), seconds: cum)
                        todayLine.addLine(to: p)
                        todayArea.addLine(to: p)
                        lastPoint = p
                    }
                }
                if pace.nowHourPosition > floor(pace.nowHourPosition) + 0.001 || pace.nowHourPosition == 0 {
                    let liveP = pointAt(hourX: pace.nowHourPosition, seconds: pace.todayElapsedSeconds)
                    todayLine.addLine(to: liveP)
                    todayArea.addLine(to: liveP)
                    lastPoint = liveP
                }
                todayArea.addLine(to: CGPoint(x: lastPoint.x, y: top + plotH))
                todayArea.closeSubpath()

                // Zero-offscreen direct clip (avoids allocating a transparency render target at 120Hz)
                do {
                    var layer = context
                    layer.clip(to: revealClip)

                    if hasSpread {
                        for pt in pace.points.reversed() {
                            let pLow = pointAt(hourX: Double(pt.id), seconds: pt.baselineLowCumulativeSeconds)
                            bandFill.addLine(to: pLow)
                        }
                        bandFill.closeSubpath()
                        layer.fill(bandFill, with: .color(teal.opacity(isDark ? 0.20 : 0.14)))
                        layer.stroke(
                            upperLine,
                            with: .color(teal.opacity(isDark ? 0.44 : 0.36)),
                            style: StrokeStyle(lineWidth: 1.0, lineCap: .round, lineJoin: .round)
                        )
                        layer.stroke(
                            lowerLine,
                            with: .color(teal.opacity(isDark ? 0.36 : 0.28)),
                            style: StrokeStyle(lineWidth: 1.0, lineCap: .round, lineJoin: .round)
                        )
                        layer.stroke(
                            medianLine,
                            with: .color(teal.opacity(isDark ? 0.78 : 0.70)),
                            style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round, dash: [4.0, 3.5])
                        )
                    } else {
                        var fallbackFill = medianLine
                        fallbackFill.addLine(to: CGPoint(x: left + plotW, y: top + plotH))
                        fallbackFill.addLine(to: CGPoint(x: left, y: top + plotH))
                        fallbackFill.closeSubpath()
                        layer.fill(fallbackFill, with: .color(teal.opacity(isDark ? 0.08 : 0.06)))
                        layer.stroke(
                            medianLine,
                            with: .color(teal.opacity(0.85)),
                            style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round, dash: [4.5, 3.5])
                        )
                    }

                    layer.fill(
                        todayArea,
                        with: .linearGradient(
                            Gradient(colors: [accent.opacity(isDark ? 0.24 : 0.16), accent.opacity(0.02)]),
                            startPoint: CGPoint(x: left, y: top),
                            endPoint: CGPoint(x: left, y: top + plotH)
                        )
                    )
                    layer.stroke(
                        todayLine,
                        with: .color(isDark ? accentBright : accent),
                        style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)
                    )
                }

                // 4. Live Solar Amber Anchor Bead (<5% warm touch) blooms right as sweep reaches now
                let nowFrac = min(max(pace.nowHourPosition / 24.0, 0), 1)
                let beadT = min(max((clampedReveal - max(0, nowFrac - 0.04)) / 0.16, 0), 1)
                let beadScale = CGFloat(1.0 - pow(1.0 - beadT, 2))
                if beadScale > 0.01 {
                    let haloR = 8.0 * beadScale
                    let coreR = 4.2 * beadScale
                    context.fill(
                        Path(ellipseIn: CGRect(x: lastPoint.x - haloR, y: lastPoint.y - haloR, width: haloR * 2, height: haloR * 2)),
                        with: .color(amber.opacity(0.24 * Double(beadScale)))
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: lastPoint.x - coreR, y: lastPoint.y - coreR, width: coreR * 2, height: coreR * 2)),
                        with: .color(amber.opacity(Double(beadScale)))
                    )
                }
            }

            // 5. Active Scrubber Vertical Reticle & Range Span Anchors
            if let hr = scrubbedHour {
                let sx = left + CGFloat(min(max(hr / 24.0, 0), 1)) * plotW
                var ret = Path()
                ret.move(to: CGPoint(x: sx, y: top))
                ret.addLine(to: CGPoint(x: sx, y: top + plotH))
                context.stroke(ret, with: .color(amber.opacity(0.75)), lineWidth: 1.2)

                let lowP = pointAt(hourX: hr, seconds: pace.interpolatedBaselineLowSeconds(atHourPosition: hr))
                let highP = pointAt(hourX: hr, seconds: pace.interpolatedBaselineHighSeconds(atHourPosition: hr))
                if abs(lowP.y - highP.y) >= 2.0 {
                    var span = Path()
                    span.move(to: highP)
                    span.addLine(to: lowP)
                    context.stroke(span, with: .color(teal.opacity(0.92)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                    context.fill(Path(ellipseIn: CGRect(x: highP.x - 2.8, y: highP.y - 2.8, width: 5.6, height: 5.6)), with: .color(teal))
                    context.fill(Path(ellipseIn: CGRect(x: lowP.x - 2.8, y: lowP.y - 2.8, width: 5.6, height: 5.6)), with: .color(teal))
                } else {
                    let bp = pointAt(hourX: hr, seconds: pace.interpolatedBaselineSeconds(atHourPosition: hr))
                    context.fill(
                        Path(ellipseIn: CGRect(x: bp.x - 3.5, y: bp.y - 3.5, width: 7, height: 7)),
                        with: .color(teal)
                    )
                }

                if let tSec = pace.interpolatedTodaySeconds(atHourPosition: hr) {
                    let tp = pointAt(hourX: hr, seconds: tSec)
                    context.fill(
                        Path(ellipseIn: CGRect(x: tp.x - 4, y: tp.y - 4, width: 8, height: 8)),
                        with: .color(isDark ? accentBright : accent)
                    )
                }
            }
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
