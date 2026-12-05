import SwiftUI
import Charts

enum HardwareStageMode: String, CaseIterable, Identifiable {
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
    @Binding var mode: HardwareStageMode
    let devices: [DeviceListeningTotal]
    let awards: [HeadphoneAward]
    let allHeadphones: [Headphones]
    let showsModeInHeader: Bool
    var deviceZoomNamespace: Namespace.ID? = nil
    let duration: (Double) -> String
    let onInspectDevice: (DeviceListeningTotal, DeviceZoomOrigin) -> Void
    let onRefresh: () async -> Void

    @State private var focusedDeviceID: String?
    @State private var isDeviceListExpanded = false
    @State private var compareA: String = ""
    @State private var compareB: String = ""
    @State private var scrubbedSegmentID: ShareSegment.ID?
    @Namespace private var shareRowSelectionNS
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var activeDeviceID: String? {
        focusedDeviceID ?? devices.first?.id
    }
    @Environment(\.appThemeColor) private var themeColor

    private var totalSeconds: Double {
        devices.reduce(0) { $0 + $1.seconds }
    }

    private func shareRatio(for seconds: Double) -> Double {
        totalSeconds > 0 ? seconds / totalSeconds : 0
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 16, leadingWeight: 0.48) { ctx in
                if devices.count >= 2 && !showsModeInHeader {
                    TactileSegmentedBar(
                        title: L10n.tr("tab.headphones"),
                        options: HardwareStageMode.allCases,
                        selection: $mode,
                        usesGlass: false,
                        accessibilityId: "hardware-mode-picker",
                        label: \.localizedTitle,
                        optionId: { "hardware-mode-\($0.rawValue)" }
                    )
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
                        isWide: ctx.isWideUnfolded,
                        duration: duration,
                        selectionA: $compareA,
                        selectionB: $compareB
                    )
                    .transition(.opacity)
                    .dashboardColumn(.fullWidth)
                } else {
                    galleryStage(ctx: ctx)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 34)
        }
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
        // Pair equal-height top row only when the right-hand list has enough devices (4+) to naturally match
        // the left Keynote Spotlight height; for 2–3 devices, stay top-aligned to avoid hollow trailing voids.
        let pairTopRow = ctx.isWideUnfolded && devices.count >= 4
        let shouldReduceMotion = reduceMotion

        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(devices.enumerated()), id: \.element.id) { index, item in
                        keynoteHardwareCard(
                            item,
                            rank: index + 1,
                            fillsHeight: pairTopRow,
                            reserveInlineIndicatorSpace: pairTopRow
                        )
                        .padding(.horizontal, 12)
                        .padding(.bottom, pairTopRow ? 14 : 24)
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity || shouldReduceMotion ? 1.0 : 0.95)
                                .opacity(phase.isIdentity ? 1.0 : 0.72)
                        }
                        .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollClipDisabled()
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $focusedDeviceID)
            .padding(.horizontal, -12)
            .padding(.bottom, pairTopRow ? -14 : -18)
            .overlay(alignment: .bottom) {
                if pairTopRow && devices.count > 1 {
                    AcousticPageIndicator(
                        ids: devices.map(\.id),
                        activeID: focusedDeviceID ?? devices.first?.id ?? "",
                        labelForID: { id in
                            devices.first(where: { $0.id == id })?.headphone.disambiguatedName(among: allHeadphones) ?? L10n.tr("common.headphone")
                        },
                        onSelect: { id in
                            guard focusedDeviceID != id else { return }
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                focusedDeviceID = id
                            }
                        }
                    )
                    .padding(.bottom, 14)
                }
            }

            if !pairTopRow && devices.count > 1 {
                AcousticPageIndicator(
                    ids: devices.map(\.id),
                    activeID: focusedDeviceID ?? devices.first?.id ?? "",
                    labelForID: { id in
                        devices.first(where: { $0.id == id })?.headphone.disambiguatedName(among: allHeadphones) ?? L10n.tr("common.headphone")
                    },
                    onSelect: { id in
                        guard focusedDeviceID != id else { return }
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            focusedDeviceID = id
                        }
                    }
                )
                .frame(maxWidth: .infinity)
            }
        }
        .transition(.opacity)
        .dashboardColumn(pairTopRow ? .rowLeading : .leading)

        if devices.count > 1 {
            let hasManyDevices = devices.count > 5
            let useScrollableRightPane = pairTopRow && hasManyDevices

            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: pairTopRow) {
                Text(L10n.tr("gear.share_title"))
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("gear-share-title")

                proportionStrip

                let activeIdx = devices.firstIndex(where: { $0.id == activeDeviceID }) ?? 0

                if useScrollableRightPane {
                    // Height-matched scrollable master-detail list: keeps left Keynote Card & right Share Card
                    // pixel-aligned even with 14–30+ headphones, auto-following carousel selection!
                    ScrollViewReader { scrollProxy in
                        ScrollView(.vertical, showsIndicators: true) {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(devices.enumerated()), id: \.element.id) { idx, item in
                                    compactHardwareRow(item, rank: idx)
                                        .id(item.id)
                                    if idx + 1 < devices.count {
                                        shareRowDivider(afterIndex: idx, activeIndex: activeIdx)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                            .padding(.trailing, 2)
                            .animation(reduceMotion ? nil : Motion.fluid, value: activeDeviceID)
                        }
                        .padding(.horizontal, -10)
                        .frame(height: 360)
                        .onChange(of: activeDeviceID, initial: true) { oldID, newID in
                            guard let newID else { return }
                            withAnimation(reduceMotion || oldID == newID ? nil : Motion.fluid) {
                                scrollProxy.scrollTo(newID, anchor: .center)
                            }
                        }
                    }
                } else {
                    let compactLimit = 5
                    let canCollapse = !pairTopRow && devices.count > compactLimit + 1
                    let headDevices = canCollapse ? Array(devices.prefix(compactLimit)) : devices
                    let tailDevices = canCollapse ? Array(devices.dropFirst(compactLimit)) : []
                    let disclosureSpring: Animation? = reduceMotion ? nil : .smooth(duration: 0.34, extraBounce: 0.0)

                    VStack(spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(headDevices.enumerated()), id: \.element.id) { idx, item in
                                compactHardwareRow(item, rank: idx)
                                if idx + 1 < headDevices.count {
                                    shareRowDivider(afterIndex: idx, activeIndex: activeIdx)
                                }
                            }
                        }
                        .zIndex(2)

                        VStack(spacing: 0) {
                            if !tailDevices.isEmpty && isDeviceListExpanded {
                                VStack(spacing: 0) {
                                    shareRowDivider(afterIndex: headDevices.count - 1, activeIndex: activeIdx)
                                    ForEach(Array(tailDevices.enumerated()), id: \.element.id) { offset, item in
                                        let rank = headDevices.count + offset
                                        compactHardwareRow(item, rank: rank)
                                        if offset + 1 < tailDevices.count {
                                            shareRowDivider(afterIndex: rank, activeIndex: activeIdx)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .top)
                                .transition(
                                    reduceMotion
                                        ? .identity
                                        : .asymmetric(
                                            insertion: .opacity.animation(.easeOut(duration: 0.22).delay(0.06)),
                                            removal: .opacity.animation(.easeIn(duration: 0.12))
                                        )
                                )
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .top)
                        .clipped()
                        .zIndex(1)
                    }
                    .padding(.horizontal, -10)
                    .padding(.vertical, -2)
                    .animation(reduceMotion ? nil : Motion.fluid, value: activeDeviceID)
                    .animation(disclosureSpring, value: isDeviceListExpanded)

                    if canCollapse {
                        Button {
                            TactileEngine.shared.faderDetent()
                            withAnimation(disclosureSpring) {
                                isDeviceListExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(isDeviceListExpanded
                                     ? L10n.tr("gear.collapse_list")
                                     : L10n.fmt("gear.expand_all_fmt", devices.count))
                                    .font(.caption.weight(.semibold))
                                    .contentTransition(.identity)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                                    .rotationEffect(.degrees(isDeviceListExpanded ? 180 : 0))
                            }
                            .foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Palette.innerWell, in: Capsule())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
                        .zIndex(3)
                        .accessibilityIdentifier("gear-toggle-expand-list")
                    }

                    if pairTopRow {
                        Spacer(minLength: 0)
                    }
                }
            }
            .transition(.opacity)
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
                }
                .padding(.horizontal, 2)

                let colCount = typeSize.isAccessibilitySize ? 1 : (useWideStrip ? min(4, max(2, awards.count)) : 2)
                let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: colCount)

                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(awards) { award in
                        Button {
                            TactileEngine.shared.faderDetent(accent: true)
                            onInspectDevice(award.device, .award(award.id))
                        } label: {
                            awardCard(award)
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                        .matchedDeviceZoomSource(
                            origin: .award(award.id),
                            cornerRadius: 24,
                            namespace: deviceZoomNamespace,
                            surfaceColor: Palette.surface
                        )
                        .accessibilityIdentifier("highlight-award-\(award.id)")
                    }
                }
            }
            .transition(.opacity)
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
                HardwareProductView(kind: award.device.headphone.visualKind, assetName: award.device.headphone.productAssetName, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(award.deviceName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                        .fixedSize(horizontal: false, vertical: true)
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

    private func keynoteHardwareCard(
        _ item: DeviceListeningTotal,
        rank: Int,
        fillsHeight: Bool = false,
        reserveInlineIndicatorSpace: Bool = false
    ) -> some View {
        let share = shareRatio(for: item.seconds)
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spanText = item.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) }
        let spotlight = Palette.stageSpotlight(for: item.headphone.visualKind, scheme: scheme)

        return Button {
            TactileEngine.shared.shockwavePulse()
            onInspectDevice(item, .carousel(item.id))
        } label: {
            ZStack(alignment: .top) {
                RadialGradient(
                    colors: spotlight,
                    center: UnitPoint(x: 0.5, y: 0.24),
                    startRadius: 8,
                    endRadius: 210
                )
                .clipShape(shape)

                VStack(alignment: .leading, spacing: 14) {
                    let identityLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                        : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
                    identityLayout {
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
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .allowsTightening(true)
                            .truncationMode(.tail)

                        if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                        if let spanText {
                            Text(spanText)
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize)
                                .layoutPriority(1)
                        }
                    }

                    ZStack {
                        AmbientAcousticHalo(hours: item.hours, tint: segmentColor(rank: rank - 1))
                            .frame(width: 212, height: 212)

                        HardwareProductView(
                            kind: item.headphone.visualKind,
                            assetName: item.headphone.productAssetName,
                            size: 200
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
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .allowsTightening(true)
                            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.76)
                            .truncationMode(.tail)
                        MetricDurationText(seconds: item.seconds, style: .display)
                    }

                    EditorialRule()

                    let metricsLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        : AnyLayout(HStackLayout(spacing: 0))
                    metricsLayout {
                        specColumn(L10n.tr("gear.active_days"), value: L10n.days(item.activeDays))
                        if typeSize.isAccessibilitySize { EditorialRule() } else { Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 30).padding(.horizontal, 10) }
                        specColumn(L10n.tr("bento.daily_avg"), value: duration(item.activeDayAverage))
                        if typeSize.isAccessibilitySize { EditorialRule() } else { Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 30).padding(.horizontal, 10) }
                        specColumn(L10n.tr("gear.peak_hour"), value: item.peakHour.map { String(format: "%02d:00", $0) } ?? "—")
                    }

                    if fillsHeight {
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, reserveInlineIndicatorSpace ? 62 : 20)
            }
            .frame(maxHeight: fillsHeight ? .infinity : nil, alignment: .top)
            .background {
                shape
                    .fill(Palette.surface)
                    .shadow(
                        color: Color.black.opacity(scheme == .dark ? 0.30 : 0.065),
                        radius: 18,
                        x: 0,
                        y: 7
                    )
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: scheme == .dark
                            ? [Color.white.opacity(0.16), Color.white.opacity(0.04)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.055)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.965))
        .matchedDeviceZoomSource(
            origin: .carousel(item.id),
            cornerRadius: 30,
            namespace: deviceZoomNamespace,
            surfaceColor: Palette.surface
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("device-inspect-\(rank - 1)")
    }

    private func shareRowDivider(afterIndex idx: Int, activeIndex: Int) -> some View {
        let touchesFocused = (idx == activeIndex) || (idx + 1 == activeIndex)
        return EditorialRule()
            .opacity(touchesFocused ? 0 : 1)
            .padding(.horizontal, 10)
    }

    private func compactHardwareRow(_ item: DeviceListeningTotal, rank: Int) -> some View {
        let share = shareRatio(for: item.seconds)
        let isFocused = activeDeviceID == item.id
        let segColor = segmentColor(rank: rank)
        let rowShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let shareText = L10n.sharePercent(share)
        let totalText = duration(item.seconds)
        let avgText = L10n.fmt("highlights.daily_avg_fmt", duration(item.activeDayAverage))

        return HStack(alignment: .center, spacing: 6) {
            Button {
                guard focusedDeviceID != item.id else { return }
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    focusedDeviceID = item.id
                }
            } label: {
                HStack(alignment: .center, spacing: 10) {
                    HardwareProductView(kind: item.headphone.visualKind, assetName: item.headphone.productAssetName, size: 44)
                        .scaleEffect(isFocused ? 1.05 : 1.0)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 6) {
                        // Tier 1: Identity group (name + share %, model subtitle on its own line)
                        VStack(alignment: .leading, spacing: 2) {
                            if typeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(alignment: .center, spacing: 6) {
                                        Circle()
                                            .fill(segColor)
                                            .frame(width: 7, height: 7)
                                            .scaleEffect(isFocused ? 1.15 : 1.0)
                                        Text(item.headphone.localizedName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .allowsTightening(true)
                                            .truncationMode(.tail)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Text(shareText)
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(isFocused ? segColor : Color.primary)
                                }
                            } else {
                                HStack(alignment: .center, spacing: 6) {
                                    Circle()
                                        .fill(segColor)
                                        .frame(width: 7, height: 7)
                                        .scaleEffect(isFocused ? 1.15 : 1.0)
                                    Text(item.headphone.localizedName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                        .allowsTightening(true)
                                        .minimumScaleFactor(0.82)
                                        .truncationMode(.tail)
                                    Spacer(minLength: 8)
                                    Text(shareText)
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(isFocused ? segColor : Color.primary)
                                        .fixedSize()
                                        .layoutPriority(1)
                                }
                            }

                            if let sub = item.headphone.displaySubtitle {
                                Text(sub)
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                                    .allowsTightening(true)
                                    .truncationMode(.tail)
                            }
                        }

                        // Tier 2: Zero-GeometryReader proportional bar for smooth LazyVStack scrolling
                        Canvas { ctx, size in
                            let r = size.height / 2
                            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(Palette.innerWell))
                            let fillW = min(size.width, max(4, size.width * share))
                            if fillW > 0 {
                                ctx.fill(
                                    Path(roundedRect: CGRect(x: 0, y: 0, width: fillW, height: size.height), cornerRadius: r),
                                    with: .color(segColor.opacity(isFocused ? 0.96 : 0.58))
                                )
                            }
                        }
                        .frame(height: 4.5)
                        .accessibilityHidden(true)

                        // Tier 3: Usage telemetry — dedicated full-width line, auto-reflows to 2 lines instead of ellipsizing
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                Text(totalText)
                                    .font(.caption2.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                    .fixedSize(horizontal: true, vertical: false)
                                Spacer(minLength: 6)
                                Text(avgText)
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.subtleInk)
                                    .fixedSize(horizontal: true, vertical: false)
                            }

                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(totalText)
                                    .font(.caption2.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(avgText)
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.subtleInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isFocused ? .isSelected : [])
            .accessibilityIdentifier("gear-list-row-\(rank)")

            Button {
                TactileEngine.shared.shockwavePulse()
                onInspectDevice(item, .shareRow(item.id))
            } label: {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isFocused ? segColor : Palette.subtleInk)
                    .frame(width: 28, height: 28)
                    .background(
                        isFocused
                            ? segColor.opacity(scheme == .dark ? 0.18 : 0.12)
                            : Palette.innerWell.opacity(0.7),
                        in: Circle()
                    )
                    .scaleEffect(isFocused ? 1.04 : 1.0)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.90))
            .padding(.trailing, -3)
            .accessibilityLabel(L10n.tr("gear.open_profile"))
            .accessibilityIdentifier("gear-list-detail-\(rank)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background {
            if isFocused {
                rowShape
                    .fill(segColor.opacity(scheme == .dark ? 0.14 : 0.08))
                    .overlay {
                        rowShape
                            .strokeBorder(
                                segColor.opacity(scheme == .dark ? 0.28 : 0.18),
                                lineWidth: 0.75
                            )
                    }
                    .matchedGeometryEffect(id: "gear-share-row-focus", in: shareRowSelectionNS)
                    .transition(.opacity)
            }
        }
        .matchedDeviceZoomSource(
            origin: .shareRow(item.id),
            cornerRadius: 18,
            namespace: deviceZoomNamespace,
            surfaceColor: Palette.surface
        )
        .padding(.vertical, 4)
    }

    private struct ShareSegment: Identifiable {
        enum ID: Hashable {
            case device(String)
            case other
        }

        let id: ID
        let name: String
        let share: Double
        let color: Color
    }

    private var proportionSegments: [ShareSegment] {
        let maxDirect = 6
        let directCount = devices.count <= maxDirect ? maxDirect : maxDirect - 1
        let head = devices.prefix(directCount).enumerated().map { idx, device in
            ShareSegment(
                id: .device(device.id),
                name: device.headphone.compactToolbarName(among: allHeadphones),
                share: shareRatio(for: device.seconds),
                color: segmentColor(rank: idx)
            )
        }
        let tail = devices.dropFirst(directCount)
        guard !tail.isEmpty else { return head }
        let tailSeconds = tail.reduce(0) { $0 + $1.seconds }
        return head + [
            ShareSegment(
                id: .other,
                name: L10n.fmt("hero.summary.other_devices_fmt", tail.count),
                share: shareRatio(for: tailSeconds),
                color: Palette.subtleInk.opacity(0.65)
            )
        ]
    }

    private var proportionStrip: some View {
        let segments = proportionSegments
        let selectedSegmentID = scrubbedSegmentID ?? activeDeviceID.map(ShareSegment.ID.device)
        return GeometryReader { proxy in
            let gap: CGFloat = segments.count > 1 ? 3.5 : 0
            let totalGap = gap * CGFloat(max(0, segments.count - 1))
            let usable = max(0, proxy.size.width - totalGap)
            let minSeg: CGFloat = min(14, usable / CGFloat(max(1, segments.count)))
            let rawWidths = segments.map { max(minSeg, usable * $0.share) }
            let rawSum = max(rawWidths.reduce(0, +), 0.001)
            let scale = usable / rawSum
            let widths = rawWidths.map { max(6, $0 * scale) }

            let segmentCenters: [(start: CGFloat, end: CGFloat, mid: CGFloat)] = {
                var result: [(CGFloat, CGFloat, CGFloat)] = []
                var cursor: CGFloat = 0
                for (idx, w) in widths.enumerated() {
                    let end = cursor + w
                    result.append((cursor, end, (cursor + end) / 2))
                    cursor = end + (idx + 1 < widths.count ? gap : 0)
                }
                return result
            }()

            ZStack(alignment: .center) {
                HStack(spacing: gap) {
                    ForEach(Array(segments.enumerated()), id: \.element.id) { index, seg in
                        let isSelected = seg.id == selectedSegmentID
                        let w = widths[index]
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [seg.color, seg.color.opacity(0.82)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(isSelected ? 0.68 : 0.16), lineWidth: isSelected ? 1.4 : 0.5)
                            }
                            .opacity(isSelected ? 1.0 : 0.52)
                            .scaleEffect(y: isSelected ? (scrubbedSegmentID != nil ? 1.26 : 1.15) : 1.0)
                            .frame(width: w, height: 18)
                    }
                }
                .animation(reduceMotion ? nil : Motion.snappy, value: selectedSegmentID)
                .frame(width: proxy.size.width, height: 44, alignment: .leading)

                if let scrubbedSegmentID,
                   let activeIdx = segments.firstIndex(where: { $0.id == scrubbedSegmentID }) {
                    let seg = segments[activeIdx]
                    let maxLoupeWidth = min(max(120, proxy.size.width - 12), 220)
                    let halfLoupe = maxLoupeWidth / 2
                    let clampedX = min(max(halfLoupe, segmentCenters[activeIdx].mid), max(halfLoupe, proxy.size.width - halfLoupe))
                    HStack(spacing: 5) {
                        Circle().fill(seg.color).frame(width: 6, height: 6)
                        Text(seg.name)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .allowsTightening(true)
                            .truncationMode(.tail)
                        Text("· \(L10n.sharePercent(seg.share))")
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                            .fixedSize()
                            .layoutPriority(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .frame(maxWidth: maxLoupeWidth)
                    .studioFloatingLoupe()
                    .position(x: clampedX, y: -14)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                }

                // Scrub across the chart. List rows provide direct device selection.
                HorizontalPlotScrubber(
                    allowsTap: false,
                    onChange: { x in
                        var matchedIdx = segmentCenters.count - 1
                        for (idx, bounds) in segmentCenters.enumerated() where x <= bounds.end + gap / 2 {
                            matchedIdx = idx
                            break
                        }
                        guard segments.indices.contains(matchedIdx) else { return }
                        let target = segments[matchedIdx]
                        guard scrubbedSegmentID != target.id else { return }
                        scrubbedSegmentID = target.id
                        let segShare = Float(min(max(target.share, 0.2), 1.0))
                        TactileEngine.shared.dialTick(intensityNormalized: segShare)
                        if case .device(let targetID) = target.id, focusedDeviceID != targetID {
                            withAnimation(reduceMotion ? nil : Motion.snappy) {
                                focusedDeviceID = targetID
                            }
                        }
                    },
                    onEnd: {
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            scrubbedSegmentID = nil
                        }
                    }
                )
            }
        }
        .frame(height: 44)
        .padding(.vertical, -3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("gear.share_title"))
        .accessibilityValue(activeShareDescription)
        .accessibilityAdjustableAction { direction in
            guard let current = devices.firstIndex(where: { $0.id == activeDeviceID }) else { return }
            let target: Int
            switch direction {
            case .increment: target = current + 1
            case .decrement: target = current - 1
            @unknown default: return
            }
            guard devices.indices.contains(target) else { return }
            withAnimation(reduceMotion ? nil : Motion.fluid) {
                focusedDeviceID = devices[target].id
            }
        }
        .accessibilityIdentifier("gear-share-chart")
    }

    private var activeShareDescription: String {
        guard let active = devices.first(where: { $0.id == activeDeviceID }) else { return "" }
        return "\(active.headphone.disambiguatedName(among: allHeadphones)), \(L10n.sharePercent(shareRatio(for: active.seconds)))"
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
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func segmentColor(rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.teal
        case 2: Palette.accentBright
        case 3: Palette.accentDeep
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
    var currentOverride: HeadphoneCatalog.IdentityOverride? = nil
    var onSaveOverride: ((HeadphoneCatalog.IdentityOverride?) -> Void)? = nil
    let onDismiss: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @State private var showSharePoster = false
    @State private var showCalibrationSheet = false
    @State private var scrollState = StudioHeaderScrollState()

    private var share: Double {
        totalAllDevicesSeconds > 0 ? device.seconds / totalAllDevicesSeconds : 1
    }

    var body: some View {
        let _ = themeColor
        let metricsLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 0))
        let hourlyHours = deviceReport.map { ListeningSignature(report: $0).hours } ?? device.hours
        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: device.headphone.visualKind)

            ScrollView(showsIndicators: false) {
                AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.46) { ctx in
                    SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 16, fillsHeight: ctx.isWideUnfolded) {
                        ZStack {
                            AmbientAcousticHalo(hours: device.hours, tint: Palette.accent)
                                .frame(width: 212, height: 212)

                            HardwareProductView(
                                kind: device.headphone.visualKind,
                                assetName: device.headphone.productAssetName,
                                size: 200,
                                synchronous: true
                            )
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 212)

                        VStack(spacing: 4) {
                            Text(device.headphone.localizedName)
                                .font(typeSize.isAccessibilitySize ? .title2.weight(.bold) : .system(size: 26, weight: .bold, design: .rounded))
                                .tracking(-0.5)
                                .multilineTextAlignment(.center)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                                .allowsTightening(true)
                                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.76)
                                .truncationMode(.tail)
                                .accessibilityIdentifier("detail-device-name")
                            if let sub = device.headphone.displaySubtitle {
                                Text(sub)
                                    .font(.subheadline.weight(.medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        EditorialRule()

                        metricsLayout {
                            detailKPIBlock(
                                L10n.tr("gear.detail.total"),
                                sub: L10n.fmt("gear.detail.share_all_fmt", L10n.sharePercent(share))
                            ) {
                                MetricDurationText(seconds: device.seconds, style: .compact)
                            }
                            detailMetricDivider(height: 42)
                            detailKPIBlock(
                                L10n.tr("bento.daily_avg"),
                                sub: L10n.fmt("gear.detail.active_fmt", device.activeDays)
                            ) {
                                MetricDurationText(seconds: device.activeDayAverage, style: .compact)
                            }
                            detailMetricDivider(height: 42)
                            detailKPI(
                                L10n.tr("gear.peak_hour"),
                                value: device.peakHour.map { String(format: "%02d:00", $0) } ?? "—",
                                sub: device.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) } ?? ""
                            )
                        }

                        if ctx.isWideUnfolded {
                            Spacer(minLength: 0)
                        }
                    }
                    .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .fullWidth)

                    OperableHourlyChart(
                        hours: hourlyHours,
                        duration: duration,
                        title: L10n.tr("gear.detail.hourly_title"),
                        fillsHeight: ctx.isWideUnfolded,
                        animateReveal: false
                    )
                    .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .fullWidth)

                    if let report = deviceReport, report.seconds > 0 {
                        OperableTrendChart(
                            report: report,
                            duration: duration,
                            title: L10n.tr("gear.detail.trend_title"),
                            compact: !ctx.isWideUnfolded,
                            accessibilityPrefix: "detail-trend"
                        )
                        .dashboardColumn(.fullWidth)
                        .transition(.opacity)

                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14, fillsHeight: false) {
                            Text(L10n.tr("gear.detail.habits"))
                                .font(.headline.weight(.semibold))
                                .tracking(-0.2)

                            metricsLayout {
                                detailKPI(L10n.tr("rhythm.total_sessions"), value: L10n.sessions(report.sessions), sub: L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak)))
                                detailMetricDivider(height: 38)
                                detailKPIBlock(L10n.tr("bento.avg_session"), sub: L10n.tr("gear.detail.per_wear")) {
                                    MetricDurationText(seconds: report.averageSessionSeconds, style: .compact)
                                }
                                detailMetricDivider(height: 38)
                                detailKPIBlock(L10n.tr("rhythm.longest_session"), sub: L10n.tr("gear.detail.continuous_record")) {
                                    MetricDurationText(seconds: report.longest, style: .compact)
                                }
                            }
                        }
                        .dashboardColumn(ctx.isWideUnfolded ? .leading : .fullWidth)
                        .transition(.opacity)
                    } else {
                        SculptedBentoCard(padding: 20, cornerRadius: 24) {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text(L10n.tr("gear.detail.loading"))
                                    .font(.subheadline)
                                    .foregroundStyle(Palette.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 160)
                        }
                        .dashboardColumn(.fullWidth)
                    }

                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 10, fillsHeight: false) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(L10n.tr("gear.meta.title"))
                                    .font(.headline.weight(.semibold))
                                    .tracking(-0.2)
                                Spacer(minLength: 8)
                                if device.id != "unknown", onSaveOverride != nil {
                                    Button {
                                        TactileEngine.shared.faderDetent()
                                        showCalibrationSheet = true
                                    } label: {
                                        Label(L10n.tr("gear.calibrate.action"), systemImage: "slider.horizontal.3")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Palette.accent)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("detail-calibrate-button")
                                }
                            }
                            metaRow(L10n.tr("gear.meta.name"), value: device.headphone.localizedName, lineLimit: nil)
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
                                let firstDay = calendar.startOfDay(for: first)
                                let spanValue = firstDay >= endDay
                                    ? L10n.dateYMAbbrD(firstDay)
                                    : L10n.intervalYMAbbrD(firstDay, endDay)
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.span"), value: spanValue)
                            }
                            if let db = device.decibels {
                                EditorialRule()
                                metaRow(L10n.tr("gear.meta.db_ref"), value: "\(db.formatted(.number.precision(.fractionLength(1)))) dB(A)")
                            }
                        }
                        .dashboardColumn(ctx.isWideUnfolded && (deviceReport?.seconds ?? 0) > 0 ? .trailing : .fullWidth)
                    }
                .padding(.top, 4)
                .padding(.bottom, 44)
            }
            .environment(\.updateStudioHeaderScroll) { step in
                scrollState.applyQuantizedStep(step)
            }
            .trackStudioScrollHeader()
            .adaptiveTopSafeAreaBar(scrollState: scrollState) {
                ZStack {
                    Text(device.headphone.localizedName)
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .padding(.horizontal, 54)

                    HStack(alignment: .center, spacing: 8) {
                        Button {
                            TactileEngine.shared.faderDetent()
                            dismiss()
                        } label: {
                            Image(systemName: "chevron.backward")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .frame(width: 40, height: 40)
                                .adaptiveGlassSurface(in: .circle, interactive: true)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                        .accessibilityLabel(L10n.tr("common.back"))
                        .accessibilityIdentifier("detail-dismiss-button")

                        Spacer(minLength: 4)

                        if deviceReport != nil {
                            Button {
                                TactileEngine.shared.faderDetent()
                                showSharePoster = true
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 40, height: 40)
                                    .adaptiveGlassSurface(in: .circle, interactive: true)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                            .accessibilityLabel(L10n.tr("menu.poster"))
                            .accessibilityIdentifier("detail-share-button")
                            .transition(.opacity)
                        } else {
                            Color.clear
                                .frame(width: 44, height: 44)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)
            } fallbackFill: {
                DetailScrolledHeaderFill(state: scrollState)
            }
        }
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
        .sheet(isPresented: $showCalibrationSheet) {
            HeadphoneCalibrationSheet(
                headphone: device.headphone,
                currentOverride: currentOverride,
                onSave: { override in
                    showCalibrationSheet = false
                    onSaveOverride?(override)
                }
            )
        }
    }

    @ViewBuilder
    private func detailMetricDivider(height: CGFloat) -> some View {
        if typeSize.isAccessibilitySize {
            EditorialRule()
        } else {
            Rectangle().fill(Palette.hairline).frame(width: 0.5, height: height).padding(.horizontal, 10)
        }
    }

    private func detailKPIBlock<ValueView: View>(
        _ title: String,
        sub: String,
        @ViewBuilder valueView: () -> ValueView
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
            valueView()
            if !sub.isEmpty {
                Text(sub).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailKPI(_ title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
            Text(value)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
            if !sub.isEmpty {
                Text(sub).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metaRow(_ key: String, value: String, lineLimit: Int? = 2) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(key)
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .lineLimit(lineLimit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

private struct DetailScrolledHeaderFill: View {
    let state: StudioHeaderScrollState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(Palette.canvas.opacity(scheme == .dark ? 0.56 : 0.72))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.hairline).frame(height: 0.5)
            }
            .ignoresSafeArea(edges: .top)
            .opacity(state.fillProgress)
    }
}

private struct HeadphoneCalibrationSheet: View {
    let headphone: Headphones
    let currentOverride: HeadphoneCatalog.IdentityOverride?
    let onSave: (HeadphoneCatalog.IdentityOverride?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var customName: String
    @State private var customMaker: String
    @State private var customForm: HeadphoneVisualKind

    init(
        headphone: Headphones,
        currentOverride: HeadphoneCatalog.IdentityOverride?,
        onSave: @escaping (HeadphoneCatalog.IdentityOverride?) -> Void
    ) {
        self.headphone = headphone
        self.currentOverride = currentOverride
        self.onSave = onSave
        _customName = State(initialValue: currentOverride?.customName ?? headphone.name)
        _customMaker = State(initialValue: currentOverride?.customManufacturer ?? headphone.manufacturer ?? "")
        let initialForm: HeadphoneVisualKind = {
            if let k = currentOverride?.customVisualKind { return k }
            switch headphone.visualKind {
            case .genericEarClip: return .genericEarClip
            case .genericOpenEar, .airPodsOpen: return .genericOpenEar
            case .genericInEar, .airPodsPro, .airPodsProCase, .airPodsClassic: return .genericInEar
            default: return .studioOverEar
            }
        }()
        _customForm = State(initialValue: initialForm)
    }

    private var filteredSpecs: [HeadphoneCatalog.Spec] {
        HeadphoneCatalog.searchSpecs(matching: query)
    }

    private var showsCustomAppearance: Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func previewAsset(for spec: HeadphoneCatalog.Spec) -> String {
        HeadphoneCatalog.assetName(forCanonicalKey: spec.canonicalKey)
            ?? HeadphoneCatalog.appleCanonicalAssetName(for: spec.canonicalKey)
            ?? spec.visualKind.assetName
    }

    var body: some View {
        NavigationStack {
            List {
                if currentOverride != nil {
                    Section {
                        Button(role: .destructive) {
                            TactileEngine.shared.faderDetent()
                            onSave(nil)
                        } label: {
                            Label(L10n.tr("gear.calibrate.reset"), systemImage: "arrow.counterclockwise")
                        }
                    }
                }

                if showsCustomAppearance {
                    Section {
                        HStack(spacing: 12) {
                            HardwareProductView(kind: customForm, assetName: customForm.assetName, size: 42)
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 6) {
                                TextField(L10n.tr("gear.calibrate.custom_name"), text: $customName)
                                    .font(.subheadline.weight(.medium))
                                Divider()
                                TextField(L10n.tr("gear.calibrate.custom_maker"), text: $customMaker)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)

                        Picker(L10n.tr("gear.calibrate.form_factor"), selection: $customForm) {
                            Text(L10n.tr("gear.calibrate.form_over_ear")).tag(HeadphoneVisualKind.studioOverEar)
                            Text(L10n.tr("gear.calibrate.form_in_ear")).tag(HeadphoneVisualKind.genericInEar)
                            Text(L10n.tr("gear.calibrate.form_open_ear")).tag(HeadphoneVisualKind.genericOpenEar)
                            Text(L10n.tr("gear.calibrate.form_ear_clip")).tag(HeadphoneVisualKind.genericEarClip)
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("headphone-calibration-form-picker")
                    } header: {
                        Text(L10n.tr("gear.calibrate.custom_section"))
                    } footer: {
                        Text(L10n.tr("gear.calibrate.hint"))
                    }
                }

                Section {
                    ForEach(filteredSpecs) { spec in
                        let isSelected = currentOverride?.canonicalSpecKey == spec.canonicalKey
                        Button {
                            TactileEngine.shared.faderDetent()
                            onSave(HeadphoneCatalog.IdentityOverride(canonicalSpecKey: spec.canonicalKey))
                        } label: {
                            HStack(spacing: 12) {
                                HardwareProductView(kind: spec.visualKind, assetName: previewAsset(for: spec), size: 36)
                                    .frame(width: 38, height: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(spec.productName)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    let sub = [
                                        HeadphoneCatalog.canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue,
                                        spec.generationKey != nil ? spec.generationLabel : nil,
                                        spec.canonicalCode
                                    ].compactMap { $0 }.joined(separator: " · ")
                                    Text(sub)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(Palette.accent)
                                }
                            }
                        }
                        .tint(.primary)
                    }
                } header: {
                    Text(L10n.tr("gear.calibrate.catalog_section"))
                }
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: L10n.tr("gear.calibrate.search_prompt"))
            .navigationTitle(L10n.tr("gear.calibrate.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) {
                        dismiss()
                    }
                }
                if showsCustomAppearance {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(action: applyCustomAppearance) {
                            Label(L10n.tr("gear.calibrate.apply_custom"), systemImage: "checkmark")
                                .labelStyle(.iconOnly)
                        }
                        .accessibilityIdentifier("headphone-calibration-apply-custom")
                    }
                }
            }
        }
    }

    private func applyCustomAppearance() {
        TactileEngine.shared.faderDetent()
        onSave(
            HeadphoneCatalog.IdentityOverride(
                canonicalSpecKey: nil,
                customName: customName.trimmingCharacters(in: .whitespacesAndNewlines),
                customManufacturer: customMaker.trimmingCharacters(in: .whitespacesAndNewlines),
                customVisualKind: customForm,
                customAssetName: customForm.assetName
            )
        )
    }
}

// MARK: - Face-to-Face Luminous Headphone Time Arena

private struct HeadphoneCompareStudio: View {
    let devices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let isWide: Bool
    let duration: (Double) -> String
    @Binding var selectionA: String
    @Binding var selectionB: String

    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @State private var swapTrigger = 0

    private var devA: DeviceListeningTotal {
        devices.first { $0.id == selectionA } ?? devices[0]
    }

    private var devB: DeviceListeningTotal {
        devices.first { $0.id == selectionB } ?? devices[min(1, devices.count - 1)]
    }

    var body: some View {
        let _ = themeColor
        let useSideBySide = isWide && !typeSize.isAccessibilitySize
        let layout: AnyLayout = useSideBySide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: 18))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 16))

        layout {
            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 18, fillsHeight: useSideBySide) {
                headphonePickers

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

                    if devA.decibels != nil || devB.decibels != nil {
                        let dbA = devA.decibels
                        let dbB = devB.decibels
                        compareScaleBarRow(
                            title: L10n.tr("hero.avg_volume"),
                            normA: dbA.map { min(max(($0 - 45.0) / 50.0, 0.08), 1.0) } ?? 0,
                            labelA: dbA.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB" } ?? "—",
                            colorA: (dbA ?? 0) >= 80 ? Palette.volume : Palette.accent,
                            normB: dbB.map { min(max(($0 - 45.0) / 50.0, 0.08), 1.0) } ?? 0,
                            labelB: dbB.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB" } ?? "—",
                            colorB: (dbB ?? 0) >= 80 ? Palette.volume : Palette.teal
                        )
                    }

                    EditorialRule().padding(.top, 2)

                    CompareMetricValues(
                        title: L10n.tr("compare.peak_window"),
                        labelA: devA.peakHourLabel,
                        labelB: devB.peakHourLabel
                    )
                }

                if useSideBySide {
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity)

            CompareHourlyOverlayCard(
                devA: devA,
                devB: devB,
                allHeadphones: allHeadphones,
                useSideBySide: useSideBySide
            )
            .frame(maxWidth: .infinity)
        }
        .fixedSize(horizontal: false, vertical: useSideBySide)
    }

    @ViewBuilder
    private var headphonePickers: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                compareHeader(device: devA, tint: Palette.accent, selection: $selectionA, otherSelection: $selectionB)
                swapButton.frame(maxWidth: .infinity, alignment: .trailing)
                compareHeader(device: devB, tint: Palette.teal, selection: $selectionB, otherSelection: $selectionA)
            }
        } else {
            ZStack {
                HStack(alignment: .top, spacing: 12) {
                    compareHeader(device: devA, tint: Palette.accent, selection: $selectionA, otherSelection: $selectionB)
                    Rectangle().fill(Palette.hairline).frame(width: 0.5, height: 158)
                    compareHeader(device: devB, tint: Palette.teal, selection: $selectionB, otherSelection: $selectionA)
                }
                swapButton.offset(y: -14)
            }
        }
    }

    private var swapButton: some View {
        Button {
            TactileEngine.shared.faderDetent(accent: true)
            swapTrigger += 1
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0)) {
                let oldA = selectionA
                selectionA = selectionB
                selectionB = oldA
            }
        } label: {
            Image(systemName: typeSize.isAccessibilitySize ? "arrow.up.arrow.down" : "arrow.left.arrow.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.primary)
                .symbolEffect(.bounce.byLayer, value: swapTrigger)
                .symbolEffectsRemoved(reduceMotion)
                .frame(width: 32, height: 32)
                .background(Palette.surfaceElevated, in: Circle())
                .overlay(Circle().strokeBorder(Palette.hairline, lineWidth: 0.75))
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.34 : 0.08), radius: 5, y: 2)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.90))
        .accessibilityLabel(L10n.tr("compare.swap_headphones"))
        .accessibilityIdentifier("compare-swap-button")
    }

    private func compareScaleBarRow(
        title: String,
        normA: Double,
        labelA: String,
        colorA: Color,
        normB: Double,
        labelB: String,
        colorB: Color
    ) -> some View {
        let clampedA = min(max(normA, 0), 1)
        let clampedB = min(max(normB, 0), 1)
        return VStack(spacing: 6) {
            CompareMetricValues(title: title, labelA: labelA, labelB: labelB, colorA: colorA, colorB: colorB)

            MirroredScaleBarCanvas(
                normA: clampedA,
                normB: clampedB,
                colorA: colorA,
                colorB: colorB,
                trackColor: Palette.innerWell
            )
            .frame(height: 8)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: clampedA)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: clampedB)
            .accessibilityHidden(true)
        }
    }

    private func compareHeader(device: DeviceListeningTotal, tint: Color, selection: Binding<String>, otherSelection: Binding<String>) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let name = stacked
            ? device.headphone.disambiguatedName(among: allHeadphones)
            : device.headphone.compactToolbarName(among: allHeadphones)
        let layout = stacked
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 10))
            : AnyLayout(VStackLayout(spacing: 10))
        return layout {
            HardwareProductView(kind: device.headphone.visualKind, assetName: device.headphone.productAssetName, size: stacked ? 60 : 112)
                .id(device.id)
                .transition(
                    reduceMotion
                        ? .identity
                        : .opacity.combined(with: .scale(scale: 0.96))
                )
            Menu {
                ForEach(devices) { candidate in
                    Button {
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.34, extraBounce: 0.0)) {
                            if candidate.id == otherSelection.wrappedValue {
                                otherSelection.wrappedValue = selection.wrappedValue
                            }
                            selection.wrappedValue = candidate.id
                        }
                    } label: {
                        if candidate.id == selection.wrappedValue {
                            Label(candidate.headphone.disambiguatedName(among: allHeadphones), systemImage: "checkmark")
                        } else {
                            Text(candidate.headphone.disambiguatedName(among: allHeadphones))
                        }
                    }
                }
            } label: {
                VStack(alignment: stacked ? .leading : .center, spacing: 2) {
                    HStack(spacing: 4) {
                        Circle().fill(tint).frame(width: 7, height: 7)
                        Text(name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(stacked ? nil : 1)
                            .allowsTightening(!stacked)
                            .minimumScaleFactor(stacked ? 1 : 0.76)
                            .truncationMode(.tail)
                            .fixedSize(horizontal: false, vertical: stacked)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11))
                            .foregroundStyle(Palette.muted)
                            .fixedSize()
                    }
                    let subtitle = device.headphone.displaySubtitle
                    Text(subtitle ?? " ")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .lineLimit(stacked ? nil : 1)
                        .fixedSize(horizontal: false, vertical: stacked)
                        .opacity(subtitle != nil ? 1 : 0)
                        .accessibilityHidden(subtitle == nil)
                }
            }
            .tint(.primary)
        }
        .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
    }

    private func compareBarRow(title: String, valA: Double, labelA: String, valB: Double, labelB: String) -> some View {
        let total = valA + valB
        let shareA = total > 0 ? valA / total : 0.5
        let shareB = total > 0 ? valB / total : 0.5
        let pctA = L10n.sharePercent(shareA, maxFractionDigits: 0)
        let pctB = L10n.sharePercent(shareB, maxFractionDigits: 0)

        let hasBoth = valA > 0 && valB > 0
        let rawA = valA > 0 ? max(hasBoth ? 0.08 : 0.0, shareA) : 0.0
        let rawB = valB > 0 ? max(hasBoth ? 0.08 : 0.0, shareB) : 0.0
        let rawSum = max(rawA + rawB, 0.001)
        let targetFracA = total > 0 ? (rawA / rawSum) : 0.5
        let targetFracB = total > 0 ? max(0.0, 1.0 - targetFracA) : 0.5

        return VStack(spacing: 6) {
            CompareMetricValues(title: title, labelA: labelA, labelB: labelB, shareA: pctA, shareB: pctB)

            // Animatable 120Hz 100% head-to-head split proportion bar
            SplitCompareBarCanvas(
                fracA: targetFracA,
                fracB: targetFracB,
                colorA: Palette.accent.opacity(valA >= valB ? 1.0 : 0.72),
                colorB: Palette.teal.opacity(valB >= valA ? 1.0 : 0.72),
                trackColor: Palette.innerWell
            )
            .frame(height: 8)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: targetFracA)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: targetFracB)
            .accessibilityHidden(true)
        }
    }
}

