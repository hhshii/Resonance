import Observation
import SwiftUI

enum ChartStudioSection: String, CaseIterable, Identifiable {
    case trend = "趋势"
    case clock = "表盘"
    case calendar = "足迹"
    var id: Self { self }

    var localizedTitle: String {
        switch self {
        case .trend: L10n.tr("rhythm.section.trend")
        case .clock: L10n.tr("rhythm.section.clock")
        case .calendar: L10n.tr("rhythm.section.calendar")
        }
    }
}

// MARK: - SPACE 2: Tactile Time Observatory (Trend, 360° Chronometer + Weekly Matrix, Heatmap & Calendar)

@MainActor
@Observable
private final class ClockSelectionModel {
    var focusedHour: Int? = nil
    var matrixDay: Int?
    var matrixHour: Int?
}

private struct TimingDaySelection: Identifiable {
    let day: Int
    var id: Int { day }
}

struct ChartsStudioStage: View {
    let section: ChartStudioSection
    @Binding var chosenCalendarDate: Date?
    let report: ListeningReport
    let signature: ListeningSignature
    let highlights: ListeningHighlights
    let devices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    var deviceZoomNamespace: Namespace.ID? = nil
    let duration: (Double) -> String
    let onInspectDay: (ListeningDay) -> Void
    let onOpenMonthJump: (Date) -> Void
    var onInspectDevice: ((DeviceListeningTotal, DeviceZoomOrigin) -> Void)? = nil

    @State private var clockModel = ClockSelectionModel()
    @State private var openTimingDay: TimingDaySelection?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var activeCalendarDate: Date {
        if let chosenCalendarDate, let first = report.days.first, let last = report.days.last,
           (first.date...last.date).contains(chosenCalendarDate) {
            return chosenCalendarDate
        }
        return report.days.last(where: { $0.seconds > 0 })?.date ?? report.days.last?.date ?? .now
    }

    private var recentCalendarDays: ArraySlice<ListeningDay> {
        guard let last = report.days.last,
              let end = calendar.dateInterval(of: .day, for: last.date)?.end,
              let start = calendar.date(byAdding: .month, value: -6, to: end) else {
            return report.days[...]
        }
        return report.days[dayIndex(onOrAfter: start)...]
    }

    private var sectionLeadingWeight: CGFloat {
        switch section {
        case .trend: 0.56
        case .clock: 0.50
        case .calendar: 0.56
        }
    }

    private func timingExplorer(_ mode: TimingExplorerLayoutMode, fillsHeight: Bool = false) -> some View {
        @Bindable var selection = clockModel
        return TimingExplorer(
            report: report,
            duration: duration,
            selectedDay: $selection.matrixDay,
            selectedHour: $selection.matrixHour,
            layoutMode: mode,
            fillsHeight: fillsHeight,
            onOpenDay: { openTimingDay = TimingDaySelection(day: $0) }
        )
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 16, leadingWeight: sectionLeadingWeight) { ctx in
                switch section {
                case .trend:
                    OperableTrendChart(
                        report: report,
                        duration: duration,
                        title: L10n.tr("chart.multiscale_title"),
                        compact: false,
                        fillsHeight: false,
                        accessibilityPrefix: "charts-trend"
                    )
                    .transition(.opacity)
                    .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : .leading)

                    let factsCols = typeSize.isAccessibilitySize ? 1 : (ctx.tier == .expanded ? 3 : (ctx.isWideUnfolded ? 2 : 1))
                    listeningFactsSection(columnCount: factsCols)
                        .transition(.opacity)
                        .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : .trailing)

                case .clock:
                    let hourBinding = Binding<Int?>(
                        get: { clockModel.focusedHour },
                        set: { clockModel.focusedHour = $0 }
                    )
                    if ctx.isWideUnfolded {
                        CircadianChronometerSection(
                            signature: signature,
                            duration: duration,
                            layoutMode: .dialOnly,
                            fillsHeight: true,
                            focusedHour: hourBinding
                        )
                        .transition(.opacity)
                        .dashboardColumn(.rowLeading)

                        timingExplorer(.matrixOnly, fillsHeight: true)
                            .transition(.opacity)
                            .dashboardColumn(.rowTrailing)

                        CircadianChronometerSection(
                            signature: signature,
                            duration: duration,
                            layoutMode: .daypartsOnly,
                            fillsHeight: true,
                            focusedHour: hourBinding
                        )
                        .transition(.opacity)
                        .dashboardColumn(.rowLeading)

                        timingExplorer(.comparisonOnly, fillsHeight: true)
                            .transition(.opacity)
                            .dashboardColumn(.rowTrailing)
                    } else {
                        CircadianChronometerSection(
                            signature: signature,
                            duration: duration,
                            focusedHour: hourBinding
                        )
                        .transition(.opacity)
                        .dashboardColumn(.leading)

                        timingExplorer(.combined)
                            .transition(.opacity)
                            .dashboardColumn(.trailing)
                    }

