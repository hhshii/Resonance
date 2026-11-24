import SwiftUI

private enum ChartStudioSection: String, CaseIterable, Identifiable {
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

// MARK: - SPACE 2: Tactile Time Observatory (Trend, 360° Chronometer + Weekly Matrix, GitHub Contribution Heatmap & Calendar)

struct ChartsStudioStage: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let highlights: ListeningHighlights
    let devices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let duration: (Double) -> String
    let onInspectDevice: (DeviceListeningTotal) -> Void
    let onRefresh: () async -> Void

    @State private var section: ChartStudioSection = .trend
    @State private var chosenCalendarDate: Date?
    @State private var inspectedDay: ListeningDay?
    @State private var showMonthJumpSheet = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar

    private var activeCalendarDate: Date {
        chosenCalendarDate ?? report.days.last(where: { $0.seconds > 0 })?.date ?? report.days.last?.date ?? .now
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                TactileSegmentedBar(
                    title: L10n.tr("tab.rhythm"),
                    options: ChartStudioSection.allCases,
                    selection: $section,
                    accessibilityId: "charts-section-picker",
                    label: \.localizedTitle,
                    optionId: { "charts-section-\($0.rawValue)" }
                )

                switch section {
                case .trend:
                    OperableTrendChart(
                        report: report,
                        duration: duration,
                        title: L10n.tr("chart.multiscale_title"),
                        compact: false,
                        accessibilityPrefix: "charts-trend"
                    )
                    timeMilestonesBento
                    listeningHighlightsSection
                case .clock:
                    CircadianChronometerSection(
                        signature: signature,
                        duration: duration
                    )
                    TimingExplorer(report: report, duration: duration)
                case .calendar:
                    if !typeSize.isAccessibilitySize && report.days.count >= 7 {
                        GitHubListeningHeatmap(
                            days: Array(report.days.suffix(365)),
                            calendar: calendar,
                            duration: duration,
                            onOpenDay: { day in
                                chosenCalendarDate = day.date
                                if day.seconds > 0 { inspectedDay = day }
                            }
                        )
                    }
                    monthlyCalendarCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 2)
            .padding(.bottom, 34)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .all)
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
        .sheet(item: $inspectedDay) { day in
            TimelineDaySheet(day: day, averageDaySeconds: report.insights.activeDayAverage, duration: duration)
        }
        .sheet(isPresented: $showMonthJumpSheet) {
            let months = report.periods(.month)
            let activeIdx = max(0, insertionIndex(in: months, after: activeCalendarDate, key: \.date) - 1)
            let activeMonth = months.indices.contains(activeIdx) ? months[activeIdx].date : activeCalendarDate
            MonthJumpSheet(
                months: months,
                selectedMonth: activeMonth,
                calendar: calendar,
                duration: duration
            ) { picked in
                chooseMonth(picked)
            }
        }
    }

    // 2×2 Sculpted Time Records Bento
    private var timeMilestonesBento: some View {
        let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: cols, spacing: 12) {
            if let peak = report.insights.peak {
                Button {
                    TactileEngine.shared.faderDetent(accent: true)
                    inspectedDay = peak
                } label: {
                    milestoneCard(
                        icon: "crown.fill",
                        color: Palette.accent,
                        title: L10n.tr("rhythm.peak_day"),
                        value: duration(peak.seconds),
                        sub: peak.date.formatted(.dateTime.year().month().day()),
                        tappable: true
                    )
                }
                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                .accessibilityIdentifier("charts-peak-day")
            }

            milestoneCard(
                icon: "flame.fill",
                color: Palette.amber,
                title: L10n.tr("rhythm.longest_streak_title"),
                value: L10n.days(report.insights.longestStreak),
                sub: L10n.fmt("rhythm.active_rate_fmt",
                              L10n.sharePercent(report.insights.activeDayRatio, maxFractionDigits: 0)),
                tappable: false
            )

            milestoneCard(
                icon: "timer",
                color: Palette.teal,
                title: L10n.tr("rhythm.longest_session"),
                value: duration(report.longest),
                sub: L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds)),
                tappable: false
            )

            milestoneCard(
                icon: "waveform.path",
                color: Palette.accentBright,
                title: L10n.tr("rhythm.total_sessions"),
                value: L10n.sessions(report.sessions),
                sub: L10n.fmt("rhythm.covering_days_fmt", report.insights.activeDays),
                tappable: false
            )
        }
    }

    private func milestoneCard(icon: String, color: Color, title: String, value: String, sub: String, tappable: Bool) -> some View {
        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if tappable {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Palette.accent)
                }
            }
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .tracking(-0.4)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(Palette.subtleInk)
                .lineLimit(1)
        }
    }

    // MARK: - Listening Awards & Fun Data Facts (All-Headphones Editorial Highlights)

    @ViewBuilder
    private var listeningHighlightsSection: some View {
        if !highlights.awards.isEmpty || !highlights.facts.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                if !highlights.awards.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(L10n.tr("highlights.awards_title"))
                                .font(.headline.weight(.semibold))
                                .tracking(-0.2)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("highlights-awards-title")
                            Spacer()
                            Text(L10n.fmt("gear.count_hint_fmt", devices.count))
                                .font(.caption)
                                .foregroundStyle(Palette.muted)
                        }
                        .padding(.horizontal, 2)

                        let cols = typeSize.isAccessibilitySize
                            ? [GridItem(.flexible())]
                            : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

                        LazyVGrid(columns: cols, spacing: 12) {
                            ForEach(highlights.awards) { award in
                                Button {
                                    TactileEngine.shared.faderDetent(accent: true)
                                    onInspectDevice(award.device)
                                } label: {
                                    awardCard(award)
                                }
                                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                                .accessibilityIdentifier("highlight-award-\(award.id)")
                            }
                        }
                    }
                }

                if !highlights.facts.isEmpty {
                    SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 0) {
                        Text(L10n.tr("highlights.facts_title"))
                            .font(.headline.weight(.semibold))
                            .tracking(-0.2)
                            .padding(.bottom, 10)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(Array(highlights.facts.enumerated()), id: \.element.id) { idx, fact in
                            HStack(alignment: .center, spacing: 12) {
                                Image(systemName: fact.icon)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(fact.accent.color)
                                    .frame(width: 34, height: 34)
                                    .background(fact.accent.color.opacity(0.13), in: Circle())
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
                            .padding(.vertical, 10)

                            if idx + 1 < highlights.facts.count {
                                EditorialRule()
                            }
                        }
                    }
                }
            }
        }
    }

    private func awardCard(_ award: HeadphoneAward) -> some View {
        SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: award.icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(award.accent.color)
                Text(award.badgeTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(award.accent.color)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Palette.subtleInk)
            }

            HStack(alignment: .center, spacing: 10) {
                HardwareProductView(kind: award.device.headphone.visualKind, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(award.deviceName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(award.metric)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(award.detail)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Redesigned Monthly Calendar Card (1-Tap Month Ribbon + Year×Month Grid Picker + Airy Day Circles)

    private var monthlyCalendarCard: some View {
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
        let maxMonthSec = max(months.map(\.seconds).max() ?? 1, 1)

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
            // Top bar: Year-Month grid sheet trigger (left) + paired compact stepper arrows (right)
            HStack(alignment: .center, spacing: 10) {
                Button {
                    TactileEngine.shared.faderDetent()
                    showMonthJumpSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Text(month.formatted(Date.FormatStyle().year().month().locale(L10n.activeLocale)))
                            .font(.title3.weight(.bold))
                            .tracking(-0.3)
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.down.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(Palette.accent.opacity(0.85))
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("calendar-month-jump-button")

                Spacer()

                HStack(spacing: 6) {
                    navArrow(L10n.tr("calendar.prev_month"), left: true, enabled: monthIndex > 0) {
                        chooseMonth(months[monthIndex - 1].date)
                    }
                    navArrow(L10n.tr("calendar.next_month"), left: false, enabled: monthIndex + 1 < months.count) {
                        chooseMonth(months[monthIndex + 1].date)
                    }
                }
            }

            // 1-Tap Horizontally Scrollable Month Ribbon (instant switching without opening popups!)
            if months.count > 1 {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 6) {
                            ForEach(months) { item in
                                let isCurrent = calendar.isDate(item.date, equalTo: month, toGranularity: .month)
                                let yearNum = calendar.component(.year, from: item.date)
                                let isJan = calendar.component(.month, from: item.date) == 1
                                let ratio = item.seconds / maxMonthSec
                                Button {
                                    TactileEngine.shared.faderDetent(accent: true)
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        chooseMonth(item.date)
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(isJan
                                             ? "\(String(yearNum % 100))/\(L10n.monthShort(item.date))"
                                             : L10n.monthShort(item.date))
                                            .font(.caption.weight(isCurrent ? .bold : .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(isCurrent ? .white : (item.seconds > 0 ? Color.primary : Palette.subtleInk))
                                            .lineLimit(1)
                                        Capsule()
                                            .fill(
                                                isCurrent
                                                    ? Color.white.opacity(0.85)
                                                    : (item.seconds > 0 ? Palette.accent.opacity(0.28 + 0.70 * ratio) : Color.clear)
                                            )
                                            .frame(width: max(6, 22 * ratio), height: 2.5)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        isCurrent ? Palette.accent : Palette.innerWell,
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .defaultScrollAnchor(.trailing)
                    .onChange(of: month) { _, newMonth in
                        if let match = months.first(where: { calendar.isDate($0.date, equalTo: newMonth, toGranularity: .month) }) {
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                proxy.scrollTo(match.id, anchor: .center)
                            }
                        }
                    }
                }
            }

            if let selected {
                Button {
                    guard selected.seconds > 0 else { return }
                    TactileEngine.shared.faderDetent(accent: true)
                    inspectedDay = selected
                } label: {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selected.seconds > 0 ? duration(selected.seconds) : L10n.tr("calendar.no_record_day"))
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(selected.seconds > 0 ? .primary : Palette.muted)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: selected.id)
                                .accessibilityIdentifier("calendar-day-reading")
                            Text(selected.date.formatted(Date.FormatStyle().month().day().weekday().locale(L10n.activeLocale)))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Palette.accent)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(L10n.fmt("calendar.month_total_fmt", duration(monthTotal)))
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                            Text(L10n.fmt("calendar.month_active_fmt", monthActiveDays))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Palette.subtleInk)
                        }
                        if selected.seconds > 0 {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Palette.accent)
                                .padding(.leading, 4)
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
            }

            if let selected {
                LuminousCalendarGrid(
                    days: days,
                    selected: selected,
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
                        inspectedDay = day
                    }
                )
            }
        }
    }

    private func navArrow(_ label: String, left: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Image(systemName: left ? "chevron.left" : "chevron.right")
                .font(.caption.weight(.bold))
                .frame(width: 32, height: 32)
                .background(Palette.innerWell, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Palette.subtleInk.opacity(0.32))
        .disabled(!enabled)
        .accessibilityLabel(label)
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
            content.mask {
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let feather = max(64, width * 0.28)
                    let sweep = (width + feather) * max(0, progress)
                    HStack(spacing: 0) {
                        Color.black
                            .frame(width: max(0, sweep - feather))
                        LinearGradient(
                            colors: [.black, .black.opacity(0.45), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: min(feather, sweep))
                        Spacer(minLength: 0)
                    }
                    .frame(width: width, height: geo.size.height, alignment: .leading)
                }
            }
        }
    }
}

