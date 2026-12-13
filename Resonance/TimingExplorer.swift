import SwiftUI
import UIKit

private struct TimingDistribution {
    let hours, dayTotals, weekdays, weekend: [Double]
    let maxHour, total: Double
    let peakDay, peakHour: Int

    init(report: ListeningReport) {
        let safeHours = report.hoursByWeekday.count == 168 ? report.hoursByWeekday : Array(repeating: 0.0, count: 168)
        hours = safeHours
        var totals = Array(repeating: 0.0, count: 7)
        var wd = Array(repeating: 0.0, count: 4), we = Array(repeating: 0.0, count: 4)
        var sum = 0.0, bestVal = -1.0, bestDay = 0, bestHour = 0

        for day in 0..<7 {
            var daySum = 0.0
            for hour in 0..<24 {
                let sec = safeHours[day * 24 + hour]
                daySum += sec
                if day < 5 { wd[hour / 6] += sec } else { we[hour / 6] += sec }
                if sec > bestVal {
                    bestVal = sec
                    bestDay = day
                    bestHour = hour
                }
            }
            totals[day] = daySum
            sum += daySum
        }
        (dayTotals, maxHour, peakDay, peakHour, total, weekdays, weekend) = (totals, max(bestVal, 0), bestDay, bestHour, sum, wd, we)
    }

    var capsuleThreshold: Double { maxHour >= 300 ? maxHour * 0.24 : 0.001 }
    func seconds(day: Int, hour: Int) -> Double { hours.indices.contains(day * 24 + hour) ? hours[day * 24 + hour] : 0 }
    func peakHour(for day: Int) -> Int {
        let base = day * 24
        guard base + 24 <= hours.count else { return 0 }
        return (0..<24).max { hours[base + $0] < hours[base + $1] } ?? 0
    }
}

private enum SchedulePlotMetrics {
    static let left: CGFloat = 4, right: CGFloat = 44, top: CGFloat = 8, bottom: CGFloat = 26
    static let hourTicks = stride(from: 0, through: 24, by: 4).map { ($0, String(format: "%02d:00", $0)) }
    static func plotSize(in size: CGSize) -> (w: CGFloat, h: CGFloat) { (max(1, size.width - left - right), max(1, size.height - top - bottom)) }
    static func barWidth(colW: CGFloat) -> CGFloat { min(24.0, colW * 0.56) }
}

enum TimingExplorerLayoutMode {
    case combined, matrixOnly, comparisonOnly
}

struct TimingExplorer: View {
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

    @Binding private var selectedDay: Int?
    @Binding private var selectedHour: Int?
    @State private var isScrubbing = false
    @State private var entranceProgress: Double = 0

    init(
        report: ListeningReport, duration: @escaping (Double) -> String,
        selectedDay: Binding<Int?>, selectedHour: Binding<Int?>,
        layoutMode: TimingExplorerLayoutMode = .combined, fillsHeight: Bool = false
    ) {
        self.distribution = TimingDistribution(report: report)
        self.duration = duration
        self.layoutMode = layoutMode
        self.fillsHeight = fillsHeight
        _selectedDay = selectedDay
        _selectedHour = selectedHour
    }

    private var activeDay: Int { selectedDay ?? distribution.peakDay }
    private var activeHour: Int { selectedHour ?? (selectedDay != nil ? distribution.peakHour(for: activeDay) : distribution.peakHour) }
    private var isInspecting: Bool { selectedDay != nil || isScrubbing }

    private var tierPalette: (light: Color, normal: Color, high: Color, peak: Color) {
        let light = themeColor.heatmapColor(level: 1, scheme: scheme)
        let normal = themeColor.heatmapColor(level: 2, scheme: scheme)
        return (light.mix(with: normal, by: 0.4, in: .perceptual), normal, themeColor.heatmapColor(level: 3, scheme: scheme), themeColor.heatmapColor(level: 4, scheme: scheme))
    }