private struct CompareMetricValues: View {
    let title: String
    let labelA: String
    let labelB: String
    var colorA: Color = Palette.accent
    var colorB: Color = Palette.teal
    var shareA: String? = nil
    var shareB: String? = nil

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            stackedValues
        } else {
            ViewThatFits(in: .horizontal) {
                inlineValues
                stackedValues
            }
        }
    }

    private var inlineValues: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            value(labelA, color: colorA)
            if let shareA { percentage(shareA) }
            Spacer(minLength: 4)
            metricTitle
            Spacer(minLength: 4)
            if let shareB { percentage(shareB) }
            value(labelB, color: colorB)
        }
        .lineLimit(1)
    }

    private var stackedValues: some View {
        VStack(alignment: .leading, spacing: 6) {
            metricTitle
                .accessibilityAddTraits(.isHeader)
            value(shareA.map { "\(labelA) · \($0)" } ?? labelA, color: colorA)
            value(shareB.map { "\(labelB) · \($0)" } ?? labelB, color: colorB)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metricTitle: some View {
        Text(title)
            .font(.caption2.weight(.medium))
            .foregroundStyle(Palette.muted)
    }

    private func value(_ label: String, color: Color) -> some View {
        Text(label)
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(color)
    }

    private func percentage(_ label: String) -> some View {
        Text(label)
            .font(.caption2.weight(.semibold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(Palette.muted)
    }
}

private struct SplitCompareBarCanvas: View, Animatable {
    var fracA: Double
    var fracB: Double
    let colorA: Color
    let colorB: Color
    let trackColor: Color

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(fracA, fracB) }
        set {
            fracA = newValue.first
            fracB = newValue.second
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let r = size.height / 2
            let clipPath = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r)
            ctx.fill(clipPath, with: .color(trackColor))
            ctx.clip(to: clipPath)

            let a = max(0, fracA)
            let b = max(0, fracB)
            let sum = max(a + b, 0.0001)
            let hasBoth = a > 0.002 && b > 0.002
            let gap: CGFloat = hasBoth ? 3 : 0
            let usable = max(0, size.width - gap)
            let widthA = usable * CGFloat(a / sum)
            let widthB = max(0, usable - widthA)

            if widthA > 0.25 {
                ctx.fill(
                    Path(CGRect(x: 0, y: 0, width: widthA, height: size.height)),
                    with: .color(colorA)
                )
            }
            if widthB > 0.25 {
                ctx.fill(
                    Path(CGRect(x: widthA + gap, y: 0, width: widthB, height: size.height)),
                    with: .color(colorB)
                )
            }
        }
    }
}

