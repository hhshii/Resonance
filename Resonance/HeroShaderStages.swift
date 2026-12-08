import SwiftUI

// MARK: - Apple HIG Health-Style Metric Typography (Unified 4-Tier Scale)

enum MetricTypographyStyle {
    case hero, display, bento, compact

    private var spec: (digit: CGFloat, unit: CGFloat, tracking: CGFloat, unitGap: CGFloat, pairGap: CGFloat) {
        switch self {
        case .hero: (36, 16, -0.8, 3, 6)
        case .display: (28, 14, -0.6, 2.5, 5)
        case .bento: (24, 13, -0.45, 2.5, 4.5)
        case .compact: (20, 12, -0.3, 2, 4)
        }
    }

    var baseDigitSize: CGFloat { spec.digit }
    var baseUnitSize: CGFloat { spec.unit }
    var tracking: CGFloat { spec.tracking }
    var unitSpacing: CGFloat { spec.unitGap }
    var pairSpacing: CGFloat { spec.pairGap }
}

private struct MetricScaleScope<Content: View>: View {
    let style: MetricTypographyStyle
    @ViewBuilder let content: (CGFloat, CGFloat) -> Content

    @ScaledMetric(relativeTo: .largeTitle) private var heroScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title) private var displayScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title2) private var bentoScale: CGFloat = 1.0
    @ScaledMetric(relativeTo: .title3) private var compactScale: CGFloat = 1.0

    var body: some View {
        let raw = switch style {
        case .hero: heroScale
        case .display: displayScale
        case .bento: bentoScale
        case .compact: compactScale
        }
        let factor = min(max(raw, 0.88), 1.32)
        content(style.baseDigitSize * factor, style.baseUnitSize * factor)
    }
}

private func metricDigitText(_ text: String, size: CGFloat, style: MetricTypographyStyle, color: Color, numericValue: Double? = nil) -> some View {
    Text(text)
        .font(.system(size: size, weight: .bold, design: .rounded))
        .tracking(style.tracking).monospacedDigit().foregroundStyle(color)
        .contentTransition(numericValue.map { ContentTransition.numericText(value: $0) } ?? .numericText())
}

private func metricUnitText(_ unit: String, size: CGFloat) -> some View {
    Text(unit).font(.system(size: size, weight: .semibold, design: .rounded)).foregroundStyle(Palette.muted)
}

struct MetricDurationText: View {
    let seconds: Double
    let style: MetricTypographyStyle
    var showMinutes: Bool = true
    var digitColor: Color = .primary

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        let _ = locale
        MetricScaleScope(style: style) { digitSize, unitSize in
            Group {
                if typeSize.isAccessibilitySize || seconds < 60 {
                    if !typeSize.isAccessibilitySize && seconds >= 1 && seconds < 60 {
                        let secInt = Int(seconds)
                        let unitStr = L10n.fmt("duration.seconds_fmt", secInt)
                            .replacingOccurrences(of: secInt.formatted(), with: "")
                            .replacingOccurrences(of: "\(secInt)", with: "")
                            .trimmingCharacters(in: .whitespaces)
                        MetricNumberUnitText(number: secInt.formatted(), unit: unitStr, style: style, digitColor: digitColor)
                    } else if !typeSize.isAccessibilitySize && seconds <= 0 {
                        MetricNumberUnitText(number: 0.formatted(), unit: L10n.tr("unit.minutes_label"), style: style, digitColor: digitColor)
                    } else {
                        metricDigitText(L10n.duration(seconds), size: digitSize * 0.84, style: style, color: digitColor, numericValue: seconds)
                            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.74)
                            .animation(reduceMotion ? nil : Motion.snappy, value: seconds)
                    }
                } else {
                    let totalMinutes = L10n.ceilingMinutes(for: seconds)
                    if totalMinutes >= 60 {
                        let h = totalMinutes / 60
                        let m = totalMinutes % 60
                        HStack(alignment: .firstTextBaseline, spacing: style.unitSpacing) {
                            metricDigitText(h.formatted(), size: digitSize, style: style, color: digitColor, numericValue: Double(h))
                            metricUnitText(L10n.tr("unit.hour"), size: unitSize)
                            if showMinutes && m > 0 {
                                metricDigitText(m.formatted(), size: digitSize, style: style, color: digitColor, numericValue: Double(m))
                                    .padding(.leading, max(1, style.pairSpacing - style.unitSpacing))
                                metricUnitText(L10n.tr("unit.minute_short"), size: unitSize)
                            }
                        }
                        .lineLimit(1).minimumScaleFactor(0.70)
                        .animation(reduceMotion ? nil : Motion.snappy, value: totalMinutes)
                    } else {
                        MetricNumberUnitText(number: totalMinutes.formatted(), unit: L10n.tr("unit.minutes_label"), style: style, digitColor: digitColor)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.duration(seconds))
        }
    }
}

struct MetricNumberUnitText: View {
    let number: String
    let unit: String
    let style: MetricTypographyStyle
    var digitColor: Color = .primary

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        MetricScaleScope(style: style) { digitSize, unitSize in
            HStack(alignment: .firstTextBaseline, spacing: style.unitSpacing) {
                metricDigitText(number, size: digitSize, style: style, color: digitColor)
                if !unit.isEmpty { metricUnitText(unit, size: unitSize) }
            }
            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.72)
            .animation(reduceMotion ? nil : Motion.snappy, value: number)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(unit.isEmpty ? number : "\(number) \(unit)")
        }
    }
}

// MARK: - Shared Hero Metric Grid & Badge Primitives

private struct AdaptiveMetricPairRow<First: View, Second: View>: View {
    var spacing: CGFloat = 13
    @ViewBuilder let first: () -> First
    @ViewBuilder let second: () -> Second
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: spacing) {
                first()
                EditorialRule()
                second()
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                first().padding(.trailing, 12)
                Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)
                second().padding(.leading, 14)
            }
        }
    }
}

private struct HeroMetricCell<ValueContent: View>: View {
    let icon: String
    let tint: Color
    let label: String
    var detail: String? = nil
    var wrapLabelInA11y: Bool = false
    @ViewBuilder let valueContent: () -> ValueContent
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.caption2.weight(.bold)).foregroundStyle(tint).accessibilityHidden(true)
                Text(label).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                    .lineLimit(wrapLabelInA11y && typeSize.isAccessibilitySize ? nil : 1)
            }
            valueContent()
            if let detail, !detail.isEmpty {
                Text(detail).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.84)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    func studioPillBadge(foreground: Color = .primary, background: Color, weight: Font.Weight = .semibold) -> some View {
        font(.caption2.weight(weight)).monospacedDigit().foregroundStyle(foreground)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(background, in: Capsule())
    }
}

private extension PaceState {
    var accentColor: Color {
        switch self {
        case .quieter, .steady: Palette.teal
        case .busier: Palette.accent
        case .noBaseline: Palette.muted
        }
    }

    var badgeLabel: String? {
        switch self {
        case .busier: L10n.tr("today.pace.state.busier")
        case .quieter: L10n.tr("today.pace.state.quieter")
        case .steady: L10n.tr("today.pace.state.steady")
        case .noBaseline: nil
        }
    }
}

// MARK: - Unified Flat-Metrics Overview Hero Card

struct AllHeadphonesLiquidHeroCard: View {
    let report: ListeningReport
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

    private var isDark: Bool { scheme == .dark }

    private var totalEquivalentHint: String? {
        let totalHours = Int(report.seconds / 3600)
        if totalHours >= 24 {
            let fullDays = totalHours / 24
            let remHours = totalHours % 24
            return remHours > 0 ? L10n.fmt("hero.equiv_days_hours", fullDays, remHours) : L10n.fmt("hero.equiv_full_days", fullDays)
        }
        return report.sessions > 0 ? L10n.fmt("hero.total_sessions_fmt", report.sessions.formatted()) : nil
    }

