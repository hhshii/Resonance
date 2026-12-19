import SwiftUI
import Charts
import UIKit

struct ListeningSignature: Sendable {
    let hours, blockSeconds: [Double]
    let total: Double
    let peakHour, peakBlock: Int

    init(report: ListeningReport) {
        var totals = Array(repeating: 0.0, count: 24)
        for (slot, seconds) in report.hoursByWeekday.enumerated() { totals[slot % 24] += seconds }
        hours = totals
        total = totals.reduce(0, +)
        peakHour = totals.indices.max { totals[$0] < totals[$1] } ?? 0
        let blocks = (0..<4).map { totals[($0 * 6)..<($0 * 6 + 6)].reduce(0, +) }
        blockSeconds = blocks
        peakBlock = blocks.indices.max { blocks[$0] < blocks[$1] } ?? 0
    }

    func hourRange(_ hour: Int) -> String { String(format: "%02d:00–%02d:00", hour, hour + 1) }
    var peakHourShare: Double { total > 0 ? hours[peakHour] / total : 0 }
}

struct TodayOverviewSummary: Sendable {
    let date: Date
    let day: ListeningDay
    let seconds: Double
    let decibels: Double?
    let loudShare: Double
    let sessions: Int
    let hourlySeconds: [Double]
    let topDeviceName: String?
    var referenceAverageSeconds: Double
    var breakdown: ListeningDayBreakdown? = nil
    var pace: TodayPaceComparison = .empty(for: Date())
    var hasRecord: Bool { seconds > 0 }

    static func resolvePaceNow(day: Date, breakdown: ListeningDayBreakdown?, now: Date = .now, calendar: Calendar) -> Date {
        guard let dayInterval = calendar.dateInterval(of: .day, for: day) else { return now }
        let floorNow = calendar.isDate(now, inSameDayAs: day) ? now : dayInterval.end
        let latestSession = breakdown?.sessions.map(\.end).max() ?? dayInterval.start
        return min(dayInterval.end, max(dayInterval.start, max(floorNow, latestSession)))
    }

    static func empty(for date: Date, referenceAverageSeconds: Double = 0, pace: TodayPaceComparison? = nil) -> TodayOverviewSummary {
        TodayOverviewSummary(
            date: date, day: ListeningDay(date: date, seconds: 0, decibels: nil, loudShare: 0, byVolume: VolumeBand.zeroDurations),
            seconds: 0, decibels: nil, loudShare: 0, sessions: 0, hourlySeconds: Array(repeating: 0.0, count: 24),
            topDeviceName: nil, referenceAverageSeconds: referenceAverageSeconds, breakdown: nil, pace: pace ?? .empty(for: date)
        )
    }
}