    private func resetSelection() {
        guard selectedDay != nil || selectedHour != nil else { return }
        TactileEngine.shared.faderDetent()
        withAnimation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0)) {
            (selectedDay, selectedHour, isScrubbing) = (nil, nil, false)
        }
    }

    var body: some View {
        let _ = (locale, themeColor)
        let palette = tierPalette
        switch layoutMode {
        case .combined:
            VStack(alignment: .leading, spacing: 16) {
                matrixCardView(palette: palette)
                comparison
            }
        case .matrixOnly: matrixCardView(palette: palette)
        case .comparisonOnly: comparison
        }
    }

    private func matrixCardView(palette: (light: Color, normal: Color, high: Color, peak: Color)) -> some View {
        let shownDay = activeDay, shownHour = activeHour
        let shownSec = distribution.seconds(day: shownDay, hour: shownHour)
        let shownDayTotal = distribution.dayTotals.indices.contains(shownDay) ? distribution.dayTotals[shownDay] : 0
        let dayName = L10n.weekdayShort(shownDay, calendar: calendar)
        let clockRange = String(format: "%02d:00–%02d:00", shownHour, shownHour + 1)
        let summaryDetail = isInspecting
            ? (shownSec > 0 ? L10n.fmt("chart.day_share_fmt", L10n.sharePercent(shownDayTotal > 0 ? shownSec / shownDayTotal : 0)) : L10n.fmt("matrix.day_total_fmt", dayName, duration(shownDayTotal)))
            : "\(L10n.tr("common.peak")) · \(L10n.fmt("matrix.day_total_fmt", dayName, duration(shownDayTotal)))"

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            Label(L10n.tr("matrix.title"), systemImage: "calendar").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 3) {
                ZStack(alignment: .leading) {
                    Text(L10n.tr("common.no_record"))
                        .font(.title2.weight(.bold)).fontDesign(.rounded).tracking(-0.5)
                        .foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.76)
                        .opacity(shownSec > 0 ? 0 : 1).accessibilityHidden(shownSec > 0)
                    MetricDurationText(seconds: max(distribution.maxHour, 61 * 60), style: .display).hidden().accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) { if shownSec > 0 { MetricDurationText(seconds: shownSec, style: .display) } }

                HStack(spacing: 5) {
                    Text("\(dayName) \(clockRange)")
                        .font(.caption.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(isInspecting ? palette.peak : Palette.accent).lineLimit(1)
                        .contentTransition(.numericText(value: Double(shownDay * 24 + shownHour)))
                        .animation(reduceMotion ? nil : Motion.snappy, value: shownDay * 24 + shownHour)
                        .accessibilityAdjustableAction { direction in
                            let day: Int
                            switch direction {
                            case .increment: day = shownDay + 1
                            case .decrement: day = shownDay - 1
                            @unknown default: return
                            }
                            guard distribution.dayTotals.indices.contains(day) else { return }
                            (selectedDay, selectedHour) = (day, nil)
                        }
                        .accessibilityIdentifier("timing-chart-context")
                    Text("·").font(.caption).foregroundStyle(Palette.subtleInk)
                    Text(summaryDetail).font(.caption).monospacedDigit().foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.82)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            .onTapGesture { if isInspecting { resetSelection() } }

            if typeSize.isAccessibilitySize {
                accessibleGrid
            } else {
                verticalScheduleChart(palette: palette)
                    .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("matrix.title"))
                    .studioAudioGraph(lazy: {
                        .duration(StudioDurationSeriesAudioGraph(
                            title: L10n.tr("matrix.title"), summary: nil,
                            xAxisTitle: L10n.tr("matrix.title"), seriesName: L10n.tr("lens.duration"),
                            points: (0..<7).map { StudioAudioGraphPoint(label: L10n.weekdayShort($0, calendar: calendar), value: (distribution.dayTotals.indices.contains($0) ? distribution.dayTotals[$0] : 0) / 60.0) },
                            isContinuous: false
                        ))
                    })
                    .accessibilityIdentifier("timing-weekly-schedule")
            }

            if fillsHeight { Spacer(minLength: 0) }
        }
    }

    private func verticalScheduleChart(palette: (light: Color, normal: Color, high: Color, peak: Color)) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            WeekdayScheduleCanvas(
                columns: distribution.scheduleColumns(light: palette.light, normal: palette.normal, high: palette.high),
                dayLabels: (0..<7).map { L10n.weekdayShort($0, calendar: calendar) },
                selectedDay: selectedDay, selectedHour: selectedHour, isDark: scheme == .dark,
                peakColor: palette.peak, entranceProgress: entranceProgress, focusProgress: isInspecting ? 1.0 : 0.0
            )
            .frame(height: 268)
            .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: isInspecting)
            .overlay {
                TapAndScrubGestureOverlay(
                    mode: .longPress(minimumDuration: 0.16, allowableMovement: 12, cancelsTouches: true),
                    onTap: { handleChartTouch(at: $0, in: $1, isTap: true) },
                    onScrubChanged: { handleChartTouch(at: $0, in: $1, isTap: false, began: $2) },
                    onScrubEnded: { withAnimation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0)) { isScrubbing = false } }
                )
            }
            .onAppear {
                if reduceMotion { entranceProgress = 1.0 }
                else if entranceProgress < 1.0 { withAnimation(.spring(duration: 0.44, bounce: 0.04)) { entranceProgress = 1.0 } }
            }

            HStack(spacing: 12) {
                tierSwatch(palette.light, title: L10n.tr("matrix.tier.light"))
                tierSwatch(palette.normal, title: L10n.tr("matrix.tier.normal"))
                tierSwatch(palette.high, title: L10n.tr("matrix.tier.high"))
                tierSwatch(palette.peak, title: L10n.tr("common.peak"))
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .onTapGesture { if isInspecting { resetSelection() } }
            .accessibilityHidden(true)
        }
    }

    private func tierSwatch(_ color: Color, title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color).frame(width: 10, height: 10)
            Text(title).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted).lineLimit(1)
        }
    }

    private func handleChartTouch(at point: CGPoint, in size: CGSize, isTap: Bool, began: Bool = false) {
        let plot = SchedulePlotMetrics.plotSize(in: size)
        let relX = (point.x - SchedulePlotMetrics.left) / plot.w, relY = (point.y - SchedulePlotMetrics.top) / plot.h
        if isTap && (relX < 0 || relX >= 1 || relY < 0 || relY >= 1) { return resetSelection() }
        guard relX >= -0.04 && relX <= 1.04 else { return }

        let day = max(0, min(6, Int(floor(relX * 7.0)))), rawHour = max(0, min(23, Int(floor(relY * 24.0))))
        if isTap {
            let colW = plot.w / 7.0, barW = SchedulePlotMetrics.barWidth(colW: colW)
            let cx = SchedulePlotMetrics.left + (CGFloat(day) + 0.5) * colW
            let inside = abs(point.x - cx) <= max(barW * 0.5 + 6.0, colW * 0.42) && distribution.seconds(day: day, hour: rawHour) >= distribution.capsuleThreshold
            guard inside && !(selectedDay == day && selectedHour == rawHour) else { return resetSelection() }
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.0)) {
                (selectedDay, selectedHour) = (day, rawHour)
            }
        } else {
            let changed = selectedDay != day || selectedHour != rawHour || began
            guard changed || !isScrubbing else { return }
            if changed {
                let norm: Float = distribution.maxHour > 0 ? Float(min(max(distribution.seconds(day: day, hour: rawHour) / distribution.maxHour, 0.2), 1.0)) : 0.25
                TactileEngine.shared.dialTick(intensityNormalized: norm)
            }
            if !isScrubbing { isScrubbing = true }
            if selectedDay != day { selectedDay = day }
            if selectedHour != rawHour { selectedHour = rawHour }
        }
    }

    private var accessibleGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<4, id: \.self) { part in
                let start = part * 6
                let partSec = (start..<(start + 6)).reduce(0.0) { $0 + distribution.seconds(day: activeDay, hour: $1) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(L10n.daypart(part)) · \(String(format: "%02d–%02d", start, start + 6))").font(.subheadline.weight(.medium))
                    Text(partSec > 0 ? duration(partSec) : L10n.tr("common.no_record")).font(.body.weight(.semibold)).foregroundStyle(Palette.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var comparison: some View {
        let weekdays = distribution.weekdays, weekend = distribution.weekend
        let weekdayTotal = weekdays.reduce(0, +), weekendTotal = weekend.reduce(0, +)
        let wdPeak = weekdays.indices.max { weekdays[$0] < weekdays[$1] } ?? 0
        let wePeak = weekend.indices.max { weekend[$0] < weekend[$1] } ?? 0
        let insight: String? = (weekdayTotal > 0 && weekendTotal > 0)
            ? (wdPeak == wePeak ? L10n.fmt("matrix.same_peak_fmt", L10n.daypart(wdPeak)) : L10n.fmt("matrix.diff_peak_fmt", L10n.daypart(wdPeak), L10n.daypart(wePeak)))
            : nil

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.tr("matrix.weekday_vs_weekend")).font(.headline.weight(.semibold)).tracking(-0.2)
                    .accessibilityIdentifier("timing-comparison-title")
                Text(insight ?? L10n.tr("matrix.compare_fallback")).font(.caption).foregroundStyle(Palette.muted)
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
                let pills = Group {
                    legendPill(L10n.tr("matrix.weekdays"), detail: duration(weekdayTotal), color: Palette.accent)
                    legendPill(L10n.tr("matrix.weekends"), detail: duration(weekendTotal), color: Palette.teal)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { pills }
                    VStack(alignment: .leading, spacing: 6) { pills }
                }
                .accessibilityHidden(true)

                VStack(spacing: 13) {
                    ForEach(0..<4, id: \.self) { part in
                        let wdShare = weekdayTotal > 0 ? weekdays[part] / weekdayTotal : 0
                        let weShare = weekendTotal > 0 ? weekend[part] / weekendTotal : 0
                        HStack(alignment: .center, spacing: 10) {
                            Text(L10n.daypart(part)).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                                .frame(width: 58, alignment: .leading).lineLimit(1).minimumScaleFactor(0.8)
                            VStack(spacing: 6) {
                                pairedBar(value: weekdays[part], total: weekdayTotal, color: Palette.accent, emphasize: wdShare >= weShare)
                                pairedBar(value: weekend[part], total: weekendTotal, color: Palette.teal, emphasize: weShare >= wdShare)
                            }
                        }
                        if part < 3 { EditorialRule() }
                    }
                }
            }

            if fillsHeight { Spacer(minLength: 0) }
        }
    }

    private func legendPill(_ title: String, detail: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(detail).font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted).lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 5).background(Palette.innerWell, in: Capsule())
    }

    private func pairedBar(value: Double, total: Double, color: Color, emphasize: Bool) -> some View {
        HStack(spacing: 8) {
            AcousticProgressBar(fraction: total > 0 ? value / total : 0, color: emphasize ? color : color.opacity(0.42), height: 5.5)
            Text(percent(value, of: total))
                .font(.caption.monospacedDigit().weight(emphasize ? .bold : .medium))
                .foregroundStyle(emphasize ? Color.primary : Palette.muted).frame(width: 42, alignment: .trailing)
        }
    }

    private func percent(_ value: Double, of total: Double) -> String {
        total > 0 ? L10n.sharePercent(value / total, maxFractionDigits: 0) : L10n.tr("common.no_record")
    }
}