    var body: some View {
        let _ = locale
        let recentDurations = report.days.suffix(14).map(\.seconds)

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    heroHeader
                    MetricDurationText(seconds: report.seconds, style: .hero)
                    if let hint = totalEquivalentHint {
                        Text(hint).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(heroAccessibilitySummary)
                .accessibilityIdentifier("overview-total-duration")

                if !typeSize.isAccessibilitySize && recentDurations.count > 1 {
                    HeroRecentDurationBars(durations: recentDurations)
                        .frame(width: 78, height: 38).padding(.bottom, 3).accessibilityHidden(true)
                }
            }

            EditorialRule()
            flatMetricsGrid
            if fillsHeight { Spacer(minLength: 0) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .modifier(HeroCardChrome(isDark: isDark, spotlightKind: selectedHeadphone?.visualKind))
    }

    @ViewBuilder
    private var heroHeader: some View {
        if let hp = selectedHeadphone {
            let allCatalog = devices.map(\.headphone)
            let hpName = allCatalog.isEmpty ? hp.localizedName : hp.shortDisambiguatedName(among: allCatalog)
            let headerContent = HStack(spacing: 10) {
                HardwareProductView(kind: hp.visualKind, assetName: hp.productAssetName, size: 42)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hpName).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1).truncationMode(.tail)
                    Text(hp.displaySubtitle ?? L10n.tr("hero.total_listening"))
                        .font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted).lineLimit(1)
                }
                if scopedDevice != nil, onInspectScopedDevice != nil {
                    Image(systemName: "chevron.forward").font(.caption2.weight(.bold)).foregroundStyle(Palette.accent)
                }
            }
            if let targetDevice = scopedDevice, let inspect = onInspectScopedDevice {
                Button {
                    TactileEngine.shared.shockwavePulse()
                    inspect(targetDevice, .overviewScoped(targetDevice.id))
                } label: {
                    headerContent.padding(.trailing, 4).contentShape(Rectangle())
                }
                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
                .matchedDeviceZoomSource(origin: .overviewScoped(targetDevice.id), cornerRadius: 16, namespace: deviceZoomNamespace, surfaceColor: Palette.surface)
            } else {
                headerContent
            }
        } else {
            HStack(spacing: 6) {
                Image(systemName: "waveform").font(.caption.weight(.bold)).foregroundStyle(Palette.accent).accessibilityHidden(true)
                Text(L10n.tr("hero.total_listening")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1).truncationMode(.middle)
            }
        }
    }

    private var flatMetricsGrid: some View {
        let activeRatio = min(max(report.insights.activeDayRatio, 0), 1)
        let under80Ratio = report.decibels != nil ? min(max(1.0 - report.loudShare, 0), 1) : 0
        let peakDay = report.insights.peak.flatMap { $0.seconds > 0 ? $0 : nil }
        let topDevice = totalDevicesSeconds > 0 ? devices.first : nil
        let topShare = topDevice.map { min(max($0.seconds / totalDevicesSeconds, 0), 1) } ?? 0
        let shareStr = L10n.fmt("hero.share_fmt", L10n.sharePercent(topShare, maxFractionDigits: 0))

        let daysDetail = "\(L10n.tr("poster.dna.attendance")) \(L10n.sharePercent(activeRatio, maxFractionDigits: 0))"
        let volumeNumber = report.decibels.map { "\(Int($0.rounded()))" }
        let volumeDetail = report.decibels != nil ? "\(L10n.tr("hero.under_80db")) \(L10n.sharePercent(under80Ratio, maxFractionDigits: 0))" : nil
        let topDetail: String? = topDevice == nil ? nil : (devices.count > 1 ? "\(shareStr) · \(L10n.fmt("hero.swipe_hint_fmt", devices.count))" : shareStr)
        let scopedDetail = report.sessions > 0 ? "\(shareStr) · \(L10n.sessions(report.sessions))" : shareStr

        return VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 12 : 13) {
            AdaptiveMetricPairRow(spacing: 12) {
                HeroMetricCell(icon: "calendar", tint: Palette.accent, label: L10n.tr("hero.listening_days"), detail: daysDetail) {
                    MetricNumberUnitText(number: report.insights.activeDays.formatted(), unit: L10n.fmt("hero.of_total_days_fmt", report.insights.totalDays.formatted()), style: .compact)
                }
            } second: {
                HeroMetricCell(icon: "speaker.wave.2.fill", tint: (report.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal, label: L10n.tr("hero.avg_volume"), detail: volumeDetail) {
                    if let volumeNumber { MetricNumberUnitText(number: volumeNumber, unit: "dB", style: .compact) }
                    else { compactTextValue("—") }
                }
            }

            EditorialRule()

            AdaptiveMetricPairRow(spacing: 12) {
                HeroMetricCell(icon: "flame.fill", tint: Palette.amber, label: L10n.tr("rhythm.peak_day"), detail: peakDay.map { L10n.dateYMAbbrD($0.date) }) {
                    if let peakDay { MetricDurationText(seconds: peakDay.seconds, style: .compact) }
                    else { compactTextValue("—") }
                }
            } second: {
                if selectedHeadphone != nil {
                    HeroMetricCell(icon: "waveform.path", tint: Palette.accentBright, label: L10n.tr("rhythm.longest_session"), detail: scopedDetail) {
                        if report.longest > 0 { MetricDurationText(seconds: report.longest, style: .compact) }
                        else { compactTextValue("—") }
                    }
                } else {
                    HeroMetricCell(icon: "headphones", tint: Palette.accentBright, label: L10n.tr("hero.top_headphone"), detail: topDetail) {
                        compactTextValue(topDevice?.headphone.localizedName ?? "—")
                    }
                }
            }
        }
    }

    private func compactTextValue(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 19, weight: .bold, design: .rounded)).tracking(-0.3).monospacedDigit()
            .foregroundStyle(.primary).lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            .allowsTightening(true).minimumScaleFactor(0.74).truncationMode(.tail)
    }

    private var heroAccessibilitySummary: String {
        var parts = [L10n.fmt("hero.a11y_total_fmt", duration(report.seconds))]
        if let hint = totalEquivalentHint { parts.append(hint) }
        parts.append("\(L10n.tr("hero.listening_days")) \(L10n.days(report.insights.activeDays))")
        if let db = report.decibels { parts.append("\(L10n.tr("hero.avg_volume")) \(Int(db.rounded())) dB") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Subtle Data-Driven 24h Acoustic Micro Waveform & Surface Chrome

private struct HeroRecentDurationBars: View {
    let durations: [Double]

    var body: some View {
        Canvas { context, size in
            guard let peak = durations.max(), peak > 0 else { return }
            let gap: CGFloat = 2
            let width = (size.width - gap * CGFloat(durations.count - 1)) / CGFloat(durations.count)
            for (index, seconds) in durations.enumerated() {
                let ratio = seconds / peak
                let height = max(3, size.height * ratio)
                let bar = CGRect(x: CGFloat(index) * (width + gap), y: size.height - height, width: width, height: height)
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2), with: .color(Palette.accent.opacity(0.15 + ratio * 0.81)))
            }
        }
    }
}

private struct HeroCardChrome: ViewModifier {
    let isDark: Bool
    var spotlightKind: HeadphoneVisualKind? = nil
    @Environment(\.appThemeColor) private var themeColor

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let resolvedScheme: ColorScheme = isDark ? .dark : .light
        let spotlight = spotlightKind
            .map { Palette.stageSpotlight(for: $0, scheme: resolvedScheme).map { $0.opacity(0.55) } }
            ?? themeColor.stageSpotlight(scheme: resolvedScheme).map { $0.opacity(0.36) }

