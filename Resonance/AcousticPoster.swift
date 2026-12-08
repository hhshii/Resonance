import SwiftUI
import UIKit
import Photos
import CoreImage
import CoreImage.CIFilterBuiltins

private typealias PosterRGB = (Double, Double, Double)

private func posterRGB(_ c: PosterRGB) -> Color { Color(red: c.0, green: c.1, blue: c.2) }

enum PosterTheme: String, CaseIterable, Identifiable {
    case obsidian, porcelain, sapphire, sunset, titanium
    var id: Self { self }

    var localizedTitle: String {
        switch self {
        case .porcelain: L10n.tr("poster.theme.porcelain")
        case .obsidian: L10n.tr("poster.theme.obsidian")
        case .titanium: L10n.tr("poster.theme.titanium")
        case .sapphire: L10n.tr("poster.theme.sapphire")
        case .sunset: L10n.tr("poster.theme.sunset")
        }
    }

    var isLight: Bool { self == .porcelain }

    private struct Spec { let swatch, bgTop, bgBottom, accent, warmAccent: PosterRGB }

    private static let specs: [PosterTheme: Spec] = [
        .obsidian: Spec(swatch: (0.08, 0.10, 0.15), bgTop: (0.06, 0.08, 0.13), bgBottom: (0.02, 0.03, 0.05), accent: (0.40, 0.74, 1.00), warmAccent: (1.00, 0.62, 0.26)),
        .porcelain: Spec(swatch: (0.94, 0.96, 0.99), bgTop: (0.97, 0.98, 1.00), bgBottom: (0.90, 0.93, 0.98), accent: (0.02, 0.42, 0.98), warmAccent: (0.94, 0.44, 0.08)),
        .sapphire: Spec(swatch: (0.07, 0.25, 0.62), bgTop: (0.05, 0.19, 0.50), bgBottom: (0.02, 0.08, 0.24), accent: (0.40, 0.74, 1.00), warmAccent: (1.00, 0.62, 0.26)),
        .sunset: Spec(swatch: (0.72, 0.28, 0.16), bgTop: (0.28, 0.11, 0.10), bgBottom: (0.11, 0.05, 0.07), accent: (1.00, 0.60, 0.32), warmAccent: (1.00, 0.78, 0.42)),
        .titanium: Spec(swatch: (0.34, 0.36, 0.41), bgTop: (0.23, 0.25, 0.29), bgBottom: (0.12, 0.13, 0.16), accent: (0.40, 0.74, 1.00), warmAccent: (1.00, 0.62, 0.26)),
    ]

    private var spec: Spec { Self.specs[self]! }
    var swatchColor: Color { posterRGB(spec.swatch) }
    var backgroundColors: [Color] { [posterRGB(spec.bgTop), posterRGB(spec.bgBottom)] }
    var primaryInk: Color { isLight ? Color(red: 0.06, green: 0.08, blue: 0.12) : .white }
    var secondaryInk: Color { isLight ? Color(red: 0.36, green: 0.40, blue: 0.48) : .white.opacity(0.68) }
    var accent: Color { posterRGB(spec.accent) }
    var warmAccent: Color { posterRGB(spec.warmAccent) }
    var tileFill: Color { .white.opacity(isLight ? 0.86 : 0.085) }
    var rule: Color { isLight ? .black.opacity(0.08) : .white.opacity(0.14) }

    func heatmapColor(level: Int) -> Color {
        if level <= 0 { return isLight ? .black.opacity(0.065) : .white.opacity(0.085) }
        return accent.opacity((isLight ? [0.28, 0.52, 0.78, 1.0] : [0.30, 0.54, 0.78, 1.0])[min(level, 4) - 1])
    }
}

private enum PosterStyle: String, CaseIterable, Identifiable {
    case summary, awards, dna, yearwall, minimal
    var id: Self { self }

    var localizedTitle: String {
        switch self {
        case .summary: L10n.tr("poster.style.summary")
        case .awards: L10n.tr("poster.style.awards")
        case .dna: L10n.tr("poster.style.dna")
        case .yearwall: L10n.tr("poster.style.yearwall")
        case .minimal: L10n.tr("poster.style.minimal")
        }
    }
}

private struct PosterSnapshot: Sendable {
    var report: ListeningReport
    var signature: ListeningSignature
    var persona: AcousticPersona
    var highlights: ListeningHighlights
    var topDevice: DeviceListeningTotal?
    var devices: [DeviceListeningTotal]
    var periodLabel: String
}

struct PosterStudioSheet: View {
    let allHeadphones: [Headphones]
    let samples: [ListeningSample]
    let duration: (Double) -> String
    private let initialTopDevice: DeviceListeningTotal?
    private let fallbackDeviceLabel: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var snap: PosterSnapshot
    @State private var selectedDeviceID: String
    @State private var posterRange: ListeningRange
    @State private var posterCustomStart: Date
    @State private var posterCustomEnd: Date
    @State private var showCustomDate = false
    @State private var hasChangedFilter = false
    @State private var isRecomputing = false
    @State private var dataRevision = 0
    @State private var recomputeGeneration = 0
    @State private var completedFilterKey: String
    @State private var scrolledStyle: PosterStyle? = .summary
    @State private var theme: PosterTheme = .obsidian
    @State private var activeAppIcon: AppIconOption = .from(alternateIconName: UIApplication.shared.alternateIconName)
    @AppStorage("poster.showBrandFooter") private var showBrandFooter = true
    @AppStorage("poster.showScopeMeta") private var showScopeMeta = true
    @State private var renderedImage: UIImage?
    @State private var renderedKey = ""
    @State private var saveFeedback: SaveFeedback = .idle
    @State private var showPhotoPermissionAlert = false

    private enum SaveFeedback: Equatable { case idle, saving, saved }
    private var report: ListeningReport { snap.report }
    private var signature: ListeningSignature { snap.signature }
    private var persona: AcousticPersona { snap.persona }

    private static func makeFilterKey(device: String, range: ListeningRange, start: Date, end: Date) -> String {
        let lo = min(start, end), hi = max(start, end)
        return "\(device)-\(range.rawValue)-\(Int(lo.timeIntervalSince1970))-\(Int(hi.timeIntervalSince1970))"
    }

    init(
        report: ListeningReport, signature: ListeningSignature, persona: AcousticPersona,
        initialHighlights: ListeningHighlights? = nil, topDevice: DeviceListeningTotal?,
        devices: [DeviceListeningTotal], allHeadphones: [Headphones], samples: [ListeningSample],
        initialRange: ListeningRange, initialCustomStart: Date, initialCustomEnd: Date,
        targetDeviceID: String, periodLabel: String, deviceLabel: String,
        duration: @escaping (Double) -> String
    ) {
        self.allHeadphones = allHeadphones
        self.samples = samples
        self.fallbackDeviceLabel = deviceLabel
        self.duration = duration
        self.initialTopDevice = topDevice
        let resolvedHighlights = initialHighlights ?? (targetDeviceID == "all"
            ? ListeningHighlights(report: report, devices: devices, allHeadphones: allHeadphones, calendar: .current, duration: duration) : .empty)
        _snap = State(initialValue: PosterSnapshot(report: report, signature: signature, persona: persona, highlights: resolvedHighlights, topDevice: topDevice, devices: devices, periodLabel: periodLabel))
        _selectedDeviceID = State(initialValue: targetDeviceID)
        _posterRange = State(initialValue: initialRange)
        _posterCustomStart = State(initialValue: initialCustomStart)
        _posterCustomEnd = State(initialValue: initialCustomEnd)
        _completedFilterKey = State(initialValue: Self.makeFilterKey(device: targetDeviceID, range: initialRange, start: initialCustomStart, end: initialCustomEnd))
    }

    private var isSingleDevice: Bool { selectedDeviceID != "all" }
    private var selectedHeadphone: Headphones? { isSingleDevice ? allHeadphones.first { $0.id == selectedDeviceID } : nil }