private struct GitHubListeningHeatmap: View {
    let days: [ListeningDay]
    let calendar: Calendar
    let duration: (Double) -> String
    let onOpenDay: (ListeningDay) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDay: ListeningDay?
    @State private var revealProgress: CGFloat = 0

    private let cellSize: CGFloat = 11.5
    private let cellGap: CGFloat = 3.2

    // Luminous 5-step Apple Sapphire Blue palette harmonized with the entire app & Monthly Calendar
    private func githubColor(level: Int) -> Color {
        if scheme == .dark {
            switch level {
            case 0: return Color(red: 0.086, green: 0.106, blue: 0.149)
            case 1: return Color(red: 0.075, green: 0.173, blue: 0.314)
            case 2: return Color(red: 0.094, green: 0.306, blue: 0.592)
            case 3: return Color(red: 0.145, green: 0.478, blue: 0.965)
            default: return Color(red: 0.424, green: 0.714, blue: 1.000)
            }
        } else {
            switch level {
            case 0: return Color(red: 0.933, green: 0.949, blue: 0.969)
            case 1: return Color(red: 0.784, green: 0.878, blue: 1.000)
            case 2: return Color(red: 0.486, green: 0.718, blue: 1.000)
            case 3: return Color(red: 0.169, green: 0.502, blue: 1.000)
            default: return Color(red: 0.000, green: 0.310, blue: 0.843)
            }
        }
    }

