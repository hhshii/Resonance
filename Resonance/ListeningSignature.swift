import SwiftUI
import Charts

struct ListeningSignature: Sendable {
    let hours: [Double]
    let total: Double
    let peakHour: Int
    let peakBlock: Int
    let blockSeconds: [Double]

    init(report: ListeningReport) {
        var totals = Array(repeating: 0.0, count: 24)
        for (slot, seconds) in report.hoursByWeekday.enumerated() {
            totals[slot % 24] += seconds
        }
        hours = totals
        total = totals.reduce(0, +)
        peakHour = totals.indices.max { totals[$0] < totals[$1] } ?? 0
        let blocks = (0..<4).map { index in
            totals[(index * 6)..<(index * 6 + 6)].reduce(0, +)
        }
        blockSeconds = blocks
        peakBlock = blocks.indices.max { blocks[$0] < blocks[$1] } ?? 0
    }

    func hourRange(_ hour: Int) -> String {
        String(format: "%02d:00–%02d:00", hour, hour + 1)
    }

    var peakHourShare: Double {
        total > 0 ? hours[peakHour] / total : 0
    }
}

// MARK: - SPACE 1: Living Hardware-First Acoustic Studio Overview

struct OverviewStage: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let periodLabel: String
    let duration: (Double) -> String
    let onOpenHourly: () -> Void
    let onOpenPoster: () -> Void
    let onJumpSpace: (ResonanceSpace) -> Void
    let onRefresh: () async -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("allHeadphonesHeroStyle") private var heroStyleRaw: String = LiquidHeroStyle.cleanGlassIsland.rawValue

    private var heroStyle: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: heroStyleRaw) ?? .cleanGlassIsland
    }

    private var totalDevicesSeconds: Double {
        max(devices.reduce(0) { $0 + $1.seconds }, 1)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                AllHeadphonesLiquidHeroCard(
                    style: heroStyle,
                    report: report,
                    signature: signature,
                    persona: persona,
                    devices: devices,
                    totalDevicesSeconds: totalDevicesSeconds,
                    isActiveSlide: true,
                    duration: duration,
                    onOpenHourly: onOpenHourly
                )
                .padding(.horizontal, 18)

                tactileMetricBento
                    .padding(.horizontal, 18)

                OperableTrendChart(
                    report: report,
                    duration: duration,
                    title: L10n.tr("chart.trend_title"),
                    compact: true,
                    accessibilityPrefix: "overview-trend"
                )
                .padding(.horizontal, 18)

                OperableHourlyChart(
                    hours: signature.hours,
                    duration: duration,
                    title: L10n.tr("chart.hourly_wave_title"),
                    onOpenDetail: onOpenHourly
                )
                .padding(.horizontal, 18)
            }
            .padding(.top, 6)
            .padding(.bottom, 34)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .all)
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
    }

    // MARK: - Asymmetric Tactile Spatial Bento Grid

    private var tactileMetricBento: some View {
        let days = report.insights.activeDays
        let hasCurrentStreak = report.insights.currentStreak >= 2
        let streakVal = hasCurrentStreak ? report.insights.currentStreak : report.insights.longestStreak
        let recent14 = Array(report.days.suffix(14))

        return Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    dailyAverageTile(days: days, recentDays: recent14)
                    streakTile(hasCurrent: hasCurrentStreak, streakVal: streakVal)
                    sessionTile
                }
            } else {
                HStack(spacing: 12) {
                    dailyAverageTile(days: days, recentDays: recent14)
                    VStack(spacing: 12) {
                        streakTile(hasCurrent: hasCurrentStreak, streakVal: streakVal)
                        sessionTile
                    }
                }
            }
        }
    }

    private func dailyAverageTile(days: Int, recentDays: [ListeningDay]) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            onJumpSpace(.charts)
        } label: {
            SculptedBentoCard(padding: 16, cornerRadius: 26, spacing: 10) {
                HStack {
                    Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Palette.accent)
                    Text(L10n.tr("bento.daily_avg"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.muted)
                }

                Text(duration(days > 1 ? report.insights.activeDayAverage : report.seconds))
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .tracking(-0.5)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.snappy, value: report.insights.activeDayAverage)

                if !recentDays.isEmpty {
                    let ceiling = max(recentDays.map(\.seconds).max() ?? 1, 1)
                    let values = recentDays.map { $0.seconds / ceiling }
                    Canvas { ctx, size in
                        guard values.count >= 2 else { return }
                        let padY: CGFloat = 5
                        let usableH = max(1, size.height - padY * 2)
                        let stepX = size.width / CGFloat(values.count - 1)
                        let pts = values.enumerated().map { idx, v in
                            CGPoint(x: CGFloat(idx) * stepX, y: size.height - padY - CGFloat(v) * usableH)
                        }
                        var line = Path()
                        line.move(to: pts[0])
                        for i in 1..<pts.count {
                            let prev = pts[i - 1]
                            let curr = pts[i]
                            let midX = (prev.x + curr.x) / 2
                            line.addCurve(
                                to: curr,
                                control1: CGPoint(x: midX, y: prev.y),
                                control2: CGPoint(x: midX, y: curr.y)
                            )
                        }
                        var fill = line
                        fill.addLine(to: CGPoint(x: pts.last!.x, y: size.height))
                        fill.addLine(to: CGPoint(x: pts[0].x, y: size.height))
                        fill.closeSubpath()
                        ctx.fill(
                            fill,
                            with: .linearGradient(
                                Gradient(colors: [Palette.accent.opacity(0.30), .clear]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: 0, y: size.height)
                            )
                        )
                        ctx.stroke(
                            line,
                            with: .color(Palette.accent),
                            style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round)
                        )
                    }
                    .drawingGroup()
                    .frame(height: 52)
                    .accessibilityHidden(true)
                }

                Spacer(minLength: 0)

                Text(L10n.fmt("bento.active_rate_days_fmt",
                              L10n.sharePercent(report.insights.activeDayRatio, maxFractionDigits: 0),
                              days))
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(1)
            }
            .frame(maxHeight: .infinity)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
    }

    private func streakTile(hasCurrent: Bool, streakVal: Int) -> some View {
        let recent7 = Array(report.days.suffix(7))
        return Button {
            TactileEngine.shared.faderDetent()
            onJumpSpace(.charts)
        } label: {
            SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.amber)
                    Text(hasCurrent ? L10n.tr("bento.current_streak") : L10n.tr("bento.longest_streak"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.muted)
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(L10n.days(streakVal))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                    Spacer()
                    HStack(spacing: 3.5) {
                        ForEach(recent7.indices, id: \.self) { idx in
                            Circle()
                                .fill(recent7[idx].seconds > 0 ? Palette.amber : Palette.innerWell)
                                .frame(width: 6, height: 6)
                        }
                    }
                }

                Text(hasCurrent
                     ? L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak))
                     : L10n.tr("bento.keep_rhythm"))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(1)
            }
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
    }

    private var sessionTile: some View {
        Button {
            TactileEngine.shared.faderDetent()
            onOpenHourly()
        } label: {
            SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "waveform.path")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.teal)
                    Text(L10n.tr("bento.avg_session"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.muted)
                }

                Text(duration(report.averageSessionSeconds))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(L10n.fmt("bento.sessions_longest_fmt", L10n.sessions(report.sessions), duration(report.longest)))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(Palette.subtleInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
    }
}

