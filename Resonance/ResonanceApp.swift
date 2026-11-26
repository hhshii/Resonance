import Observation
import SwiftUI

enum ResonanceSpace: Hashable {
    case overview, charts, headphones

    var title: String {
        switch self {
        case .overview: L10n.tr("tab.overview")
        case .charts: L10n.tr("tab.rhythm")
        case .headphones: L10n.tr("tab.headphones")
        }
    }
}

@main struct ResonanceApp: App {
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguagePreference.system.rawValue
    @AppStorage("appThemeColor") private var appThemeColorRaw: String = AppThemeColor.sapphire.rawValue

    init() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-ResonanceResetLanguage") {
            UserDefaults.standard.removeObject(forKey: "appLanguage")
        }
        #endif
        let initialTheme = AppThemeColor.resolved(
            rawValue: UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue
        )
        Palette.setTheme(initialTheme)
    }

    private var resolvedAppearance: AppAppearancePreference {
        AppAppearancePreference.resolved(rawValue: appearanceRaw)
    }

    private var resolvedTheme: AppThemeColor {
        AppThemeColor.resolved(rawValue: appThemeColorRaw)
    }

    private var resolvedLocale: Locale {
        if let pref = AppLanguagePreference(rawValue: appLanguageRaw), pref != .system {
            return pref.locale
        }
        return .autoupdatingCurrent
    }

    var body: some Scene {
        let theme = resolvedTheme
        let _ = Palette.setTheme(theme)
        WindowGroup {
            ListeningView()
                .environment(\.locale, resolvedLocale)
                .environment(\.appThemeColor, theme)
                .tint(theme.accent)
                .onAppear {
                    Palette.setTheme(theme)
                    AppAppearancePreference.applyToWindows(resolvedAppearance)
                }
                .onChange(of: appearanceRaw) { _, _ in
                    AppAppearancePreference.applyToWindows(resolvedAppearance)
                }
                .onChange(of: appThemeColorRaw) { _, newRaw in
                    Palette.setTheme(AppThemeColor.resolved(rawValue: newRaw))
                }
        }
    }
}

private struct ReportKey: Hashable, Sendable {
    let revision: Int
    let range: ListeningRange
    let device: String
    let custom: ClosedRange<Date>?
    let day: Date
    let calendar: Calendar
    let language: String
}

private struct ReportSnapshot: Sendable {
    let key: ReportKey
    let report: ListeningReport
    let devices: [DeviceListeningTotal]
    let signature: ListeningSignature
    let persona: AcousticPersona
    let highlights: ListeningHighlights
}

private enum AppModal: String, Identifiable {
    case poster, methodology, customDate, settings, monthJump
    var id: Self { self }
}

struct ListeningView: View {
    @StateObject private var store = ListeningStore()
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguagePreference.system.rawValue
    @AppStorage("appThemeColor") private var appThemeColorRaw: String = AppThemeColor.sapphire.rawValue
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    @Environment(\.calendar) private var calendar
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @State private var today = Date.now
    @State private var space: ResonanceSpace = .overview
    @State private var chartSection: ChartStudioSection = .trend
    @State private var chosenCalendarDate: Date?
    @State private var monthJumpAnchor: Date?
    @State private var inspectedDay: ListeningDay?
    @State private var modal: AppModal?
    @State private var customStart = Calendar.current.date(byAdding: .day, value: -29, to: .now) ?? .now
    @State private var customEnd = Date.now
    @State private var snapshots: [ReportSnapshot] = []
    @State private var lastOverviewSnapshot: ReportSnapshot?
    @State private var lastAllSnapshot: ReportSnapshot?

    @State private var inspectedDevice: DeviceListeningTotal?
    @State private var inspectedDeviceReport: ListeningReport?
    @State private var onboardingRevealed = false

    private var normalizedCustomRange: ClosedRange<Date>? {
        guard store.range == .custom else { return nil }
        return min(customStart, customEnd)...max(customStart, customEnd)
    }