    private func level(for seconds: Double, q1: Double, q2: Double, q3: Double) -> Int {
        guard seconds > 0 else { return 0 }
        if seconds <= q1 { return 1 }
        if seconds <= q2 { return 2 }
        if seconds <= q3 { return 3 }
        return 4
    }

    private func monthLabel(for weekStart: Date?, previousStart: Date?) -> String? {
        guard let weekStart else { return nil }
        let m = calendar.component(.month, from: weekStart)
        if let prev = previousStart, calendar.component(.month, from: prev) == m {
            return nil
        }
        return L10n.monthShort(weekStart)
    }

    var body: some View {
        let nonZero = days.map(\.seconds).filter { $0 > 0 }.sorted()
        let q1 = nonZero.isEmpty ? 900 : nonZero[nonZero.count / 4]
        let q2 = nonZero.isEmpty ? 2700 : nonZero[nonZero.count / 2]
        let q3 = nonZero.isEmpty ? 5400 : nonZero[(nonZero.count * 3) / 4]

        let activeCount = nonZero.count
        let leadingPad = days.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        let padded: [ListeningDay?] = Array(repeating: nil, count: leadingPad) + days.map { Optional($0) }
        let weekCount = max(1, Int(ceil(Double(padded.count) / 7.0)))
        let colStep = cellSize + cellGap

        // Compute non-overlapping month header labels matching GitHub's contribution graph
        let weekFirstDays: [Date?] = (0..<weekCount).map { w in
            let lo = w * 7
            let hi = min(padded.count, lo + 7)
            return padded[lo..<hi].compactMap { $0?.date }.first
        }
        let monthHeaders: [(week: Int, label: String)] = {
            var raw: [(Int, String)] = []
            for w in 0..<weekCount {
                let prev = w > 0 ? weekFirstDays[w - 1] : nil
                if let label = monthLabel(for: weekFirstDays[w], previousStart: prev) {
                    raw.append((w, label))
                }
            }
            var filtered: [(Int, String)] = []
            for item in raw {
                if let last = filtered.last, item.0 - last.0 < 3 {
                    // Replace a short leading stub (week 0) with the new month starting right after it
                    if last.0 == 0 {
                        filtered[filtered.count - 1] = item
                    }
                    continue
                }
                filtered.append(item)
            }
            return filtered
        }()

        SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("heatmap.github_title"))
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                    Text(L10n.fmt("heatmap.active_of_total_fmt", activeCount, days.count))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                }

                Spacer(minLength: 4)

                if let picked = selectedDay {
                    Button {
                        if picked.seconds > 0 { onOpenDay(picked) }
                    } label: {
                        HStack(spacing: 4) {
                            Text(picked.date.formatted(.dateTime.month(.abbreviated).day()))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Palette.muted)
                            Text(picked.seconds > 0 ? duration(picked.seconds) : L10n.tr("common.no_record"))
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(picked.seconds > 0 ? githubColor(level: 3) : Palette.muted)
                            if picked.seconds > 0 {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                        .padding(.horizontal, 9).padding(.vertical, 4.5)
                        .background(Palette.innerWell, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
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

                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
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

                        // Single-Pass Metal Canvas for 7-Row × N-Week Contribution Squares (replaces ~1,500 SwiftUI views!)
                        let gridWidth = CGFloat(weekCount) * colStep - cellGap
                        let gridHeight = 7.0 * colStep - cellGap
                        Canvas { ctx, _ in
                            let strokeColor = scheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04)
                            let pickedID = selectedDay?.id
                            for week in 0..<weekCount {
                                let x = CGFloat(week) * colStep
                                for row in 0..<7 {
                                    let idx = week * 7 + row
                                    guard padded.indices.contains(idx), let day = padded[idx] else { continue }
                                    let lvl = level(for: day.seconds, q1: q1, q2: q2, q3: q3)
                                    let rect = CGRect(x: x, y: CGFloat(row) * colStep, width: cellSize, height: cellSize)
                                    let path = Path(roundedRect: rect, cornerRadius: 3.2)
                                    ctx.fill(path, with: .color(githubColor(level: lvl)))
                                    if day.id == pickedID {
                                        ctx.stroke(path, with: .color(Color.primary), lineWidth: 1.5)
                                    } else {
                                        ctx.stroke(path, with: .color(strokeColor), lineWidth: 0.5)
                                    }
                                }
                            }
                        }
                        .frame(width: max(cellSize, gridWidth), height: gridHeight)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            let week = Int(floor(location.x / colStep))
                            let row = Int(floor(location.y / colStep))
                            guard (0..<weekCount).contains(week), (0..<7).contains(row) else { return }
                            let idx = week * 7 + row
                            guard padded.indices.contains(idx), let day = padded[idx] else { return }
                            let lvl = level(for: day.seconds, q1: q1, q2: q2, q3: q3)
                            TactileEngine.shared.dialTick(intensityNormalized: lvl > 0 ? 0.5 : 0.2)
                            withAnimation(reduceMotion ? nil : Motion.snappy) {
                                selectedDay = day
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxWidth: .infinity)
                .defaultScrollAnchor(.trailing)
                .modifier(LeftToRightGradientReveal(progress: reduceMotion ? 1.0 : revealProgress))
                .task {
                    guard revealProgress < 0.999 else { return }
                    if reduceMotion {
                        revealProgress = 1.0
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(70))
                    guard !Task.isCancelled else { return }
                    withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 1.15)) {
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
                        .fill(githubColor(level: lvl))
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
}

// MARK: - Slide-Scrubbable Monthly Calendar Grid

private struct LuminousCalendarGrid: View {
    let days: [ListeningDay]
    let selected: ListeningDay
    let calendar: Calendar
    let duration: (Double) -> String
    let onSelect: (ListeningDay) -> Void
    let onOpenDetail: (ListeningDay) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gridSize: CGSize = .zero

    var body: some View {
        let maximum = max(days.map(\.seconds).max() ?? 0, 1)
        let peakDayID = days.max(by: { $0.seconds < $1.seconds })?.id
        let gap = days.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        let totalCells = gap + days.count
        let rowCount = max(1, Int(ceil(Double(totalCells) / 7.0)))

        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { idx in
                    Text(L10n.weekdayNarrow(idx, calendar: calendar))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(idx >= 5 ? Palette.amber : Palette.subtleInk)
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                }
            }
            .accessibilityHidden(true)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(0..<gap, id: \.self) { _ in Color.clear.frame(height: 42).accessibilityHidden(true) }
                ForEach(days) { day in
                    let picked = selected.id == day.id
                    let isPeak = day.id == peakDayID && day.seconds > 0
                    let ratio = day.seconds / maximum
                    let strongFill = day.seconds > 0 && ratio > 0.62

                    Button {
                        if picked && day.seconds > 0 {
                            onOpenDetail(day)
                        } else {
                            onSelect(day)
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(calendar.component(.day, from: day.date))")
                                .font(.subheadline.weight(picked || isPeak ? .bold : (day.seconds > 0 ? .semibold : .regular)))
                                .monospacedDigit()
                                .foregroundStyle(
                                    day.seconds > 0
                                        ? (strongFill && !isPeak ? .white : (isPeak ? .white : Color.primary))
                                        : Palette.subtleInk.opacity(0.55)
                                )
                            Circle()
                                .fill(
                                    isPeak
                                        ? Color.white.opacity(0.95)
                                        : (day.seconds > 0 ? (strongFill ? Color.white.opacity(0.75) : Palette.accent) : Color.clear)
                                )
                                .frame(width: isPeak ? 4.5 : 3.5, height: isPeak ? 4.5 : 3.5)
                        }
                        .frame(width: 40, height: 40)
                        .background {
                            if day.seconds > 0 {
                                Circle()
                                    .fill(
                                        isPeak
                                            ? Palette.amber
                                            : Palette.accent.opacity(scheme == .dark ? (0.16 + 0.72 * ratio) : (0.11 + 0.76 * ratio))
                                    )
                            }
                        }
                        .overlay {
                            if picked {
                                Circle()
                                    .strokeBorder(isPeak ? Palette.amber : Palette.accent, lineWidth: 2)
                                    .padding(-3)
                            }
                        }
                        .shadow(color: picked ? (isPeak ? Palette.amber : Palette.accent).opacity(0.24) : .clear, radius: 5, y: 2)
                        .scaleEffect(picked && !reduceMotion ? 1.06 : 1.0)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(String(format: "trend-calendar-%04d-%02d-%02d",
                                                    calendar.component(.year, from: day.date),
                                                    calendar.component(.month, from: day.date),
                                                    calendar.component(.day, from: day.date)))
                }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { gridSize = $0 }
            .simultaneousGesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { value in
                        guard gridSize.width > 0, gridSize.height > 0 else { return }
                        let col = Int(floor(value.location.x / max(1, gridSize.width / 7.0)))
                        let row = Int(floor(value.location.y / max(1, gridSize.height / CGFloat(rowCount))))
                        guard (0..<7).contains(col), (0..<rowCount).contains(row) else { return }
                        let idx = row * 7 + col - gap
                        if days.indices.contains(idx) {
                            onSelect(days[idx])
                        }
                    }
            )
        }
    }
}