                case .calendar:
                    let monthCtx = activeMonthContext
                    let recentDays = recentCalendarDays
                    let showsHeatmap = !typeSize.isAccessibilitySize && recentDays.count >= 7
                    if showsHeatmap {
                        GitHubListeningHeatmap(
                            days: Array(recentDays),
                            calendar: calendar,
                            duration: duration,
                            availableWidth: ctx.isWideUnfolded ? ctx.width : 0,
                            onOpenDay: { day in
                                chosenCalendarDate = day.date
                                if day.seconds > 0 { onInspectDay(day) }
                            }
                        )
                        .transition(.opacity)
                        .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : .leading)
                    }
                    if ctx.isWideUnfolded {
                        monthlyCalendarCard(ctx: monthCtx, fillsHeight: true, hideSelectedBanner: true)
                            .transition(.opacity)
                            .dashboardColumn(.rowLeading)
                        selectedDaySpotlightCard(ctx: monthCtx, fillsHeight: true)
                            .transition(.opacity)
                            .dashboardColumn(.rowTrailing)
                    } else {
                        monthlyCalendarCard(ctx: monthCtx, fillsHeight: false, hideSelectedBanner: false)
                            .transition(.opacity)
                            .dashboardColumn(showsHeatmap ? .trailing : .fullWidth)
                    }
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 34)
        }
        .trackStudioScrollHeader()
        .sheet(item: $openTimingDay) { selection in
            TimingDayDetailSheet(
                day: selection.day,
                report: report,
                peakColor: themeColor.heatmapColor(level: 4, scheme: scheme),
                calendar: calendar,
                duration: duration
            )
        }
    }

    // MARK: - Listening Superlatives & Records ("聆听趣闻")

    @ViewBuilder
    private func listeningFactsSection(columnCount: Int) -> some View {
        let isGrid = columnCount >= 2
        if !highlights.facts.isEmpty {
            SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: isGrid ? 12 : 0, fillsHeight: false) {
                Text(L10n.tr("highlights.facts_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .padding(.bottom, isGrid ? 0 : 10)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("highlights-facts-title")

                if isGrid {
                    let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: columnCount)
                    LazyVGrid(columns: cols, spacing: 10) {
                        ForEach(highlights.facts) { fact in
                            factRow(fact, compactWell: true)
                        }
                    }
                } else {
                    ForEach(Array(highlights.facts.enumerated()), id: \.element.id) { idx, fact in
                        factRow(fact, compactWell: false)

                        if idx + 1 < highlights.facts.count {
                            EditorialRule()
                        }
                    }
                }
            }
        }
    }

    private func factRow(_ fact: ListeningFunFact, compactWell: Bool) -> some View {
        let iconTint = fact.accent.color
        return HStack(alignment: .center, spacing: 12) {
            Image(systemName: fact.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(iconTint)
                .frame(width: 34, height: 34)
                .background(iconTint.opacity(scheme == .dark ? 0.16 : 0.13), in: Circle())
                .overlay(
                    Circle().strokeBorder(iconTint.opacity(scheme == .dark ? 0.22 : 0.14), lineWidth: 0.5)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2.5) {
                Text(fact.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.muted)
                Text(fact.detail)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(0)

            Spacer(minLength: 8)

            Text(fact.value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, compactWell ? 11 : 10)
        .padding(.horizontal, compactWell ? 13 : 0)
        .background {
            if compactWell {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Palette.innerWell)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Redesigned Monthly Calendar Card (1-Tap Month Ribbon + Year×Month Grid Picker + Airy Day Circles)

    private struct ActiveMonthContext {
        let months: [ListeningPeriod]
        let monthIndex: Int
        let month: Date
        let days: [ListeningDay]
        let selected: ListeningDay?
        let monthTotal: Double
        let monthActiveDays: Int
        let monthPeak: ListeningDay?
    }

    private var activeMonthContext: ActiveMonthContext {
        let months = report.periods(.month)
        let monthIndex = max(0, insertionIndex(in: months, after: activeCalendarDate, key: \.date) - 1)
        let month = months.indices.contains(monthIndex) ? months[monthIndex].date : activeCalendarDate
        let first = dayIndex(onOrAfter: month)
        let end = monthIndex + 1 < months.count ? dayIndex(onOrAfter: months[monthIndex + 1].date) : report.days.count
        let days = Array(report.days[first..<end])
        let selectedIdx = min(max(0, dayIndex(onOrAfter: activeCalendarDate) - first), max(0, days.count - 1))
        let selected = days.indices.contains(selectedIdx) ? days[selectedIdx] : nil
        let monthTotal = days.reduce(0) { $0 + $1.seconds }
        let monthActiveDays = days.filter { $0.seconds > 0 }.count
        let monthPeak = days.max(by: { $0.seconds < $1.seconds }).flatMap { $0.seconds > 0 ? $0 : nil }
        return ActiveMonthContext(
            months: months,
            monthIndex: monthIndex,
            month: month,
            days: days,
            selected: selected,
            monthTotal: monthTotal,
            monthActiveDays: monthActiveDays,
            monthPeak: monthPeak
        )
    }

    private func monthlyCalendarCard(ctx: ActiveMonthContext, fillsHeight: Bool, hideSelectedBanner: Bool = false) -> some View {
        let months = ctx.months
        let monthIndex = ctx.monthIndex
        let month = ctx.month
        let days = ctx.days
        let selected = ctx.selected
        let monthTotal = ctx.monthTotal
        let monthActiveDays = ctx.monthActiveDays

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            // Top bar: Year-Month grid sheet trigger (left) + paired compact stepper arrows (right)
            let headerLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
            headerLayout {
                Button {
                    TactileEngine.shared.faderDetent()
                    onOpenMonthJump(month)
                } label: {
                    HStack(spacing: 6) {
                        Text(L10n.dateYM(month))
                            .font(.title3.weight(.bold))
                            .tracking(-0.3)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : Motion.snappy, value: month)
                            .accessibilityIdentifier("calendar-month-title")
                        Image(systemName: "chevron.down.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(Palette.accent.opacity(0.85))
                    }
                    .padding(.vertical, 4)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("calendar-month-jump-button")

                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                HStack(spacing: 2) {
                    navArrow(
                        L10n.tr("calendar.prev_month"),
                        left: true,
                        enabled: monthIndex > 0,
                        accessibilityId: "calendar-prev-month"
                    ) {
                        chooseMonth(months[monthIndex - 1].date)
                    }
                    navArrow(
                        L10n.tr("calendar.next_month"),
                        left: false,
                        enabled: monthIndex + 1 < months.count,
                        accessibilityId: "calendar-next-month"
                    ) {
                        chooseMonth(months[monthIndex + 1].date)
                    }
                }
            }

            if !hideSelectedBanner, let selected {
                Button {
                    guard selected.seconds > 0 else { return }
                    TactileEngine.shared.faderDetent(accent: true)
                    onInspectDay(selected)
                } label: {
                    let bannerLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
                    bannerLayout {
                        VStack(alignment: .leading, spacing: 2) {
                            Group {
                                if selected.seconds > 0 {
                                    MetricDurationText(seconds: selected.seconds, style: .bento)
                                } else {
                                    Text(L10n.tr("calendar.no_record_day"))
                                        .font(.system(size: 22, weight: .bold, design: .rounded))
                                        .foregroundStyle(Palette.muted)
                                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                }
                            }
                            .accessibilityIdentifier("calendar-day-reading")
                            Text(L10n.dateMDWeekday(selected.date))
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: selected.id)
                        }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                            Text(L10n.fmt("calendar.month_total_fmt", duration(monthTotal)))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: monthTotal)
                            Text(L10n.fmt("calendar.month_active_fmt", monthActiveDays))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Palette.subtleInk)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: monthActiveDays)
                        }
                        if selected.seconds > 0 {
                            if typeSize.isAccessibilitySize {
                                Label(L10n.tr("gear.open_profile"), systemImage: "chevron.forward")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.accentInk)
                            } else {
                                Image(systemName: "chevron.forward")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Palette.accentInk)
                                    .padding(.leading, 4)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
            }

            if selected != nil && !months.isEmpty {
                VStack(spacing: 8) {
                    InteractiveTimePager(
                        pageCount: months.count,
                        currentIndex: monthIndex,
                        resetID: "\(report.days.count)-\(months.count)-\(Int(months.first?.date.timeIntervalSince1970 ?? 0))-\(Int(months.last?.date.timeIntervalSince1970 ?? 0))",
                        pageGap: 16,
                        clipInset: 6,
                        onSelectIndex: { newIdx in
                            guard months.indices.contains(newIdx) else { return }
                            chooseMonth(months[newIdx].date)
                        }
                    ) { idx, isCurrent in
                        let pageDays = isCurrent ? days : monthDays(at: idx, months: months)
                        LuminousCalendarGrid(
                            days: pageDays,
                            selected: isCurrent ? selected : nil,
                            calendar: calendar,
                            duration: duration,
                            onSelect: { day in
                                if chosenCalendarDate != day.date {
                                    TactileEngine.shared.dialTick(intensityNormalized: day.seconds > 0 ? 0.55 : 0.2)
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        chosenCalendarDate = day.date
                                    }
                                }
                            },
                            onOpenDetail: { day in
                                guard day.seconds > 0 else { return }
                                TactileEngine.shared.lockConfirm()
                                onInspectDay(day)
                            }
                        )
                    }
                    .accessibilityIdentifier("calendar-month-pager")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .decrement:
                            guard monthIndex > 0 else { return }
                            TactileEngine.shared.faderDetent()
                            chooseMonth(months[monthIndex - 1].date)
                        case .increment:
                            guard monthIndex + 1 < months.count else { return }
                            TactileEngine.shared.faderDetent()
                            chooseMonth(months[monthIndex + 1].date)
                        @unknown default:
                            break
                        }
                    }
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Wide-Canvas Inline Selected Day Spotlight (Eliminates Calendar Column Void on iPad)

    private func selectedDaySpotlightCard(ctx: ActiveMonthContext, fillsHeight: Bool) -> some View {
        let selected = ctx.selected
        let avgDay = report.insights.activeDayAverage
        let monthAvg = ctx.monthActiveDays > 0 ? ctx.monthTotal / Double(ctx.monthActiveDays) : 0

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 16, fillsHeight: fillsHeight) {
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("calendar.day_sheet_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                Spacer(minLength: 4)
                if let selected {
                    if selected.seconds > 0 {
                        Button {
                            TactileEngine.shared.faderDetent(accent: true)
                            onInspectDay(selected)
                        } label: {
                            HStack(spacing: 4) {
                                Text(L10n.dateYMDWeekday(selected.date))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                            }
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Palette.accent.opacity(scheme == .dark ? 0.18 : 0.10), in: Capsule())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                        .hoverEffect(.highlight)
                    } else {
                        Text(L10n.dateYMDWeekday(selected.date))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }

            if let selected {
                VStack(alignment: .leading, spacing: 6) {
                    Group {
                        if selected.seconds > 0 {
                            MetricDurationText(seconds: selected.seconds, style: .hero)
                        } else {
                            Text(L10n.tr("calendar.no_record_day"))
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .tracking(-0.8)
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .accessibilityIdentifier("calendar-day-reading")

                    let hasRatio = selected.seconds > 0 && avgDay > 0
                    let ratio = avgDay > 0 ? selected.seconds / avgDay : 0
                    Text(hasRatio ? L10n.fmt("calendar.day_ratio_fmt", ratio.formatted(.number.precision(.fractionLength(1)))) : " ")
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .opacity(hasRatio ? 1 : 0)
                        .accessibilityHidden(!hasRatio)
                }

                let dayDuration = max(1.0, calendar.dateInterval(of: .day, for: selected.date)?.duration ?? 86400.0)
                let dayShare = min(1.0, selected.seconds / dayDuration)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L10n.tr("calendar.share_of_24h"))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Palette.muted)
                        Spacer()
                        Text(L10n.sharePercent(dayShare))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                    AcousticProgressBar(fraction: dayShare, color: Palette.accent, height: 6)

                    EditorialRule().padding(.top, 2)
                    HStack {
                        Text(L10n.tr("gear.meta.db_ref"))
                            .font(.caption)
                            .foregroundStyle(Palette.subtleInk)
                        Spacer()
                        Text(selected.decibels.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB(A)" } ?? "—")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(selected.decibels != nil ? Color.primary : Palette.muted)
                    }
                }
                .padding(14)
                .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            Spacer(minLength: 4)

            EditorialRule()

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.dateYM(ctx.month))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(L10n.fmt("calendar.month_active_fmt", ctx.monthActiveDays))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("gear.detail.total"))
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                        Text(duration(ctx.monthTotal))
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("bento.daily_avg"))
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                        Text(monthAvg > 0 ? duration(monthAvg) : "—")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                if let peak = ctx.monthPeak {
                    Button {
                        TactileEngine.shared.faderDetent(accent: true)
                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                            chosenCalendarDate = peak.date
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "flame.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Palette.accent)
                            Text(L10n.dateMD(peak.date))
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(duration(peak.seconds))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(Palette.accent)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(Palette.accent.opacity(scheme == .dark ? 0.14 : 0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func navArrow(
        _ label: String,
        left: Bool,
        enabled: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Image(systemName: left ? "chevron.left" : "chevron.right")
                .font(.caption.weight(.bold))
                .frame(width: 32, height: 32)
                .background(Palette.innerWell, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Palette.subtleInk.opacity(0.32))
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(accessibilityId)
    }

    private func monthDays(at monthIndex: Int, months: [ListeningPeriod]) -> [ListeningDay] {
        guard months.indices.contains(monthIndex) else { return [] }
        let first = dayIndex(onOrAfter: months[monthIndex].date)
        let end = monthIndex + 1 < months.count ? dayIndex(onOrAfter: months[monthIndex + 1].date) : report.days.count
        guard first <= end else { return [] }
        return Array(report.days[first..<end])
    }

    private func chooseMonth(_ month: Date) {
        let index = dayIndex(onOrAfter: month)
        let next = calendar.date(byAdding: .month, value: 1, to: month) ?? month
        let end = dayIndex(onOrAfter: next)
        let slice = report.days[index..<end]
        chosenCalendarDate = slice.last(where: { $0.seconds > 0 })?.date ?? slice.last?.date
    }

    private func dayIndex(onOrAfter date: Date) -> Int {
        var low = 0, high = report.days.count
        while low < high {
            let mid = low + (high - low) / 2
            if report.days[mid].date < date { low = mid + 1 } else { high = mid }
        }
        return low
    }

    private func insertionIndex<T>(in entries: [T], after date: Date, key: KeyPath<T, Date>) -> Int {
        var low = 0, high = entries.count
        while low < high {
            let mid = low + (high - low) / 2
            if !(entries[mid][keyPath: key] > date) { low = mid + 1 } else { high = mid }
        }
        return low
    }
}

// MARK: - GitHub-Style Annual Contribution Heatmap (53-Week Scrollable Grid, Month Headers, Weekday Axis & Tap-to-Inspect)

private struct LeftToRightGradientReveal: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        if progress >= 0.999 {
            content
        } else {
            // Zero-GeometryReader feathered wipe mask using normalized UnitPoint coordinates
            let p = max(0, progress)
            let feather: CGFloat = 0.28
            let leadingEdge = (1.0 + feather) * p - feather
            let trailingEdge = (1.0 + feather) * p
            content.mask {
                LinearGradient(
                    colors: [.black, .black.opacity(0.45), .clear],
                    startPoint: UnitPoint(x: leadingEdge, y: 0.5),
                    endPoint: UnitPoint(x: trailingEdge, y: 0.5)
                )
            }
        }
    }
}

private struct HeatmapGridData {
    let activeCount: Int
    let weekCount: Int
    let padded: [ListeningDay?]
    let levels: [UInt8]
    let dayByID: [Date: ListeningDay]
    let monthHeaders: [(week: Int, label: String)]

    init(days: [ListeningDay], calendar: Calendar) {
        let nonZero = days.lazy.map(\.seconds).filter { $0 > 0 }.sorted()
        let q1 = nonZero.isEmpty ? 900.0 : nonZero[nonZero.count / 4]
        let q2 = nonZero.isEmpty ? 2700.0 : nonZero[nonZero.count / 2]
        let q3 = nonZero.isEmpty ? 5400.0 : nonZero[(nonZero.count * 3) / 4]
        self.activeCount = nonZero.count

        let leadingPad = days.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        var padded: [ListeningDay?] = Array(repeating: nil, count: leadingPad)
        padded.reserveCapacity(leadingPad + days.count)
        var levels: [UInt8] = Array(repeating: 0, count: leadingPad)
        levels.reserveCapacity(leadingPad + days.count)
        var lookup: [Date: ListeningDay] = [:]
        lookup.reserveCapacity(days.count)

        for day in days {
            padded.append(day)
            lookup[day.id] = day
            let sec = day.seconds
            let lvl: UInt8
            if sec <= 0 { lvl = 0 }
            else if sec <= q1 { lvl = 1 }
            else if sec <= q2 { lvl = 2 }
            else if sec <= q3 { lvl = 3 }
            else { lvl = 4 }
            levels.append(lvl)
        }

        let weekCount = max(1, Int(ceil(Double(padded.count) / 7.0)))
        self.padded = padded
        self.levels = levels
        self.dayByID = lookup
        self.weekCount = weekCount

        let weekFirstDays: [Date?] = (0..<weekCount).map { w in
            let lo = w * 7
            let hi = min(padded.count, lo + 7)
            for idx in lo..<hi {
                if let d = padded[idx]?.date { return d }
            }
            return nil
        }

        var raw: [(Int, String)] = []
        var prevMonth: Int?
        for w in 0..<weekCount {
            guard let weekStart = weekFirstDays[w] else {
                prevMonth = nil
                continue
            }
            let m = calendar.component(.month, from: weekStart)
            if prevMonth != m {
                raw.append((w, L10n.monthShort(weekStart)))
            }
            prevMonth = m
        }
        var filtered: [(Int, String)] = []
        for item in raw {
            if let last = filtered.last, item.0 - last.0 < 3 {
                if last.0 == 0 {
                    filtered[filtered.count - 1] = item
                }
                continue
            }
            filtered.append(item)
        }
        self.monthHeaders = filtered
    }
}

@MainActor
private enum HeatmapGridCache {
    private static var entries: [Int: HeatmapGridData] = [:]
    private static var order: [Int] = []

    static func resolve(signature: Int, days: [ListeningDay], calendar: Calendar) -> HeatmapGridData {
        if let hit = entries[signature] {
            return hit
        }
        let built = HeatmapGridData(days: days, calendar: calendar)
        entries[signature] = built
        order.removeAll { $0 == signature }
        order.insert(signature, at: 0)
        if order.count > 6 {
            let evicted = order.dropFirst(6)
            for key in evicted { entries.removeValue(forKey: key) }
            order = Array(order.prefix(6))
        }
        return built
    }
}

private struct GitHubListeningHeatmap: View {
    let days: [ListeningDay]
    let calendar: Calendar
    let duration: (Double) -> String
    var availableWidth: CGFloat = 0
    let onOpenDay: (ListeningDay) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.locale) private var locale
    @State private var selectedDate: Date?
    @State private var revealProgress: CGFloat = 0

    private static func dataSignature(days: [ListeningDay], calendar: Calendar, localeID: String) -> Int {
        var hasher = Hasher()
        hasher.combine(days.count)
        hasher.combine(days.first?.date)
        hasher.combine(days.last?.date)
        for day in days { hasher.combine(day.seconds) }
        hasher.combine(calendar.timeZone.identifier)
        hasher.combine(localeID)
        return hasher.finalize()
    }

    private func selectedDay(in grid: HeatmapGridData) -> ListeningDay? {
        guard let target = selectedDate else { return nil }
        return grid.dayByID[target]
    }

    private func resolvedGridMetrics(weekCount: Int) -> (cellSize: CGFloat, cellGap: CGFloat) {
        guard availableWidth >= 640, weekCount > 0 else { return (11.5, 3.2) }
        let plotWidth = max(240, availableWidth - 62)
        let step = plotWidth / CGFloat(weekCount)
        if step >= 11.5 {
            let gap: CGFloat = step >= 17.5 ? 3.8 : (step >= 14.0 ? 3.2 : 2.6)
            let cell = min(15.5, max(9.0, floor((step - gap) * 2) / 2))
            return (cell, gap)
        }
        return (11.5, 3.2)
    }

    // Luminous 5-step palette synchronized with the active Studio Theme Color
    private func githubColor(level: Int) -> Color {
        themeColor.heatmapColor(level: level, scheme: scheme)
    }

    var body: some View {
        let _ = locale
        let signature = Self.dataSignature(days: days, calendar: calendar, localeID: L10n.effectiveLanguagePrefix)
        let grid = HeatmapGridCache.resolve(signature: signature, days: days, calendar: calendar)
        let activeCount = grid.activeCount
        let padded = grid.padded
        let levels = grid.levels
        let weekCount = grid.weekCount
        let monthHeaders = grid.monthHeaders
        let metrics = resolvedGridMetrics(weekCount: weekCount)
        let cellSize = metrics.cellSize
        let cellGap = metrics.cellGap
        let colStep = cellSize + cellGap
        let paletteColors: [Color] = (0..<5).map { themeColor.heatmapColor(level: $0, scheme: scheme) }

        SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("heatmap.github_title"))
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(L10n.fmt("heatmap.active_of_total_fmt", activeCount, days.count))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                        .contentTransition(reduceMotion ? .identity : .numericText(value: Double(activeCount)))
                        .animation(reduceMotion ? nil : Motion.snappy, value: activeCount)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                let picked = selectedDay(in: grid)
                Button {
                    if let picked, picked.seconds > 0 { onOpenDay(picked) }
                } label: {
                    HStack(spacing: 4) {
                        Text(picked.map { L10n.dateMAbbrD($0.date) } ?? " ")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                        Text(picked.map { $0.seconds > 0 ? duration($0.seconds) : L10n.tr("common.no_record") } ?? " ")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle((picked?.seconds ?? 0) > 0 ? paletteColors[3] : Palette.muted)
                            .lineLimit(1)
                        if (picked?.seconds ?? 0) > 0 {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 9).padding(.vertical, 4.5)
                    .background(Palette.innerWell, in: Capsule())
                }
                .buttonStyle(.plain)
                .opacity(picked != nil ? 1 : 0)
                .allowsHitTesting(picked != nil)
                .accessibilityHidden(picked == nil)
                .animation(reduceMotion ? nil : Motion.snappy, value: picked?.id)
            }

            // Pinned left weekday labels + full-width horizontally scrollable GitHub matrix (anchored to latest week!)
            HStack(alignment: .top, spacing: 6) {
                // Left weekday axis aligned with Mon (row 0), Wed (row 2), Fri (row 4)
                VStack(alignment: .trailing, spacing: cellGap) {
                    Color.clear.frame(width: 1, height: 15) // aligns under month header row
                    ForEach(0..<7, id: \.self) { row in
                        Group {
                            if row == 0 || row == 2 || row == 4 {
                                Text(L10n.weekdayNarrow(row, calendar: calendar))
                                    .font(.system(size: 9.5, weight: .medium))
                                    .foregroundStyle(Palette.subtleInk)
                                    .lineLimit(1)
                            } else {
                                Color.clear.frame(width: 1)
                            }
                        }
                        .frame(height: cellSize)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityHidden(true)

                let heatmapContent = VStack(alignment: .leading, spacing: 4) {
                    // Top GitHub Month Header Row
                    ZStack(alignment: .leading) {
                        Color.clear.frame(width: CGFloat(weekCount) * colStep, height: 14)
                        ForEach(monthHeaders, id: \.week) { header in
                            Text(header.label)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Palette.subtleInk)
                                .fixedSize()
                                .offset(x: CGFloat(header.week) * colStep)
                        }
                    }

                    // Single-Pass Metal Canvas with batched level paths (isolated from `selectedDate` so scrubbing never rebuilds 730 rects!)
                    let gridWidth = CGFloat(weekCount) * colStep - cellGap
                    let gridHeight = 7.0 * colStep - cellGap
                    ZStack {
                        HeatmapBatchedCellsCanvas(
                            weekCount: weekCount,
                            padded: padded,
                            levels: levels,
                            colStep: colStep,
                            cellSize: cellSize,
                            paletteColors: paletteColors,
                            isDark: scheme == .dark
                        )
                        .id(signature)
                        .transition(reduceMotion ? .identity : .opacity)
                    }
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: signature)
                    .overlay {
                        if let pickedID = selectedDate,
                           let idx = padded.firstIndex(where: { $0?.id == pickedID }) {
                            let week = idx / 7
                            let row = idx % 7
                            RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                                .strokeBorder(Color.primary, lineWidth: 1.5)
                                .frame(width: cellSize - 1.5, height: cellSize - 1.5)
                                .position(
                                    x: CGFloat(week) * colStep + cellSize * 0.5,
                                    y: CGFloat(row) * colStep + cellSize * 0.5
                                )
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width: max(cellSize, gridWidth), height: gridHeight)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        selectHeatmapPoint(location, colStep: colStep, weekCount: weekCount, padded: padded, levels: levels)
                    }
                    .gesture(
                        LongPressGesture(minimumDuration: 0.18)
                            .sequenced(before: DragGesture(minimumDistance: 0))
                            .onChanged { value in
                                if case .second(true, let drag?) = value {
                                    selectHeatmapPoint(drag.location, colStep: colStep, weekCount: weekCount, padded: padded, levels: levels)
                                }
                            }
                    )
                }
                .padding(.vertical, 2)

                let fitsDirectly = availableWidth >= 640 && (CGFloat(weekCount) * colStep - cellGap) <= max(240, availableWidth - 54)
                Group {
                    if fitsDirectly {
                        heatmapContent
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            heatmapContent
                        }
                        .frame(maxWidth: .infinity)
                        .defaultScrollAnchor(.trailing)
                    }
                }
                .modifier(LeftToRightGradientReveal(progress: reduceMotion ? 1.0 : revealProgress))
                .task {
                    guard revealProgress < 0.999 else { return }
                    if reduceMotion {
                        revealProgress = 1.0
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(70))
                    guard !Task.isCancelled else { return }
                    withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 0.88)) {
                        revealProgress = 1.0
                    }
                }
            }

            // Classic GitHub Footer: "Less [][][][][] More"
            HStack(spacing: 3.5) {
                Spacer()
                Text(L10n.tr("common.less"))
                ForEach(0..<5, id: \.self) { lvl in
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(paletteColors[lvl])
                        .frame(width: 10, height: 10)
                        .overlay {
                            RoundedRectangle(cornerRadius: 2.5)
                                .strokeBorder(scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.06), lineWidth: 0.5)
                        }
                }
                Text(L10n.tr("common.more"))
            }
            .font(.caption2)
            .foregroundStyle(Palette.subtleInk)
            .accessibilityHidden(true)
        }
    }

    private func selectHeatmapPoint(
        _ location: CGPoint,
        colStep: CGFloat,
        weekCount: Int,
        padded: [ListeningDay?],
        levels: [UInt8]
    ) {
        let week = Int(floor(location.x / colStep))
        let row = Int(floor(location.y / colStep))
        guard (0..<weekCount).contains(week), (0..<7).contains(row) else { return }
        let idx = week * 7 + row
        guard padded.indices.contains(idx), let day = padded[idx] else { return }
        guard selectedDate != day.id else { return }
        let lvl = levels[idx]
        TactileEngine.shared.dialTick(intensityNormalized: lvl > 0 ? 0.55 : 0.2, decibels: day.decibels)
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            selectedDate = day.id
        }
    }
}