struct OverviewStage: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    var selectedHeadphone: Headphones? = nil
    var annualWrapped: AnnualWrappedReport? = nil
    var milestones: ListeningMilestonesSnapshot? = nil
    var deviceZoomNamespace: Namespace.ID? = nil
    let chartZoomNamespace: Namespace.ID
    let duration: (Double) -> String
    var onInspectDevice: ((DeviceListeningTotal, DeviceZoomOrigin) -> Void)? = nil
    var onOpenAnnualWrapped: (() -> Void)? = nil
    var onDismissAnnualWrapped: (() -> Void)? = nil
    var onOpenMilestones: (() -> Void)? = nil
    let onRefresh: () async -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bannerRevealed = false

    private var totalDevicesSeconds: Double { devices.reduce(0) { $0 + $1.seconds } }
    private var scopedDevice: DeviceListeningTotal? { selectedHeadphone.flatMap { hp in devices.first { $0.id == hp.id } } }
    private var hasWrappedBanner: Bool { annualWrapped?.hasData == true && onOpenAnnualWrapped != nil }

    var body: some View {
        let _ = (locale, themeColor)
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
                if let annualWrapped, annualWrapped.hasData, let onOpenAnnualWrapped {
                    let visible = reduceMotion || bannerRevealed
                    AnnualWrappedBannerCard(
                        year: annualWrapped.year,
                        totalSeconds: annualWrapped.totalSeconds,
                        activeDays: annualWrapped.activeDays,
                        onOpen: onOpenAnnualWrapped,
                        onDismiss: onDismissAnnualWrapped
                    )
                    .opacity(visible ? 1 : 0)
                    .scaleEffect(visible ? 1 : 0.95, anchor: .top)
                    .offset(y: visible ? 0 : -8)
                    .transition(.opacity)
                    .dashboardColumn(.fullWidth)
                }

                AllHeadphonesLiquidHeroCard(
                    report: report, devices: devices, totalDevicesSeconds: totalDevicesSeconds,
                    selectedHeadphone: selectedHeadphone, scopedDevice: scopedDevice,
                    deviceZoomNamespace: deviceZoomNamespace, fillsHeight: ctx.isWideUnfolded,
                    duration: duration, onInspectScopedDevice: onInspectDevice
                )
                .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .leading)

                ListeningChartLinks(report: report, signature: signature, stacked: ctx.isWideUnfolded, chartZoomNamespace: chartZoomNamespace)
                    .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .fullWidth)

                tactileMetricBento(isHorizontalStrip: ctx.isWideUnfolded, isCompactHeight: ctx.isCompactHeight)
                    .dashboardColumn(.fullWidth)

                if let milestones, !milestones.items.isEmpty, let onOpenMilestones {
                    MilestonesOverviewCard(
                        snapshot: milestones,
                        zoomNamespace: chartZoomNamespace,
                        onOpen: onOpenMilestones
                    )
                    .dashboardColumn(.fullWidth)
                }

                AcousticPersonaCard(persona: persona, duration: duration)
                    .dashboardColumn(.fullWidth)
            }
            .animation(reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.52), value: hasWrappedBanner)
            .padding(.top, 4).padding(.bottom, 34)
        }
        .onAppear {
            if hasWrappedBanner { bannerRevealed = true }
        }
        .task(id: hasWrappedBanner) {
            guard hasWrappedBanner else { bannerRevealed = false; return }
            guard !bannerRevealed else { return }
            if reduceMotion { bannerRevealed = true; return }
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.48)) {
                bannerRevealed = true
            }
        }
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
    }

    private func avgCard(fills: Bool, strip: Bool) -> some View {
        OverviewDailyAverageBentoCard(
            days: report.insights.activeDays, activeDayAverage: report.insights.activeDayAverage,
            totalSeconds: report.seconds, activeDayRatio: report.insights.activeDayRatio,
            periodDelta: report.periodDelta, recentDays: Array(report.days.suffix(14)),
            fillsHeight: fills, isHorizontalStrip: strip
        )
    }

    private func streakCard(fills: Bool, strip: Bool) -> some View {
        let hasCurrent = report.insights.currentStreak >= 2
        let streakVal = hasCurrent ? report.insights.currentStreak : report.insights.longestStreak
        return OverviewStreakBentoCard(
            hasCurrent: hasCurrent, streakVal: streakVal, longestStreak: report.insights.longestStreak,
            recent7: Array(report.days.suffix(7)), fillsHeight: fills, isHorizontalStrip: strip
        )
    }

    @ViewBuilder
    private func tactileMetricBento(isHorizontalStrip: Bool, isCompactHeight: Bool) -> some View {
        let strip = !typeSize.isAccessibilitySize && isHorizontalStrip

        if typeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                avgCard(fills: false, strip: false)
                streakCard(fills: false, strip: false)
                sessionTile(fillsHeight: false, isHorizontalStrip: false)
            }
        } else if isHorizontalStrip {
            HStack(alignment: .top, spacing: isCompactHeight ? 12 : 14) {
                avgCard(fills: true, strip: strip)
                streakCard(fills: true, strip: strip)
                sessionTile(fillsHeight: true, isHorizontalStrip: true)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(spacing: 12) {
                avgCard(fills: true, strip: false)
                VStack(spacing: 12) {
                    streakCard(fills: false, strip: false)
                    sessionTile(fillsHeight: false, isHorizontalStrip: false)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sessionTile(fillsHeight: Bool, isHorizontalStrip: Bool) -> some View {
        let sessionRatio = report.longest > 0 ? min(1.0, max(0.06, report.averageSessionSeconds / report.longest)) : 0
        return SculptedBentoCard(padding: isHorizontalStrip ? 16 : 15, cornerRadius: 24, spacing: isHorizontalStrip ? 10 : 7, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "waveform.path").font(.caption2.weight(.bold)).foregroundStyle(Palette.teal)
                Text(L10n.tr("bento.avg_session")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            }
            MetricDurationText(seconds: report.averageSessionSeconds, style: .bento)
            if isHorizontalStrip {
                Spacer(minLength: 2)
                AcousticProgressBar(fraction: sessionRatio, color: Palette.teal, height: 4.5)
                Spacer(minLength: 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.sessions(report.sessions)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.teal).lineLimit(1)
                    Text("\(L10n.tr("rhythm.longest_session")) \(duration(report.longest))")
                        .font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1).minimumScaleFactor(0.8)
                }
            } else {
                Text(L10n.fmt("bento.sessions_longest_fmt", L10n.sessions(report.sessions), duration(report.longest)))
                    .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
    }
}

struct ListeningChartLinks: View {
    let report: ListeningReport?
    let signature: ListeningSignature?
    var stacked = false
    let chartZoomNamespace: Namespace.ID
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var usesRows: Bool { stacked || typeSize.isAccessibilitySize }

    var body: some View {
        let layout = usesRows ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            chartLink(.trend, symbol: "chart.xyaxis.line", detail: trendDetail)
            chartLink(.clock, symbol: "clock", detail: clockDetail)
            chartLink(.calendar, symbol: "calendar", detail: L10n.tr("calendar.daily_listening"))
        }
        .frame(maxWidth: .infinity)
    }

    private var trendDetail: String {
        if let delta = report?.periodDelta, let ratio = delta.durationChangeRatio {
            let change = ratio.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false)))
            return L10n.fmt("delta.vs_prev_days_fmt", delta.windowDays) + " " + change
        }
        return [L10n.tr("chart.unit.day"), L10n.tr("chart.unit.week"), L10n.tr("chart.unit.month")].joined(separator: " · ")
    }

    private var clockDetail: String {
        guard let signature, signature.total > 0 else { return L10n.tr("chart.hourly_title") }
        return signature.hourRange(signature.peakHour)
    }

    private func chartLink(_ section: ChartStudioSection, symbol: String, detail: String) -> some View {
        let r: CGFloat = 20
        return NavigationLink(value: section) {
            SculptedBentoCard(padding: 12, cornerRadius: r, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                    if usesRows { Text(section.localizedTitle).font(.subheadline.weight(.semibold)).foregroundStyle(.primary) }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward").font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                }
                .accessibilityHidden(true)
                if !usesRows { Text(section.localizedTitle).font(.subheadline.weight(.semibold)).foregroundStyle(.primary) }
                Text(detail).font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                    .lineLimit(usesRows ? nil : 1).minimumScaleFactor(0.72)
            }
            .contentShape(RoundedRectangle(cornerRadius: r))
            .background(ChartCardAnchorView(section: section))
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
        .matchedZoomSource(id: section, cornerRadius: r, namespace: chartZoomNamespace, surfaceColor: Palette.surface)
        .accessibilityLabel(section.localizedTitle).accessibilityValue(detail)
        .accessibilityIdentifier("listening-chart-\(section)")
    }
}