        ZStack(alignment: .top) {
            RadialGradient(colors: spotlight, center: UnitPoint(x: 0.82, y: 0.14), startRadius: 10, endRadius: 240).clipShape(shape)
            content
        }
        .background { shape.fill(Palette.surface).shadow(color: Color.black.opacity(isDark ? 0.30 : 0.065), radius: 18, x: 0, y: 7) }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: isDark ? [Color.white.opacity(0.18), Color.white.opacity(0.05)] : [Color.white.opacity(0.96), Color.black.opacity(0.06)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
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

    private var isDark: Bool { scheme == .dark }
    private var todayHours: [Double] { summary.hourlySeconds.count == 24 ? summary.hourlySeconds : Array(repeating: 0.0, count: 24) }
    private var hasHourlyData: Bool { todayHours.contains(where: { $0 > 0 }) }
    private var hourlyPlotHeight: CGFloat {
        verticalSizeClass == .compact ? 108 : (horizontalSizeClass == .regular && verticalSizeClass == .regular ? 146 : 118)
    }
    private var skeletonBaseColor: Color { isDark ? Color.white.opacity(0.14) : Color.primary.opacity(0.11) }
    private var skeletonSoftColor: Color { isDark ? Color.white.opacity(0.09) : Color.primary.opacity(0.075) }
    private var skeletonHighlightColor: Color { isDark ? Color.white.opacity(0.20) : Color.white.opacity(0.78) }
    private var peakHourIndex: Int? {
        let hours = todayHours
        return hours.indices.max(by: { hours[$0] < hours[$1] }).flatMap { hours[$0] > 0 ? $0 : nil }
    }

    private func skeletonRect(width: CGFloat? = nil, height: CGFloat, cornerRadius: CGFloat = 6, soft: Bool = false) -> some View {
        SkeletonShimmerBox(
            base: soft ? skeletonSoftColor : skeletonBaseColor, highlight: skeletonHighlightColor,
            phase: shimmerPhase, animated: isDetailsLoading && !reduceMotion, cornerRadius: cornerRadius
        )
        .frame(width: width, height: height).accessibilityHidden(true)
    }

    private func skeletonPlaceholder(
        _ sample: String, font: Font, width: CGFloat, height: CGFloat,
        cornerRadius: CGFloat = 5, alignment: Alignment = .leading,
        soft: Bool = false, capsule: Bool = false, hPad: CGFloat = 0, vPad: CGFloat = 0
    ) -> some View {
        Text(sample).font(font).monospacedDigit().lineLimit(1)
            .padding(.horizontal, hPad).padding(.vertical, vPad).hidden()
            .overlay(alignment: alignment) {
                skeletonRect(width: width, height: height, cornerRadius: capsule ? height / 2 : cornerRadius, soft: soft)
            }
    }

    private func resolvedHeadphone(id: String, fallbackName: String) -> Headphones {
        allHeadphones.first(where: { $0.id == id }) ?? Headphones(id: id, name: fallbackName, visualKind: .unknown)
    }

    private func colorForDevice(_ deviceID: String, in devices: [ListeningDayDeviceUsage]) -> Color {
        Palette.rankColor(devices.firstIndex(where: { $0.deviceID == deviceID }) ?? 0)
    }

    private func formatTimeLabel(_ date: Date, dayInterval: DateInterval) -> String {
        if abs(date.timeIntervalSince(dayInterval.end)) < 1 { return "24:00" }
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        if let h = comps.hour, let m = comps.minute { return String(format: "%02d:%02d", h, m) }
        return L10n.timeHM(date)
    }

    private func formatSessionRange(_ start: Date, _ end: Date, dayInterval: DateInterval) -> String {
        "\(formatTimeLabel(start, dayInterval: dayInterval))–\(formatTimeLabel(end, dayInterval: dayInterval))"
    }

    var body: some View {
        let _ = locale
        let devices = summary.breakdown?.devices ?? []
        let activeFilterID = selectedDeviceID.flatMap { sel in devices.contains(where: { $0.deviceID == sel }) ? sel : nil }
        let allSessions = summary.breakdown?.sessions ?? []
        let filteredSessions = activeFilterID.map { id in allSessions.filter { $0.deviceID == id } } ?? allSessions
        let dayInterval = summary.breakdown?.dayInterval ?? calendar.dateInterval(of: .day, for: summary.date) ?? DateInterval(start: summary.date, duration: 86400)
        let deviceSum = summary.breakdown?.deviceSumSeconds ?? 0

        AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
            todayHeroCard(fillsHeight: ctx.isWideUnfolded)
                .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .leading)

            if isDetailsLoading && !hasHourlyData {
                todayHourlyLoadingCard(fillsHeight: ctx.isWideUnfolded)
                    .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)
            } else {
                OperableHourlyChart(
                    hours: todayHours, duration: duration, title: L10n.tr("chart.hourly_wave_title"),
                    fillsHeight: ctx.isWideUnfolded, fixedCeilingSeconds: 3600,
                    currentHour: calendar.isDateInToday(summary.date) ? calendar.component(.hour, from: .now) : nil,
                    externalFocusedHour: $focusedHourlyHour
                )
                .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .trailing)
            }

            TimelineView(.everyMinute) { context in
                TodayPaceTrajectoryCard(
                    date: summary.date, pace: summary.pace.advancing(to: context.date, calendar: calendar),
                    duration: duration, onScrubStart: { clearSessionFocus() }
                )
            }
            .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : .leading)

            todayDevicesCard(devices: devices, dayInterval: dayInterval, deviceSum: deviceSum)
                .dashboardColumn(.leading)

            todayTimelineCard(allSessions: allSessions, displayedSessions: filteredSessions, devices: devices, dayInterval: dayInterval)
                .dashboardColumn(.trailing)
        }
        .contentShape(Rectangle())
        .onTapGesture { clearSessionFocus() }
        .onAppear { syncShimmerAnimation() }
        .onDisappear { stopShimmerAnimation() }
        .onChange(of: isDetailsLoading && !reduceMotion && scenePhase == .active) { _, _ in syncShimmerAnimation() }
        .onChange(of: summary.date) { _, _ in
            selectedDeviceID = nil
            highlightedSessionID = nil
            focusedHourlyHour = nil
        }
        .onChange(of: focusedHourlyHour) { _, newHour in
            if newHour != nil, highlightedSessionID != nil { withAnimation(reduceMotion ? nil : Motion.snappy) { highlightedSessionID = nil } }
        }
        .onChange(of: highlightedSessionID) { _, newID in
            if newID != nil, focusedHourlyHour != nil { withAnimation(reduceMotion ? nil : Motion.snappy) { focusedHourlyHour = nil } }
        }
        .onChange(of: devices.map(\.deviceID)) { _, ids in
            if let sel = selectedDeviceID, !ids.contains(sel) { selectedDeviceID = nil }
        }
    }

    private func syncShimmerAnimation() {
        stopShimmerAnimation()
        guard isDetailsLoading && !reduceMotion && scenePhase == .active else { return }
        withAnimation(.linear(duration: 1.45).repeatForever(autoreverses: false)) { shimmerPhase = 1.8 }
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

    // MARK: - Today Hero Card

    private func todayHeroCard(fillsHeight: Bool) -> some View {
        let peak = peakHourIndex
        let dayDuration = max(1.0, calendar.dateInterval(of: .day, for: summary.date)?.duration ?? 86400.0)
        let dayShare = min(1.0, summary.seconds / dayDuration)
        let peakRangeText = peak.map { String(format: "%02d:00–%02d:00", $0, $0 + 1) } ?? "—"
        let showHeroSkeleton = isDetailsLoading && !summary.hasRecord

        return VStack(alignment: .leading, spacing: 16) {
            AccessibleHStack(alignment: .center, spacing: 6, vSpacing: 6) {
                Label {
                    Text(L10n.tr("widget.today.title")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                } icon: {
                    Image(systemName: "sun.max.fill").font(.caption.weight(.bold))
                        .foregroundStyle(summary.hasRecord ? Palette.amber : (isDetailsLoading ? Palette.amber.opacity(0.65) : Palette.muted))
                        .accessibilityHidden(true)
                }

                if !typeSize.isAccessibilitySize {
                    Text("·").font(.caption).foregroundStyle(Palette.subtleInk).accessibilityHidden(true)
                }

                Text(L10n.dateMDWeekday(summary.date))
                    .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).fixedSize(horizontal: false, vertical: true)

                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                if isDetailsLoading {
                    skeletonPlaceholder(L10n.sessions(2), font: .caption2.weight(.semibold), width: 44, height: 22, alignment: .center, capsule: true, hPad: 9, vPad: 4)
                        .accessibilityIdentifier("today-loading-badge")
                } else {
                    HStack(spacing: 6) {
                        if isSyncingLive {
                            ProgressView().controlSize(.mini).tint(Palette.muted).accessibilityLabel(L10n.tr("onboarding.loading"))
                        }
                        if summary.hasRecord && summary.sessions > 0 {
                            Text(L10n.sessions(summary.sessions))
                                .studioPillBadge(background: Palette.accent.opacity(isDark ? 0.18 : 0.11))
                        }
                    }
                }
            }
            .frame(minHeight: 22)

            if showHeroSkeleton {
                MetricDurationText(seconds: 5400, style: .hero).hidden()
                    .overlay(alignment: .leading) {
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            skeletonRect(width: 44, height: 34, cornerRadius: 9)
                            skeletonRect(width: 26, height: 15, cornerRadius: 5, soft: true)
                            skeletonRect(width: 58, height: 34, cornerRadius: 9)
                            skeletonRect(width: 22, height: 15, cornerRadius: 5, soft: true)
                        }
                    }
                    .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("onboarding.loading"))
                    .accessibilityIdentifier("today-loading-duration")
            } else if summary.hasRecord {
                MetricDurationText(seconds: summary.seconds, style: .hero)
                    .accessibilityElement(children: .ignore).accessibilityLabel(duration(summary.seconds))
                    .accessibilityIdentifier("today-total-duration")
            } else {
                Text(L10n.tr("today.card.empty_title"))
                    .font(.system(size: 30, weight: .bold, design: .rounded)).tracking(-0.5)
                    .foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.75)
                    .accessibilityIdentifier("today-total-duration")
            }

            EditorialRule()

            VStack(spacing: 13) {
                AdaptiveMetricPairRow {
                    TimelineView(.everyMinute) { context in
                        let pace = summary.pace.advancing(to: context.date, calendar: calendar)
                        let hasPace = pace.baselineKind != .none && pace.baselineFullDayHighSeconds > 0
                        let state = pace.state
                        let paceLabel = switch state {
                        case .busier: L10n.tr("today.pace.state.busier")
                        case .quieter: L10n.tr("today.pace.state.quieter")
                        case .steady, .noBaseline: L10n.tr("today.pace.metric_label")
                        }
                        todayMetricCell(
                            icon: hasPace ? "chart.line.uptrend.xyaxis" : "clock.fill",
                            tint: hasPace ? state.accentColor : Palette.accent,
                            label: hasPace ? paceLabel : L10n.tr("calendar.share_of_24h"),
                            value: hasPace
                                ? (state == .steady ? L10n.tr("today.pace.in_range") : duration(abs(pace.deltaFromRangeSeconds)))
                                : (summary.hasRecord ? L10n.sharePercent(dayShare) : "0%"),
                            isSkeleton: showHeroSkeleton, skeletonWidth: 74
                        )
                    }
                } second: {
                    todayMetricCell(
                        icon: "speaker.wave.2.fill", tint: (summary.decibels ?? 0) >= 80 ? Palette.volume : Palette.teal,
                        label: L10n.tr("hero.avg_volume"),
                        value: summary.decibels.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB" } ?? "—",
                        isSkeleton: showHeroSkeleton, skeletonWidth: 82
                    )
                }

                EditorialRule()

                AdaptiveMetricPairRow {
                    todayMetricCell(
                        icon: "flame.fill", tint: Palette.accent, label: L10n.tr("today.peak_hour"),
                        value: peakRangeText, isSkeleton: isDetailsLoading && peak == nil, skeletonWidth: 102
                    )
                } second: {
                    todayMetricCell(
                        icon: "headphones", tint: Palette.accent, label: L10n.tr("hero.top_headphone"),
                        value: summary.topDeviceName ?? "—", isSkeleton: isDetailsLoading && summary.topDeviceName == nil, skeletonWidth: 118
                    )
                }
            }

            if fillsHeight { Spacer(minLength: 0) }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    private func todayMetricCell(icon: String, tint: Color, label: String, value: String, isSkeleton: Bool = false, skeletonWidth: CGFloat = 78) -> some View {
        let valueFont: Font = typeSize.isAccessibilitySize ? .headline.weight(.bold) : .system(size: 19, weight: .bold, design: .rounded)
        return HeroMetricCell(icon: icon, tint: isSkeleton ? tint.opacity(0.45) : tint, label: label, wrapLabelInA11y: true) {
            if isSkeleton {
                Text("12:00–13:00").font(valueFont).tracking(-0.3).monospacedDigit()
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).hidden()
                    .overlay(alignment: .leading) { skeletonRect(width: skeletonWidth, height: 19, cornerRadius: 6) }
            } else {
                Text(value).font(valueFont).tracking(-0.3).monospacedDigit()
                    .foregroundStyle(value == "—" ? Palette.muted : .primary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).allowsTightening(true)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.74).truncationMode(.tail)
            }
        }
    }

    private func todayHourlyLoadingCard(fillsHeight: Bool) -> some View {
        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.tr("chart.hourly_wave_title")).font(.headline.weight(.semibold)).tracking(-0.2).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    skeletonPlaceholder(L10n.duration(3600), font: .title2.weight(.bold), width: 82, height: 22, cornerRadius: 7).fontDesign(.rounded)
                    skeletonPlaceholder("00:00–24:00", font: .caption.weight(.medium), width: 144, height: 12, soft: true)
                }
                Spacer()
                skeletonPlaceholder(L10n.fmt("chart.day_share_fmt", L10n.sharePercent(0.5)), font: .caption.weight(.semibold), width: 82, height: 22, alignment: .center, capsule: true, hPad: 10, vPad: 5)
            }

            if !typeSize.isAccessibilitySize {
                VStack(spacing: 6) {
                    Canvas { ctx, size in
                        let rows = 6, colStep = max(1, size.width - 44) / 24.0
                        let hGap = max(1.6, min(2.6, colStep * 0.21)), cellW = max(3.0, colStep - hGap)
                        let vGap = max(2.0, min(3.2, hGap + 0.4))
                        let cellH = min(max(3.0, (size.height - vGap * CGFloat(rows - 1)) / CGFloat(rows)), cellW * 1.24)
                        let totalGridH = cellH * CGFloat(rows) + vGap * CGFloat(rows - 1)
                        let gridBottom = max(0, (size.height - totalGridH) * 0.5) + totalGridH
                        let cornerR = max(1.6, min(3.0, min(cellW, cellH) * 0.27))
                        let litHeights = [0, 0, 0, 0, 0, 0, 0, 1, 2, 4, 3, 2, 3, 4, 2, 1, 2, 3, 2, 1, 2, 1, 0, 0]
                        for h in 0..<24 {
                            let x = CGFloat(h) * colStep
                            for r in 0..<rows {
                                let rect = CGRect(x: x, y: gridBottom - CGFloat(r + 1) * cellH - CGFloat(r) * vGap, width: cellW, height: cellH)
                                ctx.fill(Path(roundedRect: rect, cornerRadius: cornerR), with: .color(r < litHeights[h] ? skeletonBaseColor : skeletonSoftColor))
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)

                    HStack {
                        ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                            if hour > 0 { Spacer() }
                            Text(L10n.hourAxis(hour))
                        }
                    }
                    .padding(.trailing, 44).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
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
                    skeletonRect(width: 42, height: 42, cornerRadius: 21)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            skeletonPlaceholder("AirPods Max", font: .subheadline.weight(.semibold), width: idx == 0 ? 136 : 104, height: 14)
                            Spacer(minLength: 4)
                            skeletonPlaceholder("1h 54m", font: .subheadline.weight(.bold), width: idx == 0 ? 64 : 52, height: 14, alignment: .trailing)
                        }
                        skeletonRect(height: 4.5, cornerRadius: 2.25, soft: true)
                        HStack(spacing: 6) {
                            skeletonPlaceholder("11:14–13:08 · 1", font: .caption2, width: idx == 0 ? 116 : 92, height: 10, cornerRadius: 4, soft: true)
                            Spacer(minLength: 4)
                            skeletonPlaceholder("86.4%", font: .caption2.weight(.semibold), width: 38, height: 10, cornerRadius: 4, alignment: .trailing, soft: true)
                        }
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 12)
                if idx == 0 { EditorialRule().padding(.horizontal, 10) }
            }
        }
        .padding(.horizontal, -10).padding(.vertical, -2)
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("onboarding.loading"))
    }

    private func todaySkeletonSessionRows() -> some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { idx in
                HStack(spacing: 11) {
                    skeletonRect(width: 4, height: 28, cornerRadius: 2)
                    VStack(alignment: .leading, spacing: 2) {
                        skeletonPlaceholder("11:14–13:08", font: .subheadline.weight(.semibold), width: idx == 0 ? 102 : 88, height: 14)
                        skeletonPlaceholder("AirPods Max · 58 dB", font: .caption, width: idx == 0 ? 136 : 102, height: 11, cornerRadius: 4, soft: true)
                    }
                    Spacer(minLength: 6)
                    skeletonPlaceholder("1h 54m", font: .subheadline.weight(.bold), width: idx == 0 ? 58 : 48, height: 14, alignment: .trailing)
                }
                .padding(.vertical, 9)
                if idx == 0 { EditorialRule() }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("onboarding.loading"))
    }

    private func todayEmptyRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.caption.weight(.semibold)).foregroundStyle(Palette.subtleInk)
                .frame(width: 30, height: 30).background(Palette.innerWell, in: Circle()).accessibilityHidden(true)
            Text(text).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4).accessibilityElement(children: .combine)
    }

    // MARK: - Today Used Headphones Card

    private func todayDevicesCard(devices: [ListeningDayDeviceUsage], dayInterval: DateInterval, deviceSum: Double) -> some View {
        let canFilter = devices.count >= 2
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 12) {
            AccessibleHStack(alignment: .center, spacing: 8, vSpacing: 6) {
                Text(L10n.tr("calendar.day_devices_title")).font(.headline.weight(.semibold)).tracking(-0.2)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                if isDetailsLoading && devices.isEmpty {
                    skeletonPlaceholder(L10n.fmt("calendar.day_devices_count_fmt", 2), font: .caption2.weight(.semibold), width: 38, height: 20, alignment: .center, capsule: true, hPad: 9, vPad: 4)
                } else if canFilter {
                    let isFiltering = selectedDeviceID != nil
                    Button {
                        guard isFiltering else { return }
                        clearSessionFocus()
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.fluid) { selectedDeviceID = nil }
                    } label: {
                        Text(isFiltering ? L10n.tr("calendar.day_filter_all") : L10n.fmt("calendar.day_devices_count_fmt", devices.count))
                            .studioPillBadge(foreground: isFiltering ? Palette.accent : Palette.muted, background: isFiltering ? Palette.accent.opacity(0.11) : Palette.innerWell)
                    }
                    .buttonStyle(.plain).allowsHitTesting(isFiltering)
                }
            }
            .frame(minHeight: 22)

            if devices.isEmpty {
                if isDetailsLoading { todaySkeletonDeviceRows() }
                else { todayEmptyRow(icon: "headphones", text: L10n.tr("common.no_record")) }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(devices.enumerated()), id: \.element.id) { idx, usage in
                        let headphone = resolvedHeadphone(id: usage.deviceID, fallbackName: usage.deviceName)
                        let matchedDevice = allDevices.first(where: { $0.id == usage.deviceID })
                        let segColor = Palette.rankColor(idx)
                        let share = deviceSum > 0 ? usage.seconds / deviceSum : 1.0
                        let isSelected = selectedDeviceID == usage.deviceID
                        let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                        let spanLabel = formatSessionRange(usage.firstStart, usage.lastEnd, dayInterval: dayInterval)
                        let canInspectSingle = !canFilter && matchedDevice != nil && onInspectDevice != nil

                        HStack(spacing: 6) {
                            Button {
                                clearSessionFocus()
                                if canFilter {
                                    TactileEngine.shared.faderDetent(accent: !isSelected)
                                    withAnimation(reduceMotion ? nil : Motion.fluid) { selectedDeviceID = isSelected ? nil : usage.deviceID }
                                } else if let target = matchedDevice, let inspect = onInspectDevice {
                                    TactileEngine.shared.shockwavePulse()
                                    inspect(target, .todayRow(target.id))
                                }
                            } label: {
                                HStack(spacing: 11) {
                                    HardwareProductView(kind: headphone.visualKind, assetName: headphone.productAssetName, size: 42)
                                    VStack(alignment: .leading, spacing: 5) {
                                        AccessibleHStack(alignment: .center, spacing: 6, vSpacing: 4) {
                                            if canFilter { Circle().fill(segColor).frame(width: 7, height: 7) }
                                            Text(headphone.disambiguatedName(among: allHeadphones))
                                                .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).allowsTightening(true)
                                                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.84).truncationMode(.tail)
                                            if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
                                            Text(duration(usage.seconds))
                                                .font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(.primary)
                                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize).layoutPriority(1)
                                            if canInspectSingle {
                                                Image(systemName: "chevron.forward").font(.caption2.weight(.bold)).foregroundStyle(Palette.subtleInk)
                                            }
                                        }

                                        if canFilter {
                                            AcousticProgressBar(fraction: share, color: segColor.opacity(isSelected ? 0.96 : 0.72), height: 4.5)
                                        }

                                        AccessibleHStack(alignment: .center, spacing: 6, vSpacing: 4) {
                                            Text("\(spanLabel) · \(L10n.fmt("calendar.day_sessions_count_fmt", usage.sessionCount))")
                                                .font(.caption2).monospacedDigit().foregroundStyle(Palette.muted)
                                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                                            if canFilter {
                                                Text(L10n.sharePercent(share)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.subtleInk)
                                            } else if let db = usage.decibels {
                                                Text("\(Int(db.rounded())) dB").font(.caption2).monospacedDigit()
                                                    .foregroundStyle(db >= 80 ? Palette.volume : Palette.subtleInk)
                                            }
                                        }
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.985))
                            .allowsHitTesting(canFilter || canInspectSingle)
                            .accessibilityIdentifier(canInspectSingle ? "today-open-profile-\(usage.deviceID)" : "today-filter-device-\(usage.deviceID)")

                            if canFilter, let target = matchedDevice, let inspect = onInspectDevice {
                                Button {
                                    TactileEngine.shared.shockwavePulse()
                                    inspect(target, .todayRow(target.id))
                                } label: {
                                    Image(systemName: "chevron.forward").font(.caption2.weight(.bold))
                                        .foregroundStyle(isSelected ? segColor : Palette.subtleInk)
                                        .frame(width: 26, height: 26).background(Palette.innerWell, in: Circle())
                                        .frame(width: 44, height: 44).contentShape(Rectangle())
                                }
                                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.90))
                                .accessibilityLabel(L10n.tr("gear.open_profile"))
                                .accessibilityValue(headphone.disambiguatedName(among: allHeadphones))
                                .accessibilityIdentifier("today-open-profile-\(target.id)")
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 9)
                        .background {
                            if isSelected {
                                rowShape.fill(segColor.opacity(isDark ? 0.14 : 0.08))
                                    .overlay { rowShape.strokeBorder(segColor.opacity(isDark ? 0.28 : 0.18), lineWidth: 0.75) }
                            }
                        }
                        .matchedDeviceZoomSource(origin: matchedDevice.map { .todayRow($0.id) }, cornerRadius: 16, namespace: deviceZoomNamespace, surfaceColor: Palette.surface)
                        .opacity(selectedDeviceID != nil && !isSelected ? 0.48 : 1.0)
                        .padding(.vertical, 3)

                        if idx + 1 < devices.count {
                            let touchesSelected = selectedDeviceID == usage.deviceID || selectedDeviceID == devices[idx + 1].deviceID
                            EditorialRule().opacity(touchesSelected ? 0 : 1).padding(.horizontal, 10)
                        }
                    }
                }
                .padding(.horizontal, -10).padding(.vertical, -2)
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
        let focusedSession = highlightedSessionID.flatMap { id in allSessions.first(where: { $0.id == id }) }
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
            AccessibleHStack(alignment: .firstTextBaseline, spacing: 8, vSpacing: 6) {
                Text(L10n.tr("calendar.day_timeline_title")).font(.headline.weight(.semibold)).tracking(-0.2)
                    .accessibilityIdentifier("today-detail-timeline-title")
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                if isDetailsLoading && displayedSessions.isEmpty {
                    skeletonPlaceholder(L10n.fmt("calendar.day_sessions_count_fmt", 2), font: .caption2.weight(.semibold), width: 42, height: 20, alignment: .center, capsule: true, hPad: 9, vPad: 4)
                } else if !displayedSessions.isEmpty {
                    if let focused = focusedSession {
                        let focusedColor = (focused.decibels ?? 0) >= 80 ? Palette.volume : colorForDevice(focused.deviceID, in: devices)
                        let dbSuffix = focused.decibels.map { " · \(Int($0.rounded())) dB" } ?? ""
                        HStack(spacing: 5) {
                            Circle().fill(focusedColor).frame(width: 6, height: 6)
                            Text("\(formatSessionRange(focused.start, focused.end, dayInterval: dayInterval))\(dbSuffix)")
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        }
                        .studioPillBadge(background: focusedColor.opacity(isDark ? 0.18 : 0.11))
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    } else {
                        Text(L10n.fmt("calendar.day_sessions_count_fmt", displayedSessions.count))
                            .studioPillBadge(foreground: Palette.accentInk, background: Palette.accent.opacity(isDark ? 0.18 : 0.11))
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    }
                }
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: highlightedSessionID)
            .frame(minHeight: 22)

            if !typeSize.isAccessibilitySize {
                if isDetailsLoading && allSessions.isEmpty { todayTimelineSkeletonStrip() }
                else { todayTimelineStrip(sessions: allSessions, devices: devices, dayInterval: dayInterval) }
            }

            EditorialRule()

            if displayedSessions.isEmpty {
                if isDetailsLoading { todaySkeletonSessionRows() }
                else { todayEmptyRow(icon: "clock", text: L10n.tr("common.no_record")) }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedSessions.enumerated()), id: \.element.id) { idx, session in
                        todaySessionRow(session, index: idx, devices: devices, dayInterval: dayInterval)
                        if idx + 1 < displayedSessions.count { EditorialRule() }
                    }
                }
            }
        }
    }

    private func todaySessionRow(_ session: ListeningDaySession, index: Int, devices: [ListeningDayDeviceUsage], dayInterval: DateInterval) -> some View {
        let headphone = resolvedHeadphone(id: session.deviceID, fallbackName: session.deviceName)
        let segColor = colorForDevice(session.deviceID, in: devices)
        let isHighlighted = highlightedSessionID == session.id

        return Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Motion.snappy) { highlightedSessionID = isHighlighted ? nil : session.id }
        } label: {
            HStack(spacing: 11) {
                Capsule().fill((session.decibels ?? 0) >= 80 ? Palette.volume : segColor)
                    .frame(width: isHighlighted ? 5 : 4, height: 28).accessibilityHidden(true)

                AccessibleHStack(alignment: .center, spacing: 11, vSpacing: 5) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(formatSessionRange(session.start, session.end, dayInterval: dayInterval))
                            .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.primary)
                        AccessibleHStack(alignment: .center, spacing: 5, vSpacing: 3) {
                            Text(headphone.shortDisambiguatedName(among: allHeadphones))
                                .font(.caption).foregroundStyle(Palette.muted)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).allowsTightening(true).truncationMode(.tail)
                            if let db = session.decibels {
                                Text("\(Int(db.rounded())) dB").font(.caption2).monospacedDigit()
                                    .foregroundStyle(db >= 80 ? Palette.volume : Palette.subtleInk)
                                    .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize).layoutPriority(1)
                            }
                        }
                    }

                    if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }

                    Text(duration(session.seconds))
                        .font(.subheadline.weight(.bold)).fontDesign(.rounded).monospacedDigit()
                        .foregroundStyle(isHighlighted ? Palette.accentInk : .primary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, isHighlighted ? 8 : 0).padding(.vertical, 9)
            .background(isHighlighted ? segColor.opacity(isDark ? 0.14 : 0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Palette.innerWell)
                    skeletonRect(width: w * 0.18, height: 18, cornerRadius: 5).offset(x: w * 0.34)
                    skeletonRect(width: w * 0.11, height: 18, cornerRadius: 5).offset(x: w * 0.62)
                }
            }
            .frame(height: 28).accessibilityHidden(true)

            ListeningTimelineLabels(guideFractions: [0.25, 0.5, 0.75])
        }
    }

    private func sessionBarSpan(_ session: ListeningDaySession, dayInterval: DateInterval, width: CGFloat, totalSpan: Double) -> (x: CGFloat, w: CGFloat) {
        let startFrac = max(0, min(1, session.start.timeIntervalSince(dayInterval.start) / totalSpan))
        let endFrac = max(startFrac, min(1, session.end.timeIntervalSince(dayInterval.start) / totalSpan))
        let blockW = max(5.0, (endFrac - startFrac) * width)
        return (min(width - blockW, startFrac * width), blockW)
    }

    private func todayTimelineStrip(sessions: [ListeningDaySession], devices: [ListeningDayDeviceUsage], dayInterval: DateInterval) -> some View {
        let totalSpan = max(1.0, dayInterval.duration)
        let guides = ListeningDayBreakdown.timelineGuideFractions(in: dayInterval, calendar: calendar)
        let activeFilterID = selectedDeviceID

        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                Canvas { ctx, size in
                    let w = max(1, size.width)
                    ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 9), with: .color(Palette.innerWell))
                    for frac in guides {
                        ctx.fill(Path(CGRect(x: w * frac, y: 4, width: 0.6, height: size.height - 8)), with: .color(Palette.hairline))
                    }
                    let blockY = (size.height - 18) * 0.5
                    for session in sessions {
                        let span = sessionBarSpan(session, dayInterval: dayInterval, width: w, totalSpan: totalSpan)
                        let baseColor = (session.decibels ?? 0) >= 80 ? Palette.volume : colorForDevice(session.deviceID, in: devices)
                        let isFocused = highlightedSessionID == session.id
                        let dimmed = (activeFilterID != nil && activeFilterID != session.deviceID) || (highlightedSessionID != nil && !isFocused)
                        let blockPath = Path(roundedRect: CGRect(x: span.x, y: blockY, width: span.w, height: 18), cornerRadius: min(5.0, span.w * 0.45))
                        ctx.fill(blockPath, with: .color(baseColor.opacity(dimmed ? 0.22 : (isFocused ? 1.0 : 0.92))))
                        if isFocused { ctx.stroke(blockPath, with: .color(Color.primary.opacity(isDark ? 0.88 : 0.72)), lineWidth: 1.4) }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { location in
                    let tapX = location.x
                    let tapTime = Double(tapX / width) * totalSpan
                    let matched = sessions
                        .filter { activeFilterID == nil || $0.deviceID == activeFilterID }
                        .compactMap { session -> (session: ListeningDaySession, distance: CGFloat)? in
                            let span = sessionBarSpan(session, dayInterval: dayInterval, width: width, totalSpan: totalSpan)
                            let dist = tapX < span.x ? span.x - tapX : (tapX > span.x + span.w ? tapX - (span.x + span.w) : 0)
                            return dist <= 10.0 ? (session, dist) : nil
                        }
                        .min { a, b in
                            guard a.distance == b.distance else { return a.distance < b.distance }
                            let aMid = a.session.start.timeIntervalSince(dayInterval.start) + a.session.seconds * 0.5
                            let bMid = b.session.start.timeIntervalSince(dayInterval.start) + b.session.seconds * 0.5
                            return abs(aMid - tapTime) < abs(bMid - tapTime)
                        }

                    if let target = matched?.session {
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.snappy) { highlightedSessionID = highlightedSessionID == target.id ? nil : target.id }
                    } else {
                        clearSessionFocus()
                    }
                }
            }
            .frame(height: 28)
            .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("calendar.day_timeline_title"))
            .accessibilityHint(L10n.tr("today.ribbon.hint")).accessibilityIdentifier("today-session-ribbon")

            ListeningTimelineLabels(guideFractions: guides)
        }
    }
}