private struct MirroredScaleBarCanvas: View, Animatable {
    var normA: Double
    var normB: Double
    let colorA: Color
    let colorB: Color
    let trackColor: Color

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(normA, normB) }
        set {
            normA = newValue.first
            normB = newValue.second
        }
    }

    var body: some View {
        Canvas { ctx, size in
            let gutter: CGFloat = 4
            let halfW = max(0, (size.width - gutter) * 0.5)
            let r = size.height / 2

            // Left half (grows right-to-left from center gutter)
            let leftRect = CGRect(x: 0, y: 0, width: halfW, height: size.height)
            ctx.fill(Path(roundedRect: leftRect, cornerRadius: r), with: .color(trackColor))
            let wA = halfW * CGFloat(min(max(normA, 0), 1))
            if wA > 0.25 {
                ctx.fill(
                    Path(roundedRect: CGRect(x: halfW - wA, y: 0, width: wA, height: size.height), cornerRadius: r),
                    with: .color(colorA)
                )
            }

            // Right half (grows left-to-right from center gutter)
            let rightX = halfW + gutter
            let rightRect = CGRect(x: rightX, y: 0, width: halfW, height: size.height)
            ctx.fill(Path(roundedRect: rightRect, cornerRadius: r), with: .color(trackColor))
            let wB = halfW * CGFloat(min(max(normB, 0), 1))
            if wB > 0.25 {
                ctx.fill(
                    Path(roundedRect: CGRect(x: rightX, y: 0, width: wB, height: size.height), cornerRadius: r),
                    with: .color(colorB)
                )
            }
        }
    }
}