@MainActor
final class ChartCardAnchorRegistry {
    static let shared = ChartCardAnchorRegistry()
    private struct WeakAnchor { weak var view: UIView? }
    private var anchors: [ChartStudioSection: WeakAnchor] = [:]
    private weak var activeOverlay: UIView?
    private var activeAnimators: [UIViewPropertyAnimator] = []

    func register(_ view: UIView, for section: ChartStudioSection) { anchors[section] = WeakAnchor(view: view) }
    func anchorView(for section: ChartStudioSection) -> UIView? {
        guard let view = anchors[section]?.view, view.window != nil else { return nil }
        return view
    }
    func registerActivePopOverlay(_ overlay: UIView, animators: [UIViewPropertyAnimator]) {
        clearActivePopOverlay()
        activeOverlay = overlay
        activeAnimators = animators
    }
    func finishPopOverlay(_ overlay: UIView) {
        guard activeOverlay === overlay else { return }
        overlay.removeFromSuperview()
        activeOverlay = nil
        activeAnimators.removeAll()
    }
    func clearActivePopOverlay() {
        activeAnimators.forEach { $0.stopAnimation(true) }
        activeAnimators.removeAll()
        activeOverlay?.removeFromSuperview()
        activeOverlay = nil
    }
}

private struct ChartCardAnchorView: UIViewRepresentable {
    let section: ChartStudioSection
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        ChartCardAnchorRegistry.shared.register(view, for: section)
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) { ChartCardAnchorRegistry.shared.register(uiView, for: section) }
}