private struct ScheduleRun {
    enum Fill {
        case solid(Color, isPeak: Bool)
        case gradient(Gradient, peakHours: [Int])
    }
    let hours: Range<Int>
    let fill: Fill
}

private extension TimingDistribution {
    // The animation changes geometry and opacity. Its frames share the same runs and colors.
    func scheduleColumns(light: Color, normal: Color, high: Color) -> [[ScheduleRun]] {
        let threshold = capsuleThreshold, scale = max(maxHour, 1)
        let floorRatio = maxHour > 0 ? min(threshold / maxHour, 0.40) : 0.24
        func tone(_ ratio: Double) -> Color {
            let norm = min(max((ratio - floorRatio) / max(0.01, 0.88 - floorRatio), 0.0), 1.0)
            return norm < 0.5
                ? light.mix(with: normal, by: norm * 2.0, in: .perceptual)
                : normal.mix(with: high, by: (norm - 0.5) * 2.0, in: .perceptual)
        }

        return (0..<7).map { day in
            func ratio(_ hour: Int) -> Double { hours[day * 24 + hour] / scale }
            func isPeak(_ hour: Int) -> Bool { (day == peakDay && hour == peakHour) || ratio(hour) >= 0.86 }
            var runs: [ScheduleRun] = []
            var hour = 0
            while hour < 24 {
                guard hours[day * 24 + hour] >= threshold else { hour += 1; continue }
                let start = hour
                repeat { hour += 1 } while hour < 24 && hours[day * 24 + hour] >= threshold
                let range = start..<hour
                if range.count == 1 {
                    runs.append(ScheduleRun(hours: range, fill: .solid(tone(ratio(start)), isPeak: isPeak(start))))
                } else {
                    var stops: [Gradient.Stop] = []
                    stops.reserveCapacity(range.count + 2)
                    for h in range {
                        let value = 0.22 * ratio(max(h - 1, start)) + 0.56 * ratio(h) + 0.22 * ratio(min(h + 1, hour - 1))
                        let color = tone(value)
                        if h == start { stops.append(.init(color: color, location: 0)) }
                        stops.append(.init(color: color, location: (Double(h - start) + 0.5) / Double(range.count)))
                        if h == hour - 1 { stops.append(.init(color: color, location: 1)) }
                    }
                    let fill = ScheduleRun.Fill.gradient(Gradient(stops: stops), peakHours: range.filter(isPeak))
                    runs.append(ScheduleRun(hours: range, fill: fill))
                }
            }
            return runs
        }
    }
}