// MARK: - Scrubbable 24-Hour Dual-Headphone Comparison Overlay Card

@Observable
private final class CompareHourlyScrubState {
    var hour: Int?
    var isDragging = false
}

private struct CompareHourlyOverlayCard: View {
    let devA: DeviceListeningTotal
    let devB: DeviceListeningTotal
    let allHeadphones: [Headphones]
    let useSideBySide: Bool

    @State private var scrubState = CompareHourlyScrubState()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.dynamicTypeSize) private var typeSize

    private var nameA: String { devA.headphone.compactToolbarName(among: allHeadphones) }
    private var nameB: String { devB.headphone.compactToolbarName(among: allHeadphones) }

    private var audioGraphDescriptor: StudioAudioGraphDescriptor {
        let slots = (0..<24).map { String(format: "%02d:00–%02d:00", $0, $0 + 1) }
        return .duration(
            StudioDurationSeriesAudioGraph(
                title: L10n.tr("compare.overlay_title"),
                summary: "\(nameA) / \(nameB)",
                xAxisTitle: L10n.tr("dial.title"),
                seriesName: nameA,
                points: (0..<24).map { h in
                    StudioAudioGraphPoint(label: slots[h], value: (devA.hours.indices.contains(h) ? devA.hours[h] : 0) / 60.0)
                },
                secondarySeriesName: nameB,
                secondaryPoints: (0..<24).map { h in
                    StudioAudioGraphPoint(label: slots[h], value: (devB.hours.indices.contains(h) ? devB.hours[h] : 0) / 60.0)
                },
                isContinuous: true
            )
        )
    }

    var body: some View {
        let _ = themeColor
        let maxVal = max(devA.hours.max() ?? 1, devB.hours.max() ?? 1, 1)

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: useSideBySide) {
            CompareOverlayHeader(scrubState: scrubState)

            Chart {
                ForEach(0..<24, id: \.self) { h in
                    AreaMark(
                        x: .value("Hour", h),
                        y: .value("Primary", (devA.hours.indices.contains(h) ? devA.hours[h] : 0) / maxVal),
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
                        x: .value("Hour", h),
                        y: .value("Primary", (devA.hours.indices.contains(h) ? devA.hours[h] : 0) / maxVal),
                        series: .value("Gear", "A")
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Palette.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                    AreaMark(
                        x: .value("Hour", h),
                        y: .value("Secondary", (devB.hours.indices.contains(h) ? devB.hours[h] : 0) / maxVal),
                        series: .value("Gear", "B"),
                        stacking: .unstacked
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Palette.teal.opacity(0.26), .clear],
                            startPoint: .top, endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Hour", h),
                        y: .value("Secondary", (devB.hours.indices.contains(h) ? devB.hours[h] : 0) / maxVal),
                        series: .value("Gear", "B")
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Palette.teal)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
            .chartXScale(domain: 0...23)
            .chartYScale(domain: 0...1.12)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: typeSize.isAccessibilitySize ? [0, 12, 23] : [0, 6, 12, 18, 23]) { value in
                    if let h = value.as(Int.self) {
                        AxisValueLabel {
                            Text(L10n.hourAxis(h))
                                .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                CompareHourlyScrubOverlay(
                    proxy: proxy,
                    devA: devA,
                    devB: devB,
                    maxVal: maxVal,
                    scrubState: scrubState,
                    reduceMotion: reduceMotion
                )
            }
            .frame(minHeight: useSideBySide ? 240 : 162, maxHeight: useSideBySide ? .infinity : 162)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.tr("compare.overlay_title"))
            .studioAudioGraph(audioGraphDescriptor)

            CompareOverlayLegend(
                nameA: typeSize.isAccessibilitySize ? devA.headphone.disambiguatedName(among: allHeadphones) : nameA,
                nameB: typeSize.isAccessibilitySize ? devB.headphone.disambiguatedName(among: allHeadphones) : nameB,
                devA: devA,
                devB: devB,
                scrubState: scrubState
            )
        }
    }
}

