import SwiftUI

private struct TimingCell: Identifiable {
    let day: Int
    let part: Int
    let seconds: Double
    var id: Int { day * 4 + part }
    var label: String { "\(L10n.weekdayShort(day)) \(L10n.daypart(part))" }
    var startHour: Int { part * 6 }
}

private struct TimingDistribution {
    let cells: [TimingCell]
    let peak: TimingCell
    let total: Double
    let weekdays: [Double]
    let weekend: [Double]
    let usesHours: Bool

    init(report: ListeningReport) {
        let hours = report.hoursByWeekday
        var cells: [TimingCell] = []
        var weekdays = Array(repeating: 0.0, count: 4)
        var weekend = weekdays
        var total = 0.0
        for day in 0..<7 {
            for part in 0..<4 {
                let lower = day * 24 + part * 6
                let sum = hours[lower..<(lower + 6)].reduce(0, +)
                cells.append(TimingCell(day: day, part: part, seconds: sum))
                if day < 5 { weekdays[part] += sum } else { weekend[part] += sum }
                total += sum
            }
        }
        self.cells = cells
        self.peak = cells.max { $0.seconds < $1.seconds } ?? cells[0]
        self.total = total
        self.weekdays = weekdays
        self.weekend = weekend
        self.usesHours = peak.seconds >= 3600
    }

    var unit: String { usesHours ? L10n.tr("unit.hours_label") : L10n.tr("unit.minutes_label") }

    func compactValue(_ seconds: Double) -> String {
        guard seconds > 0 else { return "—" }
        let amount = seconds / (usesHours ? 3600 : 60)
        if amount < 0.1 { return "<0.1" }
        return amount.formatted(.number.precision(.fractionLength(0...1)))
    }
}

struct TimingExplorer: View {
    private let report: ListeningReport
    private let distribution: TimingDistribution
    private let duration: (Double) -> String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @State private var openCell: TimingCell?
    @State private var lastSelected: Int?
    @State private var expandedDay = 0

    init(report: ListeningReport, duration: @escaping (Double) -> String) {
        self.report = report
        distribution = TimingDistribution(report: report)
        self.duration = duration
    }

    var body: some View {
        let _ = locale
        VStack(alignment: .leading, spacing: 16) {
            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("matrix.title"))
                            .font(.headline.weight(.semibold))
                            .tracking(-0.2)
                            .accessibilityAddTraits(.isHeader)
                        if distribution.peak.seconds > 0 {
                            Text(L10n.fmt("matrix.peak_summary_fmt", distribution.peak.label, duration(distribution.peak.seconds)))
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    Spacer()
                    Text(L10n.fmt("matrix.unit_fmt", distribution.unit))
                        .font(.caption2)
                        .foregroundStyle(Palette.subtleInk)
                }

                if typeSize.isAccessibilitySize {
                    accessibleGrid
                } else {
                    heatmap
                }
            }