// MARK: - Centered Apple-Style Dynamic Carousel Page Indicator (Scales Outer Dots Gracefully for Many Devices)

struct AcousticPageIndicator: View {
    let ids: [String]
    let activeID: String
    var identifierPrefix: String = "hero-stage-dot"
    let labelForID: (String) -> String
    let onSelect: (String) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pillWidth: CGFloat = 0
    @State private var isScrubbing = false
    @State private var lastScrubIndex: Int?

    private let maxVisible = 7

    private var activeIndex: Int {
        ids.firstIndex(of: activeID) ?? 0
    }

    private var visibleRange: Range<Int> {
        guard ids.count > maxVisible else { return 0..<ids.count }
        let half = maxVisible / 2
        let clampedStart = min(max(0, activeIndex - half), ids.count - maxVisible)
        return clampedStart..<(clampedStart + maxVisible)
    }

    private func dotScale(for index: Int, in range: Range<Int>) -> CGFloat {
        guard ids.count > maxVisible else { return index == activeIndex ? 1.0 : 0.86 }
        let hasMoreLeft = range.lowerBound > 0
        let hasMoreRight = range.upperBound < ids.count
        if hasMoreLeft && index == range.lowerBound { return 0.52 }
        if hasMoreLeft && index == range.lowerBound + 1 { return 0.76 }
        if hasMoreRight && index == range.upperBound - 1 { return 0.52 }
        if hasMoreRight && index == range.upperBound - 2 { return 0.76 }
        return index == activeIndex ? 1.0 : 0.86
    }

    private func indexForLocation(_ x: CGFloat) -> Int {
        guard ids.count > 1, pillWidth > 0 else { return 0 }
        let inset: CGFloat = 10
        let usable = max(1, pillWidth - inset * 2)
        let frac = min(max((x - inset) / usable, 0), 1)
        return min(ids.count - 1, max(0, Int((frac * CGFloat(ids.count - 1)).rounded())))
    }