private struct CompareOverlayHeader: View {
    let scrubState: CompareHourlyScrubState

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            Text(L10n.tr("compare.overlay_title"))
                .font(.headline.weight(.semibold))
                .tracking(-0.2)
            if !stacked { Spacer(minLength: 4) }
            if let h = scrubState.hour {
                Text(String(format: "%02d:00–%02d:00", h, h + 1))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.accent)
            }
        }
    }
}

private struct CompareOverlayLegend: View {
    let nameA: String
    let nameB: String
    let devA: DeviceListeningTotal
    let devB: DeviceListeningTotal
    let scrubState: CompareHourlyScrubState

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 14))
        layout {
            legendItem(
                Palette.accent,
                label: nameA,
                hourSec: scrubState.hour.flatMap { devA.hours.indices.contains($0) ? devA.hours[$0] : nil }
            )
            legendItem(
                Palette.teal,
                label: nameB,
                hourSec: scrubState.hour.flatMap { devB.hours.indices.contains($0) ? devB.hours[$0] : nil }
            )
        }
    }

    private func legendItem(_ color: Color, label: String, hourSec: Double?) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 5))
        return HStack(alignment: .firstTextBaseline, spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            layout {
                Text(label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(stacked ? nil : 1)
                    .fixedSize(horizontal: false, vertical: stacked)
                if let hourSec {
                    Text(L10n.compactLoupeDuration(hourSec))
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(color)
                        .fixedSize(horizontal: !stacked, vertical: true)
                }
            }
        }
    }
}

