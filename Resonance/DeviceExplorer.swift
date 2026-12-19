import SwiftUI

private struct AdaptiveMetricDivider: View {
    let height: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            EditorialRule()
        } else {
            Rectangle().fill(Palette.hairline).frame(width: 0.5, height: height).padding(.horizontal, 10)
        }
    }
}

// MARK: - SPACE 3: Hardware Gallery

struct HeadphonesStudioStage: View {
    let devices: [DeviceListeningTotal]
    let awards: [HeadphoneAward]
    let allHeadphones: [Headphones]
    var deviceZoomNamespace: Namespace.ID? = nil
    let duration: (Double) -> String
    let onInspectDevice: (DeviceListeningTotal, DeviceZoomOrigin) -> Void
    let onRefresh: () async -> Void

    @State private var focusedDeviceID: String?
    @State private var isDeviceListExpanded = false
    @State private var scrubbedSegmentID: ShareSegment.ID?
    @Namespace private var shareRowSelectionNS
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var activeDeviceID: String? { focusedDeviceID ?? devices.first?.id }
    private var totalSeconds: Double { devices.reduce(0) { $0 + $1.seconds } }
    private func shareRatio(for seconds: Double) -> Double { totalSeconds > 0 ? seconds / totalSeconds : 0 }

    var body: some View {
        let _ = locale
        let _ = themeColor
        ScrollView(showsIndicators: false) {
            AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 16, leadingWeight: 0.48) { ctx in
                if devices.isEmpty {
                    SculptedBentoCard(padding: 24, cornerRadius: 28) {
                        ContentUnavailableView {
                            Label(L10n.tr("gear.empty_title"), systemImage: "headphones")
                        } description: {
                            Text(L10n.tr("gear.empty_desc"))
                        }
                    }
                    .dashboardColumn(.fullWidth)
                } else {
                    galleryStage(ctx: ctx)
                }
            }
            .padding(.top, 2).padding(.bottom, 34)
        }
        .trackStudioScrollHeader()
        .refreshable { await onRefresh() }
        .onAppear { syncFocusedDevice() }
        .onChange(of: devices.map(\.id)) { _, _ in syncFocusedDevice() }
        .onChange(of: focusedDeviceID) { oldVal, newVal in
            if oldVal != nil, newVal != oldVal { TactileEngine.shared.faderDetent() }
        }
    }

    private func syncFocusedDevice() {
        if focusedDeviceID == nil || !devices.contains(where: { $0.id == focusedDeviceID }) { focusedDeviceID = devices.first?.id }
    }

    // MARK: - Keynote Hardware Spotlight Carousel + Model Directory

    private var pageIndicator: some View {
        AcousticPageIndicator(
            ids: devices.map(\.id),
            activeID: focusedDeviceID ?? devices.first?.id ?? "",
            labelForID: { id in
                devices.first(where: { $0.id == id })?.headphone.disambiguatedName(among: allHeadphones) ?? L10n.tr("common.headphone")
            },
            onSelect: { id in
                guard focusedDeviceID != id else { return }
                withAnimation(reduceMotion ? nil : Motion.fluid) { focusedDeviceID = id }
            }
        )
    }

    @ViewBuilder
    private func hardwareRowList(_ items: [DeviceListeningTotal], startRank: Int = 0, activeIndex: Int, leadingDivider: Bool = false) -> some View {
        if leadingDivider { shareRowDivider(afterIndex: startRank - 1, activeIndex: activeIndex) }
        ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
            let rank = startRank + offset
            compactHardwareRow(item, rank: rank).id(item.id)
            if offset + 1 < items.count { shareRowDivider(afterIndex: rank, activeIndex: activeIndex) }
        }
    }

    @ViewBuilder
    private func galleryStage(ctx: AdaptiveLayoutContext) -> some View {
        let pairTopRow = ctx.isWideUnfolded && devices.count >= 4
        let shouldReduceMotion = reduceMotion

        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(devices.enumerated()), id: \.element.id) { index, item in
                        keynoteHardwareCard(item, rank: index + 1, fillsHeight: pairTopRow, reserveInlineIndicatorSpace: pairTopRow)
                            .padding(.horizontal, 12).padding(.bottom, pairTopRow ? 14 : 24)
                            .containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content.scaleEffect(phase.isIdentity || shouldReduceMotion ? 1.0 : 0.95)
                                    .opacity(phase.isIdentity ? 1.0 : 0.72)
                            }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollClipDisabled().scrollTargetBehavior(.paging).scrollPosition(id: $focusedDeviceID)
            .padding(.horizontal, -12).padding(.bottom, pairTopRow ? -14 : -18)
            .overlay(alignment: .bottom) { if pairTopRow && devices.count > 1 { pageIndicator.padding(.bottom, 14) } }

            if !pairTopRow && devices.count > 1 { pageIndicator.frame(maxWidth: .infinity) }
        }
        .transition(.opacity).dashboardColumn(pairTopRow ? .rowLeading : .leading)

        if devices.count > 1 {
            let activeIdx = devices.firstIndex(where: { $0.id == activeDeviceID }) ?? 0

            SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: pairTopRow) {
                Text(L10n.tr("gear.share_title")).font(.headline.weight(.semibold)).tracking(-0.2)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("gear-share-title")

                proportionStrip

                if pairTopRow && devices.count > 5 {
                    ScrollViewReader { scrollProxy in
                        ScrollView(.vertical, showsIndicators: true) {
                            LazyVStack(spacing: 0) { hardwareRowList(devices, activeIndex: activeIdx) }
                                .padding(.vertical, 2).padding(.trailing, 2)
                                .animation(reduceMotion ? nil : Motion.fluid, value: activeDeviceID)
                        }
                        .padding(.horizontal, -10).frame(height: 360)
                        .onChange(of: activeDeviceID, initial: true) { oldID, newID in
                            guard let newID else { return }
                            withAnimation(reduceMotion || oldID == newID ? nil : Motion.fluid) { scrollProxy.scrollTo(newID, anchor: .center) }
                        }
                    }
                } else {
                    let compactLimit = 5, canCollapse = !pairTopRow && devices.count > compactLimit + 1
                    let headDevices = canCollapse ? Array(devices.prefix(compactLimit)) : devices
                    let tailDevices = canCollapse ? Array(devices.dropFirst(compactLimit)) : []
                    let disclosureSpring: Animation? = reduceMotion ? nil : .smooth(duration: 0.34, extraBounce: 0.0)

                    VStack(spacing: 0) {
                        VStack(spacing: 0) { hardwareRowList(headDevices, activeIndex: activeIdx) }.zIndex(2)
                        VStack(spacing: 0) {
                            if !tailDevices.isEmpty && isDeviceListExpanded {
                                VStack(spacing: 0) { hardwareRowList(tailDevices, startRank: headDevices.count, activeIndex: activeIdx, leadingDivider: true) }
                                    .frame(maxWidth: .infinity, alignment: .top)
                                    .transition(reduceMotion ? .identity : .asymmetric(
                                        insertion: .opacity.animation(.easeOut(duration: 0.22).delay(0.06)),
                                        removal: .opacity.animation(.easeIn(duration: 0.12))
                                    ))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .top).clipped().zIndex(1)
                    }
                    .padding(.horizontal, -10).padding(.vertical, -2)
                    .animation(reduceMotion ? nil : Motion.fluid, value: activeDeviceID)
                    .animation(disclosureSpring, value: isDeviceListExpanded)

                    if canCollapse {
                        Button {
                            TactileEngine.shared.faderDetent()
                            withAnimation(disclosureSpring) { isDeviceListExpanded.toggle() }
                        } label: {
                            HStack(spacing: 5) {
                                Text(isDeviceListExpanded ? L10n.tr("gear.collapse_list") : L10n.fmt("gear.expand_all_fmt", devices.count))
                                    .font(.caption.weight(.semibold)).contentTransition(.identity)
                                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                                    .rotationEffect(.degrees(isDeviceListExpanded ? 180 : 0))
                            }
                            .foregroundStyle(Palette.accent).frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(Palette.innerWell, in: Capsule())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
                        .zIndex(3).accessibilityIdentifier("gear-toggle-expand-list")
                    }
                    if pairTopRow { Spacer(minLength: 0) }
                }
            }
            .transition(.opacity).dashboardColumn(pairTopRow ? .rowTrailing : .trailing)
        }

        if !awards.isEmpty {
            let useWideStrip = ctx.isWideUnfolded && ctx.width >= 740 && !typeSize.isAccessibilitySize
            let colCount = typeSize.isAccessibilitySize ? 1 : (useWideStrip ? min(4, max(2, awards.count)) : 2)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("highlights.awards_title")).font(.headline.weight(.semibold)).tracking(-0.2)
                        .accessibilityAddTraits(.isHeader).accessibilityIdentifier("highlights-awards-title")
                    Spacer()
                }
                .padding(.horizontal, 2)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: colCount), spacing: 12) {
                    ForEach(awards) { award in
                        Button {
                            TactileEngine.shared.faderDetent(accent: true)
                            onInspectDevice(award.device, .award(award.id))
                        } label: { awardCard(award) }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96))
                            .matchedDeviceZoomSource(origin: .award(award.id), cornerRadius: 24, namespace: deviceZoomNamespace, surfaceColor: Palette.surface)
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
                Image(systemName: award.icon).font(.caption2.weight(.bold)).foregroundStyle(award.accent.color)
                Text(award.badgeTitle).font(.caption.weight(.semibold)).foregroundStyle(award.accent.color).lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "chevron.forward").font(.system(size: 9, weight: .bold)).foregroundStyle(Palette.subtleInk)
            }
            HStack(alignment: .center, spacing: 10) {
                HardwareProductView(kind: award.device.headphone.visualKind, assetName: award.device.headphone.productAssetName, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(award.deviceName).font(.caption.weight(.semibold)).foregroundStyle(.primary)
                        .lineLimit(2).minimumScaleFactor(0.78).fixedSize(horizontal: false, vertical: true)
                    Text(award.metric).font(.system(size: 16, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.75)
                    Text(award.detail).font(.caption2).monospacedDigit().foregroundStyle(Palette.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func keynoteHardwareCard(_ item: DeviceListeningTotal, rank: Int, fillsHeight: Bool = false, reserveInlineIndicatorSpace: Bool = false) -> some View {
        let share = shareRatio(for: item.seconds), shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spanText = item.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) }
        let spotlight = Palette.stageSpotlight(for: item.headphone.visualKind, scheme: scheme)
        let rankTint = Palette.rankColor(rank - 1), isA11y = typeSize.isAccessibilitySize

        return Button {
            TactileEngine.shared.shockwavePulse()
            onInspectDevice(item, .carousel(item.id))
        } label: {
            ZStack(alignment: .top) {
                RadialGradient(colors: spotlight, center: UnitPoint(x: 0.5, y: 0.24), startRadius: 8, endRadius: 210).clipShape(shape)

                VStack(alignment: .leading, spacing: 14) {
                    AccessibleHStack(alignment: .center, spacing: 8, vAlignment: .leading, vSpacing: 4) {
                        Text(item.headphone.displaySubtitle ?? "#\(rank)").font(.caption.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(.primary).padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.white.opacity(scheme == .dark ? 0.10 : 0.86), in: Capsule())
                            .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.7))
                            .lineLimit(isA11y ? nil : 1).allowsTightening(true).truncationMode(.tail)
                        if !isA11y { Spacer(minLength: 4) }
                        if let spanText {
                            Text(spanText).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                                .lineLimit(isA11y ? nil : 1).fixedSize(horizontal: !isA11y, vertical: isA11y).layoutPriority(1)
                        }
                    }

                    ZStack {
                        AmbientAcousticHalo(hours: item.hours, tint: rankTint).frame(width: 212, height: 212)
                        HardwareProductView(kind: item.headphone.visualKind, assetName: item.headphone.productAssetName, size: 200)
                        HStack(spacing: 5) {
                            Circle().fill(rankTint).frame(width: 6.5, height: 6.5)
                            Text(L10n.fmt("hero.share_fmt", L10n.sharePercent(share))).font(.caption.weight(.bold)).monospacedDigit()
                        }
                        .padding(.horizontal, 11).padding(.vertical, 5.5)
                        .background(Color.white.opacity(scheme == .dark ? 0.11 : 0.88), in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.7))
                        .shadow(color: .black.opacity(scheme == .dark ? 0.36 : 0.08), radius: 8, y: 3)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                    .frame(height: 214)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.headphone.localizedName).font(.title2.weight(.bold)).tracking(-0.4)
                            .lineLimit(isA11y ? nil : 1).allowsTightening(true).minimumScaleFactor(isA11y ? 1 : 0.76).truncationMode(.tail)
                        MetricDurationText(seconds: item.seconds, style: .display)
                    }

                    EditorialRule()

                    AccessibleHStack(alignment: .center, spacing: 0, vAlignment: .leading, vSpacing: 8) {
                        specColumn(L10n.tr("gear.active_days"), value: L10n.days(item.activeDays))
                        AdaptiveMetricDivider(height: 30)
                        specColumn(L10n.tr("bento.daily_avg"), value: duration(item.activeDayAverage))
                        AdaptiveMetricDivider(height: 30)
                        specColumn(L10n.tr("gear.peak_hour"), value: item.peakHour.map { String(format: "%02d:00", $0) } ?? "—")
                    }

                    if fillsHeight { Spacer(minLength: 0) }
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, reserveInlineIndicatorSpace ? 62 : 20)
            }
            .frame(maxHeight: fillsHeight ? .infinity : nil, alignment: .top)
            .sculptedCardChrome(cornerRadius: 30, scheme: scheme)
            .contentShape(shape)
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.965))
        .matchedDeviceZoomSource(origin: .carousel(item.id), cornerRadius: 30, namespace: deviceZoomNamespace, surfaceColor: Palette.surface)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("device-inspect-\(rank - 1)")
    }

    private func shareRowDivider(afterIndex idx: Int, activeIndex: Int) -> some View {
        EditorialRule().opacity((idx == activeIndex || idx + 1 == activeIndex) ? 0 : 1).padding(.horizontal, 10)
    }

    private func compactHardwareRow(_ item: DeviceListeningTotal, rank: Int) -> some View {
        let share = shareRatio(for: item.seconds), isFocused = activeDeviceID == item.id
        let segColor = Palette.rankColor(rank), rowShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let totalText = duration(item.seconds), avgText = L10n.fmt("highlights.daily_avg_fmt", duration(item.activeDayAverage))
        let isA11y = typeSize.isAccessibilitySize

        return HStack(alignment: .center, spacing: 6) {
            Button {
                guard focusedDeviceID != item.id else { return }
                withAnimation(reduceMotion ? nil : Motion.fluid) { focusedDeviceID = item.id }
            } label: {
                HStack(alignment: .center, spacing: 10) {
                    HardwareProductView(kind: item.headphone.visualKind, assetName: item.headphone.productAssetName, size: 44)
                        .scaleEffect(isFocused ? 1.05 : 1.0).accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            AccessibleHStack(alignment: .center, spacing: 6, vAlignment: .leading, vSpacing: 2) {
                                HStack(alignment: .center, spacing: 6) {
                                    Circle().fill(segColor).frame(width: 7, height: 7).scaleEffect(isFocused ? 1.15 : 1.0)
                                    Text(item.headphone.localizedName).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                        .lineLimit(isA11y ? 2 : 1).allowsTightening(true).minimumScaleFactor(isA11y ? 1 : 0.82)
                                        .truncationMode(.tail).fixedSize(horizontal: false, vertical: isA11y)
                                }
                                if !isA11y { Spacer(minLength: 8) }
                                Text(L10n.sharePercent(share)).font(.subheadline.weight(.bold)).monospacedDigit()
                                    .foregroundStyle(isFocused ? segColor : Color.primary)
                                    .fixedSize(horizontal: !isA11y, vertical: false).layoutPriority(1)
                            }
                            if let sub = item.headphone.displaySubtitle {
                                Text(sub).font(.caption2).monospacedDigit().foregroundStyle(Palette.muted)
                                    .lineLimit(isA11y ? 2 : 1).allowsTightening(true).truncationMode(.tail)
                            }
                        }

                        AcousticProgressBar(fraction: share, color: segColor.opacity(isFocused ? 0.96 : 0.58), height: 4.5)

                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                rowTelemetry(totalText, isTotal: true, inline: true)
                                Spacer(minLength: 6)
                                rowTelemetry(avgText, isTotal: false, inline: true)
                            }
                            VStack(alignment: .leading, spacing: 1.5) {
                                rowTelemetry(totalText, isTotal: true, inline: false)
                                rowTelemetry(avgText, isTotal: false, inline: false)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityElement(children: .combine)
            .accessibilityAddTraits(isFocused ? .isSelected : []).accessibilityIdentifier("gear-list-row-\(rank)")

            Button {
                TactileEngine.shared.shockwavePulse()
                onInspectDevice(item, .shareRow(item.id))
            } label: {
                Image(systemName: "chevron.forward").font(.caption.weight(.bold))
                    .foregroundStyle(isFocused ? segColor : Palette.subtleInk)
                    .frame(width: 28, height: 28)
                    .background(isFocused ? segColor.opacity(scheme == .dark ? 0.18 : 0.12) : Palette.innerWell.opacity(0.7), in: Circle())
                    .scaleEffect(isFocused ? 1.04 : 1.0).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.90))
            .padding(.trailing, -3).accessibilityLabel(L10n.tr("gear.open_profile"))
            .accessibilityIdentifier("gear-list-detail-\(rank)")
        }
        .padding(.horizontal, 10).padding(.vertical, 10)
        .background {
            if isFocused {
                rowShape.fill(segColor.opacity(scheme == .dark ? 0.14 : 0.08))
                    .overlay { rowShape.strokeBorder(segColor.opacity(scheme == .dark ? 0.28 : 0.18), lineWidth: 0.75) }
                    .matchedGeometryEffect(id: "gear-share-row-focus", in: shareRowSelectionNS).transition(.opacity)
            }
        }
        .matchedDeviceZoomSource(origin: .shareRow(item.id), cornerRadius: 18, namespace: deviceZoomNamespace, surfaceColor: Palette.surface)
        .padding(.vertical, 4)
    }

    private func rowTelemetry(_ text: String, isTotal: Bool, inline: Bool) -> some View {
        Text(text).font(isTotal ? .caption2.weight(.medium) : .caption2).monospacedDigit()
            .foregroundStyle(isTotal ? Palette.muted : Palette.subtleInk)
            .fixedSize(horizontal: inline, vertical: !inline)
    }

    private struct ShareSegment: Identifiable {
        enum ID: Hashable { case device(String), other }
        let id: ID
        let name: String
        let share: Double
        let color: Color
    }

    private var proportionSegments: [ShareSegment] {
        let directCount = devices.count <= 6 ? 6 : 5
        let head = devices.prefix(directCount).enumerated().map { idx, dev in
            ShareSegment(id: .device(dev.id), name: dev.headphone.compactToolbarName(among: allHeadphones), share: shareRatio(for: dev.seconds), color: Palette.rankColor(idx))
        }
        let tail = devices.dropFirst(directCount)
        guard !tail.isEmpty else { return head }
        return head + [ShareSegment(id: .other, name: L10n.fmt("hero.summary.other_devices_fmt", tail.count), share: shareRatio(for: tail.reduce(0) { $0 + $1.seconds }), color: Palette.subtleInk.opacity(0.65))]
    }

    private var proportionStrip: some View {
        let segments = proportionSegments
        let selectedSegmentID = scrubbedSegmentID ?? activeDeviceID.map(ShareSegment.ID.device)
        return GeometryReader { proxy in
            let gap: CGFloat = segments.count > 1 ? 3.5 : 0
            let usable = max(0, proxy.size.width - gap * CGFloat(max(0, segments.count - 1)))
            let minSeg = min(14, usable / CGFloat(max(1, segments.count)))
            let rawWidths = segments.map { max(minSeg, usable * $0.share) }
            let scale = usable / max(rawWidths.reduce(0, +), 0.001)
            let widths = rawWidths.map { max(6, $0 * scale) }
            let centers: [(end: CGFloat, mid: CGFloat)] = {
                var out: [(CGFloat, CGFloat)] = [], cursor: CGFloat = 0
                for (i, w) in widths.enumerated() {
                    let end = cursor + w
                    out.append((end, (cursor + end) / 2))
                    cursor = end + (i + 1 < widths.count ? gap : 0)
                }
                return out
            }()

            ZStack(alignment: .center) {
                HStack(spacing: gap) {
                    ForEach(Array(segments.enumerated()), id: \.element.id) { index, seg in
                        let isSelected = seg.id == selectedSegmentID
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(LinearGradient(colors: [seg.color, seg.color.opacity(0.82)], startPoint: .top, endPoint: .bottom))
                            .overlay { RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.white.opacity(isSelected ? 0.68 : 0.16), lineWidth: isSelected ? 1.4 : 0.5) }
                            .opacity(isSelected ? 1.0 : 0.52)
                            .scaleEffect(y: isSelected ? (scrubbedSegmentID != nil ? 1.26 : 1.15) : 1.0)
                            .frame(width: widths[index], height: 18)
                    }
                }
                .animation(reduceMotion ? nil : Motion.snappy, value: selectedSegmentID)
                .frame(width: proxy.size.width, height: 44, alignment: .leading)

                if let scrubbedSegmentID, let activeIdx = segments.firstIndex(where: { $0.id == scrubbedSegmentID }) {
                    let seg = segments[activeIdx], maxW = min(max(120, proxy.size.width - 12), 220), half = maxW / 2
                    HStack(spacing: 5) {
                        Circle().fill(seg.color).frame(width: 6, height: 6)
                        Text(seg.name).font(.caption2.weight(.bold)).lineLimit(1).allowsTightening(true).truncationMode(.tail)
                        Text("· \(L10n.sharePercent(seg.share))").font(.caption2.weight(.bold)).monospacedDigit().fixedSize().layoutPriority(1)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5).frame(maxWidth: maxW).studioFloatingLoupe()
                    .position(x: min(max(half, centers[activeIdx].mid), max(half, proxy.size.width - half)), y: -14)
                    .allowsHitTesting(false).transition(.opacity.combined(with: .scale(scale: 0.94)))
                }

                HorizontalPlotScrubber(
                    allowsTap: false,
                    onChange: { x in
                        let idx = centers.firstIndex { x <= $0.end + gap / 2 } ?? (centers.count - 1)
                        guard segments.indices.contains(idx) else { return }
                        let target = segments[idx]
                        guard scrubbedSegmentID != target.id else { return }
                        scrubbedSegmentID = target.id
                        TactileEngine.shared.dialTick(intensityNormalized: Float(min(max(target.share, 0.2), 1.0)))
                        if case .device(let targetID) = target.id, focusedDeviceID != targetID {
                            withAnimation(reduceMotion ? nil : Motion.snappy) { focusedDeviceID = targetID }
                        }
                    },
                    onEnd: { withAnimation(reduceMotion ? nil : Motion.fluid) { scrubbedSegmentID = nil } }
                )
            }
        }
        .frame(height: 44).padding(.vertical, -3)
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("gear.share_title"))
        .accessibilityValue(activeShareDescription)
        .accessibilityAdjustableAction { direction in
            guard let cur = devices.firstIndex(where: { $0.id == activeDeviceID }) else { return }
            let target = direction == .increment ? cur + 1 : (direction == .decrement ? cur - 1 : -1)
            guard devices.indices.contains(target) else { return }
            withAnimation(reduceMotion ? nil : Motion.fluid) { focusedDeviceID = devices[target].id }
        }
        .accessibilityIdentifier("gear-share-chart")
    }

    private var activeShareDescription: String {
        guard let active = devices.first(where: { $0.id == activeDeviceID }) else { return "" }
        return "\(active.headphone.disambiguatedName(among: allHeadphones)), \(L10n.sharePercent(shareRatio(for: active.seconds)))"
    }

    private func specColumn(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(Palette.muted)
            Text(value).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.primary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Dedicated Per-Headphone Full Studio Time Dossier

struct HeadphoneDetailOverlay: View {
    let device: DeviceListeningTotal
    let totalAllDevicesSeconds: Double
    let deviceReport: ListeningReport?
    let allDevices: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let sampleIndex: ListeningSampleIndex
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

    private var share: Double { totalAllDevicesSeconds > 0 ? device.seconds / totalAllDevicesSeconds : 1 }

    private var metadataRows: [(key: String, value: String, lineLimit: Int?)] {
        let hp = device.headphone
        let span: String? = device.firstDate.flatMap { first in
            device.inclusiveEndDate(calendar: calendar).map { endDay in
                let firstDay = calendar.startOfDay(for: first)
                return firstDay >= endDay ? L10n.dateYMAbbrD(firstDay) : L10n.intervalYMAbbrD(firstDay, endDay)
            }
        }
        let entries: [(String, String?, Int?)] = [
            (L10n.tr("gear.meta.name"), hp.localizedName, nil),
            (L10n.tr("gear.meta.generation"), hp.localizedModelLabel, 2),
            (L10n.tr("gear.meta.model_code"), hp.modelCode, 2),
            (L10n.tr("gear.meta.pid"), hp.bluetoothPID, 2),
            (L10n.tr("gear.meta.hw"), hp.hardwareVersion, 2),
            (L10n.tr("gear.meta.maker"), hp.manufacturer, 2),
            (L10n.tr("gear.meta.fw"), hp.firmwareVersion, 2),
            (L10n.tr("gear.meta.span"), span, 2),
            (L10n.tr("gear.meta.db_ref"), device.decibels.map { "\($0.formatted(.number.precision(.fractionLength(1)))) dB(A)" }, 2),
        ]
        return entries.compactMap { key, val, limit in val.map { (key, $0, limit) } }
    }

    var body: some View {
        let _ = themeColor
        let hourlyHours = deviceReport.map { ListeningSignature(report: $0).hours } ?? device.hours
        let isA11y = typeSize.isAccessibilitySize
        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: device.headphone.visualKind)

            ScrollView(showsIndicators: false) {
                AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.46) { ctx in
                    SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 16, fillsHeight: ctx.isWideUnfolded) {
                        ZStack {
                            AmbientAcousticHalo(hours: device.hours, tint: Palette.accent).frame(width: 212, height: 212)
                            HardwareProductView(kind: device.headphone.visualKind, assetName: device.headphone.productAssetName, size: 200, synchronous: true)
                        }
                        .frame(maxWidth: .infinity).frame(height: 212)

                        VStack(spacing: 4) {
                            Text(device.headphone.localizedName)
                                .font(isA11y ? .title2.weight(.bold) : .system(size: 26, weight: .bold, design: .rounded))
                                .tracking(-0.5).multilineTextAlignment(.center).lineLimit(isA11y ? nil : 2)
                                .allowsTightening(true).minimumScaleFactor(isA11y ? 1 : 0.76).truncationMode(.tail)
                                .accessibilityIdentifier("detail-device-name")
                            if let sub = device.headphone.displaySubtitle {
                                Text(sub).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        EditorialRule()

                        AccessibleHStack(alignment: .center, spacing: 0, vAlignment: .leading, vSpacing: 8) {
                            detailKPIBlock(L10n.tr("gear.detail.total"), sub: L10n.fmt("gear.detail.share_all_fmt", L10n.sharePercent(share))) { MetricDurationText(seconds: device.seconds, style: .compact) }
                            AdaptiveMetricDivider(height: 42)
                            detailKPIBlock(L10n.tr("bento.daily_avg"), sub: L10n.fmt("gear.detail.active_fmt", device.activeDays)) { MetricDurationText(seconds: device.activeDayAverage, style: .compact) }
                            AdaptiveMetricDivider(height: 42)
                            detailKPI(L10n.tr("gear.peak_hour"), value: device.peakHour.map { String(format: "%02d:00", $0) } ?? "—", sub: device.companionshipDays(calendar: calendar).map { L10n.fmt("gear.companion_days_fmt", $0) } ?? "")
                        }
                        if ctx.isWideUnfolded { Spacer(minLength: 0) }
                    }
                    .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .fullWidth)

                    OperableHourlyChart(hours: hourlyHours, duration: duration, title: L10n.tr("gear.detail.hourly_title"), fillsHeight: ctx.isWideUnfolded, animateReveal: false)
                        .dashboardColumn(ctx.isWideUnfolded ? .rowTrailing : .fullWidth)

                    if let report = deviceReport, report.seconds > 0 {
                        OperableTrendChart(report: report, duration: duration, title: L10n.tr("gear.detail.trend_title"), compact: !ctx.isWideUnfolded, accessibilityPrefix: "detail-trend")
                            .dashboardColumn(.fullWidth).transition(.opacity)

                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14, fillsHeight: false) {
                            Text(L10n.tr("gear.detail.habits")).font(.headline.weight(.semibold)).tracking(-0.2)
                            AccessibleHStack(alignment: .center, spacing: 0, vAlignment: .leading, vSpacing: 8) {
                                detailKPI(L10n.tr("rhythm.total_sessions"), value: L10n.sessions(report.sessions), sub: L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak)))
                                AdaptiveMetricDivider(height: 38)
                                detailKPIBlock(L10n.tr("bento.avg_session"), sub: L10n.tr("gear.detail.per_wear")) { MetricDurationText(seconds: report.averageSessionSeconds, style: .compact) }
                                AdaptiveMetricDivider(height: 38)
                                detailKPIBlock(L10n.tr("rhythm.longest_session"), sub: L10n.tr("gear.detail.continuous_record")) { MetricDurationText(seconds: report.longest, style: .compact) }
                            }
                        }
                        .dashboardColumn(ctx.isWideUnfolded ? .leading : .fullWidth).transition(.opacity)
                    } else {
                        SculptedBentoCard(padding: 20, cornerRadius: 24) {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text(L10n.tr("gear.detail.loading")).font(.subheadline).foregroundStyle(Palette.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 160)
                        }
                        .dashboardColumn(.fullWidth)
                    }

                    SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 10, fillsHeight: false) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(L10n.tr("gear.meta.title")).font(.headline.weight(.semibold)).tracking(-0.2)
                            Spacer(minLength: 8)
                            if device.id != "unknown", onSaveOverride != nil {
                                Button {
                                    TactileEngine.shared.faderDetent()
                                    showCalibrationSheet = true
                                } label: {
                                    Label(L10n.tr("gear.calibrate.action"), systemImage: "slider.horizontal.3")
                                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("detail-calibrate-button")
                            }
                        }
                        ForEach(Array(metadataRows.enumerated()), id: \.offset) { idx, row in
                            if idx > 0 { EditorialRule() }
                            metaRow(row.key, value: row.value, lineLimit: row.lineLimit)
                        }
                    }
                    .dashboardColumn(ctx.isWideUnfolded && (deviceReport?.seconds ?? 0) > 0 ? .trailing : .fullWidth)
                }
                .padding(.top, 4).padding(.bottom, 44)
            }
            .environment(\.updateStudioHeaderScroll) { scrollState.applyQuantizedStep($0) }
            .trackStudioScrollHeader()
            .adaptiveTopSafeAreaBar(scrollState: scrollState) {
                ZStack {
                    Text(device.headphone.localizedName).font(.headline.weight(.semibold)).tracking(-0.2)
                        .foregroundStyle(.primary).lineLimit(1).truncationMode(.tail)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge).padding(.horizontal, 54)

                    HStack(alignment: .center, spacing: 8) {
                        detailGlassCircleButton(icon: "chevron.backward", label: L10n.tr("common.back"), id: "detail-dismiss-button") { dismiss() }
                        Spacer(minLength: 4)
                        if deviceReport != nil {
                            detailGlassCircleButton(icon: "square.and.arrow.up", label: L10n.tr("menu.poster"), id: "detail-share-button") { showSharePoster = true }
                                .transition(.opacity)
                        } else {
                            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 6)
            } fallbackFill: {
                StudioHeaderScrollFill(state: scrollState)
            }
        }
        .sheet(isPresented: $showSharePoster) {
            if let rep = deviceReport {
                PosterStudioSheet(
                    report: rep, signature: ListeningSignature(report: rep), persona: AcousticPersona(report: rep),
                    topDevice: device, devices: allDevices, allHeadphones: allHeadphones, sampleIndex: sampleIndex,
                    initialRange: currentRange, initialCustomStart: customStart, initialCustomEnd: customEnd,
                    targetDeviceID: device.id, periodLabel: periodLabel,
                    deviceLabel: device.headphone.disambiguatedName(among: allHeadphones), duration: duration
                )
            }
        }
        .sheet(isPresented: $showCalibrationSheet) {
            HeadphoneCalibrationSheet(headphone: device.headphone, currentOverride: currentOverride) { override in
                showCalibrationSheet = false
                onSaveOverride?(override)
            }
        }
    }

    private func detailGlassCircleButton(icon: String, label: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                .frame(width: 40, height: 40).adaptiveGlassSurface(in: .circle, interactive: true)
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
        .accessibilityLabel(label).accessibilityIdentifier(id)
    }

    private func detailKPIBlock<ValueView: View>(_ title: String, sub: String, @ViewBuilder valueView: () -> ValueView) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
            valueView()
            if !sub.isEmpty { Text(sub).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk).lineLimit(typeSize.isAccessibilitySize ? nil : 1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailKPI(_ title: String, value: String, sub: String) -> some View {
        detailKPIBlock(title, sub: sub) {
            Text(value).font(.system(.subheadline, design: .rounded, weight: .bold)).monospacedDigit().foregroundStyle(.primary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
        }
    }

    private func metaRow(_ key: String, value: String, lineLimit: Int? = 2) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(key).font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: true, vertical: false).layoutPriority(1)
            Spacer(minLength: 8)
            Text(value).font(.subheadline.weight(.medium)).monospacedDigit().multilineTextAlignment(.trailing).lineLimit(lineLimit).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Headphone Calibration Sheet

private struct HeadphoneCalibrationSheet: View {
    let headphone: Headphones
    let currentOverride: HeadphoneCatalog.IdentityOverride?
    let onSave: (HeadphoneCatalog.IdentityOverride?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var customName: String
    @State private var customMaker: String
    @State private var customForm: HeadphoneVisualKind

    init(headphone: Headphones, currentOverride: HeadphoneCatalog.IdentityOverride?, onSave: @escaping (HeadphoneCatalog.IdentityOverride?) -> Void) {
        self.headphone = headphone
        self.currentOverride = currentOverride
        self.onSave = onSave
        _customName = State(initialValue: currentOverride?.customName ?? headphone.name)
        _customMaker = State(initialValue: currentOverride?.customManufacturer ?? headphone.manufacturer ?? "")
        let initialForm: HeadphoneVisualKind = currentOverride?.customVisualKind ?? {
            switch headphone.visualKind {
            case .genericEarClip: .genericEarClip
            case .genericOpenEar, .airPodsOpen: .genericOpenEar
            case .genericInEar, .airPodsPro, .airPodsProCase, .airPodsClassic: .genericInEar
            default: .studioOverEar
            }
        }()
        _customForm = State(initialValue: initialForm)
    }

    private var showsCustomAppearance: Bool { query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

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
                        } label: { Label(L10n.tr("gear.calibrate.reset"), systemImage: "arrow.counterclockwise") }
                    }
                }
                if showsCustomAppearance {
                    Section {
                        HStack(spacing: 12) {
                            HardwareProductView(kind: customForm, assetName: customForm.assetName, size: 42).frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 6) {
                                TextField(L10n.tr("gear.calibrate.custom_name"), text: $customName).font(.subheadline.weight(.medium))
                                Divider()
                                TextField(L10n.tr("gear.calibrate.custom_maker"), text: $customMaker).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                        Picker(L10n.tr("gear.calibrate.form_factor"), selection: $customForm) {
                            Text(L10n.tr("gear.calibrate.form_over_ear")).tag(HeadphoneVisualKind.studioOverEar)
                            Text(L10n.tr("gear.calibrate.form_in_ear")).tag(HeadphoneVisualKind.genericInEar)
                            Text(L10n.tr("gear.calibrate.form_open_ear")).tag(HeadphoneVisualKind.genericOpenEar)
                            Text(L10n.tr("gear.calibrate.form_ear_clip")).tag(HeadphoneVisualKind.genericEarClip)
                        }
                        .pickerStyle(.menu).accessibilityIdentifier("headphone-calibration-form-picker")
                    } header: { Text(L10n.tr("gear.calibrate.custom_section")) } footer: { Text(L10n.tr("gear.calibrate.hint")) }
                }
                Section(L10n.tr("gear.calibrate.catalog_section")) {
                    ForEach(HeadphoneCatalog.searchSpecs(matching: query)) { spec in
                        Button {
                            TactileEngine.shared.faderDetent()
                            onSave(HeadphoneCatalog.IdentityOverride(canonicalSpecKey: spec.canonicalKey))
                        } label: {
                            HStack(spacing: 12) {
                                HardwareProductView(kind: spec.visualKind, assetName: previewAsset(for: spec), size: 36).frame(width: 38, height: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(spec.productName).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                                    let sub = [HeadphoneCatalog.canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue, spec.generationKey != nil ? spec.generationLabel : nil, spec.canonicalCode].compactMap { $0 }.joined(separator: " · ")
                                    Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                if currentOverride?.canonicalSpecKey == spec.canonicalKey {
                                    Image(systemName: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                                }
                            }
                        }
                        .tint(.primary)
                    }
                }
            }
            .listStyle(.insetGrouped).scrollDismissesKeyboard(.interactively)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: L10n.tr("gear.calibrate.search_prompt"))
            .navigationTitle(L10n.tr("gear.calibrate.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("common.cancel")) { dismiss() } }
                if showsCustomAppearance {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(action: applyCustomAppearance) {
                            Label(L10n.tr("gear.calibrate.apply_custom"), systemImage: "checkmark").labelStyle(.iconOnly)
                        }
                        .accessibilityIdentifier("headphone-calibration-apply-custom")
                    }
                }
            }
        }
    }

    private func applyCustomAppearance() {
        TactileEngine.shared.faderDetent()
        onSave(HeadphoneCatalog.IdentityOverride(
            canonicalSpecKey: nil,
            customName: customName.trimmingCharacters(in: .whitespacesAndNewlines),
            customManufacturer: customMaker.trimmingCharacters(in: .whitespacesAndNewlines),
            customVisualKind: customForm, customAssetName: customForm.assetName
        ))
    }
}
