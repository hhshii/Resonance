import SwiftUI
import UIKit

private struct TimingDaySelection: Identifiable {
    let day: Int
    var id: Int { day }
}

private struct TimingDistribution {
    let hours: [Double] // 7 * 24 = 168 hourly buckets
    let dayTotals: [Double]
    let maxHour: Double
    let peakDay: Int
    let peakHour: Int
    let total: Double
    let weekdays: [Double]
    let weekend: [Double]

    init(report: ListeningReport) {
        let raw = report.hoursByWeekday
        let safeHours = raw.count == 168 ? raw : Array(repeating: 0.0, count: 168)
        self.hours = safeHours

        var totals = Array(repeating: 0.0, count: 7)
        var wd = Array(repeating: 0.0, count: 4)
        var we = Array(repeating: 0.0, count: 4)
        var sum = 0.0
        var bestVal = -1.0
        var bestDay = 0
        var bestHour = 0

        for day in 0..<7 {
            var daySum = 0.0
            for hour in 0..<24 {
                let idx = day * 24 + hour
                let sec = safeHours[idx]
                daySum += sec
                let part = hour / 6
                if day < 5 {
                    wd[part] += sec
                } else {
                    we[part] += sec
                }
                if sec > bestVal {
                    bestVal = sec
                    bestDay = day
                    bestHour = hour
                }
            }
            totals[day] = daySum
            sum += daySum
        }

        self.dayTotals = totals
        self.maxHour = max(bestVal, 0)
        self.peakDay = bestDay
        self.peakHour = bestHour
        self.total = sum
        self.weekdays = wd
        self.weekend = we
    }

    /// Adaptive threshold separating core listening blocks from light background trickle in multi-year histories.
    var capsuleThreshold: Double {
        maxHour >= 300 ? maxHour * 0.24 : 0.001
    }

    func seconds(day: Int, hour: Int) -> Double {
        let idx = day * 24 + hour
        return hours.indices.contains(idx) ? hours[idx] : 0
    }

    func peakHour(for day: Int) -> Int {
        let base = day * 24
        guard base + 24 <= hours.count else { return 0 }
        var bestH = 0
        var bestSec = -1.0
        for h in 0..<24 {
            let s = hours[base + h]
            if s > bestSec {
                bestSec = s
                bestH = h
            }
        }
        return bestH
    }
}

enum TimingExplorerLayoutMode {
    case combined
    case matrixOnly
    case comparisonOnly
}

struct TimingExplorer: View {
    private let report: ListeningReport
    private let distribution: TimingDistribution
    private let duration: (Double) -> String
    private let layoutMode: TimingExplorerLayoutMode
    private let fillsHeight: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    @State private var selectedDay: Int?
    @State private var selectedHour: Int?
    @State private var isScrubbing = false
    @State private var openDay: TimingDaySelection?
    @State private var expandedDay = 0
    @State private var entranceProgress: Double = 0

    init(
        report: ListeningReport,
        duration: @escaping (Double) -> String,
        layoutMode: TimingExplorerLayoutMode = .combined,
        fillsHeight: Bool = false
    ) {
        self.report = report
        self.distribution = TimingDistribution(report: report)
        self.duration = duration
        self.layoutMode = layoutMode
        self.fillsHeight = fillsHeight
    }

    private var activeDay: Int {
        selectedDay ?? distribution.peakDay
    }

    private var activeHour: Int {
        selectedHour ?? (selectedDay != nil ? distribution.peakHour(for: activeDay) : distribution.peakHour)
    }

    private var isInspecting: Bool {
        selectedDay != nil || isScrubbing
    }

    private var tierPalette: (light: Color, normal: Color, high: Color, peak: Color) {
        let light = themeColor.heatmapColor(level: 1, scheme: scheme)
        let normal = themeColor.heatmapColor(level: 2, scheme: scheme)
        return (
            light: light.mix(with: normal, by: 0.4, in: .perceptual),
            normal: normal,
            high: themeColor.heatmapColor(level: 3, scheme: scheme),
            peak: themeColor.heatmapColor(level: 4, scheme: scheme)
        )
    }