struct AcousticPersonaCard: View {
    let persona: AcousticPersona
    let duration: (Double) -> String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var kickerIconColor: Color {
        switch persona.archetype {
        case .dawnListener, .duskPoet, .eveningResonator: Palette.amber
        case .velvetGuardian: Palette.teal
        case .stageIgniter: Palette.volume
        default: Palette.accent
        }
    }

    private func tagPills(singleLine: Bool) -> some View {
        ForEach(persona.tags, id: \.self) { tag in
            Text(tag).font(.caption2.weight(.semibold)).foregroundStyle(.primary.opacity(0.84))
                .padding(.horizontal, 9.5).padding(.vertical, 4.5)
                .background(Palette.innerWell, in: Capsule()).lineLimit(singleLine ? 1 : nil)
        }
    }

    var body: some View {
        let _ = (locale, themeColor)
        let cols: [GridItem] = typeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : Array(repeating: GridItem(.flexible(), spacing: horizontalSizeClass == .regular ? 18 : 14), count: horizontalSizeClass == .regular ? 3 : 2)

        ZStack(alignment: .topTrailing) {
            RadialGradient(
                colors: [Palette.accent.opacity(scheme == .dark ? 0.20 : 0.10), Palette.accentBright.opacity(scheme == .dark ? 0.06 : 0.03), .clear],
                center: UnitPoint(x: 0.90, y: 0.08), startRadius: 8, endRadius: 240
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        HStack(spacing: 5) {
                            Image(systemName: persona.symbol).font(.caption2.weight(.bold)).foregroundStyle(kickerIconColor)
                            Text(L10n.tr("persona.card.kicker")).font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                        }
                        Spacer(minLength: 6)
                        Text(persona.code)
                            .font(.caption2.weight(.semibold)).foregroundStyle(Palette.accent)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Palette.accent.opacity(scheme == .dark ? 0.18 : 0.10), in: Capsule()).lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    Text(persona.title)
                        .font(.system(size: 25, weight: .bold, design: .rounded)).tracking(-0.5)
                        .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.72)
                        .accessibilityIdentifier("overview-persona-title")
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(ReportLocalizationCache.usesCJKPunctuation ? "「\(persona.motto)」" : "“\(persona.motto)”")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    Text(persona.narrative(duration: duration))
                        .font(.caption).monospacedDigit().foregroundStyle(Palette.muted).lineSpacing(2.5).fixedSize(horizontal: false, vertical: true)
                }

                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) { tagPills(singleLine: false) }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 7) { tagPills(singleLine: true) } }
                        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                }

                EditorialRule()
                LazyVGrid(columns: cols, spacing: 11) { ForEach(persona.axes) { BipolarTraitAxisRow(axis: $0) } }
            }
            .padding(20)
        }
        .sculptedCardChrome(cornerRadius: 28, scheme: scheme)
        .accessibilityIdentifier("overview-persona-card")
    }
}

