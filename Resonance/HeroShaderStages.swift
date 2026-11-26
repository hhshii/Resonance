import SwiftUI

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0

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
                VStack(alignment: .leading, spacing: 5) {
                    Text(L10n.tr("hero.total_listening"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)

                    heroDurationText(size: 40, showMinutes: true)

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

        let volumeValue = m.averageDecibels ?? "—"
        let volumeDetail: String? = m.hasVolume
            ? "\(L10n.tr("hero.under_80db")) \(L10n.sharePercent(m.under80Ratio, maxFractionDigits: 0))"
            : nil

        let peakValue = m.peakDay.map { duration($0.seconds) } ?? "—"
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
                    value: daysValue,
                    valueSuffix: daysValueSuffix,
                    detail: daysDetail
                )
                EditorialRule()
                flatMetricCell(
                    icon: "speaker.wave.2.fill",
                    tint: Palette.teal,
                    label: L10n.tr("hero.avg_volume"),
                    value: volumeValue,
                    detail: volumeDetail
                )
                EditorialRule()
                flatMetricCell(
                    icon: "flame.fill",
                    tint: Palette.amber,
                    label: L10n.tr("rhythm.peak_day"),
                    value: peakValue,
                    detail: peakDetail
                )
                EditorialRule()
                flatMetricCell(
                    icon: "headphones",
                    tint: Palette.accentBright,
                    label: L10n.tr("hero.top_headphone"),
                    value: topValue,
                    detail: topDetail
                )
            }
        } else {
            VStack(spacing: 13) {
                HStack(alignment: .top, spacing: 0) {
                    flatMetricCell(
                        icon: "calendar",
                        tint: Palette.accent,
                        label: L10n.tr("hero.listening_days"),
                        value: daysValue,
                        valueSuffix: daysValueSuffix,
                        detail: daysDetail
                    )
                    .padding(.trailing, 12)

                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(width: 0.6)
                        .padding(.vertical, 2)

                    flatMetricCell(
                        icon: "speaker.wave.2.fill",
                        tint: Palette.teal,
                        label: L10n.tr("hero.avg_volume"),
                        value: volumeValue,
                        detail: volumeDetail
                    )
                    .padding(.leading, 14)
                }

                EditorialRule()

                HStack(alignment: .top, spacing: 0) {
                    flatMetricCell(
                        icon: "flame.fill",
                        tint: Palette.amber,
                        label: L10n.tr("rhythm.peak_day"),
                        value: peakValue,
                        detail: peakDetail
                    )
                    .padding(.trailing, 12)

                    Rectangle()
                        .fill(Palette.hairline)
                        .frame(width: 0.6)
                        .padding(.vertical, 2)

                    flatMetricCell(
                        icon: "headphones",
                        tint: Palette.accentBright,
                        label: L10n.tr("hero.top_headphone"),
                        value: topValue,
                        detail: topDetail
                    )
                    .padding(.leading, 14)
                }
            }
        }
    }

    private func flatMetricCell(
        icon: String,
        tint: Color,
        label: String,
        value: String,
        valueSuffix: String? = nil,
        detail: String?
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

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.snappy, value: value)
                if let valueSuffix, !valueSuffix.isEmpty {
                    Text(valueSuffix)
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                }
            }
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .minimumScaleFactor(0.74)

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

    @ViewBuilder
    private func heroDurationText(size: CGFloat, showMinutes: Bool) -> some View {
        let seconds = report.seconds
        let totalMinutes = Int(seconds / 60)
        let scaledSize = min(size * max(0.85, heroScale), size * 1.35)
        if seconds >= 3600 && !typeSize.isAccessibilitySize {
            let h = totalMinutes / 60
            let m = totalMinutes % 60
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(h.formatted())
                    .font(.system(size: scaledSize, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText(value: Double(h)))
                Text(L10n.tr("unit.hour"))
                    .font(.system(size: max(12, scaledSize * 0.42), weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
                if showMinutes && m > 0 {
                    Text(String(format: "%02d", m))
                        .font(.system(size: scaledSize * 0.72, weight: .bold, design: .rounded))
                        .tracking(-0.6)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText(value: Double(m)))
                        .padding(.leading, 2)
                    Text(L10n.tr("unit.minute_short"))
                        .font(.system(size: max(12, scaledSize * 0.42), weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.muted)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.70)
            .animation(reduceMotion ? nil : Motion.snappy, value: totalMinutes)
        } else {
            Text(duration(seconds))
                .font(.system(size: max(22, scaledSize * 0.78), weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .contentTransition(.numericText(value: seconds))
                .animation(reduceMotion ? nil : Motion.snappy, value: seconds)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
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
    @Environment(\.appThemeColor) private var themeColor

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = themeColor.stageSpotlight(scheme: isDark ? .dark : .light)

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.36) },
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