struct ListeningTimelineLabels: View {
    let guideFractions: [Double]
    @ScaledMetric(relativeTo: .caption2) private var height = 14.0

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                HStack {
                    Text("00:00")
                    Spacer()
                    Text("24:00")
                }
                ForEach(guideFractions.indices, id: \.self) { index in
                    Text(String(format: "%02d:00", (index + 1) * 6)).fixedSize()
                        .position(x: guideFractions[index] * proxy.size.width, y: proxy.size.height / 2)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: height).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).accessibilityHidden(true)
    }
}

// MARK: - Isolated Today Pace Trajectory Card (Zero Sibling Invalidation on Scrub/Reveal)

private struct TodayPaceTrajectoryCard: View {
    private let helpTouchSize: CGFloat = 44
    let date: Date
    let pace: TodayPaceComparison
    let duration: (Double) -> String
    let onScrubStart: () -> Void

    @State private var scrubbedPaceHour: Double?
    @State private var isScrubbingPace = false
    @State private var paceRevealProgress: Double = 0
    @State private var showsPaceHelp = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar

    private var isDark: Bool { scheme == .dark }

    private func formatRange(low: Double, high: Double, median: Double, compact: Bool = false) -> String {
        let format = compact ? L10n.compactLoupeDuration : duration
        let lower = format(low), upper = format(high)
        return lower == upper ? format(median) : "\(lower)\(compact ? "–" : " – ")\(upper)"
    }

