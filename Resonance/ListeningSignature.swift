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
    let allReport: ListeningReport
    let signature: ListeningSignature
    let allSignature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let selectedDeviceID: String
    let periodLabel: String
    let duration: (Double) -> String
    let onSelectDevice: (String) -> Void
    let onInspectDevice: (DeviceListeningTotal) -> Void
    let onOpenHourly: () -> Void
    let onOpenPoster: () -> Void
    let onJumpSpace: (ResonanceSpace) -> Void
    let onRefresh: () async -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("allHeadphonesHeroStyle") private var heroStyleRaw: String = LiquidHeroStyle.cleanGlassIsland.rawValue
    @State private var stageScrollID: String?

    private var heroStyle: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: heroStyleRaw) ?? .cleanGlassIsland
    }

    private var stageOrder: [String] {
        ["all"] + devices.map(\.id)
    }

    private var selectedDeviceTotal: DeviceListeningTotal? {
        devices.first { $0.id == selectedDeviceID }
    }

    private var totalDevicesSeconds: Double {
        max(devices.reduce(0) { $0 + $1.seconds }, 1)
    }

    private func stageAccent(for rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.amber
        case 2: Palette.teal
        default: Palette.accentBright
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                livingHardwareHeroStage

                tactileMetricBento
                    .padding(.horizontal, 18)

                OperableTrendChart(
                    report: report,
                    duration: duration,
                    title: selectedDeviceTotal.map { L10n.fmt("chart.device_trend_fmt", $0.headphone.name) } ?? L10n.tr("chart.trend_title"),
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
            .padding(.top, 2)
            .padding(.bottom, 34)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollEdgeEffectStyle(.soft, for: .all)
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
        .onAppear {
            stageScrollID = stageOrder.contains(selectedDeviceID) ? selectedDeviceID : "all"
        }
        .onChange(of: selectedDeviceID) { _, newVal in
            if stageScrollID != newVal {
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    stageScrollID = stageOrder.contains(newVal) ? newVal : "all"
                }
            }
        }
        .onChange(of: stageScrollID) { _, newID in
            guard let newID, newID != selectedDeviceID else { return }
            TactileEngine.shared.faderDetent(accent: true)
            onSelectDevice(newID)
        }
        .onChange(of: stageOrder) { _, order in
            if let cur = stageScrollID, !order.contains(cur) {
                stageScrollID = "all"
            }
        }
    }

    // MARK: - Unified Sculpted Hardware Studio Hero Stage (Non-Clipping HStack Pager)

    private var livingHardwareHeroStage: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(stageOrder, id: \.self) { id in
                        unifiedHeroCard(for: id)
                            .padding(.horizontal, 18)
                            .padding(.top, 14)
                            .padding(.bottom, 28)
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1.0 : 0.95)
                                    .opacity(phase.isIdentity ? 1.0 : 0.72)
                            }
                            .id(id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $stageScrollID)
            .scrollClipDisabled()
            .padding(.top, -8)
            .padding(.bottom, -22)

            if stageOrder.count > 1 {
                AcousticPageIndicator(
                    ids: stageOrder,
                    activeID: stageScrollID ?? selectedDeviceID,
                    identifierPrefix: "hero-stage-dot",
                    labelForID: stageTitle(for:),
                    onSelect: { id in
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            stageScrollID = id
                        }
                    }
                )
            }
        }
    }

    @ViewBuilder
    private func unifiedHeroCard(for id: String) -> some View {
        let isActiveSlide = (stageScrollID ?? selectedDeviceID) == id
        if id == "all" {
            allHeadphonesHeroCard(isActiveSlide: isActiveSlide)
        } else if let idx = devices.firstIndex(where: { $0.id == id }) {
            singleHeadphoneHeroCard(devices[idx], rank: idx, isActiveSlide: isActiveSlide)
        }
    }

    private func allHeadphonesHeroCard(isActiveSlide: Bool) -> some View {
        AllHeadphonesLiquidHeroCard(
            style: heroStyle,
            report: allReport,
            signature: allSignature,
            persona: persona,
            devices: devices,
            totalDevicesSeconds: totalDevicesSeconds,
            isActiveSlide: isActiveSlide,
            duration: duration,
            onOpenHourly: onOpenHourly
        )
    }

    private func singleHeadphoneHeroCard(_ item: DeviceListeningTotal, rank: Int, isActiveSlide: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = Palette.stageSpotlight(for: item.headphone.visualKind, scheme: scheme)
        let accent = stageAccent(for: rank)
        let share = item.seconds / totalDevicesSeconds

        return ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight,
                center: UnitPoint(x: 0.5, y: 0.22),
                startRadius: 10,
                endRadius: 230
            )
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 14) {
                // Header: Device Name + Model Tag + Detail Dossier Button
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(item.headphone.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if let sub = item.headphone.displaySubtitle {
                            Text(sub)
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(accent)
                                .padding(.horizontal, 7.5).padding(.vertical, 2.5)
                                .background(accent.opacity(0.12), in: Capsule())
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        TactileEngine.shared.shockwavePulse()
                        onInspectDevice(item)
                    } label: {
                        HStack(spacing: 3) {
                            Text(L10n.tr("hero.profile_link"))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(accent.opacity(scheme == .dark ? 0.16 : 0.10), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(isActiveSlide ? "hero-open-device-detail" : "hero-open-device-detail-\(item.id)")
                }

                // Studio Hardware Spotlight Visual
                ZStack {
                    AmbientAcousticHalo(hours: item.hours, tint: accent)
                        .frame(width: 196, height: 196)

                    HardwareProductView(
                        kind: item.headphone.visualKind,
                        size: 170
                    )
                }
                .frame(maxWidth: .infinity)
                .frame(height: 184)
                .contentShape(Rectangle())
                .onTapGesture {
                    TactileEngine.shared.shockwavePulse()
                    onInspectDevice(item)
                }

                // Hero Duration + Share Badge
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        heroDurationView(item.seconds)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(item.seconds)))
                            .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-\(item.id)")

                        Spacer(minLength: 4)

                        if devices.count > 1 {
                            HStack(spacing: 4.5) {
                                Circle().fill(accent).frame(width: 6, height: 6)
                                Text(L10n.fmt("hero.share_fmt", L10n.sharePercent(share)))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 9.5).padding(.vertical, 4.5)
                            .background(Palette.innerWell, in: Capsule())
                            .fixedSize()
                        }
                    }

                    AcousticProgressBar(fraction: share, color: accent, height: 5)

                    HStack(spacing: 0) {
                        heroSpecMetric(L10n.tr("gear.active_days"), value: L10n.days(item.activeDays))
                        Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 24).padding(.horizontal, 10)
                        heroSpecMetric(L10n.tr("bento.daily_avg"), value: duration(item.activeDayAverage))
                        Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 24).padding(.horizontal, 10)
                        heroSpecMetric(L10n.tr("gear.peak_hour"), value: item.peakHour.map { String(format: "%02d:00", $0) } ?? "—")
                    }
                    .padding(.top, 2)
                }
            }
            .padding(20)
            .frame(minHeight: 378, alignment: .top)
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.28 : 0.055),
                    radius: 20,
                    x: 0,
                    y: 8
                )
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.16 : 0.028),
                    radius: 4,
                    x: 0,
                    y: 1
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color.white.opacity(0.18), Color.white.opacity(0.05)]
                        : [Color.white.opacity(0.96), Color.black.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
        }
    }

    private func heroSpecMetric(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(Palette.muted)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stageTitle(for id: String) -> String {
        if id == "all" { return L10n.tr("common.all_headphones") }
        return devices.first(where: { $0.id == id })?.headphone.disambiguatedName(among: allHeadphones) ?? L10n.tr("common.headphone")
    }

    @ViewBuilder
    private func heroDurationView(_ seconds: Double, forceLightInk: Bool = false) -> some View {
        let totalMinutes = Int(seconds / 60)
        let primaryInk: Color = forceLightInk ? .white : .primary
        let secondaryInk: Color = forceLightInk ? Color.white.opacity(0.62) : Palette.muted
        if seconds >= 3600 && !typeSize.isAccessibilitySize {
            let h = totalMinutes / 60
            let m = totalMinutes % 60
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(h.formatted())
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .tracking(-1.4)
                    .monospacedDigit()
                    .foregroundStyle(primaryInk)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.snappy, value: h)
                Text(L10n.tr("unit.hour"))
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondaryInk)
                if m > 0 {
                    Text(String(format: "%02d", m))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .tracking(-0.8)
                        .monospacedDigit()
                        .foregroundStyle(primaryInk)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : Motion.snappy, value: m)
                        .padding(.leading, 3)
                    Text(L10n.tr("unit.minute_short"))
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondaryInk)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        } else {
            Text(duration(seconds))
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .tracking(-0.9)
                .monospacedDigit()
                .foregroundStyle(primaryInk)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : Motion.snappy, value: seconds)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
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