    var body: some View {
        let range = visibleRange
        HStack {
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                ForEach(Array(range), id: \.self) { idx in
                    let id = ids[idx]
                    let active = idx == activeIndex
                    let scale = dotScale(for: idx, in: range)
                    Button {
                        onSelect(id)
                    } label: {
                        Circle()
                            .fill(active ? Palette.accent : (scheme == .dark ? Color.white.opacity(0.28) : Color.black.opacity(0.20)))
                            .frame(width: 7.5, height: 7.5)
                            .scaleEffect(scale)
                            .frame(width: 14, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(labelForID(id))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .accessibilityIdentifier("\(identifierPrefix)-\(id)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 3)
            .background(
                (scheme == .dark
                 ? Color.white.opacity(isScrubbing ? 0.14 : 0.08)
                 : Color.black.opacity(isScrubbing ? 0.08 : 0.045)),
                in: Capsule()
            )
            .scaleEffect(isScrubbing ? 1.07 : 1.0)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                pillWidth = newWidth
            }
            .contentShape(Capsule())
            .highPriorityGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .local)
                    .onChanged { value in
                        if !isScrubbing {
                            isScrubbing = true
                            lastScrubIndex = activeIndex
                        }
                        let target = indexForLocation(value.location.x)
                        if target != lastScrubIndex, ids.indices.contains(target) {
                            lastScrubIndex = target
                            TactileEngine.shared.dialTick(intensityNormalized: 0.55)
                            onSelect(ids[target])
                        }
                    }
                    .onEnded { _ in
                        isScrubbing = false
                        lastScrubIndex = nil
                    }
            )
            .animation(reduceMotion ? nil : Motion.snappy, value: activeIndex)
            .animation(reduceMotion ? nil : Motion.tactile, value: isScrubbing)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 24-Hour Detailed Breakdown Sheet

struct HourlyBreakdownSheet: View {
    let signature: ListeningSignature
    let context: String
    let duration: (Double) -> String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var block: Int
    private let icons = ["moon.stars.fill", "sunrise.fill", "sun.max.fill", "sunset.fill"]

    init(signature: ListeningSignature, context: String, duration: @escaping (Double) -> String) {
        self.signature = signature
        self.context = context
        self.duration = duration
        _block = State(initialValue: signature.peakBlock)
    }

    private func percentage(_ seconds: Double) -> String {
        guard signature.total > 0 else { return "0%" }
        return L10n.sharePercent(seconds / signature.total)
    }

    private func range(_ index: Int) -> String {
        String(format: "%02d:00–%02d:00", index * 6, (index + 1) * 6)
    }

    private var chartMaximum: Double {
        let largestShare = signature.total > 0 ? signature.hours[signature.peakHour] / signature.total : 0
        return [0.05, 0.1, 0.2, 0.25, 0.5, 1].first { $0 >= largestShare } ?? 1
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(context)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.muted)

                    HStack(spacing: 8) {
                        ForEach(0..<4, id: \.self) { index in
                            let selected = block == index
                            let shape = RoundedRectangle(cornerRadius: 18)
                            Button {
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : Motion.fluid) { block = index }
                            } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: icons[index])
                                        .font(.caption)
                                        .foregroundStyle(selected ? Palette.accent : Palette.subtleInk)
                                    Text(L10n.daypart(index))
                                        .font(.subheadline.weight(selected ? .bold : .medium))
                                        .foregroundStyle(selected ? .primary : Palette.muted)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Text(percentage(signature.blockSeconds[index]))
                                        .font(.caption2.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(selected ? Palette.accent : Palette.subtleInk)
                                }
                                .frame(maxWidth: .infinity, minHeight: 72)
                                .background(selected ? Palette.surface : Palette.innerWell, in: shape)
                                .overlay {
                                    shape.strokeBorder(selected ? Palette.accent : Color.clear, lineWidth: 1.5)
                                }
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                            .accessibilityIdentifier("signature-block-\(index)")
                        }
                    }

                    SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 6) {
                        Text(range(block))
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : Motion.snappy, value: block)
                            .accessibilityIdentifier("signature-block-range")
                        Text(L10n.fmt("hourly.block_summary_fmt", duration(signature.blockSeconds[block]), percentage(signature.blockSeconds[block])))
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }

                    SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 0) {
                        ForEach((block * 6)..<(block * 6 + 6), id: \.self) { hour in
                            hourRow(hour)
                            if hour % 6 != 5 { EditorialRule() }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("hourly.sheet_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } }
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    private func hourRow(_ hour: Int) -> some View {
        let seconds = signature.hours[hour]
        let scale = signature.total * chartMaximum
        let isPeak = hour == signature.peakHour && seconds > 0
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(signature.hourRange(hour))
                    .font(.subheadline.weight(isPeak ? .bold : .medium))
                    .monospacedDigit()
                if isPeak {
                    Text(L10n.tr("common.peak"))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Palette.accent.opacity(0.12), in: Capsule())
                }
                Spacer(minLength: 4)
                Text(seconds > 0 ? duration(seconds) : L10n.tr("common.no_record"))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(seconds > 0 ? (isPeak ? Palette.accent : Color.primary) : Palette.muted)
            }
            AcousticProgressBar(
                fraction: scale > 0 ? seconds / scale : 0,
                color: isPeak ? Palette.accent : Palette.accentBright,
                height: isPeak ? 6 : 4.5
            )
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(signature.hourRange(hour))
        .accessibilityValue(seconds > 0 ? "\(duration(seconds)), \(percentage(seconds))" : L10n.tr("common.no_record"))
        .accessibilityIdentifier("signature-hour-\(hour)")
    }
}