private struct HeatmapBatchedCellsCanvas: View {
    let weekCount: Int
    let padded: [ListeningDay?]
    let levels: [UInt8]
    let colStep: CGFloat
    let cellSize: CGFloat
    let paletteColors: [Color]
    let isDark: Bool

    var body: some View {
        Canvas { ctx, _ in
            let strokeColor = isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04)
            var bucketPaths = Array(repeating: Path(), count: 5)
            var allBorders = Path()

            for week in 0..<weekCount {
                let x = CGFloat(week) * colStep
                for row in 0..<7 {
                    let idx = week * 7 + row
                    guard padded.indices.contains(idx), padded[idx] != nil else { continue }
                    let lvl = Int(levels[idx])
                    let rect = CGRect(x: x, y: CGFloat(row) * colStep, width: cellSize, height: cellSize)
                    bucketPaths[lvl].addRoundedRect(in: rect, cornerSize: CGSize(width: 3.2, height: 3.2))
                    allBorders.addRoundedRect(in: rect, cornerSize: CGSize(width: 3.2, height: 3.2))
                }
            }
            for lvl in 0..<5 where !bucketPaths[lvl].isEmpty {
                ctx.fill(bucketPaths[lvl], with: .color(paletteColors[lvl]))
            }
            ctx.stroke(allBorders, with: .color(strokeColor), lineWidth: 0.5)
        }
    }
}