    private var deviceLabel: String {
        guard isSingleDevice else { return L10n.tr("common.all_headphones") }
        return (selectedHeadphone ?? snap.topDevice?.headphone)?.disambiguatedName(among: allHeadphones) ?? fallbackDeviceLabel
    }

    private var shortDeviceMenuLabel: String {
        guard isSingleDevice else { return L10n.tr("common.all_headphones") }
        return selectedHeadphone?.shortDisambiguatedName(among: allHeadphones) ?? snap.topDevice?.headphone.name ?? fallbackDeviceLabel
    }

    private var filterTaskKey: String { Self.makeFilterKey(device: selectedDeviceID, range: posterRange, start: posterCustomStart, end: posterCustomEnd) }
    private var isSnapshotUpToDate: Bool { completedFilterKey == filterTaskKey && !isRecomputing }
    private var renderTaskKey: String {
        "\(theme.rawValue)-\(activeStyle.rawValue)-\(activeAppIcon.rawValue)-\(showBrandFooter ? 1 : 0)-\(showScopeMeta ? 1 : 0)-\(completedFilterKey)-\(dataRevision)-\(isSnapshotUpToDate ? 1 : 0)"
    }

    private var availableStyles: [PosterStyle] {
        guard report.seconds > 0 else { return [.summary] }
        let hasWall = report.days.count >= 14
        if isSingleDevice { return hasWall ? [.summary, .yearwall, .minimal] : [.summary, .minimal] }
        return hasWall ? [.summary, .awards, .dna, .yearwall, .minimal] : [.summary, .awards, .dna, .minimal]
    }

    private var activeStyle: PosterStyle {
        scrolledStyle.flatMap { availableStyles.contains($0) ? $0 : nil } ?? availableStyles.first ?? .summary
    }

    private func selectDevice(_ id: String) {
        guard selectedDeviceID != id else { return }
        TactileEngine.shared.faderDetent()
        hasChangedFilter = true
        selectedDeviceID = id
    }

    private func dateRangeLabel(_ start: Date?, _ end: Date?, fallback: String) -> String {
        guard let start, let end else { return fallback }
        return start == end ? L10n.dateYMD(start) : L10n.intervalYMAbbrD(start, end)
    }

    private func shortRangeLabel(_ item: ListeningRange) -> String {
        switch item {
        case .week: L10n.tr("range.short.7")
        case .month: L10n.tr("range.short.30")
        case .quarter: L10n.tr("range.short.90")
        case .year: L10n.tr("range.short.365")
        case .all: L10n.tr("range.short.all")
        case .custom: L10n.tr("range.short.custom")
        }
    }

    // MARK: - Studio Controls

    @ViewBuilder
    private var filterPills: some View {
        let quickRanges: [ListeningRange] = [.week, .month, .quarter, .year, .all, .custom]
        if !samples.isEmpty {
            AdaptiveGlassContainer(spacing: 8) {
                HStack(spacing: 8) {
                    if !allHeadphones.isEmpty {
                        Menu {
                            menuChoiceRow(L10n.tr("common.all_headphones"), selected: selectedDeviceID == "all") { selectDevice("all") }
                                .accessibilityIdentifier("poster-device-all")
                            Divider()
                            ForEach(allHeadphones) { item in
                                menuChoiceRow(item.disambiguatedName(among: allHeadphones), selected: selectedDeviceID == item.id) { selectDevice(item.id) }
                                    .accessibilityIdentifier("poster-device-\(item.id)")
                            }
                        } label: { filterMenuPill(icon: "headphones", title: shortDeviceMenuLabel, fixedTitle: false) }
                        .tint(.primary).accessibilityLabel(L10n.tr("tab.headphones")).accessibilityIdentifier("poster-device-menu")
                    }

                    Menu {
                        ForEach(quickRanges) { item in
                            menuChoiceRow(item.label, selected: posterRange == item) {
                                TactileEngine.shared.faderDetent()
                                if item == .custom { showCustomDate = true } else {
                                    hasChangedFilter = true
                                    posterRange = item
                                }
                            }
                            .accessibilityIdentifier("poster-range-\(item.rawValue)")
                        }
                    } label: { filterMenuPill(icon: "calendar", title: shortRangeLabel(posterRange), fixedTitle: true) }
                    .tint(.primary).layoutPriority(1).accessibilityLabel(L10n.tr("menu.range_title")).accessibilityIdentifier("poster-range-menu")
                }
            }
        }
    }

