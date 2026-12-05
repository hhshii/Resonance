import SwiftUI
import UIKit
import Photos
import CoreImage
import CoreImage.CIFilterBuiltins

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

    var swatchColor: Color {
        switch self {
        case .obsidian: Color(red: 0.08, green: 0.10, blue: 0.15)
        case .porcelain: Color(red: 0.94, green: 0.96, blue: 0.99)
        case .sapphire: Color(red: 0.07, green: 0.25, blue: 0.62)
        case .sunset: Color(red: 0.72, green: 0.28, blue: 0.16)
        case .titanium: Color(red: 0.34, green: 0.36, blue: 0.41)
        }
    }

    var backgroundColors: [Color] {
        switch self {
        case .porcelain: [Color(red: 0.97, green: 0.98, blue: 1.00), Color(red: 0.90, green: 0.93, blue: 0.98)]
        case .obsidian: [Color(red: 0.06, green: 0.08, blue: 0.13), Color(red: 0.02, green: 0.03, blue: 0.05)]
        case .titanium: [Color(red: 0.23, green: 0.25, blue: 0.29), Color(red: 0.12, green: 0.13, blue: 0.16)]
        case .sapphire: [Color(red: 0.05, green: 0.19, blue: 0.50), Color(red: 0.02, green: 0.08, blue: 0.24)]
        case .sunset: [Color(red: 0.28, green: 0.11, blue: 0.10), Color(red: 0.11, green: 0.05, blue: 0.07)]
        }
    }

    var primaryInk: Color { isLight ? Color(red: 0.06, green: 0.08, blue: 0.12) : Color.white }
    var secondaryInk: Color { isLight ? Color(red: 0.36, green: 0.40, blue: 0.48) : Color.white.opacity(0.68) }

    var accent: Color {
        switch self {
        case .porcelain: Color(red: 0.02, green: 0.42, blue: 0.98)
        case .sunset: Color(red: 1.0, green: 0.60, blue: 0.32)
        default: Color(red: 0.40, green: 0.74, blue: 1.0)
        }
    }

    var warmAccent: Color {
        switch self {
        case .porcelain: Color(red: 0.94, green: 0.44, blue: 0.08)
        case .sunset: Color(red: 1.0, green: 0.78, blue: 0.42)
        default: Color(red: 1.0, green: 0.62, blue: 0.26)
        }
    }

    var tileFill: Color { isLight ? Color.white.opacity(0.86) : Color.white.opacity(0.085) }
    var rule: Color { isLight ? Color.black.opacity(0.08) : Color.white.opacity(0.14) }

    func heatmapColor(level: Int) -> Color {
        if isLight {
            switch level {
            case 0: return Color.black.opacity(0.065)
            case 1: return accent.opacity(0.28)
            case 2: return accent.opacity(0.52)
            case 3: return accent.opacity(0.78)
            default: return accent
            }
        } else {
            switch level {
            case 0: return Color.white.opacity(0.085)
            case 1: return accent.opacity(0.30)
            case 2: return accent.opacity(0.54)
            case 3: return accent.opacity(0.78)
            default: return accent
            }
        }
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

struct PosterStudioSheet: View {
    let allHeadphones: [Headphones]
    let samples: [ListeningSample]
    let duration: (Double) -> String
    private let initialTopDevice: DeviceListeningTotal?
    private let fallbackDeviceLabel: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var report: ListeningReport
    @State private var signature: ListeningSignature
    @State private var persona: AcousticPersona
    @State private var highlights: ListeningHighlights
    @State private var topDevice: DeviceListeningTotal?
    @State private var devices: [DeviceListeningTotal]
    @State private var periodLabel: String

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

    private enum SaveFeedback: Equatable {
        case idle, saving, saved
    }

    init(
        report: ListeningReport,
        signature: ListeningSignature,
        persona: AcousticPersona,
        initialHighlights: ListeningHighlights? = nil,
        topDevice: DeviceListeningTotal?,
        devices: [DeviceListeningTotal],
        allHeadphones: [Headphones],
        samples: [ListeningSample],
        initialRange: ListeningRange,
        initialCustomStart: Date,
        initialCustomEnd: Date,
        targetDeviceID: String,
        periodLabel: String,
        deviceLabel: String,
        duration: @escaping (Double) -> String
    ) {
        self.allHeadphones = allHeadphones
        self.samples = samples
        self.fallbackDeviceLabel = deviceLabel
        self.duration = duration
        self.initialTopDevice = topDevice
        _report = State(initialValue: report)
        _signature = State(initialValue: signature)
        _persona = State(initialValue: persona)
        _highlights = State(initialValue: initialHighlights ?? (targetDeviceID == "all"
            ? ListeningHighlights(
                report: report,
                devices: devices,
                allHeadphones: allHeadphones,
                calendar: .current,
                duration: duration
            )
            : .empty))
        _topDevice = State(initialValue: topDevice)
        _devices = State(initialValue: devices)
        _periodLabel = State(initialValue: periodLabel)
        _selectedDeviceID = State(initialValue: targetDeviceID)
        _posterRange = State(initialValue: initialRange)
        _posterCustomStart = State(initialValue: initialCustomStart)
        _posterCustomEnd = State(initialValue: initialCustomEnd)
        let initLo = min(initialCustomStart, initialCustomEnd)
        let initHi = max(initialCustomStart, initialCustomEnd)
        _completedFilterKey = State(initialValue: "\(targetDeviceID)-\(initialRange.rawValue)-\(Int(initLo.timeIntervalSince1970))-\(Int(initHi.timeIntervalSince1970))")
    }

    private var isSingleDevice: Bool { selectedDeviceID != "all" }

    private var deviceLabel: String {
        guard isSingleDevice else { return L10n.tr("common.all_headphones") }
        if let match = allHeadphones.first(where: { $0.id == selectedDeviceID }) {
            return match.disambiguatedName(among: allHeadphones)
        }
        return topDevice?.headphone.disambiguatedName(among: allHeadphones) ?? fallbackDeviceLabel
    }

    private var shortDeviceMenuLabel: String {
        guard isSingleDevice else { return L10n.tr("common.all_headphones") }
        if let match = allHeadphones.first(where: { $0.id == selectedDeviceID }) {
            return match.shortDisambiguatedName(among: allHeadphones)
        }
        return topDevice?.headphone.name ?? fallbackDeviceLabel
    }

    private var filterTaskKey: String {
        let lo = min(posterCustomStart, posterCustomEnd)
        let hi = max(posterCustomStart, posterCustomEnd)
        return "\(selectedDeviceID)-\(posterRange.rawValue)-\(Int(lo.timeIntervalSince1970))-\(Int(hi.timeIntervalSince1970))"
    }

    private var isSnapshotUpToDate: Bool {
        completedFilterKey == filterTaskKey && !isRecomputing
    }

    private var renderTaskKey: String {
        "\(theme.rawValue)-\(activeStyle.rawValue)-\(activeAppIcon.rawValue)-\(showBrandFooter ? 1 : 0)-\(showScopeMeta ? 1 : 0)-\(completedFilterKey)-\(dataRevision)-\(isSnapshotUpToDate ? 1 : 0)"
    }

    private var availableStyles: [PosterStyle] {
        guard report.seconds > 0 else { return [.summary] }
        if isSingleDevice {
            return report.days.count >= 14 ? [.summary, .yearwall, .minimal] : [.summary, .minimal]
        }
        return report.days.count >= 14
            ? [.summary, .awards, .dna, .yearwall, .minimal]
            : [.summary, .awards, .dna, .minimal]
    }

    private var activeStyle: PosterStyle {
        guard let current = scrolledStyle, availableStyles.contains(current) else {
            return availableStyles.first ?? .summary
        }
        return current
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

    var body: some View {
        let quickRanges: [ListeningRange] = [.week, .month, .quarter, .year, .all, .custom]
        let readyImage = isSnapshotUpToDate ? renderedImage : nil

        let filterPills = Group {
            if !samples.isEmpty {
                AdaptiveGlassContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        if !allHeadphones.isEmpty {
                            Menu {
                                Button {
                                    guard selectedDeviceID != "all" else { return }
                                    TactileEngine.shared.faderDetent()
                                    hasChangedFilter = true
                                    selectedDeviceID = "all"
                                } label: {
                                    if selectedDeviceID == "all" {
                                        Label(L10n.tr("common.all_headphones"), systemImage: "checkmark")
                                    } else {
                                        Text(L10n.tr("common.all_headphones"))
                                    }
                                }
                                .accessibilityIdentifier("poster-device-all")

                                Divider()

                                ForEach(allHeadphones) { item in
                                    let label = item.disambiguatedName(among: allHeadphones)
                                    Button {
                                        guard selectedDeviceID != item.id else { return }
                                        TactileEngine.shared.faderDetent()
                                        hasChangedFilter = true
                                        selectedDeviceID = item.id
                                    } label: {
                                        if selectedDeviceID == item.id {
                                            Label(label, systemImage: "checkmark")
                                        } else {
                                            Text(label)
                                        }
                                    }
                                    .accessibilityIdentifier("poster-device-\(item.id)")
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "headphones")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Palette.accent)
                                    Text(shortDeviceMenuLabel)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .truncationMode(.tail)
                                    Image(systemName: "chevron.down")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(Palette.muted)
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .adaptiveGlassSurface(in: .capsule, interactive: true)
                                .frame(minHeight: 42)
                                .contentShape(Rectangle())
                            }
                            .tint(.primary)
                            .accessibilityLabel(L10n.tr("tab.headphones"))
                            .accessibilityIdentifier("poster-device-menu")
                        }

                        Menu {
                            ForEach(quickRanges) { item in
                                Button {
                                    TactileEngine.shared.faderDetent()
                                    if item == .custom {
                                        showCustomDate = true
                                    } else {
                                        hasChangedFilter = true
                                        posterRange = item
                                    }
                                } label: {
                                    if posterRange == item {
                                        Label(item.label, systemImage: "checkmark")
                                    } else {
                                        Text(item.label)
                                    }
                                }
                                .accessibilityIdentifier("poster-range-\(item.rawValue)")
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "calendar")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                                Text(shortRangeLabel(posterRange))
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Palette.muted)
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .adaptiveGlassSurface(in: .capsule, interactive: true)
                            .frame(minHeight: 42)
                            .contentShape(Rectangle())
                        }
                        .tint(.primary)
                        .layoutPriority(1)
                        .accessibilityLabel(L10n.tr("menu.range_title"))
                        .accessibilityIdentifier("poster-range-menu")
                    }
                }
            }
        }

        let stylePillsRow = HStack(spacing: 2) {
            ForEach(availableStyles) { item in
                let selected = activeStyle == item
                Button {
                    guard activeStyle != item else { return }
                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                        scrolledStyle = item
                    }
                } label: {
                    Text(item.localizedTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selected ? .primary : Palette.muted)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            selected
                                ? (scheme == .dark ? Color.white.opacity(0.14) : Color.white)
                                : Color.clear,
                            in: Capsule()
                        )
                        .shadow(color: selected ? Color.black.opacity(0.06) : .clear, radius: 2.5, y: 1)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityIdentifier("poster-style-\(item.rawValue)")
            }
        }
        .padding(3)
        .background(Palette.innerWell, in: Capsule())

        let styleSelector = Group {
            if availableStyles.count > 1 {
                ViewThatFits(in: .horizontal) {
                    stylePillsRow
                    ScrollView(.horizontal, showsIndicators: false) {
                        stylePillsRow
                    }
                    .clipShape(Capsule())
                }
            }
        }

        let scopeMetaToggle = Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Motion.snappy) {
                showScopeMeta.toggle()
            }
        } label: {
            Image(systemName: showScopeMeta ? "tag.fill" : "tag")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(showScopeMeta ? Palette.accent : Palette.muted)
                .frame(width: 29, height: 29)
                .background(
                    showScopeMeta
                        ? Palette.accent.opacity(scheme == .dark ? 0.20 : 0.12)
                        : Palette.innerWell,
                    in: Circle()
                )
                .overlay {
                    Circle().strokeBorder(
                        showScopeMeta ? Palette.accent.opacity(scheme == .dark ? 0.38 : 0.26) : Color.clear,
                        lineWidth: 0.8
                    )
                }
                .contentTransition(.symbolEffect(.replace))
                .animation(reduceMotion ? nil : Motion.snappy, value: showScopeMeta)
                .frame(width: 34, height: 36)
                .contentShape(Circle())
        }
        .buttonStyle(PosterPillPressStyle(reduceMotion: reduceMotion))
        .hoverEffect(.highlight)
        .help(L10n.tr("poster.scope_meta_toggle"))
        .accessibilityLabel(L10n.tr("poster.scope_meta_a11y"))
        .accessibilityAddTraits(showScopeMeta ? .isSelected : [])
        .accessibilityIdentifier("poster-scope-meta-toggle")

        let brandFooterToggle = Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Animation.spring(response: 0.42, dampingFraction: 0.94)) {
                showBrandFooter.toggle()
            }
        } label: {
            Image(systemName: "qrcode")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(showBrandFooter ? Palette.accent : Palette.muted)
                .frame(width: 29, height: 29)
                .background(
                    showBrandFooter
                        ? Palette.accent.opacity(scheme == .dark ? 0.20 : 0.12)
                        : Palette.innerWell,
                    in: Circle()
                )
                .overlay {
                    Circle().strokeBorder(
                        showBrandFooter ? Palette.accent.opacity(scheme == .dark ? 0.38 : 0.26) : Color.clear,
                        lineWidth: 0.8
                    )
                }
                .animation(reduceMotion ? nil : Motion.snappy, value: showBrandFooter)
                .frame(width: 34, height: 36)
                .contentShape(Circle())
        }
        .buttonStyle(PosterPillPressStyle(reduceMotion: reduceMotion))
        .hoverEffect(.highlight)
        .help(L10n.tr("poster.brand_footer_toggle"))
        .accessibilityLabel(L10n.tr("poster.brand_footer_a11y"))
        .accessibilityAddTraits(showBrandFooter ? .isSelected : [])
        .accessibilityIdentifier("poster-brand-footer-toggle")

        let themeSwatches = HStack(spacing: 2) {
            ForEach(PosterTheme.allCases) { finish in
                let selected = theme == finish
                Button {
                    TactileEngine.shared.faderDetent()
                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                        theme = finish
                    }
                } label: {
                    Circle()
                        .fill(finish.swatchColor)
                        .frame(width: 24, height: 24)
                        .overlay {
                            Circle().strokeBorder(
                                finish.isLight ? Color.black.opacity(0.16) : Color.white.opacity(0.24),
                                lineWidth: 0.8
                            )
                        }
                        .padding(2.5)
                        .overlay {
                            if selected {
                                Circle().strokeBorder(Palette.accent, lineWidth: 2)
                            }
                        }
                        .frame(width: 34, height: 36)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .hoverEffect(.highlight)
                .accessibilityLabel(finish.localizedTitle)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("poster-theme-\(finish.rawValue)")
            }
        }

        let posterOptionToggles = HStack(spacing: 4) {
            scopeMetaToggle
            brandFooterToggle
        }

        let themeAndFooterRow = ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                themeSwatches
                Rectangle()
                    .fill(Palette.muted.opacity(0.22))
                    .frame(width: 0.75, height: 18)
                posterOptionToggles
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    themeSwatches
                    Rectangle()
                        .fill(Palette.muted.opacity(0.22))
                        .frame(width: 0.75, height: 18)
                    posterOptionToggles
                }
            }
        }

        let emptyStateView = SculptedBentoCard(padding: 24, cornerRadius: 28) {
            ContentUnavailableView {
                Label(L10n.tr("empty.title"), systemImage: "waveform")
            } description: {
                Text(L10n.tr("empty.desc"))
            } actions: {
                AdaptiveGlassContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        if isSingleDevice {
                            Button(L10n.tr("empty.show_all_devices")) {
                                TactileEngine.shared.lockConfirm()
                                hasChangedFilter = true
                                selectedDeviceID = "all"
                            }
                            .adaptiveGlassButtonStyle(prominent: true)
                            .tint(Palette.accent)
                            .buttonBorderShape(.capsule)
                        }
                        Button(L10n.tr("empty.reset_history")) {
                            TactileEngine.shared.lockConfirm()
                            hasChangedFilter = true
                            selectedDeviceID = "all"
                            posterRange = .all
                        }
                        .adaptiveGlassButtonStyle()
                        .buttonBorderShape(.capsule)
                    }
                }
            }
        }
        .frame(maxWidth: 400)

        NavigationStack {
            GeometryReader { geo in
                let isLandscape = geo.size.width > geo.size.height
                let isCompactLandscape = isLandscape && geo.size.height < 520
                let isCompactPortrait = !isLandscape && geo.size.height < 700
                let useSideBySide = (geo.size.width >= 680 || (isLandscape && geo.size.width >= 560)) && !typeSize.isAccessibilitySize

                if useSideBySide {
                    // Keynote Studio Two-Pane Layout for iPhone Landscape, iPhone Duo & iPad
                    let hPad: CGFloat = isCompactLandscape ? 16 : 28
                    let vPad: CGFloat = isCompactLandscape ? 8 : 16
                    let colGap: CGFloat = isCompactLandscape ? 16 : 28
                    let containerW = min(geo.size.width, 1080)
                    let controlsW: CGFloat = isCompactLandscape
                        ? min(326, max(258, containerW * 0.45))
                        : min(384, max(310, containerW * 0.42))
                    let leftStageW = max(210, containerW - hPad * 2 - colGap - controlsW)
                    let posterMaxW = min(390, max(200, leftStageW - 36))
                    let posterMaxH = max(200, geo.size.height - vPad * 2 - 28)
                    let rightMinH = max(0, geo.size.height - vPad * 2)

                    HStack(alignment: .center, spacing: colGap) {
                        Group {
                            if report.seconds > 0 {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 0) {
                                        ForEach(availableStyles) { cardStyle in
                                            VStack {
                                                posterPreviewFrame(
                                                    for: cardStyle,
                                                    maxWidth: posterMaxW,
                                                    maxHeight: posterMaxH
                                                )
                                            }
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 14)
                                            .containerRelativeFrame(.horizontal)
                                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                                content
                                                    .opacity(reduceMotion || phase.isIdentity ? 1.0 : 0.42)
                                                    .scaleEffect(reduceMotion || phase.isIdentity ? 1.0 : 0.94)
                                            }
                                            .id(cardStyle)
                                        }
                                    }
                                    .scrollTargetLayout()
                                }
                                .scrollTargetBehavior(.paging)
                                .scrollPosition(id: $scrolledStyle)
                                .mask {
                                    LinearGradient(
                                        stops: [
                                            .init(color: .clear, location: 0.0),
                                            .init(color: .black, location: 0.06),
                                            .init(color: .black, location: 0.94),
                                            .init(color: .clear, location: 1.0),
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                }
                                .opacity(isRecomputing ? 0.55 : 1.0)
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isRecomputing)
                            } else {
                                emptyStateView
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        ScrollView(.vertical, showsIndicators: false) {
                            VStack {
                                SculptedBentoCard(
                                    padding: isCompactLandscape ? 14 : 22,
                                    cornerRadius: isCompactLandscape ? 24 : 28,
                                    spacing: isCompactLandscape ? 11 : 18
                                ) {
                                    if !samples.isEmpty {
                                        filterPills
                                        EditorialRule()
                                    }

                                    if report.seconds > 0 {
                                        styleSelector
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        VStack(alignment: .leading, spacing: isCompactLandscape ? 4 : 8) {
                                            Text(theme.localizedTitle)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(Palette.muted)
                                            themeAndFooterRow
                                        }

                                        EditorialRule()

                                        posterActionButtons(readyImage: readyImage, compact: isCompactLandscape)
                                    }
                                }
                                .frame(maxWidth: controlsW)
                            }
                            .frame(maxWidth: .infinity, minHeight: rightMinH, alignment: .center)
                            .padding(.vertical, 4)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                        .frame(width: controlsW)
                    }
                    .padding(.horizontal, hPad)
                    .padding(.vertical, vPad)
                    .frame(maxWidth: 1080, maxHeight: .infinity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // Adaptive Portrait Studio (iPhone SE 375×667 -> iPhone Pro Max 440×956 & Accessibility)
                    let filterChromeH: CGFloat = samples.isEmpty ? 0 : 54
                    let bottomBarReserve: CGFloat = report.seconds > 0 ? 76 : 0
                    let controlsReserve: CGFloat = report.seconds > 0 ? (isCompactPortrait ? 94 : 104) : 0
                    let scrollViewportH = max(240, geo.size.height - filterChromeH - bottomBarReserve)
                    let posterMaxW = min(390, max(250, geo.size.width - (isCompactPortrait ? 32 : 40)))
                    let posterMaxH: CGFloat = typeSize.isAccessibilitySize
                        ? 540
                        : max(260, min(560, scrollViewportH - controlsReserve - 20))

                    VStack(spacing: 0) {
                        filterPills
                            .padding(.horizontal, 16)
                            .padding(.top, isCompactPortrait ? 4 : 6)
                            .padding(.bottom, isCompactPortrait ? 4 : 6)

                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(spacing: 0) {
                                if report.seconds > 0 {
                                    // Exact-Paging Centered Poster Deck with viewport-fit artboard scaling (0pt clipping!)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        LazyHStack(spacing: 0) {
                                            ForEach(availableStyles) { cardStyle in
                                                VStack {
                                                    posterPreviewFrame(
                                                        for: cardStyle,
                                                        maxWidth: posterMaxW,
                                                        maxHeight: posterMaxH
                                                    )
                                                }
                                                .padding(.horizontal, isCompactPortrait ? 16 : 20)
                                                .padding(.vertical, isCompactPortrait ? 8 : 12)
                                                .containerRelativeFrame(.horizontal)
                                                .id(cardStyle)
                                            }
                                        }
                                        .scrollTargetLayout()
                                    }
                                    .scrollTargetBehavior(.paging)
                                    .scrollPosition(id: $scrolledStyle)
                                    .scrollClipDisabled()
                                    .opacity(isRecomputing ? 0.55 : 1.0)
                                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isRecomputing)

                                    VStack(spacing: isCompactPortrait ? 6 : 8) {
                                        styleSelector
                                        themeAndFooterRow
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.top, isCompactPortrait ? 4 : 6)
                                    .padding(.bottom, isCompactPortrait ? 8 : 10)
                                } else {
                                    emptyStateView
                                        .padding(.horizontal, 22)
                                        .padding(.vertical, 24)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: scrollViewportH, alignment: .center)
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .adaptiveBottomSafeAreaBar(isVisible: report.seconds > 0) {
                        posterActionButtons(readyImage: readyImage, compact: false)
                            .padding(.horizontal, 16)
                            .padding(.vertical, isCompactPortrait ? 8 : 10)
                            .frame(maxWidth: 440)
                    }
                }
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("poster.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationSizing(.page)
        .presentationCornerRadius(34)
        .alert(L10n.tr("poster.photo_denied_title"), isPresented: $showPhotoPermissionAlert) {
            Button(L10n.tr("poster.photo_open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button(L10n.tr("common.cancel"), role: .cancel) {}
        } message: {
            Text(L10n.tr("poster.photo_denied_msg"))
        }
        .sheet(isPresented: $showCustomDate) {
            CustomDateSheet(customStart: $posterCustomStart, customEnd: $posterCustomEnd) {
                hasChangedFilter = true
                posterRange = .custom
            }
        }
        .onAppear {
            activeAppIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
        }
        .onChange(of: scrolledStyle) { _, _ in
            TactileEngine.shared.faderDetent()
            saveFeedback = .idle
        }
        .onChange(of: theme) { _, _ in
            saveFeedback = .idle
        }
        .onChange(of: showBrandFooter) { _, _ in
            saveFeedback = .idle
        }
        .onChange(of: showScopeMeta) { _, _ in
            saveFeedback = .idle
        }
        .task(id: filterTaskKey) {
            guard hasChangedFilter, !samples.isEmpty else { return }
            await recomputeForSelectedFilter()
        }
        .task(id: renderTaskKey) {
            if isSnapshotUpToDate && report.seconds > 0 {
                // Wait past the interactive spring (420ms) so @3x ImageRenderer never drops frames mid-animation.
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

    private func posterActionButtons(readyImage: UIImage?, compact: Bool) -> some View {
        let iconBox: CGFloat = compact ? 15 : 16
        return AdaptiveGlassContainer(spacing: compact ? 8 : 10) {
            HStack(spacing: compact ? 8 : 10) {
                Button {
                    if let image = exportReadyImage() {
                        savePosterToPhotos(image)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: saveFeedback == .saved ? "checkmark" : "square.and.arrow.down")
                            .frame(width: iconBox, height: iconBox, alignment: .center)
                            .contentTransition(.symbolEffect(.replace))
                        Text(saveFeedback == .saved ? L10n.tr("poster.saved_btn") : L10n.tr("poster.save_btn"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .contentTransition(.opacity)
                    }
                    .font((compact ? Font.footnote : Font.subheadline).weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: compact ? 28 : 38)
                }
                .adaptiveGlassButtonStyle()
                .tint(saveFeedback == .saved ? Palette.teal : .primary)
                .buttonBorderShape(.capsule)
                .disabled(readyImage == nil || saveFeedback == .saving)
                .accessibilityIdentifier("poster-save-button")

                Button {
                    guard let image = exportReadyImage() else { return }
                    TactileEngine.shared.faderDetent()
                    presentSystemShareSheet(image: image)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: iconBox, height: iconBox, alignment: .center)
                        Text(L10n.tr("poster.share_btn"))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .font((compact ? Font.footnote : Font.subheadline).weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: compact ? 28 : 38)
                }
                .adaptiveGlassButtonStyle(prominent: true)
                .tint(Palette.accent)
                .buttonBorderShape(.capsule)
                .disabled(readyImage == nil)
                .accessibilityIdentifier("poster-share-button")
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
            guard status == .authorized || status == .limited else {
                saveFeedback = .idle
                showPhotoPermissionAlert = true
                return
            }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
                TactileEngine.shared.lockConfirm()
                withAnimation(reduceMotion ? nil : Motion.snappy) {
                    saveFeedback = .saved
                }
                try? await Task.sleep(for: .seconds(2.4))
                if !Task.isCancelled && saveFeedback == .saved {
                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                        saveFeedback = .idle
                    }
                }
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
        defer {
            if recomputeGeneration == gen {
                isRecomputing = false
            }
        }

        let allSamples = samples
        let headphones = allHeadphones
        let range = posterRange
        let custom = range == .custom ? min(posterCustomStart, posterCustomEnd)...max(posterCustomStart, posterCustomEnd) : nil
        let target = selectedDeviceID
        let cal = calendar
        let day = cal.startOfDay(for: Date.now)
        let fallbackTop = initialTopDevice

        let worker = Task.detached(priority: .userInitiated) { () -> (ListeningReport, [DeviceListeningTotal], DeviceListeningTotal?, String, ListeningSignature, AcousticPersona, ListeningHighlights) in
            let allRes = ListeningReport.analyze(allSamples, range: range, device: "all", today: day, calendar: cal, custom: custom)
            let activeRep: ListeningReport = (target == "all")
                ? allRes.report
                : ListeningReport.make(allSamples, range: range, device: target, today: day, calendar: cal, custom: custom)

            let totals = headphones.compactMap { item -> DeviceListeningTotal? in
                guard let seconds = allRes.devices[item.id], seconds > 0 else { return nil }
                let summary = allRes.report.deviceSummaries[item.id]
                return DeviceListeningTotal(
                    headphone: item,
                    seconds: seconds,
                    decibels: summary?.decibels,
                    loudShare: summary?.loudShare ?? 0,
                    activeDays: summary?.activeDays ?? 0,
                    sessions: summary?.sessions ?? 0,
                    longestSession: summary?.longestSession ?? 0,
                    hours: summary?.hours ?? Array(repeating: 0.0, count: 24),
                    byVolume: summary?.byVolume ?? VolumeBand.zeroDurations,
                    firstDate: summary?.firstDate,
                    lastDate: summary?.lastDate,
                    soundDose: summary?.soundDose ?? 0,
                    sessionBucketCounts: summary?.sessionBucketCounts ?? SessionDurationBucket.zeroCounts
                )
            }.sorted {
                if $0.seconds == $1.seconds { return $0.headphone.name < $1.headphone.name }
                return $0.seconds > $1.seconds
            }

            let resolvedTop: DeviceListeningTotal? = (target == "all")
                ? totals.first
                : (totals.first(where: { $0.id == target }) ?? fallbackTop)

            let periodStr: String = {
                guard let start = activeRep.days.first?.date, let end = activeRep.days.last?.date else { return range.label }
                if start == end { return L10n.dateYMD(start) }
                return L10n.intervalYMAbbrD(start, end)
            }()

            let sig = ListeningSignature(report: activeRep)
            let pers = AcousticPersona(report: activeRep)
            let hl = ListeningHighlights(
                report: activeRep,
                devices: totals,
                allHeadphones: headphones,
                calendar: cal,
                duration: L10n.duration
            )

            return (activeRep, totals, resolvedTop, periodStr, sig, pers, hl)
        }

        let (newReport, newDevices, newTop, newPeriod, newSignature, newPersona, newHighlights) = await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
        guard !Task.isCancelled, recomputeGeneration == gen else { return }

        report = newReport
        signature = newSignature
        persona = newPersona
        highlights = newHighlights
        devices = newDevices
        topDevice = newTop
        periodLabel = newPeriod
        completedFilterKey = expectedKey
        dataRevision += 1
        if let cur = scrolledStyle, !availableStyles.contains(cur) {
            scrolledStyle = availableStyles.first ?? .summary
        }
    }

    private func posterPreviewFrame(for cardStyle: PosterStyle, maxWidth: CGFloat, maxHeight: CGFloat) -> some View {
        PosterArtboardPreview(
            maxWidth: maxWidth,
            maxHeight: maxHeight,
            theme: theme,
            reduceMotion: reduceMotion
        ) {
            canvas(for: cardStyle)
        }
    }

    @MainActor
    private func exportReadyImage() -> UIImage? {
        guard isSnapshotUpToDate, report.seconds > 0 else { return nil }
        if renderedKey == renderTaskKey, let image = renderedImage {
            return image
        }
        renderPoster()
        return renderedImage
    }

    @MainActor
    private func renderPoster() {
        let key = renderTaskKey
        // Canonical 390pt artboard @3x (1170px wide), pinned to .large Dynamic Type for 100% WYSIWYG export parity.
        let renderer = ImageRenderer(
            content: canvas(for: activeStyle, forExport: true)
                .environment(\.colorScheme, theme.isLight ? .light : .dark)
                .environment(\.calendar, calendar)
                .environment(\.dynamicTypeSize, .large)
                .frame(width: 390)
                .fixedSize(horizontal: false, vertical: true)
        )
        renderer.scale = 3.0
        renderer.isOpaque = true
        if let cg = renderer.cgImage {
            renderedImage = UIImage(cgImage: cg, scale: renderer.scale, orientation: .up)
            renderedKey = key
        } else if let raw = renderer.uiImage {
            renderedImage = raw
            renderedKey = key
        }
    }

    @ViewBuilder
    private func canvas(for cardStyle: PosterStyle, forExport: Bool = false) -> some View {
        switch cardStyle {
        case .summary:
            summaryPosterCanvas(forExport: forExport)
        case .awards:
            awardsPosterCanvas(forExport: forExport)
        case .dna:
            dnaPosterCanvas(forExport: forExport)
        case .yearwall:
            yearWallPosterCanvas(forExport: forExport)
        case .minimal:
            minimalEditorialCanvas(forExport: forExport)
        }
    }

    // MARK: - Fun Album Equivalent Copy (Based Strictly on Recorded Seconds)

    private func funEquivalentLine(_ seconds: Double) -> String {
        let albums = max(1, Int(round(seconds / 2400.0)))
        let totalHours = Int(seconds / 3600)
        if totalHours >= 48 {
            let fullDays = totalHours / 24
            return L10n.fmt("poster.fun.days_albums_fmt", fullDays, albums.formatted())
        }
        if seconds >= 2400 {
            return L10n.fmt("poster.fun.albums_fmt", albums.formatted())
        }
        return L10n.fmt("poster.span_summary_fmt", report.insights.activeDays, L10n.sessions(report.sessions))
    }

    // MARK: - Edition 1: Signature Summary Card

    private func summaryPosterCanvas(forExport: Bool) -> some View {
        let days = report.insights.activeDays
        let dailyVal = days > 1 ? duration(report.insights.activeDayAverage) : duration(report.seconds)
        let peakVal = signature.hourRange(signature.peakHour)
        let streakVal = L10n.days(report.insights.longestStreak)
        let heroKind = topDevice?.headphone.visualKind ?? .studioOverEar
        let maxHour = max(signature.hours.max() ?? 1, 1)

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.14 : 0.26), .clear],
                center: UnitPoint(x: 0.25, y: 0.22),
                startRadius: 8,
                endRadius: 220
            )

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("poster.kicker.archive"))
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    if showScopeMeta {
                        Text([periodLabel, deviceLabel].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .transition(.opacity)
                    }
                }

                HStack(alignment: .center, spacing: 14) {
                    HardwareProductView(kind: heroKind, assetName: topDevice?.headphone.productAssetName, size: 116, synchronous: true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(persona.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(theme.accent.opacity(theme.isLight ? 0.12 : 0.22), in: Capsule())
                        Text(duration(report.seconds))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .tracking(-0.7)
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(funEquivalentLine(report.seconds))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)
                    }
                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<24, id: \.self) { h in
                            let ratio = signature.hours[h] / maxHour
                            let isPeak = h == signature.peakHour && ratio > 0
                            Capsule()
                                .fill(isPeak ? theme.accent : theme.primaryInk.opacity(ratio > 0 ? 0.24 + 0.50 * ratio : 0.10))
                                .frame(maxWidth: .infinity)
                                .frame(height: max(4, 38 * ratio))
                        }
                    }
                    .frame(height: 38, alignment: .bottom)
                    HStack {
                        Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("24")
                    }
                    .font(.system(size: 9, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(theme.secondaryInk)
                }

                HStack(spacing: 10) {
                    posterTile(days > 1 ? L10n.tr("bento.daily_avg") : L10n.tr("gear.detail.total"), value: dailyVal)
                    posterTile(L10n.tr("gear.peak_hour"), value: peakVal)
                    posterTile(L10n.tr("bento.longest_streak"), value: streakVal)
                }

                if let top = topDevice {
                    let totalDevSec = devices.reduce(0) { $0 + $1.seconds }
                    let topShare = L10n.sharePercent(totalDevSec > 0 ? top.seconds / totalDevSec : 0)
                    let mostFreq = devices.max(by: { ($0.sessions, $0.activeDays) < ($1.sessions, $1.activeDays) })

                    VStack(spacing: 7) {
                        HStack {
                            Text(isSingleDevice ? L10n.tr("poster.featured_gear") : L10n.tr("poster.lead_gear"))
                                .font(.caption2)
                                .foregroundStyle(theme.secondaryInk)
                            Spacer()
                            let resolvedTopName = top.headphone.disambiguatedName(among: allHeadphones)
                            let singleSuffix: String = {
                                guard let code = top.headphone.modelCode,
                                      !code.isEmpty,
                                      !resolvedTopName.localizedCaseInsensitiveContains(code) else { return "" }
                                return " · \(code)"
                            }()
                            posterDeviceValue(
                                isSingleDevice ? resolvedTopName + singleSuffix : resolvedTopName,
                                metric: isSingleDevice ? nil : topShare
                            )
                        }

                        if !isSingleDevice, let freq = mostFreq, freq.id != top.id, freq.sessions > 0 {
                            HStack {
                                Text(L10n.tr("highlights.award.most_frequent"))
                                    .font(.caption2)
                                    .foregroundStyle(theme.secondaryInk)
                                Spacer()
                                posterDeviceValue(
                                    freq.headphone.disambiguatedName(among: allHeadphones),
                                    metric: L10n.sessions(freq.sessions)
                                )
                            }
                        }
                    }
                }
                }

                posterBrandColophon(topGap: 20, forExport: forExport)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 2: Headphone Awards Poster

    private func awardsPosterCanvas(forExport: Bool) -> some View {
        let h = highlights
        let maxHour = max(signature.hours.max() ?? 1, 1)

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.14 : 0.28), .clear],
                center: UnitPoint(x: 0.78, y: 0.14),
                startRadius: 8,
                endRadius: 240
            )

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("poster.kicker.archive"))
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    if showScopeMeta {
                        Text(periodLabel)
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .transition(.opacity)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("poster.awards_headline"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.5)
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(L10n.fmt("poster.awards_subtitle_fmt", duration(report.seconds), devices.count))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                if h.awards.count >= 2 {
                    let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                    LazyVGrid(columns: cols, spacing: 10) {
                        ForEach(h.awards.prefix(4)) { award in
                            posterAwardTile(award)
                        }
                    }
                } else {
                    let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                    LazyVGrid(columns: cols, spacing: 10) {
                        if let only = devices.first {
                            posterSimpleAwardTile(
                                icon: "crown.fill",
                                label: L10n.tr("poster.lead_gear"),
                                value: only.headphone.localizedName,
                                sub: duration(only.seconds)
                            )
                        }
                        if let peak = report.insights.peak {
                            posterSimpleAwardTile(
                                icon: "flame.fill",
                                label: L10n.tr("rhythm.peak_day"),
                                value: duration(peak.seconds),
                                sub: L10n.dateYMAbbrD(peak.date)
                            )
                        }
                        posterSimpleAwardTile(
                            icon: "timer",
                            label: L10n.tr("rhythm.longest_session"),
                            value: duration(report.longest),
                            sub: L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds))
                        )
                        posterSimpleAwardTile(
                            icon: "calendar",
                            label: L10n.tr("bento.longest_streak"),
                            value: L10n.days(report.insights.longestStreak),
                            sub: L10n.fmt("hero.active_days_fmt", report.insights.activeDays)
                        )
                    }
                }

                if !h.facts.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(h.facts.prefix(2)) { fact in
                            HStack(spacing: 8) {
                                Image(systemName: fact.icon)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(theme.accent)
                                    .frame(width: 18)
                                Text(fact.title)
                                    .font(.caption2)
                                    .foregroundStyle(theme.secondaryInk)
                                Spacer(minLength: 6)
                                Text("\(fact.value) · \(fact.detail)")
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(theme.primaryInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                HStack(alignment: .bottom, spacing: 2.5) {
                    ForEach(0..<24, id: \.self) { hour in
                        let ratio = signature.hours[hour] / maxHour
                        let isPeak = hour == signature.peakHour && ratio > 0
                        Capsule()
                            .fill(isPeak ? theme.accent : theme.primaryInk.opacity(ratio > 0 ? 0.22 + 0.45 * ratio : 0.10))
                            .frame(maxWidth: .infinity)
                            .frame(height: max(3, 22 * ratio))
                    }
                }
                .frame(height: 22, alignment: .bottom)
                }

                posterBrandColophon(topGap: 18, forExport: forExport)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 3: Playful Listening DNA Poster (24h Luminous Ring + Personality & Records)

    private func dnaPosterCanvas(forExport: Bool) -> some View {
        let h = highlights
        let styleTag = h.rhythmStyleTag
        let favDay = h.facts.first(where: { $0.id == "favoriteWeekday" })
        let peakMonth = h.facts.first(where: { $0.id == "peakMonth" })
        let activeRate = L10n.sharePercent(report.insights.activeDayRatio, maxFractionDigits: 0)

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.10 : 0.22), .clear],
                center: UnitPoint(x: 0.80, y: 0.24),
                startRadius: 8,
                endRadius: 210
            )

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("poster.kicker.archive"))
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    if showScopeMeta {
                        Text(periodLabel)
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .transition(.opacity)
                    }
                }

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: persona.symbol)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.accent)
                            Text(L10n.tr("poster.dna.kicker"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        Text(persona.title)
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        Text(persona.code)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.accent)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 9).padding(.vertical, 3)
                            .background(theme.accent.opacity(theme.isLight ? 0.12 : 0.20), in: Capsule())
                        Text(ReportLocalizationCache.usesCJKPunctuation ? "「\(persona.motto)」" : "“\(persona.motto)”")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 1)
                    }

                    Spacer(minLength: 4)

                    miniSonicDial
                        .frame(width: 90, height: 90)
                }

                PosterWrapFlow(horizontalSpacing: 5, verticalSpacing: 5) {
                    ForEach(Array(persona.tags.prefix(3)), id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.primaryInk.opacity(0.88))
                            .padding(.horizontal, 8).padding(.vertical, 3.5)
                            .background(theme.tileFill, in: Capsule())
                            .lineLimit(1)
                    }
                    if let styleTag {
                        Text(styleTag)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.warmAccent)
                            .padding(.horizontal, 8).padding(.vertical, 3.5)
                            .background(theme.warmAccent.opacity(theme.isLight ? 0.12 : 0.18), in: Capsule())
                            .lineLimit(1)
                    }
                }

                // 6 Bipolar Trait Micro-Bars in Spacious 2×3 Grid (Generous Label Width Across All 10 Languages)
                let axisCols = [
                    GridItem(.flexible(), spacing: 14),
                    GridItem(.flexible(), spacing: 14)
                ]
                LazyVGrid(columns: axisCols, spacing: 8) {
                    ForEach(persona.axes) { axis in
                        let v = min(max(axis.value, 0.08), 0.92)
                        VStack(spacing: 3) {
                            HStack(spacing: 4) {
                                Text(axis.leftLabel)
                                    .font(.system(size: 9.5, weight: v < 0.5 ? .bold : .medium))
                                    .foregroundStyle(v < 0.5 ? theme.primaryInk : theme.secondaryInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                Spacer(minLength: 4)
                                Text(axis.rightLabel)
                                    .font(.system(size: 9.5, weight: v >= 0.5 ? .bold : .medium))
                                    .foregroundStyle(v >= 0.5 ? theme.primaryInk : theme.secondaryInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            Canvas { ctx, size in
                                let w = size.width
                                let midY = size.height / 2
                                let trackRect = CGRect(x: 0, y: midY - 1.75, width: w, height: 3.5)
                                ctx.fill(Path(roundedRect: trackRect, cornerRadius: 1.75), with: .color(theme.rule))

                                let x0 = min(w * 0.5, w * v)
                                let sw = max(4, abs(w * v - w * 0.5))
                                let segRect = CGRect(x: x0, y: midY - 1.75, width: sw, height: 3.5)
                                ctx.fill(Path(roundedRect: segRect, cornerRadius: 1.75), with: .color(theme.accent))

                                let cx = min(max(3.5, w * v), max(3.5, w - 3.5))
                                let knobRect = CGRect(x: cx - 3.25, y: midY - 3.25, width: 6.5, height: 6.5)
                                ctx.fill(Path(ellipseIn: knobRect), with: .color(theme.primaryInk))
                            }
                            .frame(height: 8)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                let cols = [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)]
                LazyVGrid(columns: cols, spacing: 9) {
                    if let favDay {
                        posterSimpleAwardTile(
                            icon: "calendar.badge.clock",
                            label: favDay.title,
                            value: favDay.value,
                            sub: favDay.detail
                        )
                    }
                    if let peak = report.insights.peak {
                        posterSimpleAwardTile(
                            icon: "crown.fill",
                            label: L10n.tr("rhythm.peak_day"),
                            value: duration(peak.seconds),
                            sub: L10n.dateYMAbbrD(peak.date)
                        )
                    }
                    if let peakMonth {
                        posterSimpleAwardTile(
                            icon: "sparkles",
                            label: peakMonth.title,
                            value: peakMonth.value,
                            sub: peakMonth.detail
                        )
                    } else {
                        posterSimpleAwardTile(
                            icon: "timer",
                            label: L10n.tr("rhythm.longest_session"),
                            value: duration(report.longest),
                            sub: L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds))
                        )
                    }
                    posterSimpleAwardTile(
                        icon: "flame.fill",
                        label: L10n.tr("poster.dna.attendance"),
                        value: activeRate,
                        sub: L10n.fmt("bento.best_streak_fmt", L10n.days(report.insights.longestStreak))
                    )
                }

                HStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(theme.accent)
                    Text(persona.narrative(duration: duration))
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 11).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                posterBrandColophon(topGap: 13, forExport: forExport)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 4: Annual Contribution Wall Poster (GitHub-Style Year-in-Pixels!)

    private func yearWallPosterCanvas(forExport: Bool) -> some View {
        let recent = Array(report.days.suffix(182)) // 26 crisp weeks fit edge-to-edge without tiny unreadable pixels!
        let isSliced = recent.count < report.days.count
        let sliceInsights = isSliced ? ListeningInsights(days: recent) : report.insights
        let sliceSeconds = isSliced ? recent.reduce(0) { $0 + $1.seconds } : report.seconds
        let nonZero = recent.map(\.seconds).filter { $0 > 0 }.sorted()
        let q1 = nonZero.isEmpty ? 900 : nonZero[nonZero.count / 4]
        let q2 = nonZero.isEmpty ? 2700 : nonZero[nonZero.count / 2]
        let q3 = nonZero.isEmpty ? 5400 : nonZero[(nonZero.count * 3) / 4]
        let activeCount = nonZero.count
        let leadingPad = recent.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        let padded: [ListeningDay?] = Array(repeating: nil, count: leadingPad) + recent.map { Optional($0) }
        let weekCount = max(1, Int(ceil(Double(padded.count) / 7.0)))
        let rate = L10n.sharePercent(recent.isEmpty ? 0 : Double(activeCount) / Double(recent.count), maxFractionDigits: 0)
        let endsToday = recent.last.map { calendar.isDate($0.date, inSameDayAs: .now) } ?? false
        let slicePeriodLabel: String = {
            guard isSliced, let start = recent.first?.date, let end = recent.last?.date else { return periodLabel }
            if start == end { return L10n.dateYMD(start) }
            return L10n.intervalYMAbbrD(start, end)
        }()

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.14 : 0.24), .clear],
                center: UnitPoint(x: 0.2, y: 0.8),
                startRadius: 8,
                endRadius: 230
            )

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("poster.kicker.archive"))
                        .font(.caption2.weight(.semibold))
                        .tracking(0.6)
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    if showScopeMeta {
                        Text(deviceLabel)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .transition(.opacity)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(
                        (recent.count >= 150 && endsToday)
                            ? L10n.fmt("poster.yearwall.headline_fmt", activeCount, recent.count)
                            : L10n.fmt("heatmap.active_of_total_fmt", activeCount, recent.count)
                    )
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                        .tracking(-0.5)
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text("\(duration(sliceSeconds)) · \(L10n.fmt("rhythm.active_rate_fmt", rate)) · \(L10n.fmt("bento.best_streak_fmt", L10n.days(sliceInsights.longestStreak)))")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                // Crisp 26-week edge-to-edge contribution wall drawn smoothly in Canvas
                Canvas { ctx, size in
                    guard size.width > 4, size.height > 4 else { return }
                    let gap: CGFloat = 2.6
                    let cellW = (size.width - gap * CGFloat(weekCount - 1)) / CGFloat(weekCount)
                    let cellH = (size.height - gap * 6.0) / 7.0
                    let side = min(cellW, cellH)
                    guard side > 0 else { return }
                    let cornerR = min(max(2.2, side * 0.28), side * 0.5)
                    let totalW = side * CGFloat(weekCount) + gap * CGFloat(weekCount - 1)
                    let startX = (size.width - totalW) / 2.0

                    for w in 0..<weekCount {
                        for r in 0..<7 {
                            let idx = w * 7 + r
                            guard padded.indices.contains(idx), let day = padded[idx] else { continue }
                            let lvl: Int = {
                                guard day.seconds > 0 else { return 0 }
                                if day.seconds <= q1 { return 1 }
                                if day.seconds <= q2 { return 2 }
                                if day.seconds <= q3 { return 3 }
                                return 4
                            }()
                            let rect = CGRect(
                                x: startX + CGFloat(w) * (side + gap),
                                y: CGFloat(r) * (side + gap),
                                width: side,
                                height: side
                            )
                            let path = Path(roundedRect: rect, cornerRadius: cornerR)
                            ctx.fill(path, with: .color(theme.heatmapColor(level: lvl)))
                        }
                    }
                }
                .frame(height: 98)
                .padding(.vertical, 8)
                .padding(.horizontal, 10)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack(spacing: 10) {
                    posterTile(L10n.tr("bento.daily_avg"), value: duration(sliceInsights.activeDayAverage))
                    if let peak = sliceInsights.peak {
                        posterTile(L10n.tr("rhythm.peak_day"), value: duration(peak.seconds))
                    }
                    if isSliced {
                        posterTile(L10n.tr("bento.longest_streak"), value: L10n.days(sliceInsights.longestStreak))
                    } else {
                        posterTile(L10n.tr("rhythm.total_sessions"), value: L10n.sessions(report.sessions))
                    }
                }

                HStack(spacing: 4) {
                    if showScopeMeta {
                        Text(slicePeriodLabel)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .transition(.opacity)
                    }
                    Spacer()
                    Text(L10n.tr("common.less"))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2.2)
                            .fill(theme.heatmapColor(level: lvl))
                            .frame(width: 9, height: 9)
                    }
                    Text(L10n.tr("common.more"))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .font(.system(size: 9.5))
                .foregroundStyle(theme.secondaryInk)
                }

                posterBrandColophon(topGap: 20, forExport: forExport)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 5: Editorial Minimalist Poster (Swiss Gallery Aesthetic)

    private func minimalEditorialCanvas(forExport: Bool) -> some View {
        let heroKind = topDevice?.headphone.visualKind ?? .studioOverEar
        let totalHours = Int(report.seconds / 3600)
        let bigDisplay = totalHours >= 1 ? "\(totalHours.formatted())h" : duration(report.seconds)

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.16 : 0.30), .clear],
                center: UnitPoint(x: 0.5, y: 0.44),
                startRadius: 10,
                endRadius: 210
            )

            VStack(spacing: 0) {
                VStack(spacing: 18) {
                HStack {
                    Text(L10n.tr("poster.minimal.caption"))
                        .font(.caption2.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(theme.accent)
                    Spacer()
                    if showScopeMeta {
                        Text(periodLabel)
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(1)
                            .transition(.opacity)
                    }
                }

                ZStack {
                    Text(bigDisplay)
                        .font(.system(size: 92, weight: .black, design: .rounded))
                        .tracking(-3.0)
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk.opacity(theme.isLight ? 0.08 : 0.11))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)

                    HardwareProductView(kind: heroKind, assetName: topDevice?.headphone.productAssetName, size: 156, synchronous: true)
                }
                .frame(height: 178)

                VStack(spacing: 5) {
                    Text(duration(report.seconds))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .tracking(-0.8)
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("\(persona.title) · \(L10n.fmt("hero.active_days_fmt", report.insights.activeDays))")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(topDevice?.headphone.localizedName ?? deviceLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                            .allowsTightening(true)
                            .minimumScaleFactor(0.80)
                            .truncationMode(.tail)
                        Text(isSingleDevice ? L10n.tr("poster.featured_gear") : L10n.tr("poster.lead_gear"))
                            .font(.caption2)
                            .foregroundStyle(theme.secondaryInk)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(signature.hourRange(signature.peakHour))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accent)
                            .fixedSize()
                        Text(L10n.tr("gear.peak_hour"))
                            .font(.caption2)
                            .foregroundStyle(theme.secondaryInk)
                            .fixedSize()
                    }
                    .layoutPriority(1)
                }
                }

                posterBrandColophon(topGap: 20, forExport: forExport)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Editorial Hairline Brand Colophon (Active App Icon + Slogan + Quiet QR)

    @ViewBuilder
    private func posterBrandColophon(topGap: CGFloat, forExport: Bool) -> some View {
        let content = VStack(spacing: 12) {
            Rectangle()
                .fill(theme.rule)
                .frame(height: 0.6)

            HStack(alignment: .center, spacing: 10) {
                Image(activeAppIcon.previewAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(
                                theme.isLight ? Color.black.opacity(0.10) : Color.white.opacity(0.18),
                                lineWidth: 0.6
                            )
                    }
                    .shadow(color: Color.black.opacity(theme.isLight ? 0.08 : 0.24), radius: 3, x: 0, y: 1)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(L10n.tr("app.title"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                    Text(L10n.tr("poster.brand.slogan"))
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                }

                Spacer(minLength: 8)

                PosterAppStoreQRView(theme: theme)
            }
        }
        .padding(.top, topGap)

        if forExport {
            if showBrandFooter {
                content
            }
        } else {
            content
                .modifier(PosterSmoothCollapseModifier(progress: showBrandFooter ? 1 : 0))
                .animation(
                    reduceMotion ? nil : Animation.spring(response: 0.42, dampingFraction: 0.94),
                    value: showBrandFooter
                )
        }
    }

    private var miniSonicDial: some View {
        let maxH = max(signature.hours.max() ?? 1, 1)
        let peakHour = signature.peakHour
        return ZStack {
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let innerR = size.width * 0.27
                let maxBar = size.width * 0.20

                var ring = Path()
                ring.addArc(center: center, radius: innerR - 4, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
                ctx.stroke(ring, with: .color(theme.rule), lineWidth: 1)

                for h in 0..<24 {
                    let angle = (Double(h) / 24.0) * .pi * 2.0 - .pi / 2.0
                    let ratio = signature.hours[h] / maxH
                    let len = max(3.0, maxBar * ratio)
                    let p0 = CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR)
                    let p1 = CGPoint(x: center.x + cos(angle) * (innerR + len), y: center.y + sin(angle) * (innerR + len))
                    var tick = Path()
                    tick.move(to: p0)
                    tick.addLine(to: p1)
                    let isPeak = h == peakHour && ratio > 0
                    let color = isPeak
                        ? theme.accent
                        : (ratio > 0 ? theme.accent.opacity(0.28 + 0.58 * ratio) : theme.primaryInk.opacity(0.14))
                    ctx.stroke(tick, with: .color(color), style: StrokeStyle(lineWidth: isPeak ? 3.5 : 2.3, lineCap: .round))
                }
            }
            VStack(spacing: 1) {
                Text(String(format: "%02d:00", peakHour))
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(theme.primaryInk)
                Text(L10n.tr("common.peak"))
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(theme.accent)
            }
        }
    }

    // MARK: - Shared Poster Tiles

    private func posterAwardTile(_ award: HeadphoneAward) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: award.icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.accent)
                Text(award.badgeTitle)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            HStack(spacing: 8) {
                HardwareProductView(kind: award.device.headphone.visualKind, assetName: award.device.headphone.productAssetName, size: 38, synchronous: true)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(award.deviceName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)
                    Text(award.metric)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(award.detail)
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func posterSimpleAwardTile(icon: String, label: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.accent)
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(theme.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundStyle(theme.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func posterDeviceValue(_ name: String, metric: String?) -> some View {
        HStack(spacing: 0) {
            Text(name)
            if let metric {
                Text(verbatim: " · \(metric)")
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .font(.caption.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(theme.primaryInk)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private func posterTile(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(theme.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(theme.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.horizontal, 10).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @MainActor
    private func presentSystemShareSheet(image: UIImage) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first
        guard var topVC = keyWindow?.rootViewController else { return }
        while let presented = topVC.presentedViewController {
            topVC = presented
        }
        let activityVC = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let popover = activityVC.popoverPresentationController {
            popover.sourceView = topVC.view
            popover.sourceRect = CGRect(
                x: topVC.view.bounds.midX,
                y: topVC.view.bounds.maxY - 64,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = [.down]
        }
        topVC.present(activityVC, animated: true)
    }
}

// MARK: - Canonical 390pt Artboard Preview with Precision Viewport-Fit Scaling (0pt Clipping in Portrait & Landscape)

private struct PosterArtboardPreview<Content: View>: View {
    private static var canonicalWidth: CGFloat { 390 }

    let maxWidth: CGFloat
    let maxHeight: CGFloat
    let theme: PosterTheme
    let reduceMotion: Bool
    let content: Content

    init(
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        theme: PosterTheme,
        reduceMotion: Bool,
        @ViewBuilder content: () -> Content
    ) {
        self.maxWidth = maxWidth
        self.maxHeight = maxHeight
        self.theme = theme
        self.reduceMotion = reduceMotion
        self.content = content()
    }

    @State private var measuredHeight: CGFloat = 520

    private var fitScale: CGFloat {
        let wScale = maxWidth / Self.canonicalWidth
        let hScale = maxHeight / max(1, measuredHeight)
        return min(1.0, max(0.38, min(wScale, hScale)))
    }

    var body: some View {
        let scale = fitScale
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

        content
            .environment(\.colorScheme, theme.isLight ? .light : .dark)
            .environment(\.dynamicTypeSize, .large)
            .frame(width: Self.canonicalWidth)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newHeight in
                if newHeight > 100, abs(newHeight - measuredHeight) > 0.05 {
                    measuredHeight = newHeight
                }
            }
            .clipShape(shape)
            .background {
                shape
                    .fill(Palette.surface)
                    .shadow(color: Color.black.opacity(theme.isLight ? 0.10 : 0.34), radius: 18, x: 0, y: 8)
            }
            .overlay {
                shape
                    .strokeBorder(theme.rule, lineWidth: 0.8)
            }
            .scaleEffect(scale, anchor: .center)
            .frame(width: Self.canonicalWidth * scale, height: max(1, measuredHeight) * scale)
            .animation(reduceMotion ? nil : Motion.fluid, value: theme)
    }
}

// MARK: - Zero-Dependency Wrapping Tag Flow Layout for Multi-Language Poster Badges

private struct PosterWrapFlow: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        var maxUsedW: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxW, height: nil))
            if x > 0 && x + size.width > maxW {
                x = 0
                y += rowH + verticalSpacing
                rowH = 0
            }
            maxUsedW = max(maxUsedW, x + size.width)
            rowH = max(rowH, size.height)
            x += size.width + horizontalSpacing
        }
        return CGSize(width: maxW.isFinite ? maxW : maxUsedW, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX + 0.5 {
                x = bounds.minX
                y += rowH + verticalSpacing
                rowH = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
            )
            rowH = max(rowH, size.height)
            x += size.width + horizontalSpacing
        }
    }
}

// MARK: - Quiet Theme-Matched App Store QR Code (Zero Dependencies, Native CoreImage)

private struct PosterQRMatrix: Sendable {
    let size: Int
    let modules: [Bool]

    subscript(row: Int, col: Int) -> Bool {
        modules[row * size + col]
    }

    static let appStoreURL = "https://apps.apple.com/app/id6839256369"

    static let appStore: PosterQRMatrix? = {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(appStoreURL.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }

        let width = Int(output.extent.width.rounded())
        let height = Int(output.extent.height.rounded())
        guard width > 0, width == height else { return nil }

        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cgImage = context.createCGImage(output, from: output.extent) else { return nil }

        var pixels = [UInt8](repeating: 255, count: width * height)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let bitmapCtx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        bitmapCtx.interpolationQuality = .none
        bitmapCtx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var minR = height, maxR = -1, minC = width, maxC = -1
        for r in 0..<height {
            for c in 0..<width where pixels[r * width + c] < 128 {
                if r < minR { minR = r }
                if r > maxR { maxR = r }
                if c < minC { minC = c }
                if c > maxC { maxC = c }
            }
        }
        guard minR <= maxR, minC <= maxC else { return nil }

        let trimmedSize = max(maxR - minR + 1, maxC - minC + 1)
        var trimmed = [Bool](repeating: false, count: trimmedSize * trimmedSize)
        for r in 0..<trimmedSize {
            for c in 0..<trimmedSize {
                let sr = minR + r
                let sc = minC + c
                if sr < height, sc < width {
                    trimmed[r * trimmedSize + c] = pixels[sr * width + sc] < 128
                }
            }
        }
        return PosterQRMatrix(size: trimmedSize, modules: trimmed)
    }()
}

private struct PosterAppStoreQRView: View {
    let theme: PosterTheme

    var body: some View {
        if let matrix = PosterQRMatrix.appStore {
            let inkColor: Color = theme.isLight
                ? theme.primaryInk.opacity(0.86)
                : Color.white.opacity(0.88)

            Canvas { ctx, size in
                let n = matrix.size
                guard n > 0 else { return }
                let cell = min(size.width, size.height) / CGFloat(n)
                let originX = (size.width - cell * CGFloat(n)) / 2
                let originY = (size.height - cell * CGFloat(n)) / 2

                func isFinder(_ r: Int, _ c: Int) -> Bool {
                    (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7)
                }

                // Draw crisp rounded finder eyes (standard 7x7 geometry for instant scanning)
                let finders = [(0, 0), (0, n - 7), (n - 7, 0)]
                for (fr, fc) in finders {
                    let outerRect = CGRect(
                        x: originX + CGFloat(fc) * cell + cell * 0.5,
                        y: originY + CGFloat(fr) * cell + cell * 0.5,
                        width: cell * 6,
                        height: cell * 6
                    )
                    ctx.stroke(
                        Path(roundedRect: outerRect, cornerRadius: cell * 1.25),
                        with: .color(inkColor),
                        lineWidth: cell
                    )

                    let innerRect = CGRect(
                        x: originX + CGFloat(fc + 2) * cell,
                        y: originY + CGFloat(fr + 2) * cell,
                        width: cell * 3,
                        height: cell * 3
                    )
                    ctx.fill(
                        Path(roundedRect: innerRect, cornerRadius: cell * 0.7),
                        with: .color(inkColor)
                    )
                }

                // Draw data modules with gentle editorial rounding
                let inset = cell * 0.05
                let modSide = max(0.5, cell - inset * 2)
                let radius = modSide * 0.28
                var modulesPath = Path()
                for r in 0..<n {
                    for c in 0..<n where matrix[r, c] && !isFinder(r, c) {
                        let rect = CGRect(
                            x: originX + CGFloat(c) * cell + inset,
                            y: originY + CGFloat(r) * cell + inset,
                            width: modSide,
                            height: modSide
                        )
                        modulesPath.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
                    }
                }
                ctx.fill(modulesPath, with: .color(inkColor))
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Silky 120Hz Collapsible Footer & Tactile Pill Motion

private struct PosterPillPressStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(
                reduceMotion ? nil : (configuration.isPressed ? Motion.tactilePress : Motion.tactileRelease),
                value: configuration.isPressed
            )
    }
}

private struct CollapsibleHeightLayout: Layout {
    var progress: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let natural = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let clamped = min(max(progress, 0), 1)
        return CGSize(width: proposal.width ?? natural.width, height: natural.height * clamped)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let natural = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        subview.place(
            at: CGPoint(x: bounds.minX, y: bounds.minY),
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: natural.height)
        )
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
        let alpha = Double(min(1, max(0, (clamped - 0.14) / 0.86)))
        CollapsibleHeightLayout(progress: clamped) {
            content
                .opacity(alpha)
                .offset(y: (1 - clamped) * -6)
                .scaleEffect(0.97 + 0.03 * clamped, anchor: .top)
        }
        .clipped()
        .allowsHitTesting(clamped > 0.5)
    }
}