    private func resetSelection() {
        guard selectedDay != nil || selectedHour != nil else { return }
        TactileEngine.shared.faderDetent()
        withAnimation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0)) {
            selectedDay = nil
            selectedHour = nil
            isScrubbing = false
        }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let palette = tierPalette

        Group {
            switch layoutMode {
            case .combined:
                VStack(alignment: .leading, spacing: 16) {
                    matrixCardView(palette: palette)
                    comparison
                }
            case .matrixOnly:
                matrixCardView(palette: palette)
            case .comparisonOnly:
                comparison
            }
        }
        .sheet(item: $openDay) { item in
            TimingDayDetailSheet(
                day: item.day,
                report: report,
                peakColor: palette.peak,
                calendar: calendar,
                duration: duration
            )
        }
    }

    @ViewBuilder
    private func matrixCardView(palette: (light: Color, normal: Color, high: Color, peak: Color)) -> some View {
        let shownDay = activeDay
        let shownHour = activeHour
        let shownSec = distribution.seconds(day: shownDay, hour: shownHour)
        let shownDayTotal = distribution.dayTotals.indices.contains(shownDay) ? distribution.dayTotals[shownDay] : 0
        let hourShareOfDay = shownDayTotal > 0 ? shownSec / shownDayTotal : 0
        let dayName = L10n.weekdayShort(shownDay, calendar: calendar)
        let clockRange = String(format: "%02d:00–%02d:00", shownHour, shownHour + 1)
        let detailLabel = L10n.tr("gear.open_profile")
        let showDayDetail = selectedDay != nil

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            HStack(spacing: 8) {
                Label {
                    Text(L10n.tr("matrix.title"))
                        .tracking(-0.2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .minimumScaleFactor(0.84)
                } icon: {
                    Image(systemName: "calendar")
                        .foregroundStyle(palette.peak)
                }
                .font(.title3.weight(.semibold))
                .layoutPriority(1)
                .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 4)

                if !typeSize.isAccessibilitySize {
                    Button {
                        guard let targetDay = selectedDay else { return }
                        TactileEngine.shared.faderDetent()
                        openDay = TimingDaySelection(day: targetDay)
                    } label: {
                        HStack(spacing: 3) {
                            Text(detailLabel)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Palette.accent.opacity(0.11), in: Capsule())
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.95))
                    .opacity(showDayDetail ? 1 : 0)
                    .allowsHitTesting(showDayDetail)
                    .accessibilityHidden(!showDayDetail)
                    .accessibilityLabel("\(L10n.weekdayFull(shownDay, calendar: calendar)) \(detailLabel)")
                    .accessibilityIdentifier("timing-open-day-detail")
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: showDayDetail)
            .contentShape(Rectangle())
            .onTapGesture {
                if isInspecting { resetSelection() }
            }

            // Live Apple-Health-Style Hero Readout (tap readout area while inspecting to reset calmly)
            VStack(alignment: .leading, spacing: 3) {
                ZStack(alignment: .leading) {
                    Text(L10n.tr("common.no_record"))
                        .font(.title2.weight(.bold))
                        .fontDesign(.rounded)
                        .tracking(-0.5)
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .opacity(shownSec > 0 ? 0 : 1)
                        .accessibilityHidden(shownSec > 0)

                    // Reserve the natural height of a full duration at this Dynamic Type size.
                    MetricDurationText(seconds: max(distribution.maxHour, 61 * 60), style: .display)
                        .hidden()
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if shownSec > 0 {
                        MetricDurationText(seconds: shownSec, style: .display)
                    }
                }

                HStack(spacing: 5) {
                    Text("\(dayName) \(clockRange)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(isInspecting ? palette.peak : Palette.accent)
                        .lineLimit(1)
                        .contentTransition(.numericText(value: Double(shownDay * 24 + shownHour)))
                        .animation(reduceMotion ? nil : Motion.snappy, value: shownDay * 24 + shownHour)
                        .accessibilityIdentifier("timing-chart-context")

                    Text("·")
                        .font(.caption)
                        .foregroundStyle(Palette.subtleInk)

                    Text(
                        isInspecting
                            ? (shownSec > 0
                               ? L10n.fmt("chart.day_share_fmt", L10n.sharePercent(hourShareOfDay))
                               : L10n.fmt("matrix.day_total_fmt", dayName, duration(shownDayTotal)))
                            : "\(L10n.tr("common.peak")) · \(L10n.fmt("matrix.day_total_fmt", dayName, duration(shownDayTotal)))"
                    )
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                if isInspecting { resetSelection() }
            }

            if typeSize.isAccessibilitySize {
                accessibleGrid
            } else {
                verticalScheduleChart(palette: palette)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.tr("matrix.title"))
                    .studioAudioGraph(lazy: {
                        let dayLabels = (0..<7).map { L10n.weekdayShort($0, calendar: calendar) }
                        let pts = (0..<7).map { day in
                            let total = distribution.dayTotals.indices.contains(day) ? distribution.dayTotals[day] : 0
                            return StudioAudioGraphPoint(label: dayLabels[day], value: total / 60.0)
                        }
                        return .duration(
                            StudioDurationSeriesAudioGraph(
                                title: L10n.tr("matrix.title"),
                                summary: nil,
                                xAxisTitle: L10n.tr("matrix.title"),
                                seriesName: L10n.tr("lens.duration"),
                                points: pts,
                                isContinuous: false
                            )
                        )
                    })
                    .accessibilityIdentifier("timing-weekly-schedule")
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Apple Health Sleep-Inspired Vertical 24h Schedule Chart

    private func verticalScheduleChart(palette: (light: Color, normal: Color, high: Color, peak: Color)) -> some View {
        let dayLabels = (0..<7).map { L10n.weekdayShort($0, calendar: calendar) }

        return VStack(alignment: .leading, spacing: 12) {
            WeekdayScheduleCanvas(
                hours: distribution.hours,
                maxHour: distribution.maxHour,
                capsuleThreshold: distribution.capsuleThreshold,
                peakDay: distribution.peakDay,
                peakHour: distribution.peakHour,
                dayLabels: dayLabels,
                selectedDay: selectedDay,
                selectedHour: selectedHour,
                isDark: scheme == .dark,
                lightColor: palette.light,
                normalColor: palette.normal,
                highColor: palette.high,
                peakColor: palette.peak,
                entranceProgress: entranceProgress,
                focusProgress: isInspecting ? 1.0 : 0.0
            )
            .frame(height: 268)
            .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: isInspecting)
            .overlay {
                WeekdayScheduleGestureOverlay(
                    onTap: { pt, size in
                        handleChartTouch(at: pt, in: size, isTap: true)
                    },
                    onScrubChanged: { pt, size, began in
                        handleChartTouch(at: pt, in: size, isTap: false, began: began)
                    },
                    onScrubEnded: {
                        withAnimation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0)) {
                            isScrubbing = false
                        }
                    }
                )
            }
            .onAppear {
                if reduceMotion {
                    entranceProgress = 1.0
                } else if entranceProgress < 1.0 {
                    withAnimation(.spring(duration: 0.44, bounce: 0.04)) {
                        entranceProgress = 1.0
                    }
                }
            }

            // Crisp single-hue progressive duration tiers legend
            HStack(spacing: 12) {
                tierSwatch(palette.light, title: L10n.tr("matrix.tier.light"))
                tierSwatch(palette.normal, title: L10n.tr("matrix.tier.normal"))
                tierSwatch(palette.high, title: L10n.tr("matrix.tier.high"))
                tierSwatch(palette.peak, title: L10n.tr("common.peak"))
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if isInspecting { resetSelection() }
            }
            .accessibilityHidden(true)
        }
    }

    private func tierSwatch(_ color: Color, title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
        }
    }

    private func handleChartTouch(at point: CGPoint, in size: CGSize, isTap: Bool, began: Bool = false) {
        let left: CGFloat = 4
        let right: CGFloat = 44
        let top: CGFloat = 8
        let bottom: CGFloat = 24
        let plotW = max(1, size.width - left - right)
        let plotH = max(1, size.height - top - bottom)

        let relX = (point.x - left) / plotW
        let relY = (point.y - top) / plotH

        // Apple Health behavior: tapping outside the active plot (right time axis, bottom labels, or margins) restores full-week view
        if isTap && (relX < 0 || relX >= 1 || relY < 0 || relY >= 1) {
            resetSelection()
            return
        }

        guard relX >= -0.04 && relX <= 1.04 else { return }

        let day = max(0, min(6, Int(floor(relX * 7.0))))
        let rawHour = max(0, min(23, Int(floor(relY * 24.0))))

        if isTap {
            let colW = plotW / 7.0
            let barW = min(24.0, colW * 0.56)
            let cx = left + (CGFloat(day) + 0.5) * colW
            let hitHalfW = max(barW * 0.5 + 6.0, colW * 0.42)
            let tappedInColumnBar = abs(point.x - cx) <= hitHalfW
            let sec = distribution.seconds(day: day, hour: rawHour)
            let isInsideCapsule = tappedInColumnBar && sec >= distribution.capsuleThreshold

            // Apple Health behavior:
            // - Tapping anywhere outside an active capsule OR tapping the already-selected cell restores overview
            if !isInsideCapsule || (selectedDay == day && selectedHour == rawHour) {
                resetSelection()
                return
            }

            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0)) {
                selectedDay = day
                selectedHour = rawHour
            }
        } else {
            let changed = (selectedDay != day || selectedHour != rawHour || began)
            guard changed || !isScrubbing else { return }
            if changed {
                let sec = distribution.seconds(day: day, hour: rawHour)
                let norm: Float = distribution.maxHour > 0 ? Float(min(max(sec / distribution.maxHour, 0.2), 1.0)) : 0.25
                TactileEngine.shared.dialTick(intensityNormalized: norm)
            }
            if !isScrubbing { isScrubbing = true }
            if selectedDay != day { selectedDay = day }
            if selectedHour != rawHour { selectedHour = rawHour }
        }
    }

    // MARK: - Accessible Dynamic Type Fallback

    private var accessibleGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $expandedDay) {
                ForEach(0..<7, id: \.self) { day in
                    Text(L10n.weekdayShort(day, calendar: calendar)).tag(day)
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)

            ForEach(0..<4, id: \.self) { part in
                let start = part * 6
                let partSec = (start..<(start + 6)).reduce(0.0) { $0 + distribution.seconds(day: expandedDay, hour: $1) }
                Button {
                    TactileEngine.shared.faderDetent()
                    openDay = TimingDaySelection(day: expandedDay)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(L10n.daypart(part)) · \(String(format: "%02d–%02d", start, start + 6))")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Text(partSec > 0 ? duration(partSec) : L10n.tr("common.no_record"))
                                .font(.body.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(partSec > 0 ? Palette.accent : Palette.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Palette.subtleInk)
                    }
                    .padding(12)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Weekday vs Weekend Paired Comparison

    private var comparison: some View {
        let weekdays = distribution.weekdays
        let weekend = distribution.weekend
        let weekdayTotal = weekdays.reduce(0, +)
        let weekendTotal = weekend.reduce(0, +)
        let wdPeak = weekdays.indices.max { weekdays[$0] < weekdays[$1] } ?? 0
        let wePeak = weekend.indices.max { weekend[$0] < weekend[$1] } ?? 0
        let insight: String? = {
            guard weekdayTotal > 0 && weekendTotal > 0 else { return nil }
            if wdPeak == wePeak {
                return L10n.fmt("matrix.same_peak_fmt", L10n.daypart(wdPeak))
            }
            return L10n.fmt("matrix.diff_peak_fmt", L10n.daypart(wdPeak), L10n.daypart(wePeak))
        }()

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.tr("matrix.weekday_vs_weekend"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityIdentifier("timing-comparison-title")
                Text(insight ?? L10n.tr("matrix.compare_fallback"))
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }

            if typeSize.isAccessibilitySize {
                ForEach(0..<4, id: \.self) { part in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.daypart(part)).font(.headline)
                        Text("\(L10n.tr("matrix.weekdays")) \(percent(weekdays[part], of: weekdayTotal))").foregroundStyle(Palette.accent)
                        Text("\(L10n.tr("matrix.weekends")) \(percent(weekend[part], of: weekendTotal))").foregroundStyle(Palette.teal)
                    }
                    if part < 3 { EditorialRule() }
                }
            } else {
                let wdSummaryText = duration(weekdayTotal)
                let weSummaryText = duration(weekendTotal)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        legendPill(L10n.tr("matrix.weekdays"), detail: wdSummaryText, color: Palette.accent)
                        legendPill(L10n.tr("matrix.weekends"), detail: weSummaryText, color: Palette.teal)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        legendPill(L10n.tr("matrix.weekdays"), detail: wdSummaryText, color: Palette.accent)
                        legendPill(L10n.tr("matrix.weekends"), detail: weSummaryText, color: Palette.teal)
                    }
                }
                .accessibilityHidden(true)

                VStack(spacing: 13) {
                    ForEach(0..<4, id: \.self) { part in
                        let wdShare = weekdayTotal > 0 ? weekdays[part] / weekdayTotal : 0
                        let weShare = weekendTotal > 0 ? weekend[part] / weekendTotal : 0
                        HStack(alignment: .center, spacing: 10) {
                            Text(L10n.daypart(part))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Palette.muted)
                                .frame(width: 58, alignment: .leading)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            VStack(spacing: 6) {
                                pairedBar(value: weekdays[part], total: weekdayTotal, color: Palette.accent, emphasize: wdShare >= weShare)
                                pairedBar(value: weekend[part], total: weekendTotal, color: Palette.teal, emphasize: weShare >= wdShare)
                            }
                        }
                        if part < 3 { EditorialRule() }
                    }
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    private func legendPill(_ title: String, detail: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(detail)
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Palette.innerWell, in: Capsule())
    }

    private func pairedBar(value: Double, total: Double, color: Color, emphasize: Bool) -> some View {
        HStack(spacing: 8) {
            AcousticProgressBar(fraction: total > 0 ? value / total : 0,
                                color: emphasize ? color : color.opacity(0.42), height: 5.5)
            Text(percent(value, of: total))
                .font(.caption.monospacedDigit().weight(emphasize ? .bold : .medium))
                .foregroundStyle(emphasize ? Color.primary : Palette.muted)
                .frame(width: 42, alignment: .trailing)
        }
    }

    private func percent(_ value: Double, of total: Double) -> String {
        guard total > 0 else { return L10n.tr("common.no_record") }
        return L10n.sharePercent(value / total, maxFractionDigits: 0)
    }
}