private struct WeekdayScheduleCanvas: View, Animatable {
    let columns: [[ScheduleRun]]
    let dayLabels: [String]
    let selectedDay, selectedHour: Int?
    let isDark: Bool
    let peakColor: Color
    var entranceProgress, focusProgress: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(entranceProgress, focusProgress) }
        set { (entranceProgress, focusProgress) = (newValue.first, newValue.second) }
    }

    var body: some View {
        Canvas { context, size in
            let left = SchedulePlotMetrics.left, top = SchedulePlotMetrics.top
            let plot = SchedulePlotMetrics.plotSize(in: size)
            let colW = plot.w / 7.0, barW = SchedulePlotMetrics.barWidth(colW: colW), hourH = plot.h / 24.0
            let gridInk = isDark ? Color.white : Color(red: 0.07, green: 0.09, blue: 0.14)
            let horizontalLineColor = gridInk.opacity(isDark ? 0.09 : 0.075)
            let axisTextColor = gridInk.opacity(isDark ? 0.72 : 0.66)

            if let sDay = selectedDay, (0..<7).contains(sDay) {
                context.fill(Path(CGRect(x: left + CGFloat(sDay) * colW, y: top, width: colW, height: plot.h)), with: .color(peakColor.opacity((isDark ? 0.14 : 0.09) * focusProgress)))
            }

            var hGrid = Path()
            for (h, label) in SchedulePlotMetrics.hourTicks {
                let y = top + CGFloat(h) / 24.0 * plot.h
                hGrid.addLines([CGPoint(x: left, y: y), CGPoint(x: left + plot.w, y: y)])
                context.draw(context.resolve(Text(label).font(.system(size: 10.5, weight: .medium)).monospacedDigit().foregroundStyle(axisTextColor)), at: CGPoint(x: size.width - 2, y: y), anchor: .trailing)
            }
            context.stroke(hGrid, with: .color(horizontalLineColor), lineWidth: 0.75)

            var outerV = Path(), innerV = Path()
            for d in 0...7 {
                let x = left + CGFloat(d) * colW
                let seg = [CGPoint(x: x, y: top), CGPoint(x: x, y: top + plot.h + 18)]
                if d == 0 || d == 7 { outerV.addLines(seg) } else { innerV.addLines(seg) }
            }
            context.stroke(outerV, with: .color(horizontalLineColor), lineWidth: 0.75)
            context.stroke(innerV, with: .color(gridInk.opacity(isDark ? 0.11 : 0.085)), style: StrokeStyle(lineWidth: 0.75, dash: [2.5, 3.0]))

            for d in columns.indices {
                let cx = left + (CGFloat(d) + 0.5) * colW, x0 = cx - barW / 2.0, isColSelected = selectedDay == d
                let colOpacity = selectedDay == nil ? 1.0 : (isColSelected ? 1.0 : max(0.28, 1.0 - 0.70 * focusProgress))
                let easedP = 1.0 - pow(1.0 - min(max((entranceProgress * 1.28) - (Double(d) / 7.0) * 0.28, 0.0), 1.0), 3.0)

                let dayTxt = context.resolve(Text(dayLabels.indices.contains(d) ? dayLabels[d] : "").font(.system(size: 11, weight: isColSelected ? .semibold : .medium)).foregroundStyle((isColSelected ? peakColor : axisTextColor).opacity(selectedDay == nil || isColSelected ? 1.0 : 0.7)))
                context.draw(dayTxt, at: CGPoint(x: cx, y: size.height - 8), anchor: .center)
                guard !columns[d].isEmpty, easedP > 0.01 else { continue }

                let peakGlowStrength = (selectedDay == nil || isColSelected) ? 1.0 : max(0.0, 1.0 - focusProgress)
                for run in columns[d] {
                    let runTop = top + CGFloat(run.hours.lowerBound) * hourH, runBottom = top + CGFloat(run.hours.upperBound) * hourH
                    let fullH = max(5.0, (runBottom - runTop) - 2.0), animH = fullH * CGFloat(easedP)
                    let midY = runTop + 1.0 + fullH * 0.5
                    let capPath = Path(roundedRect: CGRect(x: x0, y: midY - animH * 0.5, width: barW, height: animH), cornerRadius: min(5.5, animH * 0.42))

                    var layer = context
                    layer.opacity = colOpacity * easedP
                    layer.clip(to: capPath)

                    switch run.fill {
                    case let .solid(tone, isPeak):
                        layer.fill(capPath, with: .color(isPeak && peakGlowStrength > 0.5 ? peakColor : tone))
                    case let .gradient(gradient, peakHours):
                        layer.fill(capPath, with: .linearGradient(gradient, startPoint: CGPoint(x: cx, y: runTop), endPoint: CGPoint(x: cx, y: runBottom)))

                        if !peakHours.isEmpty && peakGlowStrength > 0.02 {
                            let glowStops: [Gradient.Stop] = [.init(color: peakColor.opacity(0.0), location: 0.0), .init(color: peakColor.opacity(peakGlowStrength), location: 0.14), .init(color: peakColor.opacity(peakGlowStrength), location: 0.86), .init(color: peakColor.opacity(0.0), location: 1.0)]
                            for h in peakHours {
                                let bandTop = top + CGFloat(h) * hourH - 1.5, bandBottom = top + CGFloat(h + 1) * hourH + 1.5
                                layer.fill(Path(CGRect(x: x0, y: bandTop, width: barW, height: bandBottom - bandTop)), with: .linearGradient(Gradient(stops: glowStops), startPoint: CGPoint(x: cx, y: bandTop), endPoint: CGPoint(x: cx, y: bandBottom)))
                            }
                        }
                    }
                }
            }

            if let sDay = selectedDay, let sHour = selectedHour, (0..<7).contains(sDay), (0..<24).contains(sHour) {
                let cx = left + (CGFloat(sDay) + 0.5) * colW, yMid = top + (CGFloat(sHour) + 0.5) * hourH
                context.stroke(Path { $0.addLines([CGPoint(x: left, y: yMid), CGPoint(x: left + plot.w, y: yMid)]) }, with: .color(peakColor.opacity((isDark ? 0.52 : 0.48) * focusProgress)), style: StrokeStyle(lineWidth: 1.0, dash: [3.0, 3.0]))
                let ringInk = isDark ? Color(red: 0.08, green: 0.09, blue: 0.12) : Color.white
                for (r, color) in [(7.5 as CGFloat, peakColor.opacity(0.26 * focusProgress)), (4.8, ringInk.opacity(0.95 * focusProgress)), (3.8, peakColor.opacity(focusProgress))] {
                    context.fill(Path(ellipseIn: CGRect(x: cx - r, y: yMid - r, width: r * 2, height: r * 2)), with: .color(color))
                }
            }
        }
    }
}