struct AcousticPageIndicator: UIViewRepresentable {
    let ids: [String]
    let activeID: String
    let labelForID: (String) -> String
    let onSelect: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIPageControl {
        let control = UIPageControl()
        control.hidesForSinglePage = true
        control.backgroundStyle = .prominent
        control.addTarget(context.coordinator, action: #selector(Coordinator.selectPage(_:)), for: .valueChanged)
        return control
    }
    func updateUIView(_ control: UIPageControl, context: Context) {
        context.coordinator.ids = ids
        context.coordinator.onSelect = onSelect
        control.numberOfPages = ids.count
        control.currentPage = ids.firstIndex(of: activeID) ?? 0
        control.currentPageIndicatorTintColor = UIColor(Palette.accent)
        control.accessibilityLabel = L10n.tr("tab.headphones")
        control.accessibilityIdentifier = "gear-page-control"
        if ids.indices.contains(control.currentPage) {
            control.accessibilityValue = "\(labelForID(ids[control.currentPage])), \(control.currentPage + 1) / \(ids.count)"
        }
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIPageControl, context: Context) -> CGSize? {
        let width = max(44, uiView.size(forNumberOfPages: ids.count).width)
        return CGSize(width: min(width, proposal.width ?? width), height: 44)
    }
    @MainActor final class Coordinator: NSObject {
        var ids: [String] = []
        var onSelect: (String) -> Void = { _ in }
        @objc func selectPage(_ sender: UIPageControl) {
            if ids.indices.contains(sender.currentPage) { onSelect(ids[sender.currentPage]) }
        }
    }
}

private struct OverviewDailyAverageBentoCard: View {
    let days: Int
    let activeDayAverage, totalSeconds, activeDayRatio: Double
    let periodDelta: PeriodDelta?
    let recentDays: [ListeningDay]
    let fillsHeight, isHorizontalStrip: Bool

    @State private var scrubbedIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var restingSeconds: Double { days > 1 ? activeDayAverage : totalSeconds }
    private var activeDay: ListeningDay? { scrubbedIndex.flatMap { recentDays.indices.contains($0) ? recentDays[$0] : nil } }

    var body: some View {
        let _ = (locale, themeColor)
        let inspected = activeDay
        let ceiling = max(recentDays.map(\.seconds).max() ?? 1, restingSeconds, 1)
        let values = recentDays.map { $0.seconds / ceiling }
        let avgNorm = min(1.0, max(0.0, restingSeconds / ceiling))

        SculptedBentoCard(padding: 16, cornerRadius: isHorizontalStrip ? 24 : 26, spacing: 10, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90").font(.caption.weight(.bold)).foregroundStyle(Palette.accent)
                Text(inspected.map { L10n.dateMDWeekday($0.date) } ?? L10n.tr("bento.daily_avg"))
                    .font(.caption.weight(.semibold)).foregroundStyle(inspected != nil ? Palette.accent : Palette.muted)
                    .lineLimit(1).contentTransition(.numericText())
            }
            .animation(reduceMotion ? nil : Motion.snappy, value: scrubbedIndex)

            MetricDurationText(seconds: inspected?.seconds ?? restingSeconds, style: .bento, digitColor: inspected.map { $0.seconds > 0 ? Color.primary : Palette.muted } ?? .primary)

            if recentDays.count >= 2 {
                GeometryReader { geo in
                    let usableW = max(1, geo.size.width - 4)
                    ZStack {
                        SmoothAreaWaveCanvas(values: values, strokeColors: [Palette.accent], fillTopOpacity: 0.30, lineWidth: 2.1, padX: 2, padY: 6, averageBaseline: avgNorm, scrubbedIndex: scrubbedIndex)
                        HorizontalPlotScrubber(
                            onChange: { x in
                                let idx = min(recentDays.count - 1, max(0, Int((min(max((x - 2) / usableW, 0), 1) * CGFloat(recentDays.count - 1)).rounded())))
                                if scrubbedIndex != idx {
                                    TactileEngine.shared.dialTick(intensityNormalized: Float(min(max(values[idx], 0.2), 1.0)), decibels: recentDays[idx].decibels)
                                    scrubbedIndex = idx
                                }
                            },
                            onEnd: { withAnimation(reduceMotion ? nil : Motion.fluid) { scrubbedIndex = nil } }
                        )
                    }
                }
                .frame(minHeight: isHorizontalStrip ? 40 : 52, maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.tr("bento.daily_avg"))
                .accessibilityValue(L10n.duration(inspected?.seconds ?? restingSeconds))
                .studioAudioGraph(enabled: !recentDays.isEmpty, lazy: {
                    .duration(StudioDurationSeriesAudioGraph(
                        title: L10n.tr("bento.daily_avg"), summary: L10n.duration(restingSeconds),
                        xAxisTitle: L10n.tr("chart.unit.day"), seriesName: L10n.tr("bento.daily_avg"),
                        points: recentDays.map { StudioAudioGraphPoint(label: L10n.dateMDWeekday($0.date), value: $0.seconds / 60.0) },
                        isContinuous: true
                    ))
                })
                .accessibilityAdjustableAction { direction in
                    guard !recentDays.isEmpty else { return }
                    let current = scrubbedIndex ?? (recentDays.count - 1)
                    let next = direction == .increment ? min(recentDays.count - 1, current + 1) : max(0, current - 1)
                    TactileEngine.shared.dialTick(intensityNormalized: Float(max(values[next], 0.25)), decibels: recentDays[next].decibels)
                    scrubbedIndex = next
                }
            } else if fillsHeight {
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let delta = periodDelta, let ratio = delta.durationChangeRatio {
                    let pct = Int((ratio * 100).rounded())
                    Text("\(L10n.fmt("delta.vs_prev_days_fmt", delta.windowDays)) \(pct > 0 ? "+" : "")\(pct)%")
                        .font(.caption2.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(pct >= 0 ? Palette.accent : Palette.teal).lineLimit(1)
                }
                Text(L10n.fmt("bento.active_rate_days_fmt", L10n.sharePercent(activeDayRatio, maxFractionDigits: 0), days))
                    .font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1)
            }
        }
    }
}