// MARK: - @Animatable Apple Health Vertical 24-Hour Weekday Schedule Canvas

private struct WeekdayScheduleCanvas: View, Animatable {
    let hours: [Double]
    let maxHour: Double
    let capsuleThreshold: Double
    let peakDay: Int
    let peakHour: Int
    let dayLabels: [String]
    let selectedDay: Int?
    let selectedHour: Int?
    let isDark: Bool
    let lightColor: Color
    let normalColor: Color
    let highColor: Color
    let peakColor: Color

    var entranceProgress: Double
    var focusProgress: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(entranceProgress, focusProgress) }
        set {
            entranceProgress = newValue.first
            focusProgress = newValue.second
        }
    }

    /// Smooth continuous perceptual color across the single theme ramp (no harsh 4-step banding).
    private func continuousThemeColor(for ratio: Double) -> Color {
        let floorRatio = maxHour > 0 ? min(capsuleThreshold / maxHour, 0.40) : 0.24
        let norm = min(max((ratio - floorRatio) / max(0.01, 0.88 - floorRatio), 0.0), 1.0)
        if norm < 0.5 {
            return lightColor.mix(with: normalColor, by: norm * 2.0, in: .perceptual)
        }
        return normalColor.mix(with: highColor, by: (norm - 0.5) * 2.0, in: .perceptual)
    }

    private func isPeakHour(day: Int, hour: Int, ratio: Double) -> Bool {
        (day == peakDay && hour == peakHour) || ratio >= 0.86
    }

    var body: some View {
        Canvas { context, size in
            let left: CGFloat = 4
            let right: CGFloat = 44
            let top: CGFloat = 8
            let bottom: CGFloat = 26
            let plotW = max(1, size.width - left - right)
            let plotH = max(1, size.height - top - bottom)
            let colW = plotW / 7.0
            let barW = min(24.0, colW * 0.56)
            let hourH = plotH / 24.0

            let gridInk = isDark ? Color.white : Color(red: 0.07, green: 0.09, blue: 0.14)
            let horizontalLineColor = gridInk.opacity(isDark ? 0.09 : 0.075)
            let verticalDashColor = gridInk.opacity(isDark ? 0.11 : 0.085)
            let axisTextColor = gridInk.opacity(isDark ? 0.72 : 0.66)

            // 0. Pixel-aligned column wash matching the exact vertical dashed dividers
            if let sDay = selectedDay, sDay >= 0 && sDay < 7 {
                let colRect = CGRect(
                    x: left + CGFloat(sDay) * colW,
                    y: top,
                    width: colW,
                    height: plotH
                )
                context.fill(
                    Path(colRect),
                    with: .color(peakColor.opacity((isDark ? 0.14 : 0.09) * focusProgress))
                )
            }

            // 1. Horizontal 4-hour time gridlines + crisp right-aligned Y-axis labels (00:00 -> 24:00)
            var hGrid = Path()
            for h in stride(from: 0, through: 24, by: 4) {
                let y = top + CGFloat(h) / 24.0 * plotH
                hGrid.move(to: CGPoint(x: left, y: y))
                hGrid.addLine(to: CGPoint(x: left + plotW, y: y))

                let label = context.resolve(
                    Text(String(format: "%02d:00", h))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(axisTextColor)
                )
                context.draw(label, at: CGPoint(x: size.width - 2, y: y), anchor: .trailing)
            }
            context.stroke(hGrid, with: .color(horizontalLineColor), lineWidth: 0.75)

            // 2. Vertical dashed weekday column dividers
            var outerV = Path()
            var innerV = Path()
            for d in 0...7 {
                let x = left + CGFloat(d) * colW
                if d == 0 || d == 7 {
                    outerV.move(to: CGPoint(x: x, y: top))
                    outerV.addLine(to: CGPoint(x: x, y: top + plotH + 18))
                } else {
                    innerV.move(to: CGPoint(x: x, y: top))
                    innerV.addLine(to: CGPoint(x: x, y: top + plotH + 18))
                }
            }
            context.stroke(outerV, with: .color(horizontalLineColor), lineWidth: 0.75)
            context.stroke(
                innerV,
                with: .color(verticalDashColor),
                style: StrokeStyle(lineWidth: 0.75, dash: [2.5, 3.0])
            )

            // 3. 7 Weekday Vertical Floating Capsules + Whisper Trace Stems
            let effectiveMax = max(maxHour, 1.0)

            for d in 0..<7 {
                let cx = left + (CGFloat(d) + 0.5) * colW
                let x0 = cx - barW / 2.0
                let isColSelected = (selectedDay == d)
                let colOpacity = (selectedDay == nil)
                    ? 1.0
                    : (isColSelected ? 1.0 : max(0.28, 1.0 - 0.70 * focusProgress))

                let localP = min(max((entranceProgress * 1.28) - (Double(d) / 7.0) * 0.28, 0.0), 1.0)
                let easedP = 1.0 - pow(1.0 - localP, 3.0)

                // Weekday bottom label: uniform calm Apple Health ink at rest, only selected day highlights
                let dayColor: Color = isColSelected ? peakColor : axisTextColor
                let dayTxt = context.resolve(
                    Text(dayLabels.indices.contains(d) ? dayLabels[d] : "")
                        .font(.system(size: 11, weight: isColSelected ? .semibold : .medium))
                        .foregroundStyle(dayColor.opacity(selectedDay == nil || isColSelected ? 1.0 : 0.7))
                )
                context.draw(dayTxt, at: CGPoint(x: cx, y: size.height - 8), anchor: .center)

                guard maxHour > 0, easedP > 0.01 else { continue }

                var coreRuns: [(Int, Int)] = []
                var coreStart: Int? = nil

                for h in 0...24 {
                    let sec = h < 24 ? hours[d * 24 + h] : 0
                    let isCore = h < 24 && sec >= capsuleThreshold

                    if isCore && coreStart == nil {
                        coreStart = h
                    } else if !isCore, let s = coreStart {
                        coreRuns.append((s, h))
                        coreStart = nil
                    }
                }

                // Only show warm amber peaks on full-overview OR on the active selected column
                // (prevents dimmed inactive orange from turning muddy brown against dark backgrounds)
                let peakGlowStrength = (selectedDay == nil || isColSelected) ? 1.0 : max(0.0, 1.0 - focusProgress)

                // Core active listening blocks: smooth single-hue theme gradient + crisp non-muddy peak highlight
                for (s, e) in coreRuns {
                    let runTop = top + CGFloat(s) * hourH
                    let runBottom = top + CGFloat(e) * hourH
                    let fullTop = runTop + 1.0
                    let fullH = max(5.0, (runBottom - runTop) - 2.0)
                    let midY = fullTop + fullH * 0.5
                    let animH = fullH * CGFloat(easedP)
                    let capRect = CGRect(x: x0, y: midY - animH * 0.5, width: barW, height: animH)
                    let cornerR = min(5.5, animH * 0.42)
                    let capPath = Path(roundedRect: capRect, cornerRadius: cornerR)

                    let runCount = max(1, e - s)
                    var stops: [Gradient.Stop] = []
                    stops.reserveCapacity(runCount + 2)
                    for h in s..<e {
                        let curr = hours[d * 24 + h] / effectiveMax
                        let prev = (h > s) ? (hours[d * 24 + (h - 1)] / effectiveMax) : curr
                        let next = (h + 1 < e) ? (hours[d * 24 + (h + 1)] / effectiveMax) : curr
                        let smoothed = 0.22 * prev + 0.56 * curr + 0.22 * next
                        let centerLoc = (Double(h - s) + 0.5) / Double(runCount)
                        let tone = continuousThemeColor(for: smoothed)
                        if h == s {
                            stops.append(.init(color: tone, location: 0.0))
                        }
                        stops.append(.init(color: tone, location: centerLoc))
                        if h == e - 1 {
                            stops.append(.init(color: tone, location: 1.0))
                        }
                    }

                    // Zero-offscreen direct clip & opacity (eliminates 10–21 render-target switches per frame!)
                    do {
                        var layer = context
                        layer.opacity = colOpacity * easedP
                        layer.clip(to: capPath)

                        if runCount == 1 {
                            let ratio = hours[d * 24 + s] / effectiveMax
                            let fill = (isPeakHour(day: d, hour: s, ratio: ratio) && peakGlowStrength > 0.5)
                                ? peakColor
                                : continuousThemeColor(for: ratio)
                            layer.fill(capPath, with: .color(fill))
                        } else {
                            layer.fill(
                                capPath,
                                with: .linearGradient(
                                    Gradient(stops: stops),
                                    startPoint: CGPoint(x: cx, y: runTop),
                                    endPoint: CGPoint(x: cx, y: runBottom)
                                )
                            )

                            // Tight, clean warm amber peak highlight (narrow feather prevents blue+orange brown smear)
                            if peakGlowStrength > 0.02 {
                                for h in s..<e {
                                    let ratio = hours[d * 24 + h] / effectiveMax
                                    if isPeakHour(day: d, hour: h, ratio: ratio) {
                                        let bandTop = top + CGFloat(h) * hourH - 1.5
                                        let bandBottom = top + CGFloat(h + 1) * hourH + 1.5
                                        let glowRect = CGRect(x: x0, y: bandTop, width: barW, height: bandBottom - bandTop)
                                        layer.fill(
                                            Path(glowRect),
                                            with: .linearGradient(
                                                Gradient(stops: [
                                                    .init(color: peakColor.opacity(0.0), location: 0.0),
                                                    .init(color: peakColor.opacity(peakGlowStrength), location: 0.14),
                                                    .init(color: peakColor.opacity(peakGlowStrength), location: 0.86),
                                                    .init(color: peakColor.opacity(0.0), location: 1.0)
                                                ]),
                                                startPoint: CGPoint(x: cx, y: bandTop),
                                                endPoint: CGPoint(x: cx, y: bandBottom)
                                            )
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. Refined Apple-Health full-width horizontal crosshair + luminous jewel indicator (zero bulky wireframe box!)
            if let sDay = selectedDay, let sHour = selectedHour, sDay >= 0 && sDay < 7 && sHour >= 0 && sHour < 24 {
                let cx = left + (CGFloat(sDay) + 0.5) * colW
                let yMid = top + (CGFloat(sHour) + 0.5) * hourH

                // Full-width delicate horizontal locating hairline across all 7 columns (left -> right axis)
                var fullGuide = Path()
                fullGuide.move(to: CGPoint(x: left, y: yMid))
                fullGuide.addLine(to: CGPoint(x: left + plotW, y: yMid))
                context.stroke(
                    fullGuide,
                    with: .color(peakColor.opacity((isDark ? 0.52 : 0.48) * focusProgress)),
                    style: StrokeStyle(lineWidth: 1.0, dash: [3.0, 3.0])
                )

                // Soft glowing halo + crisp jewel bead at exact (weekday, hour) intersection
                let haloR: CGFloat = 7.5
                let dotR: CGFloat = 3.8
                let ringR: CGFloat = 4.8

                context.fill(
                    Path(ellipseIn: CGRect(x: cx - haloR, y: yMid - haloR, width: haloR * 2, height: haloR * 2)),
                    with: .color(peakColor.opacity(0.26 * focusProgress))
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: cx - ringR, y: yMid - ringR, width: ringR * 2, height: ringR * 2)),
                    with: .color((isDark ? Color(red: 0.08, green: 0.09, blue: 0.12) : Color.white).opacity(0.95 * focusProgress))
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: cx - dotR, y: yMid - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(peakColor.opacity(focusProgress))
                )
            }
        }
    }
}

// MARK: - Zero-Scroll-Conflict Tap & Hold-to-Scrub Gesture Overlay

private struct WeekdayScheduleGestureOverlay: UIViewRepresentable {
    let onTap: (CGPoint, CGSize) -> Void
    let onScrubChanged: (CGPoint, CGSize, Bool) -> Void
    let onScrubEnded: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap, onScrubChanged: onScrubChanged, onScrubEnded: onScrubEnded)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        press.minimumPressDuration = 0.16
        press.allowableMovement = 12
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(press)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onScrubChanged = onScrubChanged
        context.coordinator.onScrubEnded = onScrubEnded
    }

    @MainActor final class Coordinator: NSObject {
        var onTap: (CGPoint, CGSize) -> Void
        var onScrubChanged: (CGPoint, CGSize, Bool) -> Void
        var onScrubEnded: () -> Void

        init(
            onTap: @escaping (CGPoint, CGSize) -> Void,
            onScrubChanged: @escaping (CGPoint, CGSize, Bool) -> Void,
            onScrubEnded: @escaping () -> Void
        ) {
            self.onTap = onTap
            self.onScrubChanged = onScrubChanged
            self.onScrubEnded = onScrubEnded
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let view = gesture.view else { return }
            onTap(gesture.location(in: view), view.bounds.size)
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            guard let view = gesture.view else { return }
            switch gesture.state {
            case .began:
                onScrubChanged(gesture.location(in: view), view.bounds.size, true)
            case .changed:
                onScrubChanged(gesture.location(in: view), view.bounds.size, false)
            case .ended, .cancelled, .failed:
                onScrubEnded()
            default:
                break
            }
        }
    }
}

// MARK: - 24-Hour Weekday Detail Sheet

private struct TimingDayDetailSheet: View {
    let day: Int
    let report: ListeningReport
    let peakColor: Color
    let calendar: Calendar
    let duration: (Double) -> String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let base = day * 24
        let dayHours: [Double] = base + 24 <= report.hoursByWeekday.count
            ? Array(report.hoursByWeekday[base..<(base + 24)])
            : Array(repeating: 0, count: 24)
        let total = dayHours.reduce(0, +)
        let maximum = dayHours.max() ?? 0
        let dayName = L10n.weekdayFull(day, calendar: calendar)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SculptedBentoCard(padding: 20, cornerRadius: 26, spacing: 6) {
                        Text(dayName)
                            .font(.title2.weight(.bold))
                            .tracking(-0.3)
                            .accessibilityIdentifier("timing-detail-period")
                        Text(total > 0 ? duration(total) : L10n.tr("matrix.no_record_period"))
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(total > 0 ? Palette.accent : Palette.muted)
                    }

                    SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            let amount = dayHours[hour]
                            let clock = String(format: "%02d:00–%02d:00", hour, hour + 1)
                            let reading = amount > 0 ? duration(amount) : L10n.tr("common.no_record")
                            let isPeak = maximum > 0 && amount == maximum
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(clock)
                                        .font(.subheadline.weight(isPeak ? .bold : .medium))
                                        .monospacedDigit()
                                    if isPeak {
                                        Text(L10n.tr("common.peak"))
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(peakColor)
                                    }
                                    Spacer(minLength: 4)
                                    Text(reading)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(amount > 0 ? Color.primary : Palette.muted)
                                        .monospacedDigit()
                                        .accessibilityIdentifier(String(format: "timing-hour-%02d", hour))
                                }
                                AcousticProgressBar(
                                    fraction: maximum > 0 ? amount / maximum : 0,
                                    color: isPeak ? peakColor : Palette.accent,
                                    height: isPeak ? 6 : 4.5
                                )
                            }
                            .padding(.vertical, 9)
                            if hour < 23 { EditorialRule() }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .frame(maxWidth: 560).frame(maxWidth: .infinity)
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("matrix.hourly_detail_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
        .presentationCornerRadius(32)
    }
}