    private func menuChoiceRow(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if selected { Label(title, systemImage: "checkmark") } else { Text(title) }
        }
    }

    private func filterMenuPill(icon: String, title: String, fixedTitle: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
            Text(title).font(.caption.weight(.semibold)).lineLimit(1)
                .minimumScaleFactor(fixedTitle ? 1.0 : 0.85).truncationMode(.tail)
                .fixedSize(horizontal: fixedTitle, vertical: false)
            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(Palette.muted)
        }
        .foregroundStyle(.primary).padding(.horizontal, 12).frame(height: 36)
        .adaptiveGlassSurface(in: .capsule, interactive: true)
        .frame(minHeight: 42).contentShape(Rectangle())
    }

    @ViewBuilder
    private var styleSelector: some View {
        if availableStyles.count > 1 {
            let row = HStack(spacing: 2) {
                ForEach(availableStyles) { item in
                    let selected = activeStyle == item
                    Button {
                        guard activeStyle != item else { return }
                        withAnimation(reduceMotion ? nil : Motion.fluid) { scrolledStyle = item }
                    } label: {
                        Text(item.localizedTitle).font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? .primary : Palette.muted)
                            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 11).padding(.vertical, 5)
                            .background(selected ? (scheme == .dark ? Color.white.opacity(0.14) : Color.white) : .clear, in: Capsule())
                            .shadow(color: selected ? .black.opacity(0.06) : .clear, radius: 2.5, y: 1)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain).hoverEffect(.highlight)
                    .accessibilityIdentifier("poster-style-\(item.rawValue)")
                }
            }
            .padding(3).background(Palette.innerWell, in: Capsule())

            ViewThatFits(in: .horizontal) {
                row
                ScrollView(.horizontal, showsIndicators: false) { row }.clipShape(Capsule())
            }
        }
    }

    private func posterOptionToggle(
        icon: String, iconSize: CGFloat, isOn: Bool, replaceSymbol: Bool,
        help: String, a11y: String, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(isOn ? Palette.accent : Palette.muted)
                .frame(width: 29, height: 29)
                .background(isOn ? Palette.accent.opacity(scheme == .dark ? 0.20 : 0.12) : Palette.innerWell, in: Circle())
                .overlay { Circle().strokeBorder(isOn ? Palette.accent.opacity(scheme == .dark ? 0.38 : 0.26) : .clear, lineWidth: 0.8) }
                .contentTransition(replaceSymbol ? .symbolEffect(.replace) : .identity)
                .animation(reduceMotion ? nil : Motion.snappy, value: isOn)
                .frame(width: 34, height: 36).contentShape(Circle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
        .hoverEffect(.highlight).help(help)
        .accessibilityLabel(a11y).accessibilityAddTraits(isOn ? .isSelected : []).accessibilityIdentifier(id)
    }

    private var themeAndFooterRow: some View {
        let strip = HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(PosterTheme.allCases) { finish in
                    let selected = theme == finish
                    Button {
                        TactileEngine.shared.faderDetent()
                        withAnimation(reduceMotion ? nil : Motion.fluid) { theme = finish }
                    } label: {
                        Circle().fill(finish.swatchColor).frame(width: 24, height: 24)
                            .overlay { Circle().strokeBorder(finish.isLight ? .black.opacity(0.16) : .white.opacity(0.24), lineWidth: 0.8) }
                            .padding(2.5)
                            .overlay { if selected { Circle().strokeBorder(Palette.accent, lineWidth: 2) } }
                            .frame(width: 34, height: 36).contentShape(Circle())
                    }
                    .buttonStyle(.plain).hoverEffect(.highlight)
                    .accessibilityLabel(finish.localizedTitle)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("poster-theme-\(finish.rawValue)")
                }
            }

            Rectangle().fill(Palette.muted.opacity(0.22)).frame(width: 0.75, height: 18)

            HStack(spacing: 4) {
                posterOptionToggle(icon: showScopeMeta ? "tag.fill" : "tag", iconSize: 12.5, isOn: showScopeMeta, replaceSymbol: true, help: L10n.tr("poster.scope_meta_toggle"), a11y: L10n.tr("poster.scope_meta_a11y"), id: "poster-scope-meta-toggle") {
                    TactileEngine.shared.faderDetent()
                    withAnimation(reduceMotion ? nil : Motion.snappy) { showScopeMeta.toggle() }
                }
                posterOptionToggle(icon: "qrcode", iconSize: 13, isOn: showBrandFooter, replaceSymbol: false, help: L10n.tr("poster.brand_footer_toggle"), a11y: L10n.tr("poster.brand_footer_a11y"), id: "poster-brand-footer-toggle") {
                    TactileEngine.shared.faderDetent()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.94)) { showBrandFooter.toggle() }
                }
            }
        }
        return ViewThatFits(in: .horizontal) {
            strip
            ScrollView(.horizontal, showsIndicators: false) { strip }
        }
    }

    private var emptyStateView: some View {
        SculptedBentoCard(padding: 24, cornerRadius: 28) {
            ContentUnavailableView {
                Label(L10n.tr("empty.title"), systemImage: "waveform")
            } description: { Text(L10n.tr("empty.desc")) } actions: {
                AdaptiveGlassContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        if isSingleDevice {
                            Button(L10n.tr("empty.show_all_devices")) { resetFilter(resetRange: false) }
                                .adaptiveGlassButtonStyle(prominent: true).tint(Palette.accent).buttonBorderShape(.capsule)
                        }
                        Button(L10n.tr("empty.reset_history")) { resetFilter(resetRange: true) }
                            .adaptiveGlassButtonStyle().buttonBorderShape(.capsule)
                    }
                }
            }
        }
        .frame(maxWidth: 400)
    }

    private func resetFilter(resetRange: Bool) {
        TactileEngine.shared.lockConfirm()
        hasChangedFilter = true
        selectedDeviceID = "all"
        if resetRange { posterRange = .all }
    }

    @ViewBuilder
    private func posterDeck(maxWidth: CGFloat, maxHeight: CGFloat, hPad: CGFloat, vPad: CGFloat, isLandscape: Bool) -> some View {
        let noMotion = reduceMotion
        let deck = ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(availableStyles) { cardStyle in
                    let page = VStack {
                        PosterArtboardPreview(maxWidth: maxWidth, maxHeight: maxHeight, theme: theme, reduceMotion: noMotion) { canvas(for: cardStyle) }
                    }
                    .frame(maxWidth: isLandscape ? .infinity : nil, maxHeight: isLandscape ? .infinity : nil)
                    .padding(.horizontal, hPad).padding(.vertical, vPad).containerRelativeFrame(.horizontal).id(cardStyle)
                    if isLandscape {
                        page.scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content.opacity(noMotion || phase.isIdentity ? 1.0 : 0.42).scaleEffect(noMotion || phase.isIdentity ? 1.0 : 0.94)
                        }
                    } else { page }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging).scrollPosition(id: $scrolledStyle)
        .opacity(isRecomputing ? 0.55 : 1.0).animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isRecomputing)

        if isLandscape {
            deck.mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.06), .init(color: .black, location: 0.94), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
            }
        } else { deck.scrollClipDisabled() }
    }

    var body: some View {
        let readyImage = isSnapshotUpToDate ? renderedImage : nil

        NavigationStack {
            GeometryReader { geo in
                let isLandscape = geo.size.width > geo.size.height
                let isCompactLandscape = isLandscape && geo.size.height < 520
                let isCompactPortrait = !isLandscape && geo.size.height < 700
                let useSideBySide = (geo.size.width >= 680 || (isLandscape && geo.size.width >= 560)) && !typeSize.isAccessibilitySize

                if useSideBySide {
                    let hPad: CGFloat = isCompactLandscape ? 16 : 28, vPad: CGFloat = isCompactLandscape ? 8 : 16
                    let colGap: CGFloat = isCompactLandscape ? 16 : 28, containerW = min(geo.size.width, 1080)
                    let controlsW = isCompactLandscape ? min(326, max(258, containerW * 0.45)) : min(384, max(310, containerW * 0.42))
                    let posterMaxW = min(390, max(200, max(210, containerW - hPad * 2 - colGap - controlsW) - 36))
                    let posterMaxH = max(200, geo.size.height - vPad * 2 - 28)

                    HStack(alignment: .center, spacing: colGap) {
                        Group {
                            if report.seconds > 0 {
                                posterDeck(maxWidth: posterMaxW, maxHeight: posterMaxH, hPad: 18, vPad: 14, isLandscape: true)
                            } else {
                                emptyStateView
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        ScrollView(.vertical, showsIndicators: false) {
                            VStack {
                                SculptedBentoCard(padding: isCompactLandscape ? 14 : 22, cornerRadius: isCompactLandscape ? 24 : 28, spacing: isCompactLandscape ? 11 : 18) {
                                    if !samples.isEmpty {
                                        filterPills
                                        EditorialRule()
                                    }
                                    if report.seconds > 0 {
                                        styleSelector.frame(maxWidth: .infinity, alignment: .leading)
                                        VStack(alignment: .leading, spacing: isCompactLandscape ? 4 : 8) {
                                            Text(theme.localizedTitle).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                                            themeAndFooterRow
                                        }
                                        EditorialRule()
                                        posterActionButtons(readyImage: readyImage, compact: isCompactLandscape)
                                    }
                                }
                                .frame(maxWidth: controlsW)
                            }
                            .frame(maxWidth: .infinity, minHeight: max(0, geo.size.height - vPad * 2), alignment: .center)
                            .padding(.vertical, 4)
                        }
                        .scrollBounceBehavior(.basedOnSize).frame(width: controlsW)
                    }
                    .padding(.horizontal, hPad).padding(.vertical, vPad)
                    .frame(maxWidth: 1080, maxHeight: .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let scrollViewportH = max(240, geo.size.height - (samples.isEmpty ? 0 : 54) - (report.seconds > 0 ? 76 : 0))
                    let controlsReserve: CGFloat = report.seconds > 0 ? (isCompactPortrait ? 94 : 104) : 0
                    let posterMaxW = min(390, max(250, geo.size.width - (isCompactPortrait ? 32 : 40)))
                    let posterMaxH: CGFloat = typeSize.isAccessibilitySize ? 540 : max(260, min(560, scrollViewportH - controlsReserve - 20))

                    VStack(spacing: 0) {
                        filterPills.padding(.horizontal, 16).padding(.vertical, isCompactPortrait ? 4 : 6)

                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 0) {
                                if report.seconds > 0 {
                                    posterDeck(maxWidth: posterMaxW, maxHeight: posterMaxH, hPad: isCompactPortrait ? 16 : 20, vPad: isCompactPortrait ? 8 : 12, isLandscape: false)
                                    VStack(spacing: isCompactPortrait ? 6 : 8) {
                                        styleSelector
                                        themeAndFooterRow
                                    }
                                    .padding(.horizontal, 16).padding(.top, isCompactPortrait ? 4 : 6).padding(.bottom, isCompactPortrait ? 8 : 10)
                                } else {
                                    emptyStateView.padding(.horizontal, 22).padding(.vertical, 24)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: scrollViewportH, alignment: .center)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .adaptiveBottomSafeAreaBar(isVisible: report.seconds > 0) {
                        posterActionButtons(readyImage: readyImage, compact: false)
                            .padding(.horizontal, 16).padding(.vertical, isCompactPortrait ? 8 : 10).frame(maxWidth: 440)
                    }
                }
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("poster.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } }
            }
        }
        .presentationDetents([.large]).presentationSizing(.page).presentationCornerRadius(34)
        .alert(L10n.tr("poster.photo_denied_title"), isPresented: $showPhotoPermissionAlert) {
            Button(L10n.tr("poster.photo_open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button(L10n.tr("common.cancel"), role: .cancel) {}
        } message: { Text(L10n.tr("poster.photo_denied_msg")) }
        .sheet(isPresented: $showCustomDate) {
            CustomDateSheet(customStart: $posterCustomStart, customEnd: $posterCustomEnd) {
                hasChangedFilter = true
                posterRange = .custom
            }
        }
        .onAppear { activeAppIcon = .from(alternateIconName: UIApplication.shared.alternateIconName) }
        .onChange(of: scrolledStyle) { _, _ in
            TactileEngine.shared.faderDetent()
            saveFeedback = .idle
        }
        .onChange(of: "\(theme.rawValue)-\(showBrandFooter)-\(showScopeMeta)") { _, _ in saveFeedback = .idle }
        .task(id: filterTaskKey) { if hasChangedFilter, !samples.isEmpty { await recomputeForSelectedFilter() } }
        .task(id: renderTaskKey) {
            if isSnapshotUpToDate && report.seconds > 0 {
                if renderedImage != nil {
                    try? await Task.sleep(for: .milliseconds(460))
                    guard !Task.isCancelled else { return }
                }
                renderPoster()
            } else {
                renderedImage = nil
                renderedKey = ""
            }
        }
    }

    // MARK: - Export & Save Actions

    private func posterActionButton(
        icon: String, title: String, prominent: Bool, tint: Color, compact: Bool,
        disabled: Bool, id: String, animatedCopy: Bool = false, action: @escaping () -> Void
    ) -> some View {
        let iconBox: CGFloat = compact ? 15 : 16
        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).frame(width: iconBox, height: iconBox, alignment: .center)
                    .contentTransition(animatedCopy ? .symbolEffect(.replace) : .identity)
                Text(title).lineLimit(1).minimumScaleFactor(0.85)
                    .contentTransition(animatedCopy ? .opacity : .identity)
            }
            .font((compact ? Font.footnote : Font.subheadline).weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: compact ? 28 : 38)
        }
        .adaptiveGlassButtonStyle(prominent: prominent).tint(tint).buttonBorderShape(.capsule)
        .disabled(disabled).accessibilityIdentifier(id)
    }

    private func posterActionButtons(readyImage: UIImage?, compact: Bool) -> some View {
        AdaptiveGlassContainer(spacing: compact ? 8 : 10) {
            HStack(spacing: compact ? 8 : 10) {
                posterActionButton(
                    icon: saveFeedback == .saved ? "checkmark" : "square.and.arrow.down",
                    title: saveFeedback == .saved ? L10n.tr("poster.saved_btn") : L10n.tr("poster.save_btn"),
                    prominent: false, tint: saveFeedback == .saved ? Palette.teal : .primary, compact: compact,
                    disabled: readyImage == nil || saveFeedback == .saving, id: "poster-save-button", animatedCopy: true
                ) { if let image = exportReadyImage() { savePosterToPhotos(image) } }

                posterActionButton(
                    icon: "square.and.arrow.up", title: L10n.tr("poster.share_btn"),
                    prominent: true, tint: Palette.accent, compact: compact,
                    disabled: readyImage == nil, id: "poster-share-button"
                ) {
                    guard let image = exportReadyImage() else { return }
                    TactileEngine.shared.faderDetent()
                    presentSystemShareSheet(image: image)
                }
            }
        }
        .opacity(readyImage != nil ? 1 : 0.45)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: readyImage != nil)
    }

    private func savePosterToPhotos(_ image: UIImage) {
        guard saveFeedback != .saving else { return }
        TactileEngine.shared.faderDetent()
        saveFeedback = .saving
        Task { @MainActor in
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            do {
                guard status == .authorized || status == .limited else { throw CancellationError() }
                try await PHPhotoLibrary.shared().performChanges { PHAssetChangeRequest.creationRequestForAsset(from: image) }
                TactileEngine.shared.lockConfirm()
                withAnimation(reduceMotion ? nil : Motion.snappy) { saveFeedback = .saved }
                try? await Task.sleep(for: .seconds(2.4))
                if !Task.isCancelled && saveFeedback == .saved { withAnimation(reduceMotion ? nil : Motion.fluid) { saveFeedback = .idle } }
            } catch {
                saveFeedback = .idle
                showPhotoPermissionAlert = true
            }
        }
    }

    private func recomputeForSelectedFilter() async {
        let expectedKey = filterTaskKey
        recomputeGeneration += 1
        let gen = recomputeGeneration
        isRecomputing = true
        renderedImage = nil
        defer { if recomputeGeneration == gen { isRecomputing = false } }

        let allSamples = samples, headphones = allHeadphones, range = posterRange
        let custom = range == .custom ? min(posterCustomStart, posterCustomEnd)...max(posterCustomStart, posterCustomEnd) : nil
        let target = selectedDeviceID, cal = calendar, day = cal.startOfDay(for: .now), fallbackTop = initialTopDevice

        let worker = Task.detached(priority: .userInitiated) {
            let allRes = ListeningReport.analyze(allSamples, range: range, device: "all", today: day, calendar: cal, custom: custom)
            let activeRep = target == "all" ? allRes.report : ListeningReport.make(allSamples, range: range, device: target, today: day, calendar: cal, custom: custom)
            let totals = DeviceListeningTotal.buildAll(from: allRes.devices, allHeadphones: headphones) { allRes.report.deviceSummaries[$0] }
            let resolvedTop = target == "all" ? totals.first : (totals.first { $0.id == target } ?? fallbackTop)
            let periodStr: String = {
                guard let s = activeRep.days.first?.date, let e = activeRep.days.last?.date else { return range.label }
                return s == e ? L10n.dateYMD(s) : L10n.intervalYMAbbrD(s, e)
            }()
            return PosterSnapshot(
                report: activeRep, signature: ListeningSignature(report: activeRep), persona: AcousticPersona(report: activeRep),
                highlights: ListeningHighlights(report: activeRep, devices: totals, allHeadphones: headphones, calendar: cal, duration: L10n.duration),
                topDevice: resolvedTop, devices: totals, periodLabel: periodStr
            )
        }

        let newSnap = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        guard !Task.isCancelled, recomputeGeneration == gen else { return }
        snap = newSnap
        completedFilterKey = expectedKey
        dataRevision += 1
        if let cur = scrolledStyle, !availableStyles.contains(cur) { scrolledStyle = availableStyles.first ?? .summary }
    }

    @MainActor
    private func exportReadyImage() -> UIImage? {
        guard isSnapshotUpToDate, report.seconds > 0 else { return nil }
        if renderedKey == renderTaskKey, let image = renderedImage { return image }
        renderPoster()
        return renderedImage
    }

    @MainActor
    private func renderPoster() {
        let key = renderTaskKey
        let renderer = ImageRenderer(
            content: canvas(for: activeStyle, forExport: true)
                .environment(\.colorScheme, theme.isLight ? .light : .dark).environment(\.calendar, calendar)
                .environment(\.locale, locale).environment(\.layoutDirection, layoutDirection)
                .environment(\.dynamicTypeSize, .large).frame(width: 390).fixedSize(horizontal: false, vertical: true)
        )
        renderer.scale = 3.0
        renderer.isOpaque = true
        if let image = renderer.cgImage.map({ UIImage(cgImage: $0, scale: renderer.scale, orientation: .up) }) ?? renderer.uiImage {
            renderedImage = image
            renderedKey = key
        }
    }

    @ViewBuilder
    private func canvas(for cardStyle: PosterStyle, forExport: Bool = false) -> some View {
        switch cardStyle {
        case .summary: summaryPosterCanvas(forExport: forExport)
        case .awards: awardsPosterCanvas(forExport: forExport)
        case .dna: dnaPosterCanvas(forExport: forExport)
        case .yearwall: yearWallPosterCanvas(forExport: forExport)
        case .minimal: minimalEditorialCanvas(forExport: forExport)
        }
    }

    private func funEquivalentLine(_ seconds: Double) -> String {
        let albums = max(1, Int(round(seconds / 2400.0))), totalHours = Int(seconds / 3600)
        if totalHours >= 48 { return L10n.fmt("poster.fun.days_albums_fmt", totalHours / 24, albums.formatted()) }
        if seconds >= 2400 { return L10n.fmt("poster.fun.albums_fmt", albums.formatted()) }
        return L10n.fmt("poster.span_summary_fmt", report.insights.activeDays, L10n.sessions(report.sessions))
    }

    // MARK: - Shared Poster Shell & Primitives

    private func posterShell<Content: View>(
        kicker: String = L10n.tr("poster.kicker.archive"), kickerAccent: Bool = false, meta: String,
        glowCenter: UnitPoint, glowRadius: CGFloat, glowLight: Double = 0.14, glowDark: Double,
        spacing: CGFloat = 18, alignment: HorizontalAlignment = .leading,
        padding: CGFloat = 24, colophonGap: CGFloat = 20, forExport: Bool,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? glowLight : glowDark), .clear],
                center: glowCenter, startRadius: kickerAccent ? 10 : 8, endRadius: glowRadius
            )
            VStack(alignment: alignment, spacing: 0) {
                VStack(alignment: alignment, spacing: spacing) {
                    HStack(alignment: kickerAccent ? .center : .firstTextBaseline) {
                        Text(kicker).font(.caption2.weight(.semibold)).tracking(kickerAccent ? 0.8 : 0.6)
                            .foregroundStyle(kickerAccent ? theme.accent : theme.secondaryInk)
                        Spacer()
                        if showScopeMeta {
                            Text(meta).font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(theme.secondaryInk)
                                .lineLimit(1).minimumScaleFactor(0.75).transition(.opacity)
                        }
                    }
                    content()
                }
                posterBrandColophon(topGap: colophonGap, forExport: forExport)
            }
            .padding(padding)
        }
        .frame(maxWidth: .infinity)
    }

    private func posterHourlyBars(height: CGFloat, minHeight: CGFloat, spacing: CGFloat, baseOpacity: Double, slopeOpacity: Double) -> some View {
        let maxHour = max(signature.hours.max() ?? 1, 1)
        return HStack(alignment: .bottom, spacing: spacing) {
            ForEach(0..<24, id: \.self) { h in
                let ratio = signature.hours[h] / maxHour
                let isPeak = h == signature.peakHour && ratio > 0
                Capsule()
                    .fill(isPeak ? theme.accent : theme.primaryInk.opacity(ratio > 0 ? baseOpacity + slopeOpacity * ratio : 0.10))
                    .frame(maxWidth: .infinity).frame(height: max(minHeight, height * ratio))
            }
        }
        .frame(height: height, alignment: .bottom)
    }

    private func posterDeviceRow(_ label: String, name: String, metric: String?) -> some View {
        HStack {
            Text(label).font(.caption2).foregroundStyle(theme.secondaryInk)
            Spacer()
            HStack(spacing: 0) {
                Text(name)
                if let metric { Text(verbatim: " · \(metric)").fixedSize(horizontal: true, vertical: false) }
            }
            .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1)
            .accessibilityElement(children: .combine)
        }
    }

    private func posterTagPill(_ text: String, fg: Color, bg: Color) -> some View {
        Text(text).font(.system(size: 10, weight: .semibold)).foregroundStyle(fg)
            .padding(.horizontal, 8).padding(.vertical, 3.5).background(bg, in: Capsule()).lineLimit(1)
    }

    // MARK: - Edition 1: Signature Summary Card

    private func summaryPosterCanvas(forExport: Bool) -> some View {
        let days = report.insights.activeDays
        let dailyVal = days > 1 ? duration(report.insights.activeDayAverage) : duration(report.seconds)
        let meta = [snap.periodLabel, deviceLabel].filter { !$0.isEmpty }.joined(separator: " · ")

        return posterShell(meta: meta, glowCenter: UnitPoint(x: 0.25, y: 0.22), glowRadius: 220, glowDark: 0.26, forExport: forExport) {
            HStack(alignment: .center, spacing: 14) {
                HardwareProductView(kind: snap.topDevice?.headphone.visualKind ?? .studioOverEar, assetName: snap.topDevice?.headphone.productAssetName, size: 116, synchronous: true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(persona.title).font(.caption.weight(.semibold)).foregroundStyle(theme.accent)
                        .lineLimit(1).minimumScaleFactor(0.78).padding(.horizontal, 8).padding(.vertical, 3)
                        .background(theme.accent.opacity(theme.isLight ? 0.12 : 0.22), in: Capsule())
                    Text(duration(report.seconds)).font(.system(size: 30, weight: .bold, design: .rounded))
                        .tracking(-0.7).monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.75)
                    Text(funEquivalentLine(report.seconds)).font(.caption).monospacedDigit()
                        .foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.84)
                }
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                posterHourlyBars(height: 38, minHeight: 4, spacing: 3, baseOpacity: 0.24, slopeOpacity: 0.50)
                HStack {
                    ForEach(["00", "06", "12", "18", "24"], id: \.self) { mark in
                        if mark != "00" { Spacer() }
                        Text(mark)
                    }
                }
                .font(.system(size: 9, weight: .medium)).monospacedDigit().foregroundStyle(theme.secondaryInk)
            }

            HStack(spacing: 10) {
                posterTile(days > 1 ? L10n.tr("bento.daily_avg") : L10n.tr("gear.detail.total"), value: dailyVal)
                posterTile(L10n.tr("gear.peak_hour"), value: signature.hourRange(signature.peakHour))
                posterTile(L10n.tr("bento.longest_streak"), value: L10n.days(report.insights.longestStreak))
            }

            if let top = snap.topDevice {
                let totalDevSec = snap.devices.reduce(0) { $0 + $1.seconds }
                let topShare = L10n.sharePercent(totalDevSec > 0 ? top.seconds / totalDevSec : 0)
                let mostFreq = snap.devices.max(by: { ($0.sessions, $0.activeDays) < ($1.sessions, $1.activeDays) })
                let resolvedName = top.headphone.disambiguatedName(among: allHeadphones)
                let suffix = top.headphone.modelCode.flatMap { !$0.isEmpty && !resolvedName.localizedCaseInsensitiveContains($0) ? " · \($0)" : nil } ?? ""

                VStack(spacing: 7) {
                    posterDeviceRow(
                        isSingleDevice ? L10n.tr("poster.featured_gear") : L10n.tr("poster.lead_gear"),
                        name: isSingleDevice ? resolvedName + suffix : resolvedName,
                        metric: isSingleDevice ? nil : topShare
                    )
                    if !isSingleDevice, let freq = mostFreq, freq.id != top.id, freq.sessions > 0 {
                        posterDeviceRow(L10n.tr("highlights.award.most_frequent"), name: freq.headphone.disambiguatedName(among: allHeadphones), metric: L10n.sessions(freq.sessions))
                    }
                }
            }
        }
    }

    // MARK: - Edition 2: Headphone Awards Poster

    private func awardsPosterCanvas(forExport: Bool) -> some View {
        let h = snap.highlights
        return posterShell(meta: snap.periodLabel, glowCenter: UnitPoint(x: 0.78, y: 0.14), glowRadius: 240, glowDark: 0.28, spacing: 16, colophonGap: 18, forExport: forExport) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.tr("poster.awards_headline")).font(.system(size: 24, weight: .bold, design: .rounded))
                    .tracking(-0.5).foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.75)
                Text(L10n.fmt("poster.awards_subtitle_fmt", duration(report.seconds), snap.devices.count))
                    .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.8)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                if h.awards.count >= 2 {
                    ForEach(h.awards.prefix(4)) { posterAwardTile($0) }
                } else {
                    if let only = snap.devices.first {
                        posterSimpleAwardTile(icon: "crown.fill", label: L10n.tr("poster.lead_gear"), value: only.headphone.localizedName, sub: duration(only.seconds))
                    }
                    if let peak = report.insights.peak {
                        posterSimpleAwardTile(icon: "flame.fill", label: L10n.tr("rhythm.peak_day"), value: duration(peak.seconds), sub: L10n.dateYMAbbrD(peak.date))
                    }
                    posterSimpleAwardTile(icon: "timer", label: L10n.tr("rhythm.longest_session"), value: duration(report.longest), sub: L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds)))
                    posterSimpleAwardTile(icon: "calendar", label: L10n.tr("bento.longest_streak"), value: L10n.days(report.insights.longestStreak), sub: L10n.fmt("hero.active_days_fmt", report.insights.activeDays))
                }
            }

            if !h.facts.isEmpty {
                VStack(spacing: 8) {
                    ForEach(h.facts.prefix(2)) { fact in
                        HStack(spacing: 8) {
                            Image(systemName: fact.icon).font(.caption2.weight(.bold)).foregroundStyle(theme.accent).frame(width: 18)
                            Text(fact.title).font(.caption2).foregroundStyle(theme.secondaryInk)
                            Spacer(minLength: 6)
                            Text("\(fact.value) · \(fact.detail)").font(.caption2.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            posterHourlyBars(height: 22, minHeight: 3, spacing: 2.5, baseOpacity: 0.22, slopeOpacity: 0.45)
        }
    }

    // MARK: - Edition 3: Listening DNA Poster

    private func dnaPosterCanvas(forExport: Bool) -> some View {
        let h = snap.highlights
        let favDay = h.facts.first { $0.id == "favoriteWeekday" }, peakMonth = h.facts.first { $0.id == "peakMonth" }
        let activeRate = L10n.sharePercent(report.insights.activeDayRatio, maxFractionDigits: 0)

        return posterShell(meta: snap.periodLabel, glowCenter: UnitPoint(x: 0.80, y: 0.24), glowRadius: 210, glowLight: 0.10, glowDark: 0.22, spacing: 11, padding: 20, colophonGap: 13, forExport: forExport) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: persona.symbol).font(.system(size: 10, weight: .bold)).foregroundStyle(theme.accent)
                        Text(L10n.tr("poster.dna.kicker")).font(.caption2.weight(.semibold)).foregroundStyle(theme.accent).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Text(persona.title).font(.system(size: 23, weight: .bold, design: .rounded)).tracking(-0.5)
                        .foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.72)
                    Text(persona.code).font(.caption2.weight(.semibold)).foregroundStyle(theme.accent).lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 9).padding(.vertical, 3).background(theme.accent.opacity(theme.isLight ? 0.12 : 0.20), in: Capsule())
                    Text(ReportLocalizationCache.usesCJKPunctuation ? "「\(persona.motto)」" : "“\(persona.motto)”")
                        .font(.caption2.weight(.medium)).foregroundStyle(theme.secondaryInk).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 1)
                }
                Spacer(minLength: 4)
                miniSonicDial.frame(width: 90, height: 90)
            }

            PosterWrapFlow(horizontalSpacing: 5, verticalSpacing: 5) {
                ForEach(Array(persona.tags.prefix(3)), id: \.self) { posterTagPill($0, fg: theme.primaryInk.opacity(0.88), bg: theme.tileFill) }
                if let styleTag = h.rhythmStyleTag { posterTagPill(styleTag, fg: theme.warmAccent, bg: theme.warmAccent.opacity(theme.isLight ? 0.12 : 0.18)) }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 8) {
                ForEach(persona.axes) { BipolarTraitAxisRow(axis: $0, compact: true, primaryInk: theme.primaryInk, secondaryInk: theme.secondaryInk, trackColor: theme.rule, accentColor: theme.accent) }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                if let favDay { posterSimpleAwardTile(icon: "calendar.badge.clock", label: favDay.title, value: favDay.value, sub: favDay.detail) }
                if let peak = report.insights.peak { posterSimpleAwardTile(icon: "crown.fill", label: L10n.tr("rhythm.peak_day"), value: duration(peak.seconds), sub: L10n.dateYMAbbrD(peak.date)) }
                if let peakMonth {
                    posterSimpleAwardTile(icon: "sparkles", label: peakMonth.title, value: peakMonth.value, sub: peakMonth.detail)
                } else {
                    posterSimpleAwardTile(icon: "timer", label: L10n.tr("rhythm.longest_session"), value: duration(report.longest), sub: L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds)))
                }
                posterSimpleAwardTile(icon: "flame.fill", label: L10n.tr("poster.dna.attendance"), value: activeRate, sub: L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak)))
            }

            HStack(spacing: 8) {
                Image(systemName: "waveform").font(.caption.weight(.bold)).foregroundStyle(theme.accent)
                Text(persona.narrative(duration: duration)).font(.caption2.weight(.medium)).monospacedDigit()
                    .foregroundStyle(theme.primaryInk).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 11).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Edition 4: Annual Contribution Wall Poster

    private func yearWallPosterCanvas(forExport: Bool) -> some View {
        let recent = Array(report.days.suffix(182)), isSliced = recent.count < report.days.count
        let sliceInsights = isSliced ? ListeningInsights(days: recent) : report.insights
        let sliceSeconds = isSliced ? recent.reduce(0) { $0 + $1.seconds } : report.seconds
        let nonZero = recent.map(\.seconds).filter { $0 > 0 }.sorted()
        let q = nonZero.isEmpty ? [900.0, 2700.0, 5400.0] : [nonZero[nonZero.count / 4], nonZero[nonZero.count / 2], nonZero[(nonZero.count * 3) / 4]]
        let activeCount = nonZero.count
        let leadingPad = recent.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        let padded: [ListeningDay?] = Array(repeating: nil, count: leadingPad) + recent.map { Optional($0) }
        let weekCount = max(1, Int(ceil(Double(padded.count) / 7.0)))
        let rate = L10n.sharePercent(recent.isEmpty ? 0 : Double(activeCount) / Double(recent.count), maxFractionDigits: 0)
        let endsToday = recent.last.map { calendar.isDate($0.date, inSameDayAs: .now) } ?? false
        let slicePeriodLabel = isSliced ? dateRangeLabel(recent.first?.date, recent.last?.date, fallback: snap.periodLabel) : snap.periodLabel

        return posterShell(meta: deviceLabel, glowCenter: UnitPoint(x: 0.2, y: 0.8), glowRadius: 230, glowDark: 0.24, forExport: forExport) {
            VStack(alignment: .leading, spacing: 4) {
                Text((recent.count >= 150 && endsToday)
                    ? L10n.fmt("poster.yearwall.headline_fmt", activeCount, recent.count)
                    : L10n.fmt("heatmap.active_of_total_fmt", activeCount, recent.count))
                    .font(.system(size: 25, weight: .bold, design: .rounded)).tracking(-0.5).monospacedDigit()
                    .foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.72)
                Text("\(duration(sliceSeconds)) · \(L10n.fmt("rhythm.active_rate_fmt", rate)) · \(L10n.fmt("bento.best_streak_fmt", L10n.days(sliceInsights.longestStreak)))")
                    .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.8)
            }

            Canvas { ctx, size in
                guard size.width > 4, size.height > 4 else { return }
                let gap: CGFloat = 2.6
                let side = min((size.width - gap * CGFloat(weekCount - 1)) / CGFloat(weekCount), (size.height - gap * 6.0) / 7.0)
                guard side > 0 else { return }
                let cornerR = min(max(2.2, side * 0.28), side * 0.5)
                let startX = (size.width - (side * CGFloat(weekCount) + gap * CGFloat(weekCount - 1))) / 2.0
                for w in 0..<weekCount {
                    for r in 0..<7 {
                        let idx = w * 7 + r
                        guard padded.indices.contains(idx), let day = padded[idx] else { continue }
                        let lvl = day.seconds <= 0 ? 0 : (q.firstIndex { day.seconds <= $0 }.map { $0 + 1 } ?? 4)
                        ctx.fill(Path(roundedRect: CGRect(x: startX + CGFloat(w) * (side + gap), y: CGFloat(r) * (side + gap), width: side, height: side), cornerRadius: cornerR), with: .color(theme.heatmapColor(level: lvl)))
                    }
                }
            }
            .frame(height: 98).padding(.vertical, 8).padding(.horizontal, 10)
            .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            HStack(spacing: 10) {
                posterTile(L10n.tr("bento.daily_avg"), value: duration(sliceInsights.activeDayAverage))
                if let peak = sliceInsights.peak { posterTile(L10n.tr("rhythm.peak_day"), value: duration(peak.seconds)) }
                if isSliced { posterTile(L10n.tr("bento.longest_streak"), value: L10n.days(sliceInsights.longestStreak)) }
                else { posterTile(L10n.tr("rhythm.total_sessions"), value: L10n.sessions(report.sessions)) }
            }

            HStack(spacing: 4) {
                if showScopeMeta {
                    Text(slicePeriodLabel).font(.caption2).monospacedDigit().foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.75).transition(.opacity)
                }
                Spacer()
                Text(L10n.tr("common.less")).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                ForEach(0..<5, id: \.self) { RoundedRectangle(cornerRadius: 2.2).fill(theme.heatmapColor(level: $0)).frame(width: 9, height: 9) }
                Text(L10n.tr("common.more")).lineLimit(1).fixedSize(horizontal: true, vertical: false)
            }
            .font(.system(size: 9.5)).foregroundStyle(theme.secondaryInk)
        }
    }

    // MARK: - Edition 5: Editorial Minimalist Poster

    private func minimalEditorialCanvas(forExport: Bool) -> some View {
        let totalHours = Int(report.seconds / 3600)
        let bigDisplay = totalHours >= 1 ? "\(totalHours.formatted())h" : duration(report.seconds)

        return posterShell(
            kicker: L10n.tr("poster.minimal.caption"), kickerAccent: true, meta: snap.periodLabel,
            glowCenter: UnitPoint(x: 0.5, y: 0.44), glowRadius: 210, glowLight: 0.16, glowDark: 0.30,
            alignment: .center, forExport: forExport
        ) {
            ZStack {
                Text(bigDisplay).font(.system(size: 92, weight: .black, design: .rounded)).tracking(-3.0).monospacedDigit()
                    .foregroundStyle(theme.primaryInk.opacity(theme.isLight ? 0.08 : 0.11)).lineLimit(1).minimumScaleFactor(0.55)
                HardwareProductView(kind: snap.topDevice?.headphone.visualKind ?? .studioOverEar, assetName: snap.topDevice?.headphone.productAssetName, size: 156, synchronous: true)
            }
            .frame(height: 178)

            VStack(spacing: 5) {
                Text(duration(report.seconds)).font(.system(size: 32, weight: .bold, design: .rounded)).tracking(-0.8)
                    .monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.75)
                Text("\(persona.title) · \(L10n.fmt("hero.active_days_fmt", report.insights.activeDays))")
                    .font(.subheadline.weight(.medium)).foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.78)
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snap.topDevice?.headphone.localizedName ?? deviceLabel).font(.caption.weight(.bold)).foregroundStyle(theme.primaryInk)
                        .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.80).truncationMode(.tail)
                    Text(isSingleDevice ? L10n.tr("poster.featured_gear") : L10n.tr("poster.lead_gear")).font(.caption2).foregroundStyle(theme.secondaryInk)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(signature.hourRange(signature.peakHour)).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(theme.accent).fixedSize()
                    Text(L10n.tr("gear.peak_hour")).font(.caption2).foregroundStyle(theme.secondaryInk).fixedSize()
                }
                .layoutPriority(1)
            }
        }
    }

    // MARK: - Editorial Hairline Brand Colophon & Shared Poster Tiles

    @ViewBuilder
    private func posterBrandColophon(topGap: CGFloat, forExport: Bool) -> some View {
        let content = VStack(spacing: 12) {
            Rectangle().fill(theme.rule).frame(height: 0.6)
            HStack(alignment: .center, spacing: 10) {
                Image(activeAppIcon.previewAssetName).resizable().scaledToFill().frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(theme.isLight ? .black.opacity(0.10) : .white.opacity(0.18), lineWidth: 0.6) }
                    .shadow(color: .black.opacity(theme.isLight ? 0.08 : 0.24), radius: 3, x: 0, y: 1)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(L10n.tr("app.title")).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.primaryInk).lineLimit(1)
                    Text(L10n.tr("poster.brand.slogan")).font(.system(size: 10)).foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.80)
                }
                Spacer(minLength: 8)
                PosterAppStoreQRView(theme: theme)
            }
        }
        .padding(.top, topGap)

        if forExport {
            if showBrandFooter { content }
        } else {
            content
                .modifier(PosterSmoothCollapseModifier(progress: showBrandFooter ? 1 : 0))
                .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.94), value: showBrandFooter)
        }
    }

    private var miniSonicDial: some View {
        let maxH = max(signature.hours.max() ?? 1, 1), peakHour = signature.peakHour
        return ZStack {
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let innerR = size.width * 0.27, maxBar = size.width * 0.20
                ctx.stroke(Path { $0.addArc(center: center, radius: innerR - 4, startAngle: .zero, endAngle: .degrees(360), clockwise: false) }, with: .color(theme.rule), lineWidth: 1)
                for h in 0..<24 {
                    let angle = (Double(h) / 24.0) * .pi * 2.0 - .pi / 2.0, ratio = signature.hours[h] / maxH, len = max(3.0, maxBar * ratio)
                    let p0 = CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR)
                    let p1 = CGPoint(x: center.x + cos(angle) * (innerR + len), y: center.y + sin(angle) * (innerR + len))
                    let isPeak = h == peakHour && ratio > 0
                    let color = isPeak ? theme.accent : (ratio > 0 ? theme.accent.opacity(0.28 + 0.58 * ratio) : theme.primaryInk.opacity(0.14))
                    ctx.stroke(Path { $0.addLines([p0, p1]) }, with: .color(color), style: StrokeStyle(lineWidth: isPeak ? 3.5 : 2.3, lineCap: .round))
                }
            }
            VStack(spacing: 1) {
                Text(String(format: "%02d:00", peakHour)).font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(theme.primaryInk)
                Text(L10n.tr("common.peak")).font(.system(size: 8.5, weight: .semibold)).foregroundStyle(theme.accent)
            }
        }
    }

    private func posterAwardShell<Content: View>(icon: String, title: String, spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(theme.accent)
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(theme.accent).lineLimit(1).minimumScaleFactor(0.75)
            }
            content()
        }
        .padding(11).frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func posterAwardTile(_ award: HeadphoneAward) -> some View {
        posterAwardShell(icon: award.icon, title: award.badgeTitle, spacing: 8) {
            HStack(spacing: 8) {
                HardwareProductView(kind: award.device.headphone.visualKind, assetName: award.device.headphone.productAssetName, size: 38, synchronous: true)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(award.deviceName).font(.caption2.weight(.semibold)).foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.70)
                    Text(award.metric).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.75)
                    Text(award.detail).font(.system(size: 10)).monospacedDigit().foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func posterSimpleAwardTile(icon: String, label: String, value: String, sub: String) -> some View {
        posterAwardShell(icon: icon, title: label, spacing: 4) {
            Text(value).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.75)
            Text(sub).font(.system(size: 10)).monospacedDigit().foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.72)
        }
    }

    private func posterTile(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundStyle(theme.secondaryInk).lineLimit(1).minimumScaleFactor(0.78)
            Text(value).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(theme.primaryInk).lineLimit(1).minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 10).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @MainActor
    private func presentSystemShareSheet(image: UIImage) {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        guard var topVC = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController else { return }
        while let presented = topVC.presentedViewController { topVC = presented }
        let activityVC = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = topVC.view
            popover.sourceRect = CGRect(x: topVC.view.bounds.midX, y: topVC.view.bounds.maxY - 64, width: 1, height: 1)
            popover.permittedArrowDirections = [.down]
        }
        topVC.present(activityVC, animated: true)
    }
}

