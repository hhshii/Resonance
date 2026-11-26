import SwiftUI
import Charts

private enum HardwareStageMode: String, CaseIterable, Identifiable {
    case gallery = "我的耳机"
    case compare = "对比"
    var id: Self { self }

    var localizedTitle: String {
        switch self {
        case .gallery: L10n.tr("gear.mode.gallery")
        case .compare: L10n.tr("gear.mode.compare")
        }
    }
}

// MARK: - SPACE 3: Apple Store Keynote Hardware Gallery & Face-to-Face Time Arena

struct HeadphonesStudioStage: View {
    let devices: [DeviceListeningTotal]
    let awards: [HeadphoneAward]
    let allHeadphones: [Headphones]
    let duration: (Double) -> String
    let onInspectDevice: (DeviceListeningTotal) -> Void
    let onRefresh: () async -> Void

    @State private var mode: HardwareStageMode = .gallery
    @State private var focusedDeviceID: String?
    @State private var isDeviceListExpanded = false
    @State private var compareA: String = ""
    @State private var compareB: String = ""
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.locale) private var locale

    private var totalSeconds: Double {
        devices.reduce(0) { $0 + $1.seconds }
    }

    private func shareRatio(for seconds: Double) -> Double {
        totalSeconds > 0 ? seconds / totalSeconds : 0
    }

    private var timeDistributionInsight: String? {
        guard devices.count >= 2, let top = devices.first else { return nil }
        let share = L10n.sharePercent(shareRatio(for: top.seconds), maxFractionDigits: 0)
        let topName = top.headphone.disambiguatedName(among: allHeadphones)
        return L10n.fmt("gear.lead_insight_fmt", topName, share)
    }

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 16, leadingWeight: 0.48) { ctx in
                if devices.count >= 2 {
                    TactileSegmentedBar(
                        title: L10n.tr("tab.headphones"),
                        options: HardwareStageMode.allCases,
                        selection: $mode,
                        usesGlass: false,
                        accessibilityId: "hardware-mode-picker",
                        label: \.localizedTitle,
                        optionId: { "hardware-mode-\($0.rawValue)" }
                    )
                    .frame(maxWidth: horizontalSizeClass == .regular ? 380 : .infinity)
                    .frame(maxWidth: .infinity)
                    .dashboardColumn(.fullWidth)
                }

                if devices.isEmpty {
                    SculptedBentoCard(padding: 24, cornerRadius: 28) {
                        ContentUnavailableView {
                            Label(L10n.tr("gear.empty_title"), systemImage: "headphones")
                        } description: {
                            Text(L10n.tr("gear.empty_desc"))
                        }
                    }
                    .dashboardColumn(.fullWidth)
                } else if mode == .compare && devices.count >= 2 {
                    HeadphoneCompareStudio(
                        devices: devices,
                        allHeadphones: allHeadphones,
                        duration: duration,
                        selectionA: $compareA,
                        selectionB: $compareB
                    )
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                    .dashboardColumn(.fullWidth)
                } else {
                    galleryStage(ctx: ctx)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 34)
        }
        .scrollEdgeEffectStyle(.soft, for: .all)
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
        .onAppear { syncCompareDefaults() }
        .onChange(of: devices.map(\.id)) { _, _ in syncCompareDefaults() }
        .onChange(of: focusedDeviceID) { oldVal, newVal in
            if oldVal != nil, newVal != oldVal {
                TactileEngine.shared.faderDetent()
            }
        }
    }

    private func syncCompareDefaults() {
        if focusedDeviceID == nil || !devices.contains(where: { $0.id == focusedDeviceID }) {
            focusedDeviceID = devices.first?.id
        }
        if !devices.contains(where: { $0.id == compareA }), let first = devices.first {
            compareA = first.id
        }
        if !devices.contains(where: { $0.id == compareB }) || compareB == compareA, devices.count >= 2 {
            compareB = devices.first(where: { $0.id != compareA })?.id ?? devices[1].id
        }
    }

    // MARK: - Keynote Hardware Spotlight Carousel + Model Directory

    @ViewBuilder private func galleryStage(ctx: AdaptiveLayoutContext) -> some View {
        let pairTopRow = ctx.isWideUnfolded && devices.count > 1

        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(devices.enumerated()), id: \.element.id) { index, item in
                        keynoteHardwareCard(item, rank: index + 1)
                            .padding(.horizontal, 12)
                            .padding(.top, 14)
                            .padding(.bottom, 28)
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1.0 : 0.95)
                                    .opacity(phase.isIdentity ? 1.0 : 0.72)
                            }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $focusedDeviceID)
            .padding(.horizontal, -12)
            .padding(.top, -14)
            .padding(.bottom, -22)

            if devices.count > 1 {
                AcousticPageIndicator(
                    ids: devices.map(\.id),
                    activeID: focusedDeviceID ?? devices.first?.id ?? "",
                    identifierPrefix: "gear-stage-dot",
                    labelForID: { id in
                        devices.first(where: { $0.id == id })?.headphone.disambiguatedName(among: allHeadphones) ?? L10n.tr("common.headphone")
                    },
                    onSelect: { id in
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            focusedDeviceID = id
                        }
                    }
                )
            }
        }
        .dashboardColumn(pairTopRow ? .rowLeading : .leading)

        if devices.count > 1 {
            let hasManyDevices = devices.count > 5
            let useScrollableRightPane = pairTopRow && hasManyDevices
            let activeRankIndex = devices.firstIndex(where: { $0.id == (focusedDeviceID ?? devices.first?.id) }) ?? 0

            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: pairTopRow) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("gear.share_title"))
                            .font(.headline.weight(.semibold))
                            .tracking(-0.2)
                        if let insight = timeDistributionInsight {
                            Text(insight)
                                .font(.caption)
                                .foregroundStyle(Palette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 4)

                    if hasManyDevices {
                        Text("\(activeRankIndex + 1) / \(devices.count)")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Palette.accent.opacity(0.11), in: Capsule())
                            .accessibilityIdentifier("gear-count-badge")
                    }
                }

                proportionStrip

                if useScrollableRightPane {
                    // Height-matched scrollable master-detail list: keeps left Keynote Card & right Share Card
                    // pixel-aligned even with 14–30+ headphones, auto-following carousel selection!
                    ScrollViewReader { scrollProxy in
                        ScrollView(.vertical, showsIndicators: true) {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(devices.enumerated()), id: \.element.id) { idx, item in
                                    compactHardwareRow(item, rank: idx)
                                        .id(item.id)
                                    if idx + 1 < devices.count { EditorialRule() }
                                }
                            }
                            .padding(.trailing, 2)
                        }
                        .scrollEdgeEffectStyle(.soft, for: .vertical)
                        .frame(height: 344)
                        .onChange(of: focusedDeviceID) { _, newID in
                            guard let newID else { return }
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                scrollProxy.scrollTo(newID, anchor: .center)
                            }
                        }
                    }
                } else {
                    let compactLimit = 5
                    let shouldTruncate = !pairTopRow && devices.count > compactLimit + 1 && !isDeviceListExpanded
                    let visibleDevices = shouldTruncate ? Array(devices.prefix(compactLimit)) : devices

                    VStack(spacing: 0) {
                        ForEach(Array(visibleDevices.enumerated()), id: \.element.id) { idx, item in
                            compactHardwareRow(item, rank: idx)
                            if idx + 1 < visibleDevices.count { EditorialRule() }
                        }
                    }

                    if !pairTopRow && devices.count > compactLimit + 1 {
                        Button {
                            TactileEngine.shared.faderDetent()
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                isDeviceListExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(isDeviceListExpanded
                                     ? L10n.tr("gear.collapse_list")
                                     : L10n.fmt("gear.expand_all_fmt", devices.count))
                                    .font(.caption.weight(.semibold))
                                Image(systemName: isDeviceListExpanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Palette.innerWell, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gear-toggle-expand-list")
                    }

                    if pairTopRow {
                        Spacer(minLength: 0)
                    }
                }
            }
            .dashboardColumn(pairTopRow ? .rowTrailing : .trailing)
        }

        if !awards.isEmpty {
            let useWideStrip = ctx.isWideUnfolded && ctx.width >= 740 && !typeSize.isAccessibilitySize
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

                let colCount = typeSize.isAccessibilitySize ? 1 : (useWideStrip ? min(4, max(2, awards.count)) : 2)
                let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: colCount)

                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(awards) { award in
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
            .dashboardColumn(ctx.isWideUnfolded ? .fullWidth : (devices.count > 1 ? .leading : .trailing))
        }
    }

    private func awardCard(_ award: HeadphoneAward) -> some View {
        SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 10, fillsHeight: true) {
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

    private func keynoteHardwareCard(_ item: DeviceListeningTotal, rank: Int) -> some View {
        let share = shareRatio(for: item.seconds)
        let shape = RoundedRectangle(cornerRadius: 30)
        let spanText = item.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) }
        let spotlight = Palette.stageSpotlight(for: item.headphone.visualKind, scheme: scheme)

        return ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight,
                center: UnitPoint(x: 0.5, y: 0.24),
                startRadius: 8,
                endRadius: 210
            )
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(item.headphone.displaySubtitle ?? "#\(rank)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(
                                (scheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.86)),
                                in: Capsule()
                            )
                            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.7))
                            .lineLimit(1)
                        if let spanText {
                            Text(spanText)
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        TactileEngine.shared.shockwavePulse()
                        onInspectDevice(item)
                    } label: {
                        HStack(spacing: 3.5) {
                            Text(L10n.tr("hero.profile_link"))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(segmentColor(rank: rank - 1))
                        .padding(.horizontal, 11).padding(.vertical, 5.5)
                        .background(
                            segmentColor(rank: rank - 1).opacity(scheme == .dark ? 0.18 : 0.11),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                    .accessibilityIdentifier("device-inspect-\(rank - 1)")
                }

                ZStack {
                    let isFocusedCard = (focusedDeviceID ?? devices.first?.id) == item.id
                    AmbientAcousticHalo(hours: item.hours, tint: segmentColor(rank: rank - 1))
                        .frame(width: 212, height: 212)

                    HardwareProductView(
                        kind: item.headphone.visualKind,
                        size: 200,
                        isAnimating: isFocusedCard
                    )

                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(segmentColor(rank: rank - 1))
                                    .frame(width: 6.5, height: 6.5)
                                Text(L10n.fmt("hero.share_fmt", L10n.sharePercent(share)))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, 11).padding(.vertical, 5.5)
                            .background(
                                (scheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.88)),
                                in: Capsule()
                            )
                            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.7))
                            .shadow(color: Color.black.opacity(scheme == .dark ? 0.36 : 0.08), radius: 8, y: 3)
                        }
                    }
                }
                .frame(height: 214)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.headphone.localizedName)
                        .font(.title2.weight(.bold))
                        .tracking(-0.4)
                        .lineLimit(1)
                    Text(duration(item.seconds))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .tracking(-0.6)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                }

                EditorialRule()

                HStack(spacing: 0) {
                    specColumn(L10n.tr("gear.active_days"), value: L10n.days(item.activeDays))
                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 30).padding(.horizontal, 10)
                    specColumn(L10n.tr("bento.daily_avg"), value: duration(item.activeDayAverage))
                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 30).padding(.horizontal, 10)
                    specColumn(L10n.tr("gear.peak_hour"), value: item.peakHour.map { String(format: "%02d:00", $0) } ?? "—")
                }
            }
            .padding(20)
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
                scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.06),
                lineWidth: 0.75
            )
        }
        .contentShape(shape)
        .onTapGesture {
            TactileEngine.shared.shockwavePulse()
            onInspectDevice(item)
        }
    }

    private func compactHardwareRow(_ item: DeviceListeningTotal, rank: Int) -> some View {
        let share = shareRatio(for: item.seconds)
        let isFocused = (focusedDeviceID ?? devices.first?.id) == item.id
        let segColor = segmentColor(rank: rank)

        return HStack(spacing: 11) {
            Button {
                TactileEngine.shared.faderDetent(accent: !isFocused)
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    focusedDeviceID = item.id
                }
            } label: {
                HStack(spacing: 11) {
                    HardwareProductView(kind: item.headphone.visualKind, size: 48)
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle().fill(segColor).frame(width: 7, height: 7)
                            Text(item.headphone.localizedName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text(L10n.sharePercent(share))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(isFocused ? segColor : .primary)
                                .fixedSize()
                        }

                        // Sleek per-device proportional bar right inside the row
                        GeometryReader { geo in
                            let fillW = max(4, geo.size.width * share)
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.innerWell)
                                Capsule()
                                    .fill(segColor.opacity(isFocused ? 0.95 : 0.62))
                                    .frame(width: min(geo.size.width, fillW))
                            }
                        }
                        .frame(height: 4.5)

                        HStack(spacing: 6) {
                            if let sub = item.headphone.displaySubtitle {
                                Text(sub)
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text("\(duration(item.seconds)) · \(L10n.fmt("highlights.daily_avg_fmt", duration(item.activeDayAverage)))")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Palette.subtleInk)
                                .lineLimit(1)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gear-list-row-\(rank)")

            Button {
                TactileEngine.shared.shockwavePulse()
                onInspectDevice(item)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isFocused ? Palette.accent : Palette.subtleInk)
                    .frame(width: 30, height: 30)
                    .background(
                        isFocused ? Palette.accent.opacity(0.12) : Palette.innerWell.opacity(0.7),
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("gear.open_profile"))
            .accessibilityIdentifier("gear-list-detail-\(rank)")
        }
        .padding(.vertical, 11)
        .padding(.horizontal, isFocused ? 6 : 0)
        .background(
            isFocused ? segColor.opacity(scheme == .dark ? 0.12 : 0.06) : Color.clear,
            in: RoundedRectangle(cornerRadius: 16)
        )
    }

    private struct ShareSegment: Identifiable {
        let id: String
        let deviceID: String?
        let share: Double
        let color: Color
    }

    private var proportionSegments: [ShareSegment] {
        let maxDirect = 6
        if devices.count <= maxDirect {
            return devices.enumerated().map { idx, d in
                ShareSegment(
                    id: d.id,
                    deviceID: d.id,
                    share: shareRatio(for: d.seconds),
                    color: segmentColor(rank: idx)
                )
            }
        }
        let head = devices.prefix(maxDirect - 1).enumerated().map { idx, d in
            ShareSegment(
                id: d.id,
                deviceID: d.id,
                share: shareRatio(for: d.seconds),
                color: segmentColor(rank: idx)
            )
        }
        let tail = devices.dropFirst(maxDirect - 1)
        let tailSeconds = tail.reduce(0) { $0 + $1.seconds }
        return head + [
            ShareSegment(
                id: "other-devices",
                deviceID: tail.first?.id,
                share: shareRatio(for: tailSeconds),
                color: Palette.subtleInk.opacity(0.65)
            )
        ]
    }

    private var proportionStrip: some View {
        let segments = proportionSegments
        return GeometryReader { proxy in
            let gap: CGFloat = segments.count > 1 ? 3.5 : 0
            let totalGap = gap * CGFloat(max(0, segments.count - 1))
            let usable = max(0, proxy.size.width - totalGap)
            let minSeg: CGFloat = min(14, usable / CGFloat(max(1, segments.count)))
            let rawWidths = segments.map { max(minSeg, usable * $0.share) }
            let rawSum = max(rawWidths.reduce(0, +), 0.001)
            let scale = usable / rawSum

            HStack(spacing: gap) {
                let activeID = focusedDeviceID ?? devices.first?.id
                ForEach(Array(segments.enumerated()), id: \.element.id) { index, seg in
                    let isSelected = seg.deviceID != nil && activeID == seg.deviceID
                    let w = max(6, rawWidths[index] * scale)
                    Button {
                        guard let target = seg.deviceID else { return }
                        TactileEngine.shared.faderDetent(accent: !isSelected)
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            focusedDeviceID = target
                        }
                    } label: {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(
                                LinearGradient(
                                    colors: [seg.color, seg.color.opacity(0.82)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(Color.white.opacity(isSelected ? 0.65 : 0.16), lineWidth: isSelected ? 1.3 : 0.5)
                            }
                            .opacity(isSelected ? 1.0 : 0.52)
                            .scaleEffect(y: isSelected ? 1.15 : 1.0)
                            .frame(width: w, height: 18)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("share-bar-seg-\(index)")
                }
            }
            .frame(width: proxy.size.width, height: 22, alignment: .leading)
        }
        .frame(height: 22)
    }

    private func specColumn(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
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

    private func segmentColor(rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.amber
        case 2: Palette.teal
        case 3: Palette.accentBright
        case 4: Palette.accentDeep
        default: Palette.subtleInk
        }
    }
}

// MARK: - Dedicated Per-Headphone Full Studio Time Dossier (Native Swipe-Down Dismissible Sheet)

struct HeadphoneDetailOverlay: View {
    let device: DeviceListeningTotal
    let totalAllDevicesSeconds: Double
    let deviceReport: ListeningReport?
    let allDevices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let samples: [ListeningSample]
    let currentRange: ListeningRange
    let customStart: Date
    let customEnd: Date
    let periodLabel: String
    let duration: (Double) -> String
    let onDismiss: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showSharePoster = false

    private var share: Double {
        totalAllDevicesSeconds > 0 ? device.seconds / totalAllDevicesSeconds : 1
    }

    var body: some View {
        NavigationStack {
            ZStack {
                StudioAtmosphereBackdrop(spotlightKind: device.headphone.visualKind)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(spacing: 14) {
                            ZStack {
                                AmbientAcousticHalo(hours: device.hours, tint: Palette.accent)
                                    .frame(width: 224, height: 224)

                                HardwareProductView(
                                    kind: device.headphone.visualKind,
                                    size: 206,
                                    isAnimating: true
                                )
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)

                            VStack(spacing: 4) {
                                Text(device.headphone.localizedName)
                                    .font(.system(size: 30, weight: .bold, design: .rounded))
                                    .tracking(-0.6)
                                    .accessibilityIdentifier("detail-device-name")
                                if let sub = device.headphone.displaySubtitle {
                                    Text(sub)
                                        .font(.subheadline.weight(.medium))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.muted)
                                }
                            }

                            SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 0) {
                                HStack(spacing: 0) {
                                    detailKPI(L10n.tr("gear.detail.total"), value: duration(device.seconds), sub: L10n.fmt("gear.detail.share_all_fmt", L10n.sharePercent(share)))
                                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 42).padding(.horizontal, 10)
                                    detailKPI(L10n.tr("bento.daily_avg"), value: duration(device.activeDayAverage), sub: L10n.fmt("gear.detail.active_fmt", device.activeDays))
                                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 42).padding(.horizontal, 10)
                                    detailKPI(
                                        L10n.tr("gear.peak_hour"),
                                        value: device.peakHour.map { String(format: "%02d:00", $0) } ?? "—",
                                        sub: device.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) } ?? ""
                                    )
                                }
                            }
                        }

                        if let report = deviceReport, report.seconds > 0 {
                            OperableTrendChart(
                                report: report,
                                duration: duration,
                                title: L10n.tr("gear.detail.trend_title"),
                                compact: true,
                                accessibilityPrefix: "detail-trend"
                            )

                            let sig = ListeningSignature(report: report)
                            OperableHourlyChart(
                                hours: sig.hours,
                                duration: duration,
                                title: L10n.tr("gear.detail.hourly_title")
                            )

                            SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14) {
                                Text(L10n.tr("gear.detail.habits"))
                                    .font(.headline.weight(.semibold))
                                    .tracking(-0.2)

                                HStack(spacing: 0) {
                                    detailKPI(L10n.tr("rhythm.total_sessions"), value: L10n.sessions(report.sessions), sub: L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak)))
                                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 38).padding(.horizontal, 10)
                                    detailKPI(L10n.tr("bento.avg_session"), value: duration(report.averageSessionSeconds), sub: L10n.tr("gear.detail.per_wear"))
                                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 38).padding(.horizontal, 10)
                                    detailKPI(L10n.tr("rhythm.longest_session"), value: duration(report.longest), sub: L10n.tr("gear.detail.continuous_record"))
                                }
                            }
                        } else {
                            SculptedBentoCard(padding: 20, cornerRadius: 24) {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text(L10n.tr("gear.detail.loading"))
                                        .font(.subheadline)
                                        .foregroundStyle(Palette.muted)
                                }
                            }
                        }

                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 10) {
                            Text(L10n.tr("gear.meta.title"))
                                .font(.headline.weight(.semibold))
                                .tracking(-0.2)
                            metaRow(L10n.tr("gear.meta.name"), value: device.headphone.localizedName)
                            if let label = device.headphone.localizedModelLabel {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.generation"), value: label)
                            }
                            if let code = device.headphone.modelCode {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.model_code"), value: code)
                            }
                            if let pid = device.headphone.bluetoothPID {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.pid"), value: pid)
                            }
                            if let hw = device.headphone.hardwareVersion {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.hw"), value: hw)
                            }
                            if let maker = device.headphone.manufacturer {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.maker"), value: maker)
                            }
                            if let fw = device.headphone.firmwareVersion {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.fw"), value: fw)
                            }
                            if let first = device.firstDate, let endDay = device.inclusiveEndDate(calendar: calendar) {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.span"), value: L10n.intervalYMAbbrD(first, endDay))
                            }
                            if let db = device.decibels {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.db_ref"), value: "\(db.formatted(.number.precision(.fractionLength(1)))) dB(A)")
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 44)
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                }
                .scrollEdgeEffectStyle(.soft, for: .all)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        TactileEngine.shared.faderDetent()
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel(L10n.tr("common.back"))
                    .accessibilityIdentifier("detail-dismiss-button")
                }

                ToolbarItem(placement: .primaryAction) {
                    if deviceReport != nil {
                        Button {
                            TactileEngine.shared.faderDetent()
                            showSharePoster = true
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityLabel(L10n.tr("menu.poster"))
                        .accessibilityIdentifier("detail-share-button")
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(34)
        .sheet(isPresented: $showSharePoster) {
            if let rep = deviceReport {
                PosterStudioSheet(
                    report: rep,
                    signature: ListeningSignature(report: rep),
                    persona: AcousticPersona(report: rep),
                    topDevice: device,
                    devices: allDevices,
                    allHeadphones: allHeadphones,
                    samples: samples,
                    initialRange: currentRange,
                    initialCustomStart: customStart,
                    initialCustomEnd: customEnd,
                    targetDeviceID: device.id,
                    periodLabel: periodLabel,
                    deviceLabel: device.headphone.disambiguatedName(among: allHeadphones),
                    duration: duration
                )
            }
        }
    }

    private func detailKPI(_ title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
            Text(value)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            if !sub.isEmpty {
                Text(sub).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metaRow(_ key: String, value: String) -> some View {
        HStack {
            Text(key).font(.subheadline).foregroundStyle(Palette.muted)
            Spacer()
            Text(value).font(.subheadline.weight(.medium)).monospacedDigit().multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Face-to-Face Luminous Headphone Time Arena

private struct HeadphoneCompareStudio: View {
    let devices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let duration: (Double) -> String
    @Binding var selectionA: String
    @Binding var selectionB: String

    @Environment(\.calendar) private var calendar

    private var devA: DeviceListeningTotal {
        devices.first { $0.id == selectionA } ?? devices[0]
    }

    private var devB: DeviceListeningTotal {
        devices.first { $0.id == selectionB } ?? devices[min(1, devices.count - 1)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 18) {
                HStack(spacing: 12) {
                    compareHeader(device: devA, tint: Palette.accent, selection: $selectionA)
                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 158)
                    compareHeader(device: devB, tint: Palette.amber, selection: $selectionB)
                }

                EditorialRule()

                VStack(spacing: 15) {
                    compareBarRow(
                        title: L10n.tr("compare.total_time"),
                        valA: devA.seconds, labelA: duration(devA.seconds),
                        valB: devB.seconds, labelB: duration(devB.seconds)
                    )
                    compareBarRow(
                        title: L10n.tr("compare.daily_avg"),
                        valA: devA.activeDayAverage, labelA: duration(devA.activeDayAverage),
                        valB: devB.activeDayAverage, labelB: duration(devB.activeDayAverage)
                    )
                    compareBarRow(
                        title: L10n.tr("gear.active_days"),
                        valA: Double(devA.activeDays), labelA: L10n.days(devA.activeDays),
                        valB: Double(devB.activeDays), labelB: L10n.days(devB.activeDays)
                    )
                    let spanA = Double(devA.companionshipDays(calendar: calendar) ?? 0)
                    let spanB = Double(devB.companionshipDays(calendar: calendar) ?? 0)
                    if spanA > 0 || spanB > 0 {
                        compareBarRow(
                            title: L10n.tr("compare.span"),
                            valA: spanA, labelA: L10n.days(Int(spanA)),
                            valB: spanB, labelB: L10n.days(Int(spanB))
                        )
                    }

                    EditorialRule().padding(.top, 2)

                    HStack {
                        Text(devA.peakHourLabel)
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.accent)
                        Spacer()
                        Text(L10n.tr("compare.peak_window"))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Palette.muted)
                        Spacer()
                        Text(devB.peakHourLabel)
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.amber)
                    }
                }
            }

            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
                Text(L10n.tr("compare.overlay_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)

                let maxVal = max(devA.hours.max() ?? 1, devB.hours.max() ?? 1, 1)
                Chart {
                    ForEach(0..<24, id: \.self) { h in
                        AreaMark(
                            x: .value("H", h),
                            y: .value("A", devA.hours[h] / maxVal),
                            series: .value("Gear", "A"),
                            stacking: .unstacked
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Palette.accent.opacity(0.28), .clear],
                                startPoint: .top, endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("H", h),
                            y: .value("A", devA.hours[h] / maxVal),
                            series: .value("Gear", "A")
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Palette.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                        AreaMark(
                            x: .value("H", h),
                            y: .value("B", devB.hours[h] / maxVal),
                            series: .value("Gear", "B"),
                            stacking: .unstacked
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Palette.amber.opacity(0.26), .clear],
                                startPoint: .top, endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("H", h),
                            y: .value("B", devB.hours[h] / maxVal),
                            series: .value("Gear", "B")
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(Palette.amber)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                }
                .chartXScale(domain: 0...23)
                .chartYScale(domain: 0...1.12)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                        if let h = value.as(Int.self) {
                            AxisValueLabel {
                                Text(L10n.hourAxis(h))
                                    .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
                            }
                        }
                    }
                }
                .frame(height: 162)

                HStack(spacing: 14) {
                    legendDot(Palette.accent, label: devA.headphone.disambiguatedName(among: allHeadphones))
                    legendDot(Palette.amber, label: devB.headphone.disambiguatedName(among: allHeadphones))
                }
            }
        }
    }

    private func compareHeader(device: DeviceListeningTotal, tint: Color, selection: Binding<String>) -> some View {
        VStack(spacing: 10) {
            HardwareProductView(kind: device.headphone.visualKind, size: 112, usesTilt: true)
            Menu {
                ForEach(devices) { candidate in
                    Button {
                        TactileEngine.shared.faderDetent()
                        selection.wrappedValue = candidate.id
                    } label: {
                        if candidate.id == selection.wrappedValue {
                            Label(candidate.headphone.disambiguatedName(among: allHeadphones), systemImage: "checkmark")
                        } else {
                            Text(candidate.headphone.disambiguatedName(among: allHeadphones))
                        }
                    }
                }
            } label: {
                VStack(spacing: 2) {
                    HStack(spacing: 5) {
                        Circle().fill(tint).frame(width: 7, height: 7)
                        Text(device.headphone.localizedName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                            .foregroundStyle(Palette.muted)
                    }
                    if let sub = device.headphone.displaySubtitle {
                        Text(sub)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                    }
                }
            }
            .tint(.primary)
        }
        .frame(maxWidth: .infinity)
    }

    private func compareBarRow(title: String, valA: Double, labelA: String, valB: Double, labelB: String) -> some View {
        let total = valA + valB
        let shareA = total > 0 ? valA / total : 0.5
        let shareB = total > 0 ? valB / total : 0.5
        let pctA = L10n.sharePercent(shareA, maxFractionDigits: 0)
        let pctB = L10n.sharePercent(shareB, maxFractionDigits: 0)

        return VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                HStack(spacing: 4) {
                    Text(labelA)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.accent)
                        .lineLimit(1)
                    Text(pctA)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Text(pctB)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(1)
                    Text(labelB)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.amber)
                        .lineLimit(1)
                }
            }

            // True 100% head-to-head split proportion bar (widthA + gap + widthB == 100%)
            GeometryReader { proxy in
                let hasBoth = valA > 0 && valB > 0
                let gap: CGFloat = hasBoth ? 3 : 0
                let usable = max(0, proxy.size.width - gap)
                let minSeg: CGFloat = hasBoth ? min(8, usable * 0.12) : 0
                let rawA = valA > 0 ? max(minSeg, usable * shareA) : 0
                let rawB = valB > 0 ? max(minSeg, usable * shareB) : 0
                let rawSum = max(rawA + rawB, 0.001)
                let widthA = total > 0 ? usable * (rawA / rawSum) : usable * 0.5
                let widthB = total > 0 ? max(0, usable - widthA) : usable * 0.5

                HStack(spacing: gap) {
                    if widthA > 0 {
                        Rectangle()
                            .fill(Palette.accent.opacity(valA >= valB ? 1.0 : 0.72))
                            .frame(width: widthA)
                    }
                    if widthB > 0 {
                        Rectangle()
                            .fill(Palette.amber.opacity(valB >= valA ? 1.0 : 0.72))
                            .frame(width: widthB)
                    }
                }
                .frame(width: proxy.size.width, height: 8, alignment: .leading)
                .background(Palette.innerWell)
                .clipShape(Capsule())
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
    }

    private func legendDot(_ color: Color, label: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted).lineLimit(1)
        }
    }
}