            comparison
        }
        .sheet(item: $openCell) { cell in
            TimingDetail(cell: cell, report: report, duration: duration)
        }
    }

    private var heatmap: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                GridRow {
                    Color.clear.frame(width: 34, height: 1).accessibilityHidden(true)
                    ForEach(0..<4, id: \.self) { part in
                        VStack(spacing: 1) {
                            Text(L10n.daypart(part))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text("\(part * 6)–\(part * 6 + 6)")
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(Palette.subtleInk)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                    }
                }
                ForEach(0..<5, id: \.self) { day in dayRow(day) }
                GridRow {
                    EditorialRule()
                        .gridCellColumns(5)
                        .padding(.vertical, 3)
                }
                ForEach(5..<7, id: \.self) { day in dayRow(day) }
            }

            HStack(spacing: 8) {
                Text(L10n.tr("common.less"))
                HStack(spacing: 3) {
                    ForEach([0.18, 0.38, 0.62, 0.85], id: \.self) { alpha in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Palette.accent.opacity(alpha))
                            .frame(width: 11, height: 8)
                    }
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Palette.amber)
                        .frame(width: 11, height: 8)
                }
                Text(L10n.tr("common.peak"))
                Spacer()
            }
            .font(.caption2)
            .foregroundStyle(Palette.subtleInk)
            .accessibilityHidden(true)
        }
    }

    private func dayRow(_ day: Int) -> some View {
        GridRow {
            Text(L10n.weekdayShort(day, calendar: calendar))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(day >= 5 ? Palette.amber : Palette.muted)
                .fixedSize().accessibilityHidden(true)
            ForEach(0..<4, id: \.self) { part in
                cellButton(distribution.cells[day * 4 + part], expanded: false)
            }
        }
    }

    private var accessibleGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("", selection: $expandedDay) {
                ForEach(0..<7, id: \.self) { day in Text(L10n.weekdayShort(day, calendar: calendar)).tag(day) }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            ForEach(0..<4, id: \.self) { part in
                cellButton(distribution.cells[expandedDay * 4 + part], expanded: true)
            }
        }
    }

    private func cellButton(_ cell: TimingCell, expanded: Bool) -> some View {
        let peak = distribution.peak.seconds
        let ratio = peak > 0 ? cell.seconds / peak : 0
        let isPeak = cell.id == distribution.peak.id && cell.seconds > 0
        let isSelected = lastSelected == cell.id
        let shape = RoundedRectangle(cornerRadius: 11)

        let cellFillColor: Color = isPeak
            ? Palette.amber
            : Palette.accent.opacity(expanded ? 0.14 + 0.24 * ratio : (scheme == .dark ? (0.16 + 0.72 * ratio) : (0.10 + 0.78 * ratio)))

        let strongFill = !expanded && cell.seconds > 0 && (isPeak || ratio > 0.56)
        let textStyle: Color = strongFill ? .white : (cell.seconds > 0 ? Color.primary : Palette.subtleInk)

        return Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Motion.snappy) { lastSelected = cell.id }
            openCell = cell
        } label: {
            Group {
                if expanded {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("\(L10n.daypart(cell.part)) · \(cell.startHour)–\(cell.startHour + 6)")
                                .font(.subheadline.weight(.medium))
                            if isPeak {
                                Text(L10n.tr("common.peak")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.amber)
                            }
                        }
                        Text(cell.seconds > 0 ? duration(cell.seconds) : L10n.tr("common.no_record"))
                            .font(.body.weight(.semibold)).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                } else {
                    Text(distribution.compactValue(cell.seconds))
                        .font(.subheadline.monospacedDigit().weight(isPeak ? .bold : .semibold))
                        .lineLimit(1).minimumScaleFactor(0.74)
                        .frame(maxWidth: .infinity, minHeight: 42)
                }
            }
            .foregroundStyle(textStyle)
            .background {
                shape.fill(Palette.innerWell)
                if cell.seconds > 0 { shape.fill(cellFillColor) }
            }
            .overlay {
                if isSelected {
                    shape.strokeBorder(Color.primary, lineWidth: 2)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
        .accessibilityLabel("\(cell.label), \(cell.startHour):00–\(cell.startHour + 6):00")
        .accessibilityValue(cell.seconds > 0 ? duration(cell.seconds) : L10n.tr("common.no_record"))
        .accessibilityIdentifier("timing-cell-\(cell.day)-\(cell.part)")
    }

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

        return SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.tr("matrix.weekday_vs_weekend"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                Text(insight ?? L10n.tr("matrix.compare_fallback"))
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }

            if typeSize.isAccessibilitySize {
                ForEach(0..<4, id: \.self) { part in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L10n.daypart(part)).font(.headline)
                        Text("\(L10n.tr("matrix.weekdays")) \(percent(weekdays[part], of: weekdayTotal))").foregroundStyle(Palette.accent)
                        Text("\(L10n.tr("matrix.weekends")) \(percent(weekend[part], of: weekendTotal))").foregroundStyle(Palette.amber)
                    }
                    if part < 3 { EditorialRule() }
                }
            } else {
                HStack(spacing: 10) {
                    legendPill(L10n.tr("matrix.weekdays"), total: weekdayTotal, color: Palette.accent)
                    legendPill(L10n.tr("matrix.weekends"), total: weekendTotal, color: Palette.amber)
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
                                pairedBar(value: weekend[part], total: weekendTotal, color: Palette.amber, emphasize: weShare >= wdShare)
                            }
                        }
                        if part < 3 { EditorialRule() }
                    }
                }
            }
        }
    }

    private func legendPill(_ title: String, total: Double, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            Text(duration(total))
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

private struct TimingDetail: View {
    let cell: TimingCell
    let report: ListeningReport
    let duration: (Double) -> String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SculptedBentoCard(padding: 20, cornerRadius: 26, spacing: 6) {
                        Text("\(L10n.weekdayShort(cell.day)) · \(L10n.daypart(cell.part))")
                            .font(.title2.weight(.bold))
                            .tracking(-0.3)
                            .accessibilityIdentifier("timing-detail-period")
                        Text(String(format: "%02d:00–%02d:00", cell.startHour, cell.startHour + 6))
                            .font(.footnote.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                        Text(cell.seconds > 0 ? L10n.fmt("matrix.six_hour_total_fmt", duration(cell.seconds)) : L10n.tr("matrix.no_record_period"))
                            .font(.headline)
                            .foregroundStyle(cell.seconds > 0 ? Palette.accent : Palette.muted)
                    }

                    let values = report.hoursByWeekday[(cell.day * 24 + cell.startHour)..<(cell.day * 24 + cell.startHour + 6)]
                    let maximum = values.max() ?? 0
                    SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 0) {
                        ForEach(0..<6, id: \.self) { slot in
                            let hour = cell.startHour + slot
                            let amount = values[values.startIndex + slot]
                            let clock = String(format: "%02d:00–%02d:00", hour, hour + 1)
                            let reading = amount > 0 ? duration(amount) : L10n.tr("common.no_record")
                            let isPeak = maximum > 0 && amount == maximum
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(clock)
                                        .font(.subheadline.weight(isPeak ? .bold : .medium))
                                        .monospacedDigit()
                                    if isPeak {
                                        Text(L10n.tr("common.peak"))
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(Palette.amber)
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
                                    color: isPeak ? Palette.amber : Palette.accent,
                                    height: isPeak ? 6 : 4.5
                                )
                            }
                            .padding(.vertical, 11)
                            if slot < 5 { EditorialRule() }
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
                ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } }
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}