// MARK: - Artboard Preview, Wrapping Flow, QR Code & Collapsible Footer

private struct PosterArtboardPreview<Content: View>: View {
    private static var canonicalWidth: CGFloat { 390 }
    let maxWidth, maxHeight: CGFloat
    let theme: PosterTheme
    let reduceMotion: Bool
    @ViewBuilder let content: () -> Content
    @State private var measuredHeight: CGFloat = 520

    var body: some View {
        let scale = min(1.0, max(0.38, min(maxWidth / Self.canonicalWidth, maxHeight / max(1, measuredHeight))))
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        content()
            .environment(\.colorScheme, theme.isLight ? .light : .dark).environment(\.dynamicTypeSize, .large)
            .frame(width: Self.canonicalWidth).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { h in
                if h > 100, abs(h - measuredHeight) > 0.05 { measuredHeight = h }
            }
            .clipShape(shape)
            .background { shape.fill(Palette.surface).shadow(color: .black.opacity(theme.isLight ? 0.10 : 0.34), radius: 18, x: 0, y: 8) }
            .overlay { shape.strokeBorder(theme.rule, lineWidth: 0.8) }
            .scaleEffect(scale, anchor: .center)
            .frame(width: Self.canonicalWidth * scale, height: max(1, measuredHeight) * scale)
            .animation(reduceMotion ? nil : Motion.fluid, value: theme)
    }
}