private struct TimelineDaySheet: View {
    let day: ListeningDay
    let averageDaySeconds: Double
    let duration: (Double) -> String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let ratio = averageDaySeconds > 0 ? day.seconds / averageDaySeconds : 1.0
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SculptedBentoCard(padding: 20, cornerRadius: 26, spacing: 10) {
                        Text(day.date, format: .dateTime.year().month().day().weekday(.wide))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Palette.accent)
                        Text(duration(day.seconds))
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .tracking(-0.8)
                            .monospacedDigit()
                        if averageDaySeconds > 0 {
                            Text(L10n.fmt("calendar.day_ratio_fmt", ratio.formatted(.number.precision(.fractionLength(1)))))
                                .font(.subheadline)
                                .foregroundStyle(Palette.muted)
                        }
                    }

                    SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 12) {
                        HStack {
                            Text(L10n.tr("calendar.share_of_24h"))
                                .font(.subheadline)
                                .foregroundStyle(Palette.muted)
                            Spacer()
                            Text(L10n.sharePercent(day.seconds / 86400.0))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                        }
                        AcousticProgressBar(fraction: min(1, day.seconds / 86400.0), color: Palette.accent, height: 6)

                        if let db = day.decibels {
                            EditorialRule().padding(.top, 2)
                            HStack {
                                Text(L10n.tr("gear.meta.db_ref"))
                                    .font(.footnote)
                                    .foregroundStyle(Palette.subtleInk)
                                Spacer()
                                Text("\(db.formatted(.number.precision(.fractionLength(1)))) dB(A)")
                                    .font(.footnote.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("calendar.day_sheet_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } } }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}

// MARK: - Compact Year × 12-Month Grid Jump Picker Sheet

private struct MonthJumpSheet: View {
    let months: [ListeningPeriod]
    let selectedMonth: Date
    let calendar: Calendar
    let duration: (Double) -> String
    let onSelect: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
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
    }

    private var availableYears: [Int] {
        let years = Set(months.map { calendar.component(.year, from: $0.date) })
        return years.sorted()
    }

    private var maxSeconds: Double {
        max(months.map(\.seconds).max() ?? 1, 1)
    }

    private func periodFor(year: Int, month: Int) -> ListeningPeriod? {
        months.first {
            calendar.component(.year, from: $0.date) == year &&
            calendar.component(.month, from: $0.date) == month
        }
    }

    var body: some View {
        let years = availableYears
        let yearIdx = years.firstIndex(of: activeYear) ?? max(0, years.count - 1)
        let currentYear = years.indices.contains(yearIdx) ? years[yearIdx] : activeYear

        NavigationStack {
            VStack(spacing: 18) {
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
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(yearIdx > 0 ? Color.primary : Palette.subtleInk.opacity(0.32))
                    .disabled(yearIdx <= 0)

                    Spacer()

                    Text(String(currentYear))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()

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
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(yearIdx + 1 < years.count ? Color.primary : Palette.subtleInk.opacity(0.32))
                    .disabled(yearIdx + 1 >= years.count)
                }
                .padding(.horizontal, 6)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(1...12, id: \.self) { m in
                        let entry = periodFor(year: currentYear, month: m)
                        let isSelected = entry.map { calendar.isDate($0.date, equalTo: selectedMonth, toGranularity: .month) } ?? false
                        let sec = entry?.seconds ?? 0
                        let ratio = sec / maxSeconds

                        Button {
                            guard let target = entry?.date else { return }
                            TactileEngine.shared.lockConfirm()
                            onSelect(target)
                            dismiss()
                        } label: {
                            VStack(spacing: 4) {
                                Text(L10n.monthNumber(m, year: currentYear, calendar: calendar))
                                    .font(.subheadline.weight(isSelected ? .bold : .semibold))
                                    .foregroundStyle(
                                        isSelected ? .white : (entry != nil ? Color.primary : Palette.subtleInk.opacity(0.4))
                                    )
                                Text(sec > 0 ? duration(sec) : "—")
                                    .font(.caption2.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(
                                        isSelected ? Color.white.opacity(0.88) : (sec > 0 ? Palette.muted : Palette.subtleInk.opacity(0.35))
                                    )
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .padding(.horizontal, 6)
                            .background(
                                isSelected
                                    ? Palette.accent
                                    : (sec > 0
                                        ? Palette.accent.opacity(scheme == .dark ? (0.12 + 0.28 * ratio) : (0.07 + 0.22 * ratio))
                                        : Palette.innerWell.opacity(0.55)),
                                in: RoundedRectangle(cornerRadius: 16)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(entry == nil)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("calendar.jump_month_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}