// MARK: - Monthly Calendar Grid (Swipe-Paginated by InteractiveTimePager)

private struct LuminousCalendarGrid: View {
    let days: [ListeningDay]
    let selected: ListeningDay?
    let calendar: Calendar
    let duration: (Double) -> String
    let onSelect: (ListeningDay) -> Void
    let onOpenDetail: (ListeningDay) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.appThemeColor) private var themeColor

    private let columns = Array(repeating: GridItem(.flexible(minimum: 44), spacing: 0), count: 7)

    var body: some View {
        let _ = locale
        let maximum = max(days.map(\.seconds).max() ?? 0, 1)
        let peakDayID = days.max(by: { $0.seconds < $1.seconds })?.id
        let gap = days.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0

        if typeSize.isAccessibilitySize {
            dateList
        } else {
            ViewThatFits(in: .horizontal) {
                VStack(spacing: 8) {
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { idx in
                            Text(L10n.weekdayNarrow(idx, calendar: calendar))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Palette.muted)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)

                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(0..<gap, id: \.self) { _ in Color.clear.frame(height: 44).accessibilityHidden(true) }
                        ForEach(days) { day in
                            dateButton(day) {
                                dayCircle(day, peakDayID: peakDayID, maximum: maximum)
                            }
                        }
                    }
                }
                .frame(minWidth: 308)
                dateList
            }
        }
    }

    private var dateList: some View {
        VStack(spacing: 4) {
            ForEach(days) { day in
                dateButton(day) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.dateMDWeekday(day.date))
                            .font(.subheadline.weight(.semibold))
                        Text(reading(for: day))
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background {
                        if selected?.id == day.id {
                            RoundedRectangle(cornerRadius: 10).fill(Palette.innerWell)
                        }
                    }
                }
            }
        }
    }

    private func dateButton<Label: View>(_ day: ListeningDay, @ViewBuilder label: () -> Label) -> some View {
        let picked = selected?.id == day.id
        let parts = calendar.dateComponents([.year, .month, .day], from: day.date)
        return Button {
            if picked && day.seconds > 0 {
                onOpenDetail(day)
            } else {
                onSelect(day)
            }
        } label: {
            label()
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(L10n.dateMDWeekday(day.date)), \(reading(for: day))")
        .accessibilityAddTraits(picked ? .isSelected : [])
        .accessibilityIdentifier(String(format: "trend-calendar-%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0))
    }

    private func reading(for day: ListeningDay) -> String {
        day.seconds > 0 ? duration(day.seconds) : L10n.tr("calendar.no_record_day")
    }

    private func dayCircle(_ day: ListeningDay, peakDayID: Date?, maximum: Double) -> some View {
        let picked = selected?.id == day.id
        let isPeak = day.id == peakDayID && day.seconds > 0
        let ratio = day.seconds / maximum
        let useOnAccentInk = isPeak || (day.seconds > 0 && ratio >= 0.84)
        let dayNumber = calendar.component(.day, from: day.date)
        let onAccent = themeColor.onAccentInk(scheme: scheme)
        return VStack(spacing: 2) {
            Text("\(dayNumber)")
                .font(.subheadline.weight(picked || isPeak ? .bold : (day.seconds > 0 ? .semibold : .regular)))
                .monospacedDigit()
                .foregroundStyle(
                    day.seconds > 0
                        ? (useOnAccentInk ? onAccent : Color.primary)
                        : Palette.muted
                )
            Circle()
                .fill(
                    isPeak
                        ? onAccent.opacity(0.95)
                        : (day.seconds > 0 ? (useOnAccentInk ? onAccent.opacity(0.78) : Palette.accent) : Color.clear)
                )
                .frame(width: isPeak ? 4.5 : 3.5, height: isPeak ? 4.5 : 3.5)
        }
        .frame(width: 40, height: 40)
        .background {
            if day.seconds > 0 {
                let fill = isPeak
                    ? Palette.accent
                    : Palette.accent.opacity(scheme == .dark ? (0.16 + 0.70 * ratio) : (0.10 + 0.76 * ratio))
                if picked {
                    Circle()
                        .fill(fill)
                        .shadow(color: Palette.accent.opacity(0.24), radius: 5, y: 2)
                } else {
                    Circle()
                        .fill(fill)
                }
            }
        }
        .overlay {
            if picked {
                Circle()
                    .strokeBorder(Palette.accent, lineWidth: 2)
                    .padding(-3)
            } else if isPeak {
                Circle()
                    .strokeBorder(
                        scheme == .dark ? Color.white.opacity(0.36) : Palette.accentDeep.opacity(0.32),
                        lineWidth: 1.2
                    )
            }
        }
        .scaleEffect(picked && !reduceMotion ? 1.06 : 1.0)
        .animation(reduceMotion ? nil : Motion.snappy, value: day.seconds)
    }
}

struct TimelineDaySheet: View {
    let day: ListeningDay
    let averageDaySeconds: Double
    let samples: [ListeningSample]
    let samplesRevision: Int
    let scopedDeviceID: String?
    let allHeadphones: [Headphones]
    let calendar: Calendar
    let duration: (Double) -> String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breakdown: ListeningDayBreakdown?
    @State private var selectedDeviceID: String?

    private struct BreakdownTaskKey: Equatable {
        let day: Date
        let revision: Int
        let sampleCount: Int
        let timeZoneID: String
        let deviceID: String?
    }

    private var breakdownKey: BreakdownTaskKey {
        BreakdownTaskKey(
            day: day.date,
            revision: samplesRevision,
            sampleCount: samples.count,
            timeZoneID: calendar.timeZone.identifier,
            deviceID: scopedDeviceID
        )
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
        let ratio = averageDaySeconds > 0 ? day.seconds / averageDaySeconds : 1.0
        let dayDuration = max(1.0, calendar.dateInterval(of: .day, for: day.date)?.duration ?? 86400.0)
        let dayShare = min(1.0, day.seconds / dayDuration)
        let devices = breakdown?.devices ?? []
        let allSessions = breakdown?.sessions ?? []
        let filteredSessions = selectedDeviceID.map { id in
            allSessions.filter { $0.deviceID == id }
        } ?? allSessions

        NavigationStack {
            ScrollView(showsIndicators: false) {
                AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 16, leadingWeight: 0.46) { ctx in
                    // 1. Compact Day Hero Card
                    SculptedBentoCard(padding: 20, cornerRadius: 26, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(day.date, format: .dateTime.year().month().day().weekday(.wide))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.accent)
                            MetricDurationText(seconds: day.seconds, style: .hero)
                            if averageDaySeconds > 0 {
                                Text(L10n.fmt("calendar.day_ratio_fmt", ratio.formatted(.number.precision(.fractionLength(1)))))
                                    .font(.subheadline)
                                    .foregroundStyle(Palette.muted)
                            }
                        }

                        EditorialRule()

                        VStack(spacing: 8) {
                            HStack {
                                Text(L10n.tr("calendar.share_of_24h"))
                                    .font(.footnote)
                                    .foregroundStyle(Palette.muted)
                                Spacer()
                                Text(L10n.sharePercent(dayShare))
                                    .font(.footnote.weight(.bold))
                                    .monospacedDigit()
                            }
                            AcousticProgressBar(fraction: dayShare, color: Palette.accent, height: 6)

                            if let db = day.decibels {
                                HStack {
                                    Text(L10n.tr("gear.meta.db_ref"))
                                        .font(.caption)
                                        .foregroundStyle(Palette.subtleInk)
                                    Spacer()
                                    Text("\(db.formatted(.number.precision(.fractionLength(1)))) dB(A)")
                                        .font(.caption.weight(.medium))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.muted)
                                }
                                .padding(.top, 2)
                            }
                        }
                    }
                    .dashboardColumn(ctx.useTwoColumns ? .leading : .fullWidth)

                    // 2. Headphones Used Today
                    if !devices.isEmpty, let detail = breakdown {
                        dayDevicesCard(devices: devices, dayInterval: detail.dayInterval, deviceSum: detail.deviceSumSeconds)
                            .dashboardColumn(ctx.useTwoColumns ? .leading : .fullWidth)
                    } else if (breakdown == nil || samples.isEmpty) && day.seconds > 0 {
                        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 0) {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text(L10n.tr("calendar.day_loading_detail"))
                                    .font(.footnote)
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                        .dashboardColumn(ctx.useTwoColumns ? .leading : .fullWidth)
                    }

                    // 3. 24-Hour Timeline Strip & Chronological Listening Sessions
                    if !allSessions.isEmpty, let detail = breakdown {
                        dayTimelineCard(
                            allSessions: allSessions,
                            displayedSessions: filteredSessions,
                            devices: devices,
                            dayInterval: detail.dayInterval
                        )
                        .dashboardColumn(ctx.useTwoColumns ? .trailing : .fullWidth)
                    }
                }
                .padding(.vertical, 16)
            }
            .adaptiveSoftScrollEdgeEffect(for: .vertical)
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("calendar.day_sheet_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationSizing(.page)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(34)
        .task(id: breakdownKey) {
            let targetDate = day.date
            let allSamples = samples
            let cal = calendar
            let deviceID = scopedDeviceID
            let worker = Task.detached(priority: .userInitiated) {
                let scopedSamples = deviceID.map { id in allSamples.filter { $0.device == id } } ?? allSamples
                return ListeningDayBreakdown.make(for: targetDate, samples: scopedSamples, calendar: cal)
            }
            let result = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            breakdown = result
            if let sel = selectedDeviceID, !(result?.devices.contains(where: { $0.deviceID == sel }) ?? false) {
                selectedDeviceID = nil
            }
        }
        .onChange(of: day.date) { _, _ in
            selectedDeviceID = nil
        }
    }

    private func dayDevicesCard(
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
                    .accessibilityIdentifier("day-detail-devices-title")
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
                                HStack(alignment: .center, spacing: 6) {
                                    if canFilter {
                                        Circle()
                                            .fill(segColor)
                                            .frame(width: 7, height: 7)
                                    }
                                    Text(headphone.disambiguatedName(among: allHeadphones))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                        .allowsTightening(true)
                                        .minimumScaleFactor(0.84)
                                        .truncationMode(.tail)
                                    Spacer(minLength: 6)
                                    Text(duration(usage.seconds))
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(isSelected ? segColor : Color.primary)
                                        .fixedSize()
                                        .layoutPriority(1)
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
                                    .fill(segColor.opacity(scheme == .dark ? 0.14 : 0.08))
                                    .overlay {
                                        rowShape.strokeBorder(
                                            segColor.opacity(scheme == .dark ? 0.28 : 0.18),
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
                    .accessibilityIdentifier("day-detail-device-\(idx)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])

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

    private func dayTimelineCard(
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
                    .accessibilityIdentifier("day-detail-timeline-title")
                Spacer(minLength: 4)
                Text(L10n.fmt("calendar.day_sessions_count_fmt", displayedSessions.count))
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Palette.accent.opacity(0.11), in: Capsule())
            }

            // 24-hour visual session track
            dayTimelineStrip(sessions: allSessions, devices: devices, dayInterval: dayInterval)

            EditorialRule()

            // Chronological list of all sessions (always shown in full)
            VStack(spacing: 0) {
                ForEach(Array(displayedSessions.enumerated()), id: \.element.id) { idx, session in
                    daySessionRow(session, index: idx, devices: devices, dayInterval: dayInterval)
                    if idx + 1 < displayedSessions.count {
                        EditorialRule()
                    }
                }
            }
        }
    }

    private func daySessionRow(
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
                        .allowsTightening(true)
                        .truncationMode(.tail)
                    if let db = session.decibels {
                        Text("· \(Int(db.rounded())) dB")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Palette.subtleInk)
                            .fixedSize()
                            .layoutPriority(1)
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
        .accessibilityIdentifier("day-detail-session-\(index)")
    }

    private func dayTimelineStrip(
        sessions: [ListeningDaySession],
        devices: [ListeningDayDeviceUsage],
        dayInterval: DateInterval
    ) -> some View {
        let totalSpan = max(1.0, dayInterval.duration)
        let guides = ListeningDayBreakdown.timelineGuideFractions(in: dayInterval, calendar: calendar)
        let activeFilterID = selectedDeviceID
        return VStack(spacing: 6) {
            Canvas { ctx, size in
                let width = max(1, size.width)
                let height = size.height
                ctx.fill(
                    Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 8),
                    with: .color(Palette.innerWell)
                )

                // Subtle quarter-day guide lines (06:00, 12:00, 18:00)
                let guideY = (height - 22) / 2
                for frac in guides {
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

            ListeningTimelineLabels(guideFractions: guides)
        }
    }
}

// MARK: - Compact Year × 12-Month Grid Jump Picker Sheet

struct MonthJumpSheet: View {
    private struct YearMonthKey: Hashable {
        let year: Int
        let month: Int
    }

    let months: [ListeningPeriod]
    let selectedMonth: Date
    let calendar: Calendar
    let duration: (Double) -> String
    let onSelect: (Date) -> Void

    private let indexedPeriods: [YearMonthKey: ListeningPeriod]
    private let availableYears: [Int]
    private let maxSeconds: Double

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @State private var activeYear: Int

    init(
        months: [ListeningPeriod],
        selectedMonth: Date,
        calendar: Calendar,
        duration: @escaping (Double) -> String,
        onSelect: @escaping (Date) -> Void
    ) {
        self.months = months
        self.selectedMonth = selectedMonth
        self.calendar = calendar
        self.duration = duration
        self.onSelect = onSelect
        _activeYear = State(initialValue: calendar.component(.year, from: selectedMonth))

        var lookup: [YearMonthKey: ListeningPeriod] = [:]
        lookup.reserveCapacity(months.count)
        var yearSet: Set<Int> = []
        var peakSec = 1.0
        for item in months {
            let c = calendar.dateComponents([.year, .month], from: item.date)
            if let y = c.year, let m = c.month {
                lookup[YearMonthKey(year: y, month: m)] = item
                yearSet.insert(y)
            }
            if item.seconds > peakSec { peakSec = item.seconds }
        }
        self.indexedPeriods = lookup
        self.availableYears = yearSet.sorted()
        self.maxSeconds = peakSec
    }

    private func periodFor(year: Int, month: Int) -> ListeningPeriod? {
        indexedPeriods[YearMonthKey(year: year, month: month)]
    }

    var body: some View {
        let years = availableYears
        let yearIdx = years.firstIndex(of: activeYear) ?? max(0, years.count - 1)
        let currentYear = years.indices.contains(yearIdx) ? years[yearIdx] : activeYear

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        Button {
                            guard yearIdx > 0 else { return }
                            TactileEngine.shared.faderDetent()
                            activeYear = years[yearIdx - 1]
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.bold))
                                .frame(width: 36, height: 36)
                                .background(Palette.innerWell, in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(yearIdx > 0 ? Color.primary : Palette.subtleInk.opacity(0.32))
                        .disabled(yearIdx <= 0)
                        .accessibilityLabel(L10n.tr("calendar.prev_year"))
                        .accessibilityIdentifier("month-jump-prev-year")

                        Spacer()

                        Text(String(currentYear))
                            .font(.title2.weight(.bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : Motion.snappy, value: currentYear)
                            .accessibilityIdentifier("month-jump-year-title")

                        Spacer()

                        Button {
                            guard yearIdx + 1 < years.count else { return }
                            TactileEngine.shared.faderDetent()
                            activeYear = years[yearIdx + 1]
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.bold))
                                .frame(width: 36, height: 36)
                                .background(Palette.innerWell, in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(yearIdx + 1 < years.count ? Color.primary : Palette.subtleInk.opacity(0.32))
                        .disabled(yearIdx + 1 >= years.count)
                        .accessibilityLabel(L10n.tr("calendar.next_year"))
                        .accessibilityIdentifier("month-jump-next-year")
                    }
                    .padding(.horizontal, 6)

                    if !years.isEmpty {
                        InteractiveTimePager(
                            pageCount: years.count,
                            currentIndex: yearIdx,
                            resetID: years,
                            pageGap: 16,
                            onSelectIndex: { newIdx in
                                guard years.indices.contains(newIdx) else { return }
                                activeYear = years[newIdx]
                            }
                        ) { idx, _ in
                            let displayYear = years.indices.contains(idx) ? years[idx] : currentYear
                            monthGrid(for: displayYear)
                        }
                        .accessibilityIdentifier("month-jump-year-pager")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("calendar.jump_month_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    private func monthGrid(for year: Int) -> some View {
        let onAccent = themeColor.onAccentInk(scheme: scheme)
        let colCount = typeSize.isAccessibilitySize ? 1 : (horizontalSizeClass == .regular ? 4 : 3)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: colCount), spacing: 10) {
            ForEach(1...12, id: \.self) { m in
                let entry = periodFor(year: year, month: m)
                let isSelected = entry.map { calendar.isDate($0.date, equalTo: selectedMonth, toGranularity: .month) } ?? false
                let sec = entry?.seconds ?? 0
                let ratio = sec / maxSeconds

                let titleColor: Color = isSelected
                    ? onAccent
                    : (entry != nil ? Color.primary : Palette.subtleInk.opacity(0.55))
                let subtitleColor: Color = isSelected
                    ? onAccent.opacity(0.86)
                    : (sec > 0 ? Palette.muted : Palette.subtleInk.opacity(0.48))
                let fillOpacity: Double = scheme == .dark ? (0.12 + 0.28 * ratio) : (0.07 + 0.22 * ratio)
                let fillColor: Color = isSelected
                    ? Palette.accent
                    : (sec > 0 ? Palette.accent.opacity(fillOpacity) : Palette.innerWell.opacity(0.55))

                Button {
                    guard let target = entry?.date else { return }
                    TactileEngine.shared.lockConfirm()
                    onSelect(target)
                    dismiss()
                } label: {
                    VStack(spacing: 4) {
                        Text(L10n.monthNumber(m, year: year, calendar: calendar))
                            .font(.subheadline.weight(isSelected ? .bold : .semibold))
                            .foregroundStyle(titleColor)
                        Text(sec > 0 ? duration(sec) : "—")
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(subtitleColor)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
                    }
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .padding(.vertical, typeSize.isAccessibilitySize ? 6 : 0)
                    .padding(.horizontal, 6)
                    .background(fillColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(entry == nil)
                .accessibilityIdentifier("month-jump-\(year)-\(m)")
            }
        }
    }
}