private struct PosterWrapFlow: Layout {
    var horizontalSpacing: CGFloat = 6, verticalSpacing: CGFloat = 6

    private func compute(maxWidth: CGFloat, subviews: Subviews) -> (CGSize, [(CGPoint, CGSize)]) {
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxUsedW: CGFloat = 0
        var placed: [(CGPoint, CGSize)] = []
        for subview in subviews {
            let s = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0 && x + s.width > maxWidth + 0.5 {
                x = 0
                y += rowH + verticalSpacing
                rowH = 0
            }
            placed.append((CGPoint(x: x, y: y), s))
            maxUsedW = max(maxUsedW, x + s.width)
            rowH = max(rowH, s.height)
            x += s.width + horizontalSpacing
        }
        return (CGSize(width: maxWidth.isFinite ? maxWidth : maxUsedW, height: y + rowH), placed)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        compute(maxWidth: proposal.width ?? .infinity, subviews: subviews).0
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, item) in zip(subviews, compute(maxWidth: bounds.width, subviews: subviews).1) {
            subview.place(at: CGPoint(x: bounds.minX + item.0.x, y: bounds.minY + item.0.y), anchor: .topLeading, proposal: ProposedViewSize(width: min(item.1.width, bounds.width), height: item.1.height))
        }
    }
}

