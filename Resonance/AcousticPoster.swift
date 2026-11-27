import SwiftUI
import UIKit
import Photos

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
    @State private var renderedImage: UIImage?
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
        "\(theme.rawValue)-\(activeStyle.rawValue)-\(completedFilterKey)-\(dataRevision)-\(isSnapshotUpToDate ? 1 : 0)"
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
        NavigationStack {
            VStack(spacing: 0) {
                if !samples.isEmpty {
                    GlassEffectContainer(spacing: 8) {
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
                                        Image(systemName: "airpodspro")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Palette.accent)
                                        Text(shortDeviceMenuLabel)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                        Image(systemName: "chevron.down")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(Palette.muted)
                                    }
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 12)
                                    .frame(height: 38)
                                    .glassEffect(.regular.interactive(), in: .capsule)
                                    .frame(minHeight: 44)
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
                                    Image(systemName: "chevron.down")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(Palette.muted)
                                }
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .frame(height: 38)
                                .glassEffect(.regular.interactive(), in: .capsule)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .tint(.primary)
                            .accessibilityLabel(L10n.tr("menu.range_title"))
                            .accessibilityIdentifier("poster-range-menu")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 6)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        if report.seconds > 0 {
                            // Exact-Paging Centered Poster Deck (0.0pt dead-center alignment on EVERY card!)
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 0) {
                                    ForEach(availableStyles) { cardStyle in
                                        VStack {
                                            posterPreviewFrame(for: cardStyle)
                                                .frame(maxWidth: 382)
                                        }
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 12)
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

                            // Clean Centered Edition Selector + 5 Tactile Material Swatches
                            VStack(spacing: 12) {
                                if availableStyles.count > 1 {
                                    HStack(spacing: 3) {
                                        ForEach(availableStyles) { item in
                                            let selected = activeStyle == item
                                            Button {
                                                guard activeStyle != item else { return }
                                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                                    scrolledStyle = item
                                                }
                                            } label: {
                                                Text(item.localizedTitle)
                                                    .font(.caption.weight(selected ? .bold : .medium))
                                                    .foregroundStyle(selected ? .primary : Palette.muted)
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.8)
                                                    .padding(.horizontal, 11)
                                                    .padding(.vertical, 7)
                                                    .background(
                                                        selected
                                                            ? (scheme == .dark ? Color.white.opacity(0.14) : Color.white)
                                                            : Color.clear,
                                                        in: Capsule()
                                                    )
                                                    .shadow(color: selected ? Color.black.opacity(0.06) : .clear, radius: 3, y: 1)
                                                    .frame(minHeight: 40)
                                                    .contentShape(Capsule())
                                            }
                                            .buttonStyle(.plain)
                                            .accessibilityIdentifier("poster-style-\(item.rawValue)")
                                        }
                                    }
                                    .padding(.horizontal, 3)
                                    .background(Palette.innerWell, in: Capsule())
                                }

                                HStack(spacing: 4) {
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
                                                .frame(width: 44, height: 44)
                                                .contentShape(Circle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(finish.localizedTitle)
                                        .accessibilityAddTraits(selected ? .isSelected : [])
                                        .accessibilityIdentifier("poster-theme-\(finish.rawValue)")
                                    }
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 8)
                            .padding(.bottom, 12)
                        } else {
                            SculptedBentoCard(padding: 24, cornerRadius: 28) {
                                ContentUnavailableView {
                                    Label(L10n.tr("empty.title"), systemImage: "waveform")
                                } description: {
                                    Text(L10n.tr("empty.desc"))
                                } actions: {
                                    GlassEffectContainer(spacing: 10) {
                                        HStack(spacing: 10) {
                                            if isSingleDevice {
                                                Button(L10n.tr("empty.show_all_devices")) {
                                                    TactileEngine.shared.lockConfirm()
                                                    hasChangedFilter = true
                                                    selectedDeviceID = "all"
                                                }
                                                .buttonStyle(.glassProminent)
                                                .tint(Palette.accent)
                                                .buttonBorderShape(.capsule)
                                            }
                                            Button(L10n.tr("empty.reset_history")) {
                                                TactileEngine.shared.lockConfirm()
                                                hasChangedFilter = true
                                                selectedDeviceID = "all"
                                                posterRange = .all
                                            }
                                            .buttonStyle(.glass)
                                            .buttonBorderShape(.capsule)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 24)
                            .frame(maxWidth: 400)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .containerRelativeFrame(.vertical, alignment: .center) { length, _ in length }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaBar(edge: .bottom) {
                if report.seconds > 0 {
                    let readyImage = isSnapshotUpToDate ? renderedImage : nil
                    GlassEffectContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                if let image = readyImage {
                                    savePosterToPhotos(image)
                                }
                            } label: {
                                Label(
                                    saveFeedback == .saved ? L10n.tr("poster.saved_btn") : L10n.tr("poster.save_btn"),
                                    systemImage: saveFeedback == .saved ? "checkmark" : "square.and.arrow.down"
                                )
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .contentTransition(.symbolEffect(.replace))
                            }
                            .buttonStyle(.glass)
                            .tint(saveFeedback == .saved ? Palette.teal : .primary)
                            .buttonBorderShape(.capsule)
                            .disabled(readyImage == nil || saveFeedback == .saving)
                            .accessibilityIdentifier("poster-save-button")

                            Button {
                                guard let image = readyImage else { return }
                                TactileEngine.shared.faderDetent()
                                presentSystemShareSheet(image: image)
                            } label: {
                                Label(L10n.tr("poster.share_btn"), systemImage: "square.and.arrow.up")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(Palette.accent)
                            .buttonBorderShape(.capsule)
                            .disabled(readyImage == nil)
                            .accessibilityIdentifier("poster-share-button")
                        }
                    }
                    .opacity(readyImage != nil ? 1 : 0.45)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: readyImage != nil)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .frame(maxWidth: 440)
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
        .onChange(of: scrolledStyle) { _, _ in
            TactileEngine.shared.faderDetent()
            saveFeedback = .idle
        }
        .onChange(of: theme) { _, _ in
            saveFeedback = .idle
        }
        .task(id: filterTaskKey) {
            guard hasChangedFilter, !samples.isEmpty else { return }
            await recomputeForSelectedFilter()
        }
        .task(id: renderTaskKey) {
            if isSnapshotUpToDate && report.seconds > 0 {
                // Debounce off-initial renders so rapid swiping through styles/themes cancels stale @3x snapshots.
                if renderedImage != nil {
                    try? await Task.sleep(for: .milliseconds(120))
                    guard !Task.isCancelled else { return }
                }
                renderPoster()
            } else {
                renderedImage = nil
            }
        }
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
                    lastDate: summary?.lastDate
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

    private func posterPreviewFrame(for cardStyle: PosterStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        return canvas(for: cardStyle)
            .environment(\.colorScheme, theme.isLight ? .light : .dark)
            .fixedSize(horizontal: false, vertical: true)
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
            .animation(reduceMotion ? nil : Motion.fluid, value: theme)
    }

    @MainActor
    private func renderPoster() {
        // Full-bleed opaque @3x render via cgImage directly (eliminates redundant second UIGraphicsImageRenderer pass!)
        let renderer = ImageRenderer(
            content: canvas(for: activeStyle)
                .environment(\.colorScheme, theme.isLight ? .light : .dark)
                .environment(\.calendar, calendar)
                .frame(width: 390)
        )
        renderer.scale = 3.0
        renderer.isOpaque = true
        if let cg = renderer.cgImage {
            renderedImage = UIImage(cgImage: cg, scale: renderer.scale, orientation: .up)
        } else if let raw = renderer.uiImage {
            renderedImage = raw
        }
    }

    @ViewBuilder
    private func canvas(for cardStyle: PosterStyle) -> some View {
        switch cardStyle {
        case .summary:
            summaryPosterCanvas()
        case .awards:
            awardsPosterCanvas()
        case .dna:
            dnaPosterCanvas()
        case .yearwall:
            yearWallPosterCanvas()
        case .minimal:
            minimalEditorialCanvas()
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

    private func summaryPosterCanvas() -> some View {
        let days = report.insights.activeDays
        let dailyVal = days > 1 ? duration(report.insights.activeDayAverage) : duration(report.seconds)
        let peakVal = signature.hourRange(signature.peakHour)
        let streakVal = L10n.days(report.insights.longestStreak)
        let heroKind = topDevice?.headphone.visualKind ?? .airPodsPro
        let maxHour = max(signature.hours.max() ?? 1, 1)

        return ZStack {
            LinearGradient(colors: theme.backgroundColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            RadialGradient(
                colors: [theme.accent.opacity(theme.isLight ? 0.14 : 0.26), .clear],
                center: UnitPoint(x: 0.25, y: 0.22),
                startRadius: 8,
                endRadius: 220
            )

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("app.title"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.primaryInk)
                    Spacer()
                    Text([periodLabel, deviceLabel].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                }

                HStack(alignment: .center, spacing: 14) {
                    HardwareProductView(kind: heroKind, assetName: topDevice?.headphone.productAssetName, size: 116, synchronous: true)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(persona.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.accent)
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
                            Text(resolvedTopName + (isSingleDevice ? singleSuffix : " · \(topShare)"))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                        }

                        if !isSingleDevice, let freq = mostFreq, freq.id != top.id, freq.sessions > 0 {
                            HStack {
                                Text(L10n.tr("highlights.award.most_frequent"))
                                    .font(.caption2)
                                    .foregroundStyle(theme.secondaryInk)
                                Spacer()
                                Text("\(freq.headphone.disambiguatedName(among: allHeadphones)) · \(L10n.sessions(freq.sessions))")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(theme.primaryInk)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 2: Headphone Awards Poster

    private func awardsPosterCanvas() -> some View {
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

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("app.title"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.primaryInk)
                    Spacer()
                    Text(periodLabel)
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("poster.awards_headline"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.5)
                        .foregroundStyle(theme.primaryInk)
                    Text(L10n.fmt("poster.awards_subtitle_fmt", duration(report.seconds), devices.count))
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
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
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 3: Playful Listening DNA Poster (24h Luminous Ring + Personality & Records)

    private func dnaPosterCanvas() -> some View {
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

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("app.title"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.primaryInk)
                    Spacer()
                    Text(periodLabel)
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
                }

                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 4) {
                            Image(systemName: persona.symbol)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.accent)
                            Text(L10n.tr("poster.dna.kicker"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.accent)
                        }
                        Text(persona.title)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(persona.code)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(theme.accent)
                            .padding(.horizontal, 9).padding(.vertical, 3.5)
                            .background(theme.accent.opacity(theme.isLight ? 0.12 : 0.20), in: Capsule())
                        Text(ReportLocalizationCache.usesCJKPunctuation ? "「\(persona.motto)」" : "“\(persona.motto)”")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(theme.secondaryInk)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }

                    Spacer(minLength: 4)

                    miniSonicDial
                        .frame(width: 108, height: 108)
                }

                HStack(spacing: 6) {
                    ForEach(persona.tags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.primaryInk.opacity(0.88))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(theme.tileFill, in: Capsule())
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    if let styleTag {
                        Text(styleTag)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(theme.warmAccent)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(theme.warmAccent.opacity(theme.isLight ? 0.12 : 0.18), in: Capsule())
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 0)
                }

                // 4 Bipolar NetEase-Style Trait Micro-Bars on DNA Poster (Canvas for deterministic ImageRenderer layout)
                let axisCols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                LazyVGrid(columns: axisCols, spacing: 8) {
                    ForEach(persona.axes) { axis in
                        let v = min(max(axis.value, 0.08), 0.92)
                        VStack(spacing: 4) {
                            HStack {
                                Text(axis.leftLabel)
                                    .font(.system(size: 9.5, weight: v < 0.5 ? .bold : .medium))
                                    .foregroundStyle(v < 0.5 ? theme.primaryInk : theme.secondaryInk)
                                Spacer()
                                Text(axis.rightLabel)
                                    .font(.system(size: 9.5, weight: v >= 0.5 ? .bold : .medium))
                                    .foregroundStyle(v >= 0.5 ? theme.primaryInk : theme.secondaryInk)
                            }
                            Canvas { ctx, size in
                                let w = size.width
                                let midY = size.height / 2
                                let trackRect = CGRect(x: 0, y: midY - 2, width: w, height: 4)
                                ctx.fill(Path(roundedRect: trackRect, cornerRadius: 2), with: .color(theme.rule))

                                let x0 = min(w * 0.5, w * v)
                                let sw = max(4, abs(w * v - w * 0.5))
                                let segRect = CGRect(x: x0, y: midY - 2, width: sw, height: 4)
                                ctx.fill(Path(roundedRect: segRect, cornerRadius: 2), with: .color(theme.accent))

                                let cx = min(max(4.0, w * v), max(4.0, w - 4.0))
                                let knobRect = CGRect(x: cx - 3.75, y: midY - 3.75, width: 7.5, height: 7.5)
                                ctx.fill(Path(ellipseIn: knobRect), with: .color(theme.primaryInk))
                            }
                            .frame(height: 10)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
                LazyVGrid(columns: cols, spacing: 10) {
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
                .padding(.horizontal, 12).padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 4: Annual Contribution Wall Poster (GitHub-Style Year-in-Pixels!)

    private func yearWallPosterCanvas() -> some View {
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

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.tr("app.title"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(theme.primaryInk)
                    Spacer()
                    Text(deviceLabel)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.secondaryInk)
                        .lineLimit(1)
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
                    Text(slicePeriodLabel)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    Text(L10n.tr("common.less"))
                    ForEach(0..<5, id: \.self) { lvl in
                        RoundedRectangle(cornerRadius: 2.2)
                            .fill(theme.heatmapColor(level: lvl))
                            .frame(width: 9, height: 9)
                    }
                    Text(L10n.tr("common.more"))
                }
                .font(.system(size: 9.5))
                .foregroundStyle(theme.secondaryInk)
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Edition 5: Editorial Minimalist Poster (Swiss Gallery Aesthetic)

    private func minimalEditorialCanvas() -> some View {
        let heroKind = topDevice?.headphone.visualKind ?? .airPodsPro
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

            VStack(spacing: 18) {
                HStack {
                    Text(L10n.tr("app.title"))
                        .font(.caption.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(theme.secondaryInk)
                    Spacer()
                    Text(L10n.tr("poster.minimal.caption"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(theme.accent)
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
                    Text("\(persona.title) · \(L10n.fmt("hero.active_days_fmt", report.insights.activeDays))")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.secondaryInk)
                }

                Rectangle().fill(theme.rule).frame(height: 0.6)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(topDevice?.headphone.localizedName ?? deviceLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)
                        Text(periodLabel)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryInk)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(signature.hourRange(signature.peakHour))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accent)
                        Text(L10n.tr("gear.peak_hour"))
                            .font(.caption2)
                            .foregroundStyle(theme.secondaryInk)
                    }
                }
            }
            .padding(24)
        }
        .frame(maxWidth: .infinity)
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
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.tileFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func posterTile(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2).foregroundStyle(theme.secondaryInk)
            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(theme.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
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