private struct CompareHourlyScrubOverlay: View {
    let proxy: ChartProxy
    let devA: DeviceListeningTotal
    let devB: DeviceListeningTotal
    let maxVal: Double
    let scrubState: CompareHourlyScrubState
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { geo in
            if let anchor = proxy.plotFrame {
                let plot = geo[anchor]
                ZStack(alignment: .topLeading) {
                    if let h = scrubState.hour {
                        let valA = (devA.hours.indices.contains(h) ? devA.hours[h] : 0) / maxVal
                        let valB = (devB.hours.indices.contains(h) ? devB.hours[h] : 0) / maxVal
                        if let px = proxy.position(forX: h) {
                            Path { p in
                                p.move(to: CGPoint(x: plot.minX + px, y: plot.minY + 6))
                                p.addLine(to: CGPoint(x: plot.minX + px, y: plot.maxY))
                            }
                            .stroke(Color.primary.opacity(0.32), style: StrokeStyle(lineWidth: 1.1, dash: [3, 3]))
                            .allowsHitTesting(false)

                            if let pyA = proxy.position(forY: valA) {
                                Circle()
                                    .fill(Palette.accent)
                                    .frame(width: 9, height: 9)
                                    .overlay(Circle().strokeBorder(Palette.surfaceElevated, lineWidth: 1.5))
                                    .position(x: plot.minX + px, y: plot.minY + pyA)
                                    .allowsHitTesting(false)
                            }
                            if let pyB = proxy.position(forY: valB) {
                                Circle()
                                    .fill(Palette.teal)
                                    .frame(width: 9, height: 9)
                                    .overlay(Circle().strokeBorder(Palette.surfaceElevated, lineWidth: 1.5))
                                    .position(x: plot.minX + px, y: plot.minY + pyB)
                                    .allowsHitTesting(false)
                            }
                        }

                        if scrubState.isDragging {
                            let frac = CGFloat(h) / 23.0
                            let clampedX = min(max(plot.minX + 76, plot.minX + plot.width * frac), plot.maxX - 76)
                            let secA = devA.hours.indices.contains(h) ? devA.hours[h] : 0
                            let secB = devB.hours.indices.contains(h) ? devB.hours[h] : 0
                            HStack(spacing: 6) {
                                Text(String(format: "%02d:00", h))
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                Text(L10n.compactLoupeDuration(secA))
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.accent)
                                Text("·")
                                    .font(.caption2)
                                    .foregroundStyle(Palette.subtleInk)
                                Text(L10n.compactLoupeDuration(secB))
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.teal)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .studioFloatingLoupe()
                            .position(x: clampedX, y: max(14, plot.minY + 12))
                            .allowsHitTesting(false)
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                        }
                    }

                    HorizontalPlotScrubber(
                        onChange: { x in
                            guard plot.width > 0 else { return }
                            let h = max(0, min(Int(round(x / plot.width * 23.0)), 23))
                            if scrubState.hour != h || !scrubState.isDragging {
                                if scrubState.hour != h {
                                    let combined = max(devA.hours[h], devB.hours[h])
                                    let norm = Float(min(max(combined / maxVal, 0.2), 1.0))
                                    TactileEngine.shared.dialTick(intensityNormalized: norm)
                                }
                                if !scrubState.isDragging {
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        scrubState.isDragging = true
                                    }
                                }
                                scrubState.hour = h
                            }
                        },
                        onEnd: {
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                scrubState.isDragging = false
                                scrubState.hour = nil
                            }
                        }
                    )
                    .frame(width: plot.width, height: plot.height)
                    .position(x: plot.midX, y: plot.midY)
                }
            }
        }
    }
}

// MARK: - Synchronized Height + Opacity Collapsible Reveal (Zero Lag, Zero Overflow)

struct CollapsibleRevealModifier: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let clamped = max(0, min(1, progress))
        CollapsibleRevealLayout(progress: clamped) {
            content
                .opacity(Double(clamped))
        }
        .clipped()
        .allowsHitTesting(clamped > 0.5)
        .accessibilityHidden(clamped < 0.5)
    }
}

private struct CollapsibleRevealLayout: Layout {
    var progress: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let full = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: full.width, height: full.height * progress)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let full = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: full.height)
        )
    }
}