private struct PosterQRMatrix: Sendable {
    let size: Int
    let modules: [Bool]
    subscript(row: Int, col: Int) -> Bool { modules[row * size + col] }

    static let appStoreURL = "https://apps.apple.com/app/id6839256369"

    static let appStore: PosterQRMatrix? = {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(appStoreURL.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let w = Int(output.extent.width.rounded()), h = Int(output.extent.height.rounded())
        guard w > 0, w == h, let cg = CIContext(options: [.useSoftwareRenderer: false]).createCGImage(output, from: output.extent) else { return nil }
        var pixels = [UInt8](repeating: 255, count: w * h)
        guard let bmp = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        bmp.interpolationQuality = .none
        bmp.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minR = h, maxR = -1, minC = w, maxC = -1
        for r in 0..<h {
            for c in 0..<w where pixels[r * w + c] < 128 {
                minR = min(minR, r)
                maxR = max(maxR, r)
                minC = min(minC, c)
                maxC = max(maxC, c)
            }
        }
        guard minR <= maxR, minC <= maxC else { return nil }
        let n = max(maxR - minR + 1, maxC - minC + 1)
        var trimmed = [Bool](repeating: false, count: n * n)
        for r in 0..<n {
            for c in 0..<n where minR + r < h && minC + c < w {
                trimmed[r * n + c] = pixels[(minR + r) * w + (minC + c)] < 128
            }
        }
        return PosterQRMatrix(size: n, modules: trimmed)
    }()
}

private struct PosterAppStoreQRView: View {
    let theme: PosterTheme