    private func formatDecimalHour(_ hourPos: Double) -> String {
        let totalMinutes = max(0, min(1440, pace.clockMinute(atHourPosition: hourPos, calendar: calendar)))
        return totalMinutes >= 1440 ? "24:00" : String(format: "%02d:%02d", totalMinutes / 60, totalMinutes % 60)
    }

    private func paceHelp(baseline: String) -> some View {
        Button { showsPaceHelp = true } label: {
            Image(systemName: "info.circle").font(.subheadline)
                .foregroundStyle(showsPaceHelp ? Palette.accent : Palette.muted)
                .popover(isPresented: $showsPaceHelp) {
                    let content = Text(baseline).font(.footnote.weight(.medium))
                        .accessibilityIdentifier("today-pace-baseline").padding(.horizontal, 14).padding(.vertical, 12)
                    ViewThatFits(in: .vertical) {
                        content.fixedSize(horizontal: false, vertical: true)
                        ScrollView { content }
                    }
                    .frame(maxWidth: 280, alignment: .leading)
                    .accessibilityAction(.escape) { showsPaceHelp = false }
                    .presentationCompactAdaptation(typeSize.isAccessibilitySize ? .sheet : .popover)
                }
                .frame(width: helpTouchSize, height: helpTouchSize, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(L10n.tr("today.pace.help_title")).accessibilityIdentifier("today-pace-info")
    }

    private func paceLegendItem<Swatch: View>(_ label: String, @ViewBuilder swatch: () -> Swatch) -> some View {
        HStack(spacing: 5) {
            swatch()
            Text(label).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted)
        }
    }

    private func deltaBadgeSpec(for delta: Double) -> (text: String, color: Color)? {
        if delta > 0 { return ("+\(duration(delta))", Palette.accent) }
        if delta < 0 { return ("-\(duration(-delta))", .primary) }
        return isScrubbingPace ? (L10n.tr("today.pace.in_range"), .primary) : nil
    }

    var body: some View {
        let _ = locale
        let hasBaseline = pace.baselineKind != .none && pace.baselineFullDayHighSeconds > 0
        let hasSpread = pace.points.contains { $0.baselineHighCumulativeSeconds - $0.baselineLowCumulativeSeconds >= 1.0 }
        let inspectHour = min(24.0, max(0.0, scrubbedPaceHour ?? pace.nowHourPosition))
        let inspectPoint = pace.point(atHourPosition: inspectHour)
        let inspectTodaySec = pace.todaySeconds(atHourPosition: inspectHour)
        let inspectRangeText = formatRange(low: inspectPoint.baselineLowCumulativeSeconds, high: inspectPoint.baselineHighCumulativeSeconds, median: inspectPoint.baselineCumulativeSeconds)
        let referenceDays = L10n.days(pace.baselineDaysCount)
        let baselineSummary = switch hasBaseline ? pace.baselineKind : .none {
        case .weekday: L10n.fmt("today.pace.baseline.weekday_fmt", referenceDays)
        case .weekend: pace.baselineWeekendsCount.map { L10n.fmt("today.pace.baseline.weekends_fmt", $0.formatted()) } ?? L10n.fmt("today.pace.baseline.weekend_fmt", referenceDays)
        case .allActive: L10n.fmt("today.pace.baseline.all_fmt", referenceDays)
        case .none: L10n.tr("today.pace.baseline.none")
        }

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
            AccessibleHStack(alignment: .top, spacing: 8, vSpacing: 6) {
                Text(L10n.tr("today.pace.title"))
                    .font(.headline.weight(.semibold)).tracking(-0.2).accessibilityAddTraits(.isHeader)
                    .padding(.trailing, helpTouchSize + 6)
                    .overlay(alignment: .trailing) { paceHelp(baseline: baselineSummary) }

                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                if let stateLabel = pace.state.badgeLabel {
                    Text(stateLabel).studioPillBadge(background: pace.state.accentColor.opacity(isDark ? 0.16 : 0.10), weight: .bold)
                }
            }

            if hasBaseline {
                VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 8 : 6) {
                    AccessibleHStack(alignment: .firstTextBaseline, spacing: 12, vSpacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("today.pace.today_cum")).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted)
                            Text(inspectTodaySec.map(duration) ?? "—")
                                .font(typeSize.isAccessibilitySize ? .headline : .title3.weight(.bold)).fontDesign(.rounded).monospacedDigit()
                                .foregroundStyle(inspectTodaySec == nil ? Palette.muted : Palette.accentInk)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                        }

                        if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                Circle().fill(Palette.amber).frame(width: 5.5, height: 5.5)
                                Text(formatDecimalHour(inspectHour)).font(.caption2.weight(.semibold)).monospacedDigit()
                                    .foregroundStyle(isScrubbingPace ? Palette.amber : Palette.muted)
                            }
                            if inspectTodaySec != nil, let deltaSpec = deltaBadgeSpec(for: inspectPoint.deltaFromRangeSeconds) {
                                Text(deltaSpec.text).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(deltaSpec.color)
                                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.85)
                            }
                        }
                    }

                    AccessibleHStack(alignment: .firstTextBaseline, spacing: 6, vSpacing: 2) {
                        Text(hasSpread ? L10n.tr("today.pace.typical_range") : L10n.tr("today.pace.usual_cum"))
                            .font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                        Text(inspectRangeText)
                            .font(typeSize.isAccessibilitySize ? .headline : .subheadline.weight(.semibold)).fontDesign(.rounded).monospacedDigit()
                            .foregroundStyle(.primary).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.8)
                    }
                }

                if !typeSize.isAccessibilitySize {
                    let nowRangeText = formatRange(low: pace.baselineLowAtNowSeconds, high: pace.baselineHighAtNowSeconds, median: pace.baselineAtNowSeconds)
                    let paceSummary = "\(duration(pace.todayElapsedSeconds)), \(L10n.tr("today.pace.typical_range")) \(nowRangeText)"

                    GeometryReader { geo in
                        let plot = TodayPaceTrajectoryCanvas.plotRect(for: geo.size)
                        ZStack(alignment: .topLeading) {
                            TodayPaceTrajectoryCanvas(
                                pace: pace, hasSpread: hasSpread, scrubbedHour: isScrubbingPace ? inspectHour : nil,
                                revealProgress: reduceMotion ? 1.0 : paceRevealProgress, scheme: scheme,
                                accent: Palette.accent, accentBright: Palette.accentBright, teal: Palette.teal, amber: Palette.amber
                            )

                            if isScrubbingPace {
                                let loupeValue = inspectTodaySec.map(duration) ?? formatRange(
                                    low: inspectPoint.baselineLowCumulativeSeconds, high: inspectPoint.baselineHighCumulativeSeconds,
                                    median: inspectPoint.baselineCumulativeSeconds, compact: true
                                )
                                StudioChartLoupe(x: plot.minX + CGFloat(inspectHour / 24.0) * plot.width, minX: plot.minX + 64, maxX: plot.maxX - 64, y: max(16, plot.minY + 12), horizontalPadding: 10, verticalPadding: 5) {
                                    HStack(spacing: 6) {
                                        Text(formatDecimalHour(inspectHour)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
                                        Text(loupeValue).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.primary).lineLimit(1)
                                    }
                                }
                            }

                            HorizontalPlotScrubber(
                                onChange: { x in
                                    if !isScrubbingPace { onScrubStart() }
                                    let snapped = (Double(min(max((x - plot.minX) / max(1, plot.width), 0), 1)) * 48.0).rounded() / 2.0
                                    guard !isScrubbingPace || scrubbedPaceHour == nil || abs((scrubbedPaceHour ?? 0) - snapped) >= 0.49 else { return }
                                    TactileEngine.shared.dialTick(intensityNormalized: 0.45)
                                    isScrubbingPace = true
                                    scrubbedPaceHour = snapped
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
                    .frame(height: verticalSizeClass == .compact ? 128 : 158)
                    .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("today.pace.title")).accessibilityValue(paceSummary)
                    .studioAudioGraph(lazy: {
                        .duration(
                            StudioDurationSeriesAudioGraph(
                                title: L10n.tr("today.pace.title"), summary: paceSummary, xAxisTitle: L10n.tr("dial.title"),
                                seriesName: L10n.tr("today.pace.today_cum"),
                                points: (0...24).map { StudioAudioGraphPoint(label: formatDecimalHour(Double($0)), value: pace.todaySeconds(atHourPosition: Double($0)).map { $0 / 60.0 }) },
                                secondarySeriesName: L10n.tr("today.pace.usual_cum"),
                                secondaryPoints: (0...24).map { StudioAudioGraphPoint(label: formatDecimalHour(Double($0)), value: pace.point(atHourPosition: Double($0)).baselineCumulativeSeconds / 60.0) },
                                isContinuous: true
                            )
                        )
                    })

                    HStack(spacing: 14) {
                        paceLegendItem(L10n.tr("today.pace.today_cum")) {
                            Capsule().fill(isDark ? Palette.accentBright : Palette.accent).frame(width: 14, height: 2.5)
                        }
                        if hasSpread {
                            paceLegendItem(L10n.tr("today.pace.typical_range")) {
                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                    .fill(Palette.teal.opacity(isDark ? 0.34 : 0.24))
                                    .overlay { RoundedRectangle(cornerRadius: 2.5, style: .continuous).strokeBorder(Palette.teal.opacity(0.60), lineWidth: 0.7) }
                                    .frame(width: 14, height: 8)
                            }
                        } else {
                            paceLegendItem(L10n.tr("today.pace.usual_cum")) {
                                Canvas { ctx, sz in
                                    ctx.stroke(
                                        Path { $0.addLines([CGPoint(x: 0, y: sz.height * 0.5), CGPoint(x: sz.width, y: sz.height * 0.5)]) },
                                        with: .color(Palette.teal.opacity(0.85)),
                                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [3.5, 2.5])
                                    )
                                }
                                .frame(width: 14, height: 8)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityHidden(true)
                }
            } else {
                Text(L10n.tr("today.pace.baseline.none")).font(.caption).foregroundStyle(Palette.muted).padding(.vertical, 6)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today-pace-card")
        .onChange(of: date) { _, _ in
            scrubbedPaceHour = nil
            isScrubbingPace = false
        }
        .task(id: date) {
            paceRevealProgress = reduceMotion ? 1 : 0
            guard !reduceMotion else { return }
            withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 0.72)) { paceRevealProgress = 1 }
        }
    }
}

// MARK: - Today Circadian Cumulative Trajectory Canvas

private struct TodayPaceTrajectoryCanvas: View, Animatable {
    private static let niceCeilings: [Double] = [1800, 3600, 7200, 10800, 14400, 21600, 28800, 36000, 43200, 50400, 57600, 64800, 72000, 86400]

    static func plotRect(for size: CGSize) -> CGRect {
        let left: CGFloat = 2, top: CGFloat = 10
        return CGRect(x: left, y: top, width: max(1, size.width - left - 48), height: max(1, max(top + 1, size.height - 22) - top))
    }

    let pace: TodayPaceComparison
    let hasSpread: Bool
    let scrubbedHour: Double?
    var revealProgress: Double
    let scheme: ColorScheme
    let accent, accentBright, teal, amber: Color

    var animatableData: Double {
        get { revealProgress }
        set { revealProgress = newValue }
    }

    var body: some View {
        let isDark = scheme == .dark
        Canvas { context, size in
            let plot = Self.plotRect(for: size)
            let clampedReveal = min(max(revealProgress, 0), 1)
            let rawMax = max(pace.todayElapsedSeconds, pace.baselineFullDayHighSeconds, pace.baselineFullDaySeconds)
            let peakY = Self.niceCeilings.first(where: { $0 >= max(rawMax * 1.08, 1800.0) }) ?? 86400.0

            func pointAt(hourX: Double, seconds: Double) -> CGPoint {
                CGPoint(
                    x: plot.minX + CGFloat(min(max(hourX / 24.0, 0), 1)) * plot.width,
                    y: plot.minY + plot.height * (1.0 - CGFloat(min(max(seconds / peakY, 0), 1)))
                )
            }

            func drawDot(_ pt: CGPoint, radius: CGFloat, color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
            }

            drawDayPlotGridAndAxes(
                context: context, size: size, plotRect: plot,
                yTopLabel: L10n.compactLoupeDuration(peakY), yMidLabel: L10n.compactLoupeDuration(peakY * 0.5),
                scheme: scheme, xLabels: ["00:00", "06:00", "12:00", "18:00", "24:00"]
            )

            if clampedReveal > 0.001 {
                let revealMaxX = plot.minX + plot.width * CGFloat(clampedReveal) + (clampedReveal >= 0.999 ? 4 : 2)
                let upperPts = pace.points.map { pointAt(hourX: $0.hourPosition, seconds: $0.baselineHighCumulativeSeconds) }
                let lowerPts = pace.points.map { pointAt(hourX: $0.hourPosition, seconds: $0.baselineLowCumulativeSeconds) }
                let upperLine = Path { $0.addLines(upperPts) }
                let lowerLine = Path { $0.addLines(lowerPts) }
                let lastPoint = pointAt(hourX: pace.nowHourPosition, seconds: pace.todayElapsedSeconds)
                let todayLine = Path { $0.addLines(pace.points.prefix { $0.hourPosition < pace.nowHourPosition }.map { pointAt(hourX: $0.hourPosition, seconds: $0.todayCumulativeSeconds) } + [lastPoint]) }
                var todayArea = todayLine
                todayArea.addLines([CGPoint(x: lastPoint.x, y: plot.maxY), CGPoint(x: plot.minX, y: plot.maxY)])
                todayArea.closeSubpath()

                var layer = context
                layer.clip(to: Path(CGRect(x: 0, y: 0, width: revealMaxX, height: size.height)))

                if hasSpread {
                    let bandFill = Path { path in
                        path.addLines(upperPts)
                        for point in lowerPts.reversed() { path.addLine(to: point) }
                        path.closeSubpath()
                    }
                    func drawBand(clipX: CGFloat, clipW: CGFloat, fillAlpha: Double, upperAlpha: Double, lowerAlpha: Double, lineWidth: CGFloat) {
                        var sub = layer
                        sub.clip(to: Path(CGRect(x: clipX, y: 0, width: max(0, clipW), height: size.height)))
                        let strokeStyle = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                        sub.fill(bandFill, with: .color(teal.opacity(fillAlpha)))
                        sub.stroke(upperLine, with: .color(teal.opacity(upperAlpha)), style: strokeStyle)
                        sub.stroke(lowerLine, with: .color(teal.opacity(lowerAlpha)), style: strokeStyle)
                    }
                    drawBand(clipX: 0, clipW: lastPoint.x, fillAlpha: isDark ? 0.22 : 0.15, upperAlpha: isDark ? 0.44 : 0.36, lowerAlpha: isDark ? 0.34 : 0.26, lineWidth: 1.0)
                    if lastPoint.x < plot.maxX {
                        drawBand(clipX: lastPoint.x, clipW: size.width - lastPoint.x, fillAlpha: isDark ? 0.12 : 0.08, upperAlpha: isDark ? 0.26 : 0.20, lowerAlpha: isDark ? 0.20 : 0.15, lineWidth: 0.9)
                    }
                } else {
                    let medianLine = Path { $0.addLines(pace.points.map { pointAt(hourX: $0.hourPosition, seconds: $0.baselineCumulativeSeconds) }) }
                    var fallbackFill = medianLine
                    fallbackFill.addLines([CGPoint(x: plot.maxX, y: plot.maxY), CGPoint(x: plot.minX, y: plot.maxY)])
                    fallbackFill.closeSubpath()
                    layer.fill(fallbackFill, with: .color(teal.opacity(isDark ? 0.08 : 0.06)))
                    layer.stroke(medianLine, with: .color(teal.opacity(0.85)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round, dash: [4.5, 3.5]))
                }

                layer.fill(
                    todayArea,
                    with: .linearGradient(
                        Gradient(colors: [accent.opacity(isDark ? 0.24 : 0.16), accent.opacity(0.02)]),
                        startPoint: CGPoint(x: plot.minX, y: plot.minY), endPoint: CGPoint(x: plot.minX, y: plot.maxY)
                    )
                )
                layer.stroke(todayLine, with: .color(isDark ? accentBright : accent), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))

                let nowFrac = min(max(pace.nowHourPosition / 24.0, 0), 1)
                let beadT = min(max((clampedReveal - max(0, nowFrac - 0.04)) / 0.16, 0), 1)
                let beadScale = CGFloat(1.0 - pow(1.0 - beadT, 2))
                if beadScale > 0.01 {
                    if scrubbedHour == nil && lastPoint.y < plot.maxY - 4 {
                        context.stroke(
                            Path { $0.addLines([CGPoint(x: lastPoint.x, y: lastPoint.y + 5), CGPoint(x: lastPoint.x, y: plot.maxY)]) },
                            with: .color(amber.opacity((isDark ? 0.34 : 0.28) * Double(beadScale))),
                            style: StrokeStyle(lineWidth: 0.9, dash: [2.5, 2.5])
                        )
                    }
                    drawDot(lastPoint, radius: 8.0 * beadScale, color: amber.opacity(0.24 * Double(beadScale)))
                    drawDot(lastPoint, radius: 4.2 * beadScale, color: amber.opacity(Double(beadScale)))
                }
            }

            if let hr = scrubbedHour {
                let sx = plot.minX + CGFloat(min(max(hr / 24.0, 0), 1)) * plot.width
                context.stroke(Path { $0.addLines([CGPoint(x: sx, y: plot.minY), CGPoint(x: sx, y: plot.maxY)]) }, with: .color(amber.opacity(0.75)), lineWidth: 1.2)

                let inspected = pace.point(atHourPosition: hr)
                let lowP = pointAt(hourX: hr, seconds: inspected.baselineLowCumulativeSeconds)
                let highP = pointAt(hourX: hr, seconds: inspected.baselineHighCumulativeSeconds)
                if abs(lowP.y - highP.y) >= 2.0 {
                    context.stroke(Path { $0.addLines([highP, lowP]) }, with: .color(teal.opacity(0.92)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                    drawDot(highP, radius: 2.8, color: teal)
                    drawDot(lowP, radius: 2.8, color: teal)
                } else {
                    drawDot(pointAt(hourX: hr, seconds: inspected.baselineCumulativeSeconds), radius: 3.5, color: teal)
                }
                if let tSec = pace.todaySeconds(atHourPosition: hr) {
                    drawDot(pointAt(hourX: hr, seconds: tSec), radius: 4, color: isDark ? accentBright : accent)
                }
            }
        }
    }
}

struct TodayLoadingStage: View {
    let date: Date
    let calendar: Calendar

    var body: some View {
        TodayFullScreenStage(summary: .empty(for: date), allHeadphones: [], calendar: calendar, duration: L10n.duration, isDetailsLoading: true, isSyncingLive: true)
    }
}

// MARK: - Diagonal Shimmer Skeleton Primitive

private struct SkeletonShimmerBox: View {
    let base, highlight: Color
    let phase: CGFloat
    let animated: Bool
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape.fill(base).overlay {
            if animated {
                GeometryReader { geo in
                    let w = max(1, geo.size.width), bandW = max(72, w * 0.55)
                    LinearGradient(
                        stops: [.init(color: .clear, location: 0.0), .init(color: highlight.opacity(0.65), location: 0.42),
                                .init(color: highlight, location: 0.50), .init(color: highlight.opacity(0.65), location: 0.58), .init(color: .clear, location: 1.0)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    .frame(width: bandW, height: geo.size.height * 2.2)
                    .offset(x: (w + bandW) * phase - bandW, y: -geo.size.height * 0.6)
                }
                .allowsHitTesting(false).clipShape(shape)
            }
        }
    }
}