    private var allKey: ReportKey {
        .init(revision: store.revision, range: store.range, device: "all",
              custom: normalizedCustomRange,
              day: calendar.startOfDay(for: today), calendar: calendar, language: appLanguageRaw)
    }

    private var overviewKey: ReportKey {
        .init(revision: store.revision, range: store.range, device: store.selectedDevice,
              custom: normalizedCustomRange,
              day: calendar.startOfDay(for: today), calendar: calendar, language: appLanguageRaw)
    }

    private var inspectedDeviceKey: ReportKey? {
        guard let target = inspectedDevice else { return nil }
        return .init(revision: store.revision, range: store.range, device: target.id,
                     custom: normalizedCustomRange,
                     day: calendar.startOfDay(for: today), calendar: calendar, language: appLanguageRaw)
    }

    private var currentAll: ReportSnapshot? { snapshots.first { $0.key == allKey } }
    private var currentOverview: ReportSnapshot? { snapshots.first { $0.key == overviewKey } }

    private var coldLaunchSnapshot: ReportSnapshot? {
        guard let cached = store.cachedLaunch,
              cached.isCompatible(
                range: store.range,
                day: calendar.startOfDay(for: today),
                calendar: calendar,
                excludedDeviceIDs: store.excludedDeviceIDs.sorted()
              ) else {
            return nil
        }
        let totals = cached.headphones.compactMap { item -> DeviceListeningTotal? in
            guard let seconds = cached.deviceTotals[item.id], seconds > 0 else { return nil }
            let summary = cached.report.deviceSummaries[item.id]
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
        return ReportSnapshot(
            key: allKey,
            report: cached.report,
            devices: totals,
            signature: ListeningSignature(report: cached.report),
            persona: AcousticPersona(report: cached.report),
            highlights: ListeningHighlights(
                report: cached.report,
                devices: totals,
                allHeadphones: cached.headphones,
                calendar: calendar,
                duration: L10n.duration
            )
        )
    }

    private var displayedAllSnapshot: ReportSnapshot? {
        guard let snap = currentAll ?? lastAllSnapshot ?? coldLaunchSnapshot else { return nil }
        return snap.key.language == appLanguageRaw ? snap : relocalized(snap, language: appLanguageRaw)
    }
    private var displayedOverviewSnapshot: ReportSnapshot? {
        if store.selectedDevice == "all" { return displayedAllSnapshot }
        guard let snap = currentOverview ?? lastOverviewSnapshot ?? displayedAllSnapshot else { return nil }
        return snap.key.language == appLanguageRaw ? snap : relocalized(snap, language: appLanguageRaw)
    }

    private var activeHeadphone: Headphones? {
        store.headphones.first { $0.id == store.selectedDevice }
    }

    private var overviewDeviceDisplayName: String {
        guard store.selectedDevice != "all",
              let found = activeHeadphone else { return L10n.tr("common.all_headphones") }
        return found.disambiguatedName(among: store.headphones)
    }

    private var hasActiveFilter: Bool {
        store.range != .all
    }

    var body: some View {
        let _ = appLanguageRaw // trigger live re-evaluation of localized copy when user changes language in Settings
        let activeTheme = AppThemeColor.resolved(rawValue: appThemeColorRaw)
        let _ = Palette.setTheme(activeTheme)
        ZStack {
            if !store.hasDisplayableData {
                StudioAtmosphereBackdrop()
                appleStudioOnboarding
                    .id("\(appLanguageRaw)-\(appThemeColorRaw)")
            } else {
                TabView(selection: $space) {
                    Tab(L10n.tr("tab.overview"), systemImage: "waveform", value: ResonanceSpace.overview) {
                        tabCanvas(for: .overview, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil) { snapshot in
                            OverviewStage(
                                report: snapshot.report,
                                signature: snapshot.signature,
                                persona: snapshot.persona,
                                devices: snapshot.devices,
                                periodLabel: period(snapshot.report),
                                duration: L10n.duration,
                                onOpenHourly: {
                                    chartSection = .clock
                                    space = .charts
                                },
                                onRefresh: { await store.refresh() }
                            )
                        }
                    }

                    Tab(L10n.tr("tab.rhythm"), systemImage: "clock.fill", value: ResonanceSpace.charts) {
                        tabCanvas(for: .charts, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil) { snapshot in
                            ChartsStudioStage(
                                section: $chartSection,
                                chosenCalendarDate: $chosenCalendarDate,
                                report: snapshot.report,
                                signature: snapshot.signature,
                                highlights: snapshot.highlights,
                                duration: L10n.duration,
                                onInspectDay: { day in
                                    inspectedDay = day
                                },
                                onOpenMonthJump: { month in
                                    monthJumpAnchor = month
                                    modal = .monthJump
                                },
                                onRefresh: { await store.refresh() }
                            )
                        }
                    }

                    Tab(L10n.tr("tab.headphones"), systemImage: "airpodspro", value: ResonanceSpace.headphones) {
                        tabCanvas(for: .headphones, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil, allowEmptyDeviceReport: true) { snapshot in
                            HeadphonesStudioStage(
                                devices: snapshot.devices,
                                awards: snapshot.highlights.awards,
                                allHeadphones: store.headphones,
                                duration: L10n.duration,
                                onInspectDevice: { openDeviceDetail($0) },
                                onRefresh: { await store.refresh() }
                            )
                        }
                    }
                }
                .id("\(appLanguageRaw)-\(appThemeColorRaw)")
                .tabViewStyle(.tabBarOnly)
                .tabBarMinimizeBehavior(.onScrollDown)
            }
        }
        .tint(activeTheme.accent)
        .onChange(of: appLanguageRaw) { _, newLang in
            snapshots = snapshots.map { relocalized($0, language: newLang) }
            if let lastAll = lastAllSnapshot {
                lastAllSnapshot = relocalized(lastAll, language: newLang)
            }
            if let lastOverview = lastOverviewSnapshot {
                lastOverviewSnapshot = relocalized(lastOverview, language: newLang)
            }
        }
        .task(id: allKey) { await buildReport(allKey, isAll: true) }
        .task(id: overviewKey) {
            if overviewKey != allKey {
                await buildReport(overviewKey, isAll: false)
            }
        }
        .task(id: inspectedDeviceKey) { await buildInspectedDeviceReport() }
        .task {
            TactileEngine.shared.prepare()
            await store.restoreSource()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                today = .now
                TactileEngine.shared.prepare()
                Task { await store.refreshWhenActive() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            today = .now
            Task { await store.refreshWhenActive() }
        }
        .sheet(item: $inspectedDevice, onDismiss: {
            inspectedDeviceReport = nil
        }) { inspected in
            let allDevices = displayedAllSnapshot?.devices ?? [inspected]
            let liveDevice = allDevices.first(where: { $0.id == inspected.id }) ?? inspected
            let allSec = allDevices.reduce(0) { $0 + $1.seconds }
            HeadphoneDetailOverlay(
                device: liveDevice,
                totalAllDevicesSeconds: allSec,
                deviceReport: inspectedDeviceReport,
                allDevices: allDevices,
                allHeadphones: store.headphones,
                samples: store.samples,
                currentRange: store.range,
                customStart: customStart,
                customEnd: customEnd,
                periodLabel: inspectedDeviceReport.map { period($0) } ?? store.range.label,
                duration: L10n.duration,
                onDismiss: {
                    inspectedDevice = nil
                }
            )
        }
        .sheet(item: $inspectedDay) { day in
            let liveDay = displayedAllSnapshot?.report.days.first(where: {
                calendar.isDate($0.date, inSameDayAs: day.date)
            }) ?? day
            TimelineDaySheet(
                day: liveDay,
                averageDaySeconds: displayedAllSnapshot?.report.insights.activeDayAverage ?? 0,
                duration: L10n.duration
            )
        }
        .sheet(item: $modal) { route in
            switch route {
            case .poster:
                let useOverviewDevice = (space == .overview && store.selectedDevice != "all")
                if let snap = (useOverviewDevice ? displayedOverviewSnapshot : displayedAllSnapshot) {
                    let allDevices = displayedAllSnapshot?.devices ?? snap.devices
                    let posterDevice = useOverviewDevice
                        ? allDevices.first(where: { $0.id == store.selectedDevice }) ?? allDevices.first
                        : allDevices.first
                    PosterStudioSheet(
                        report: snap.report,
                        signature: snap.signature,
                        persona: snap.persona,
                        topDevice: posterDevice,
                        devices: allDevices,
                        allHeadphones: store.headphones,
                        samples: store.samples,
                        initialRange: store.range,
                        initialCustomStart: customStart,
                        initialCustomEnd: customEnd,
                        targetDeviceID: useOverviewDevice ? store.selectedDevice : "all",
                        periodLabel: period(snap.report),
                        deviceLabel: useOverviewDevice ? overviewDeviceDisplayName : L10n.tr("common.all_headphones"),
                        duration: L10n.duration
                    )
                } else {
                    ProgressView()
                }
            case .customDate:
                CustomDateSheet(customStart: $customStart, customEnd: $customEnd) {
                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                        store.range = .custom
                    }
                }
            case .methodology:
                MethodologySheet()
            case .monthJump:
                if let rep = displayedAllSnapshot?.report {
                    let months = rep.periods(.month)
                    let activeMonth = monthJumpAnchor ?? chosenCalendarDate ?? rep.days.last?.date ?? .now
                    MonthJumpSheet(
                        months: months,
                        selectedMonth: activeMonth,
                        calendar: calendar,
                        duration: L10n.duration
                    ) { picked in
                        let startIdx = rep.days.firstIndex(where: { $0.date >= picked }) ?? 0
                        let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: picked) ?? picked
                        let endIdx = rep.days.firstIndex(where: { $0.date >= nextMonthStart }) ?? rep.days.count
                        let slice = startIdx < endIdx ? Array(rep.days[startIdx..<endIdx]) : []
                        chosenCalendarDate = slice.last(where: { $0.seconds > 0 })?.date ?? slice.first?.date ?? picked
                    }
                } else {
                    ProgressView()
                }
            case .settings:
                SettingsSheet(
                    store: store,
                    hasActiveFilter: hasActiveFilter,
                    previewReport: displayedAllSnapshot?.report ?? ListeningReport(),
                    previewSignature: displayedAllSnapshot?.signature ?? ListeningSignature(report: ListeningReport()),
                    previewPersona: displayedAllSnapshot?.persona ?? AcousticPersona(report: ListeningReport()),
                    previewDevices: displayedAllSnapshot?.devices ?? [],
                    onResetFilters: {
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            store.range = .all
                            store.selectedDevice = "all"
                        }
                    },
                    onApplyDefaultRange: { target in
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            store.range = target
                        }
                    }
                )
            }
        }
    }

    private func selectRange(_ target: ListeningRange) {
        TactileEngine.shared.faderDetent()
        if target == .custom {
            modal = .customDate
        } else {
            withAnimation(reduceMotion ? nil : Motion.fluid) {
                store.range = target
            }
        }
    }

    // MARK: - Studio Canvas with Scroll-Aware Frosted Native Liquid Glass Top Header

    @ViewBuilder
    private func tabCanvas<Content: View>(
        for targetSpace: ResonanceSpace,
        expectedKey: ReportKey,
        snapshot: ReportSnapshot?,
        spotlight: HeadphoneVisualKind?,
        allowEmptyDeviceReport: Bool = false,
        @ViewBuilder content: @escaping (ReportSnapshot) -> Content
    ) -> some View {
        StudioTabChrome(spotlight: spotlight) {
            studioTopBar(for: targetSpace, snapshot: snapshot)
        } content: {
            VStack(spacing: 0) {
                if let error = store.error {
                    errorBanner(error)
                        .padding(.horizontal, 18)
                        .padding(.top, 4)
                }

                if store.allHeadphonesExcluded {
                    allExcludedStage
                } else if let snapshot {
                    if snapshot.key == expectedKey && snapshot.report.seconds == 0 && (!allowEmptyDeviceReport || snapshot.devices.isEmpty) {
                        emptyFilterStage(for: targetSpace)
                    } else {
                        content(snapshot)
                    }
                } else {
                    DashboardLoadingPlaceholder()
                        .padding(.horizontal, 18)
                        .padding(.top, 20)
                    Spacer()
                }
            }
        }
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

    private func studioTopBar(for targetSpace: ResonanceSpace, snapshot: ReportSnapshot?) -> some View {
        let subtitle: String = {
            if let rep = snapshot?.report, rep.seconds > 0 {
                return period(rep)
            }
            return store.range.label
        }()
        let quickRanges: [ListeningRange] = [.week, .month, .quarter, .year, .all, .custom]
        let hasData = (snapshot?.report.seconds ?? 0) > 0
        let isCompactHeight = verticalSizeClass == .compact
        let pillSize: CGFloat = isCompactHeight ? 32 : 36

        return HStack(alignment: .center, spacing: 8) {
            Group {
                if isCompactHeight {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(targetSpace == .overview ? L10n.tr("app.title") : targetSpace.title)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .tracking(-0.4)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(targetSpace == .overview ? L10n.tr("app.title") : targetSpace.title)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .tracking(-0.5)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                        Text(subtitle)
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                }
            }
            .layoutPriority(0)

            Spacer(minLength: 4)

            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    // Compact integrated Liquid Glass time-range menu (reclaims ~60pt vertical height!)
                    Menu {
                        ForEach(quickRanges) { item in
                            Button {
                                selectRange(item)
                            } label: {
                                if store.range == item {
                                    Label(item.label, systemImage: "checkmark")
                                } else {
                                    Text(item.label)
                                }
                            }
                            .accessibilityIdentifier("inline-range-\(item.rawValue)")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(shortRangeLabel(store.range))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Palette.muted)
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, isCompactHeight ? 10 : 11)
                        .frame(height: pillSize)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .tint(.primary)
                    .accessibilityLabel(L10n.tr("menu.range_title"))
                    .accessibilityIdentifier("top-range-menu")

                    if !typeSize.isAccessibilitySize {
                        Button {
                            guard hasData else { return }
                            TactileEngine.shared.faderDetent()
                            modal = .poster
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: isCompactHeight ? 13 : 14, weight: .semibold))
                                .foregroundStyle(hasData ? Color.primary : Palette.muted)
                                .frame(width: pillSize, height: pillSize)
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                        .disabled(!hasData)
                        .accessibilityLabel(L10n.tr("menu.poster"))
                        .accessibilityIdentifier("open-poster-studio")
                    }

                    Button {
                        TactileEngine.shared.faderDetent()
                        modal = .settings
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: isCompactHeight ? 13 : 14, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: pillSize, height: pillSize)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                    .accessibilityLabel(L10n.tr("settings.title"))
                    .accessibilityIdentifier("open-settings-button")
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func openDeviceDetail(_ device: DeviceListeningTotal) {
        withAnimation(reduceMotion ? nil : Motion.fluid) {
            inspectedDevice = device
        }
    }

    // MARK: - Studio Onboarding (Pure Vector Living Acoustic Core, Zero Demo Mode)

    private var appleStudioOnboarding: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topTrailing) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        Spacer(minLength: 18)

                    LivingAcousticCore(
                        hours: [0.1, 0.05, 0, 0, 0, 0.1, 0.3, 0.65, 0.9, 0.7, 0.85, 1.0,
                                0.75, 0.6, 0.55, 0.68, 0.72, 0.8, 0.6, 0.45, 0.55, 0.82, 0.45, 0.2],
                        badgeText: L10n.tr("app.title"),
                        size: 236,
                        animated: true
                    )
                    .scaleEffect(onboardingRevealed || reduceMotion ? 1.0 : 0.94)
                    .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.72, bounce: 0.16), value: onboardingRevealed)

                    VStack(spacing: 10) {
                        Text(store.isLoading
                             ? L10n.tr("onboarding.loading")
                             : (store.didRequest ? L10n.tr("onboarding.empty_title") : L10n.tr("onboarding.hero_title")))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .tracking(-0.6)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)

                        Text(store.didRequest ? L10n.tr("onboarding.empty_desc") : L10n.tr("onboarding.hero_desc"))
                            .font(.subheadline)
                            .foregroundStyle(Palette.muted)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                            .padding(.horizontal, 8)
                    }
                    .offset(y: onboardingRevealed || reduceMotion ? 0 : 14)
                    .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.64, bounce: 0.12).delay(0.08), value: onboardingRevealed)

                    if !store.isLoading && !store.didRequest {
                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14) {
                            onboardingFeature("airpodspro", Palette.accent, L10n.tr("onboarding.feat1.title"), L10n.tr("onboarding.feat1.desc"))
                            EditorialRule()
                            onboardingFeature("clock", Palette.amber, L10n.tr("onboarding.feat2.title"), L10n.tr("onboarding.feat2.desc"))
                            EditorialRule()
                            onboardingFeature("lock.shield", Palette.teal, L10n.tr("onboarding.feat3.title"), L10n.tr("onboarding.feat3.desc"))
                        }
                        .offset(y: onboardingRevealed || reduceMotion ? 0 : 18)
                        .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.64, bounce: 0.12).delay(0.16), value: onboardingRevealed)
                    }

                    if store.isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(L10n.tr("onboarding.connecting"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.muted)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 12)
                        .glassEffect(.regular, in: .capsule)
                    } else {
                        VStack(spacing: 12) {
                            Button {
                                TactileEngine.shared.lockConfirm()
                                Task { if store.didRequest { await store.refresh() } else { await store.request() } }
                            } label: {
                                Label(store.didRequest ? L10n.tr("onboarding.retry_read") : L10n.tr("menu.connect"),
                                      systemImage: store.didRequest ? "arrow.clockwise" : "heart.text.square")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(Palette.accent)
                            .buttonBorderShape(.capsule)
                            .accessibilityIdentifier("connect-health-button")

                            if store.didRequest {
                                Button {
                                    if let url = URL(string: "x-apple-health://") { openURL(url) }
                                } label: {
                                    Label(L10n.tr("onboarding.open_health"), systemImage: "arrow.up.right.square")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                }
                                .buttonStyle(.glass)
                                .buttonBorderShape(.capsule)
                            }

                            Button(L10n.tr("onboarding.methodology_link")) {
                                modal = .methodology
                            }
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Palette.muted)
                            .accessibilityIdentifier("onboarding-methodology")
                        }
                        .offset(y: onboardingRevealed || reduceMotion ? 0 : 16)
                        .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.64, bounce: 0.12).delay(0.24), value: onboardingRevealed)
                    }

                        Spacer(minLength: 20)
                    }
                    .padding(.horizontal, 22)
                    .frame(minHeight: proxy.size.height)
                    .onAppear {
                        onboardingRevealed = true
                    }
                }

                Button {
                    TactileEngine.shared.faderDetent()
                    modal = .settings
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
                .padding(.trailing, 18)
                .padding(.top, 8)
                .accessibilityLabel(L10n.tr("settings.title"))
                .accessibilityIdentifier("onboarding-settings-button")
            }
        }
    }

    private func onboardingFeature(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .symbolEffect(.breathe.plain.byLayer, options: .repeating, isActive: onboardingRevealed && !reduceMotion)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.13), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var allExcludedStage: some View {
        VStack(spacing: 16) {
            Spacer()
            SculptedBentoCard(padding: 24, cornerRadius: 28) {
                ContentUnavailableView {
                    Label(L10n.tr("empty.all_excluded_title"), systemImage: "eye.slash")
                } description: {
                    Text(L10n.tr("empty.all_excluded_desc"))
                } actions: {
                    Button(L10n.tr("settings.excluded.restore_all")) {
                        TactileEngine.shared.lockConfirm()
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            store.restoreAllExcludedHeadphones()
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Palette.accent)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("all-excluded-restore-button")

                    Button(L10n.tr("empty.open_settings")) {
                        TactileEngine.shared.faderDetent()
                        modal = .settings
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .accessibilityIdentifier("all-excluded-open-settings")
                }
            }
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    private func emptyFilterStage(for targetSpace: ResonanceSpace) -> some View {
        VStack(spacing: 16) {
            Spacer()
            SculptedBentoCard(padding: 24, cornerRadius: 28) {
                ContentUnavailableView {
                    Label(L10n.tr("empty.title"), systemImage: "waveform")
                } description: {
                    Text(L10n.tr("empty.desc"))
                } actions: {
                    if targetSpace == .overview && store.selectedDevice != "all" {
                        Button(L10n.tr("empty.show_all_devices")) {
                            TactileEngine.shared.lockConfirm()
                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                store.selectedDevice = "all"
                            }
                        }
                        .buttonStyle(.glassProminent)
                        .tint(Palette.accent)
                        .buttonBorderShape(.capsule)
                    }
                    Button(L10n.tr("empty.reset_history")) {
                        TactileEngine.shared.lockConfirm()
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            store.range = .all
                            store.selectedDevice = "all"
                        }
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    private func errorBanner(_ error: String) -> some View {
        Label(error, systemImage: "exclamationmark.triangle")
            .font(.footnote.weight(.medium))
            .foregroundStyle(Palette.volume)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.volume.opacity(0.10), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Asynchronous Snapshot & Dedicated Headphone Report Builders

    private func buildReport(_ expected: ReportKey, isAll: Bool) async {
        snapshots.removeAll { $0.key.revision != expected.revision }
        if let cached = snapshots.first(where: { $0.key == expected }) {
            if isAll { lastAllSnapshot = cached }
            if expected == overviewKey { lastOverviewSnapshot = cached }
            return
        }
        let samples = store.samples
        guard !samples.isEmpty else {
            snapshots.removeAll()
            if isAll { lastAllSnapshot = nil }
            lastOverviewSnapshot = nil
            return
        }
        let headphones = store.headphones
        let task = Task.detached(priority: .userInitiated) { () -> (ReportSnapshot, [String: Double]) in
            let result = ListeningReport.analyze(samples, range: expected.range, device: expected.device,
                today: expected.day, calendar: expected.calendar, custom: expected.custom)
            let totals = headphones.compactMap { item -> DeviceListeningTotal? in
                guard let seconds = result.devices[item.id], seconds > 0 else { return nil }
                let summary = result.report.deviceSummaries[item.id]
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
            let highlights = ListeningHighlights(
                report: result.report,
                devices: totals,
                allHeadphones: headphones,
                calendar: expected.calendar,
                duration: L10n.duration
            )
            let snap = ReportSnapshot(key: expected, report: result.report, devices: totals,
                                      signature: ListeningSignature(report: result.report),
                                      persona: AcousticPersona(report: result.report),
                                      highlights: highlights)
            return (snap, result.devices)
        }
        let (result, rawDevices) = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled else { return }
        let stillRelevant = (isAll && allKey == expected) || (!isAll && overviewKey == expected)
        guard stillRelevant else { return }
        snapshots = [result] + snapshots.filter { $0.key != expected }.prefix(23)
        if isAll { lastAllSnapshot = result }
        if overviewKey == expected { lastOverviewSnapshot = result }
        if expected.device == "all" && expected.range != .custom {
            store.persistLaunchCache(
                report: result.report,
                deviceTotals: rawDevices,
                headphones: headphones,
                range: expected.range,
                day: expected.day,
                calendar: expected.calendar
            )
        }
    }

    private func buildInspectedDeviceReport() async {
        guard let target = inspectedDevice, let targetKey = inspectedDeviceKey else {
            inspectedDeviceReport = nil
            return
        }
        if let cached = snapshots.first(where: { $0.key == targetKey }) {
            inspectedDeviceReport = cached.report
            return
        }
        let samples = store.samples
        guard !samples.isEmpty else {
            inspectedDeviceReport = nil
            return
        }
        let range = targetKey.range
        let custom = targetKey.custom
        let day = targetKey.day
        let cal = targetKey.calendar
        let task = Task.detached(priority: .userInitiated) {
            ListeningReport.make(samples, range: range, device: target.id, today: day, calendar: cal, custom: custom)
        }
        let report = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled, inspectedDeviceKey == targetKey else { return }
        inspectedDeviceReport = report
    }

    private func relocalized(_ snapshot: ReportSnapshot, language: String) -> ReportSnapshot {
        let newKey = ReportKey(
            revision: snapshot.key.revision,
            range: snapshot.key.range,
            device: snapshot.key.device,
            custom: snapshot.key.custom,
            day: snapshot.key.day,
            calendar: snapshot.key.calendar,
            language: language
        )
        let highlights = ListeningHighlights(
            report: snapshot.report,
            devices: snapshot.devices,
            allHeadphones: store.headphones,
            calendar: snapshot.key.calendar,
            duration: L10n.duration
        )
        return ReportSnapshot(
            key: newKey,
            report: snapshot.report,
            devices: snapshot.devices,
            signature: snapshot.signature,
            persona: AcousticPersona(report: snapshot.report),
            highlights: highlights
        )
    }

    private func period(_ report: ListeningReport) -> String {
        guard let start = report.days.first?.date, let end = report.days.last?.date else { return "" }
        if start == end { return L10n.dateYMD(start) }
        return L10n.intervalYMAbbrD(start, end)
    }
}

// MARK: - Zero-Invalidation Isolated Scroll-Aware Frosted Studio Header

@Observable
private final class StudioHeaderScrollState {
    var isScrolled = false
}

private struct StudioTabChrome<Header: View, Content: View>: View {
    let spotlight: HeadphoneVisualKind?
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    @State private var scrollState = StudioHeaderScrollState()
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        let isRegular = horizontalSizeClass == .regular
        let isCompactHeight = verticalSizeClass == .compact
        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: spotlight)

            content()
                .environment(\.setStudioHeaderScrolled) { scrolled in
                    if scrollState.isScrolled != scrolled {
                        scrollState.isScrolled = scrolled
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    header()
                        .padding(.horizontal, isRegular ? 24 : 18)
                        .frame(maxWidth: isRegular ? 1180 : 640)
                        .frame(maxWidth: .infinity)
                        .padding(.top, isCompactHeight ? 2 : 4)
                        .padding(.bottom, isCompactHeight ? 4 : 8)
                        .background {
                            StudioScrolledHeaderFill(state: scrollState)
                        }
                }
        }
    }
}

private struct StudioScrolledHeaderFill: View {
    let state: StudioHeaderScrollState
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(Palette.canvas.opacity(scheme == .dark ? 0.56 : 0.72))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Palette.hairline).frame(height: 0.5)
            }
            .ignoresSafeArea(edges: .top)
            .opacity(state.isScrolled ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: state.isScrolled)
    }
}

private struct StudioScrollHeaderKey: EnvironmentKey {
    static let defaultValue: (Bool) -> Void = { _ in }
}

extension EnvironmentValues {
    var setStudioHeaderScrolled: (Bool) -> Void {
        get { self[StudioScrollHeaderKey.self] }
        set { self[StudioScrollHeaderKey.self] = newValue }
    }
}

extension View {
    func trackStudioScrollHeader() -> some View {
        modifier(StudioScrollHeaderTracker())
    }
}

private struct StudioScrollHeaderTracker: ViewModifier {
    @Environment(\.setStudioHeaderScrolled) private var setScrolled
    @State private var elevated = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Double.self) { geo in
                let offset = geo.contentOffset.y + geo.contentInsets.top
                return offset > 18 ? 1 : (offset < 4 ? 0 : -1)
            } action: { _, bucket in
                if bucket == 1 && !elevated {
                    elevated = true
                    setScrolled(true)
                } else if bucket == 0 && elevated {
                    elevated = false
                    setScrolled(false)
                }
            }
    }
}