    var body: some View {
        if let matrix = PosterQRMatrix.appStore {
            let inkColor: Color = theme.isLight ? theme.primaryInk.opacity(0.86) : .white.opacity(0.88)
            Canvas { ctx, size in
                let n = matrix.size
                guard n > 0 else { return }
                let cell = min(size.width, size.height) / CGFloat(n)
                let ox = (size.width - cell * CGFloat(n)) / 2, oy = (size.height - cell * CGFloat(n)) / 2
                func isFinder(_ r: Int, _ c: Int) -> Bool { (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7) }
                for (fr, fc) in [(0, 0), (0, n - 7), (n - 7, 0)] {
                    ctx.stroke(Path(roundedRect: CGRect(x: ox + CGFloat(fc) * cell + cell * 0.5, y: oy + CGFloat(fr) * cell + cell * 0.5, width: cell * 6, height: cell * 6), cornerRadius: cell * 1.25), with: .color(inkColor), lineWidth: cell)
                    ctx.fill(Path(roundedRect: CGRect(x: ox + CGFloat(fc + 2) * cell, y: oy + CGFloat(fr + 2) * cell, width: cell * 3, height: cell * 3), cornerRadius: cell * 0.7), with: .color(inkColor))
                }
                let inset = cell * 0.05, modSide = max(0.5, cell - inset * 2), r = modSide * 0.28
                var path = Path()
                for row in 0..<n {
                    for col in 0..<n where matrix[row, col] && !isFinder(row, col) {
                        path.addRoundedRect(in: CGRect(x: ox + CGFloat(col) * cell + inset, y: oy + CGFloat(row) * cell + inset, width: modSide, height: modSide), cornerSize: CGSize(width: r, height: r))
                    }
                }
                ctx.fill(path, with: .color(inkColor))
            }
            .frame(width: 36, height: 36).accessibilityHidden(true)
        }
    }
}

private struct CollapsibleHeightLayout: Layout {
    var progress: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let sub = subviews.first else { return .zero }
        let natural = sub.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? natural.width, height: natural.height * min(max(progress, 0), 1))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let sub = subviews.first else { return }
        let natural = sub.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        sub.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: natural.height))
    }
}

private struct PosterSmoothCollapseModifier: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let clamped = min(max(progress, 0), 1)
        CollapsibleHeightLayout(progress: clamped) {
            content.opacity(Double(min(1, max(0, (clamped - 0.14) / 0.86))))
                .offset(y: (1 - clamped) * -6).scaleEffect(0.97 + 0.03 * clamped, anchor: .top)
        }
        .clipped().allowsHitTesting(clamped > 0.5)
    }
}