private struct OverviewStreakBentoCard: View {
    let hasCurrent: Bool
    let streakVal, longestStreak: Int
    let recent7: [ListeningDay]
    let fillsHeight, isHorizontalStrip: Bool
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var dots: some View {
        let dotSize: CGFloat = isHorizontalStrip ? 7 : 6.5
        return HStack(spacing: isHorizontalStrip ? 6 : 4) {
            ForEach(recent7) { day in
                Circle().fill(day.seconds > 0 ? Palette.amber : Palette.innerWell).frame(width: dotSize, height: dotSize)
                    .overlay {
                        if day.date == recent7.last?.date {
                            Circle().strokeBorder(Palette.amber.opacity(0.45), lineWidth: 0.9).padding(-2)
                        }
                    }
            }
        }
        .fixedSize(horizontal: true, vertical: false).frame(height: 28)
    }

    var body: some View {
        let _ = (locale, themeColor)
        let streakRatio = min(1.0, Double(streakVal) / Double(max(1, longestStreak)))
        let streakFormatted = streakVal.formatted()
        let streakUnit = L10n.days(streakVal).replacingOccurrences(of: streakFormatted, with: "").trimmingCharacters(in: .whitespaces)
        let metric = MetricNumberUnitText(number: streakFormatted, unit: streakUnit, style: .bento)
        let caption = hasCurrent ? L10n.fmt("bento.best_streak_fmt", L10n.days(longestStreak)) : L10n.tr("bento.keep_rhythm")

        return SculptedBentoCard(padding: isHorizontalStrip ? 16 : 15, cornerRadius: 24, spacing: isHorizontalStrip ? 10 : 7, fillsHeight: fillsHeight) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill").font(.caption2.weight(.bold)).foregroundStyle(Palette.amber)
                Text(hasCurrent ? L10n.tr("bento.current_streak") : L10n.tr("bento.longest_streak"))
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            }

            if isHorizontalStrip {
                metric
                Spacer(minLength: 2)
                VStack(alignment: .leading, spacing: 4) {
                    dots
                    AcousticProgressBar(fraction: streakRatio, color: Palette.accent, height: 4.5)
                }
                Spacer(minLength: 2)
            } else {
                let trailingDots = dots.frame(maxWidth: .infinity, alignment: .trailing)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 6) {
                        metric.fixedSize(horizontal: true, vertical: false)
                        trailingDots
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        metric
                        trailingDots
                    }
                }
            }

            Text(caption).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}
