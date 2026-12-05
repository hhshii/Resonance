import Observation
import SwiftUI
import WidgetKit

enum ResonanceSpace: Hashable, Sendable {
    case today, listening, headphones

    var title: String {
        switch self {
        case .today: L10n.tr("hero.switch.tab.today")
        case .listening: L10n.tr("tab.listening")
        case .headphones: L10n.tr("tab.headphones")
        }
    }
}

@main struct ResonanceApp: App {
    @UIApplicationDelegateAdaptor(ResonanceAppDelegate.self) private var appDelegate
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("appThemeColor") private var appThemeColorRaw: String = AppThemeColor.sapphire.rawValue

    init() {
        // Clear legacy preferences that are no longer user-configurable
        UserDefaults.standard.removeObject(forKey: "appLanguage")
        UserDefaults.standard.removeObject(forKey: "overviewTodayPresentation")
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

    var body: some Scene {
        let theme = resolvedTheme
        WindowGroup {
            ListeningView()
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
                    WidgetPublication.shared.updateThemeColor(newRaw)
                }
        }
    }
}

@MainActor
private final class WidgetPublication {
    static let shared = WidgetPublication()
    private var pending: Task<Void, Never>?

    func publish(_ makeSnapshot: @escaping @Sendable () -> ResonanceWidgetSnapshot?) {
        pending?.cancel()
        let worker = Task.detached(priority: .utility, operation: makeSnapshot)
        pending = Task {
            let result = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }

            if var snapshot = result {
                snapshot.themeColorRaw = UserDefaults.standard.string(forKey: "appThemeColor")
                    ?? AppThemeColor.sapphire.rawValue
                ResonanceWidgetBridge.save(snapshot)
            } else {
                ResonanceWidgetBridge.clear()
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    func clear() {
        pending?.cancel()
        pending = nil
        ResonanceWidgetBridge.clear()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func updateThemeColor(_ rawValue: String) {
        ResonanceWidgetBridge.updateThemeColor(rawValue)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

private struct ReportKey: Hashable, Sendable {
    let revision: Int
    let range: ListeningRange
    let device: String
    let custom: ClosedRange<Date>?
    let day: Date
    let calendar: Calendar
}

private struct ReportSnapshot: Sendable {
    let key: ReportKey
    let today: TodayOverviewSummary?
    let report: ListeningReport
    let devices: [DeviceListeningTotal]
    let signature: ListeningSignature
    let persona: AcousticPersona
    let highlights: ListeningHighlights
    var todayDevices: [DeviceListeningTotal] = []
    var isFromLaunchCache: Bool = false
}

private enum ReportBuildScope {
    case all, overview, calendar
}

private struct CalendarDayInspection {
    let day: ListeningDay
    let device: String
    let averageDaySeconds: Double
}

private struct PosterPresentation {
    let snapshot: ReportSnapshot
    let headphones: [Headphones]
    let samples: [ListeningSample]
    let customDates: ClosedRange<Date>
}

private enum AppModal: Identifiable {
    case poster(PosterPresentation?)
    case methodology, settings, monthJump, healthGuide
    case filter(ListeningFilterDraft)
    case calendarDay(CalendarDayInspection)

    var id: String {
        switch self {
        case .poster: "poster"
        case .methodology: "methodology"
        case .settings: "settings"
        case .monthJump: "monthJump"
        case .healthGuide: "healthGuide"
        case .filter: "filter"
        case .calendarDay: "calendarDay"
        }
    }
}

struct ListeningView: View {
    @State private var store = ListeningStore()
    @AppStorage("appThemeColor") private var appThemeColorRaw: String = AppThemeColor.sapphire.rawValue
    @Namespace private var glassToolbarNamespace
    @Namespace private var deviceZoomNS
    @Namespace private var chartZoomNS
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @State private var todayStart = Calendar.current.startOfDay(for: .now)
    @State private var space: ResonanceSpace = {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceStartTab"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "listening", "overview", "trend", "clock", "exposure", "calendar": return .listening
            case "gear", "headphones", "compare": return .headphones
            default: return .today
            }
        }
        #endif
        return .today
    }()
    @State private var chartPath: [ChartStudioSection] = {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceStartTab"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "trend", "exposure": return [.trend]
            case "clock": return [.clock]
            case "calendar": return [.calendar]
            default: break
            }
        }
        #endif
        return []
    }()
    @State private var hardwareMode: HardwareStageMode = {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceStartTab"), idx + 1 < args.count, args[idx + 1] == "compare" {
            return .compare
        }
        #endif
        return .gallery
    }()
    @State private var chosenCalendarDate: Date?
    @State private var monthJumpAnchor: Date?
    @State private var modal: AppModal? = {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceStartModal"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "poster": return .poster(nil)
            case "settings": return .settings
            default: return nil
            }
        }
        #endif
        return nil
    }()
    @State private var customDates: ClosedRange<Date> = {
        let end = Date.now
        return (Calendar.current.date(byAdding: .day, value: -29, to: end) ?? end)...end
    }()
    @State private var snapshotCache: [ReportKey: ReportSnapshot] = [:]
    @State private var snapshotOrder: [ReportKey] = []
    @State private var launchSnapshot: ReportSnapshot?
    @State private var lastOverviewSnapshot: ReportSnapshot?
    @State private var lastAllSnapshot: ReportSnapshot?
    @State private var lastCalendarSnapshot: ReportSnapshot?

    @State private var inspectedPresentation: InspectedDevicePresentation?
    @State private var deviceReportCache: [ReportKey: ListeningReport] = [:]
    @State private var lastBriefingSyncKey: String?
    @State private var onboardingRevealed = false
    @State private var isRetryingHealth = false
    @State private var retryEmptyHintVisible = false
    @State private var retryHintTask: Task<Void, Never>?
    @State private var lastWidgetPublishKey: String = ""
    @State private var launchRouter = AppLaunchRouter.shared
    @State private var briefingCenter = ListeningBriefingCenter.shared

    private var normalizedCustomRange: ClosedRange<Date>? {
        store.range == .custom ? customDates : nil
    }

    private var allKey: ReportKey {
        .init(revision: store.revision, range: store.range, device: "all",
              custom: normalizedCustomRange,
              day: todayStart, calendar: calendar)
    }

    private var overviewKey: ReportKey {
        .init(revision: store.revision, range: store.range, device: store.selectedDevice,
              custom: normalizedCustomRange,
              day: todayStart, calendar: calendar)
    }

    private var calendarKey: ReportKey {
        .init(revision: store.revision, range: .all, device: store.selectedDevice,
              custom: nil, day: todayStart, calendar: calendar)
    }

    private var isCalendarActive: Bool { space == .listening && chartPath.last == .calendar }

    private var calendarBuildKey: ReportKey? {
        let key = calendarKey
        return isCalendarActive && key != allKey && key != overviewKey ? key : nil
    }

    private var currentCalendarSnapshot: ReportSnapshot? {
        let key = calendarKey
        if let current = snapshotCache[key] { return current }
        if lastCalendarSnapshot?.key == key { return lastCalendarSnapshot }
        if launchSnapshot?.key == key { return launchSnapshot }
        return nil
    }

    private var inspectedDeviceKey: ReportKey? {
        guard let presentation = inspectedPresentation else { return nil }
        return .init(revision: store.revision,
                     range: presentation.dayScope == nil ? store.range : .custom,
                     device: presentation.device.id,
                     custom: presentation.dayScope.map { $0...$0 } ?? normalizedCustomRange,
                     day: todayStart, calendar: calendar)
    }

    private var currentAll: ReportSnapshot? {
        guard let snapshot = snapshotCache[allKey], snapshot.today != nil else { return nil }
        return snapshot
    }
    private var currentOverview: ReportSnapshot? { snapshotCache[overviewKey] }

    private var displayedAllSnapshot: ReportSnapshot? {
        currentAll ?? lastAllSnapshot ?? launchSnapshot
    }
    private var displayedOverviewSnapshot: ReportSnapshot? {
        if store.selectedDevice == "all" { return displayedAllSnapshot }
        return currentOverview ?? lastOverviewSnapshot ?? displayedAllSnapshot
    }

    private var activeHeadphone: Headphones? {
        store.headphones.first { $0.id == store.selectedDevice }
    }

    private var overviewDeviceDisplayName: String {
        guard store.selectedDevice != "all",
              let found = activeHeadphone else { return L10n.tr("common.all_headphones") }
        return found.disambiguatedName(among: store.headphones)
    }

    private var isTodaySyncingLive: Bool {
        let syncingStore = store.isLoading || store.isAwaitingInitialLiveRead || store.isRestoringLaunchCache || store.isFilteringSamples
        let computingLive = currentAll == nil && !store.samples.isEmpty
        return syncingStore || computingLive
    }

    private func isTodayDetailsLoading(for snapshot: ReportSnapshot) -> Bool {
        isTodaySyncingLive && snapshot.isFromLaunchCache && snapshot.today?.breakdown == nil
    }

    private var hasActiveFilter: Bool {
        store.range != .all || store.selectedDevice != "all"
    }

    var body: some View {
        let activeTheme = AppThemeColor.resolved(rawValue: appThemeColorRaw)
        ZStack {
            if !store.hasDisplayableData {
                StudioAtmosphereBackdrop()
                appleStudioOnboarding
            } else {
                TabView(selection: $space) {
                    Tab(L10n.tr("hero.switch.tab.today"), systemImage: "sun.max.fill", value: ResonanceSpace.today) {
                            tabCanvas(for: .today, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil, allowEmptyDeviceReport: true) { snapshot, _ in
                                let detailsLoading = isTodayDetailsLoading(for: snapshot)
                                let today = snapshot.today ?? .empty(for: todayStart)
                                let rangeDevices = snapshot.key == allKey ? snapshot.devices : []
                                let rangeDeviceIDs = Set(rangeDevices.map(\.id))
                                let todayProfiles = rangeDevices + snapshot.todayDevices.filter { !rangeDeviceIDs.contains($0.id) }
                                ScrollView(showsIndicators: false) {
                                    TodayFullScreenStage(
                                        summary: detailsLoading && !today.hasRecord
                                            ? .empty(
                                                for: today.date,
                                                referenceAverageSeconds: today.referenceAverageSeconds,
                                                pace: today.pace
                                            )
                                            : today,
                                        allHeadphones: store.headphones,
                                        allDevices: todayProfiles,
                                        deviceZoomNamespace: deviceZoomNS,
                                        calendar: calendar,
                                        duration: L10n.duration,
                                        isDetailsLoading: detailsLoading,
                                        isSyncingLive: isTodaySyncingLive,
                                        onInspectDevice: { device, origin in
                                            openDeviceDetail(
                                                device,
                                                origin: origin,
                                                dayScope: rangeDeviceIDs.contains(device.id) ? nil : today.date
                                            )
                                        }
                                    )
                                    .padding(.top, 4)
                                    .padding(.bottom, 34)
                                }
                                .trackStudioScrollHeader()
                                .refreshable { await store.pullToRefresh() }
                            }
                        }

                        Tab(ResonanceSpace.listening.title, systemImage: "waveform", value: ResonanceSpace.listening) {
                            listeningNavigation
                        }

                        Tab(L10n.tr("tab.headphones"), systemImage: "airpodspro", value: ResonanceSpace.headphones) {
                            tabCanvas(for: .headphones, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil, allowEmptyDeviceReport: true) { snapshot, isWideHeader in
                                HeadphonesStudioStage(
                                    mode: $hardwareMode,
                                    devices: snapshot.devices,
                                    awards: snapshot.highlights.awards,
                                    allHeadphones: store.headphones,
                                    showsModeInHeader: isWideHeader,
                                    deviceZoomNamespace: deviceZoomNS,
                                    duration: L10n.duration,
                                    onInspectDevice: { device, origin in
                                        openDeviceDetail(device, origin: origin)
                                    },
                                    onRefresh: { await store.pullToRefresh() }
                                )
                            }
                        }
                    }
                .tabViewStyle(.tabBarOnly)
                .adaptiveTabBarMinimizeOnScrollDown()
                .background {
                    // Native iPadOS / hardware keyboard shortcuts (⌘1–⌘3 tabs, ⌘, settings, ⌘R refresh)
                    Group {
                        Button("") { space = .today }.keyboardShortcut("1", modifiers: .command)
                        Button("") { space = .listening }.keyboardShortcut("2", modifiers: .command)
                        Button("") { space = .headphones }.keyboardShortcut("3", modifiers: .command)
                        Button("") { modal = .settings }.keyboardShortcut(",", modifiers: .command)
                        Button("") { Task { await store.pullToRefresh() } }.keyboardShortcut("r", modifiers: .command)
                    }
                    .hidden()
                    .accessibilityHidden(true)
                }
            }
        }
        .tint(activeTheme.accent)
        .task(id: store.cachedLaunch?.savedAt) {
            await buildLaunchSnapshotIfNeeded()
        }
        .task(id: allKey) { await buildReport(allKey, scope: .all) }
        .task(id: overviewKey) {
            if overviewKey != allKey {
                await buildReport(overviewKey, scope: .overview)
            }
        }
        .task(id: calendarBuildKey) {
            if let key = calendarBuildKey {
                await buildReport(key, scope: .calendar)
            }
        }
        .task(id: inspectedDeviceKey) { await buildInspectedDeviceReport() }
        .task(id: space == .headphones ? "\(allKey.revision)-\(allKey.range.rawValue)-\(displayedAllSnapshot?.devices.first?.id ?? "")" : "") {
            guard space == .headphones, let topDevice = displayedAllSnapshot?.devices.first else { return }
            await prewarmDeviceReport(for: topDevice.id)
        }
        .task {
            TactileEngine.shared.prepare()
            launchRouter.registerHomeScreenShortcuts()
            await store.restoreSource()
            applyPendingLaunchRoutes()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                let start = calendar.startOfDay(for: .now)
                if start != todayStart { todayStart = start }
                TactileEngine.shared.prepare()
                launchRouter.registerHomeScreenShortcuts()
                applyPendingLaunchRoutes()
                Task { await store.refreshWhenActive() }
                if !store.samples.isEmpty {
                    briefingCenter.scheduleSync(samples: store.samples, headphones: store.headphones, calendar: calendar)
                }
            }
        }
        .onChange(of: launchRouter.pendingQuickAction) { _, _ in
            applyPendingLaunchRoutes()
        }
        .onChange(of: launchRouter.pendingBriefingRoute) { _, _ in
            applyPendingLaunchRoutes()
        }
        .onChange(of: displayedAllSnapshot?.key) { _, _ in
            applyPendingLaunchRoutes()
        }
        .onChange(of: currentOverview?.key) { _, _ in
            if launchRouter.pendingQuickAction == .poster { applyPendingLaunchRoutes() }
        }
        .onChange(of: isCalendarActive) { _, isActive in
            if !isActive { dismissCalendarDay() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            guard scenePhase == .active else { return }
            let start = calendar.startOfDay(for: .now)
            if start != todayStart { todayStart = start }
            Task { await store.refreshWhenActive() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            guard scenePhase == .active else { return }
            Task { await store.refreshWhenProtectedDataAvailable() }
        }
        .onOpenURL { url in
            handleWidgetDeepLink(url)
        }
        .fullScreenCover(item: $inspectedPresentation) { presentation in
            headphoneDetailDestination(for: presentation)
                .modifier(
                    DetailZoomModifier(
                        sourceID: presentation.origin,
                        namespace: deviceZoomNS,
                        reduceMotion: reduceMotion
                    )
                )
        }
        .sheet(item: $modal) { route in
            switch route {
            case let .poster(presentation):
                let previewPoster = posterPresentation(snapshot: displayedAllSnapshot, expectedKey: allKey)
                if let source = presentation ?? previewPoster {
                    let snap = source.snapshot
                    let deviceID = snap.key.device
                    let posterDevice = deviceID == "all" ? snap.devices.first : snap.devices.first(where: { $0.id == deviceID })
                    PosterStudioSheet(
                        report: snap.report,
                        signature: snap.signature,
                        persona: snap.persona,
                        initialHighlights: snap.highlights,
                        topDevice: posterDevice,
                        devices: snap.devices,
                        allHeadphones: source.headphones,
                        samples: source.samples,
                        initialRange: snap.key.range,
                        initialCustomStart: source.customDates.lowerBound,
                        initialCustomEnd: source.customDates.upperBound,
                        targetDeviceID: deviceID,
                        periodLabel: period(snap.report),
                        deviceLabel: deviceID == "all" ? L10n.tr("common.all_headphones") : posterDevice?.headphone.disambiguatedName(among: source.headphones) ?? deviceID,
                        duration: L10n.duration
                    )
                } else {
                    ProgressView()
                }
            case let .filter(draft):
                UnifiedFilterSheet(
                    draft: draft,
                    samples: store.samples,
                    revision: store.revision,
                    today: todayStart,
                    initialDeviceTotals: displayedAllSnapshot?.devices ?? [],
                    allHeadphones: store.headphones,
                    appliesDeviceToActiveSpace: space == .listening,
                    shortRangeLabel: shortRangeLabel,
                    duration: L10n.duration,
                    onApply: { applyFilterDraft(draft) }
                )
            case .methodology:
                MethodologySheet()
            case .healthGuide:
                HealthAuthGuideModalSheet(
                    activeIcon: .from(alternateIconName: UIApplication.shared.alternateIconName)
                )
            case let .calendarDay(inspection):
                calendarDayDetail(inspection)
            case .monthJump:
                if let rep = currentCalendarSnapshot?.report {
                    let months = rep.periods(.month)
                    let activeMonth = monthJumpAnchor ?? chosenCalendarDate ?? rep.days.last?.date ?? .now
                    MonthJumpSheet(
                        months: months,
                        selectedMonth: activeMonth,
                        calendar: calendar,
                        duration: L10n.duration
                    ) { picked in
                        let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: picked) ?? picked
                        let days = rep.days.drop(while: { $0.date < picked }).prefix(while: { $0.date < nextMonthStart })
                        chosenCalendarDate = days.last(where: { $0.seconds > 0 })?.date ?? days.last?.date ?? picked
                    }
                } else {
                    ProgressView()
                }
            case .settings:
                SettingsSheet(
                    store: store,
                    hasActiveFilter: hasActiveFilter,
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

    private func openFilter() {
        let draft = ListeningFilterDraft(
            range: store.range,
            dates: customDates,
            selectedDevice: store.selectedDevice,
            showsRange: !isCalendarActive
        )
        modal = .filter(draft)
    }

    private func applyFilterDraft(_ draft: ListeningFilterDraft) {
        if draft.showsRange {
            if customDates != draft.dates { customDates = draft.dates }
            if store.range != draft.range { store.range = draft.range }
        }
        let device = store.headphones.contains { $0.id == draft.selectedDevice } ? draft.selectedDevice : "all"
        guard store.selectedDevice != device else { return }
        if !draft.showsRange, chosenCalendarDate == nil,
           let days = (currentCalendarSnapshot ?? lastCalendarSnapshot)?.report.days {
            chosenCalendarDate = days.last(where: { $0.seconds > 0 })?.date ?? days.last?.date
        }
        store.selectedDevice = device
    }

    private var listeningNavigation: some View {
        NavigationStack(path: Binding(get: { chartPath }, set: setChartPath)) {
            listeningSummary
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: ChartStudioSection.self) { section in
                    listeningChart(section)
                        .toolbar(.hidden, for: .navigationBar)
                        .modifier(ListeningChartBackSwipe(isEnabled: modal == nil) {
                            guard space == .listening, chartPath.last == section, modal == nil else { return }
                            setChartPath([])
                        })
                        .accessibilityAction(.escape) { setChartPath([]) }
                        .modifier(DetailZoomModifier(
                            sourceID: section,
                            namespace: chartZoomNS,
                            reduceMotion: reduceMotion
                        ))
                }
        }
    }

    private var listeningSummary: some View {
        tabCanvas(
            for: .listening,
            expectedKey: overviewKey,
            snapshot: displayedOverviewSnapshot,
            spotlight: activeHeadphone?.visualKind
        ) { snapshot, _ in
            OverviewStage(
                report: snapshot.report,
                signature: snapshot.signature,
                persona: snapshot.persona,
                devices: snapshot.devices,
                selectedHeadphone: activeHeadphone,
                deviceZoomNamespace: deviceZoomNS,
                chartZoomNamespace: chartZoomNS,
                duration: L10n.duration,
                onInspectDevice: { device, origin in
                    openDeviceDetail(device, origin: origin)
                },
                onRefresh: { await store.pullToRefresh() }
            )
        }
    }

    @ViewBuilder
    private func listeningChart(_ section: ChartStudioSection) -> some View {
        let isCalendar = section == .calendar
        let currentCalendar = isCalendar ? currentCalendarSnapshot : nil
        let retainedCalendar = lastCalendarSnapshot.flatMap { $0.report.seconds > 0 ? $0 : nil }
        let isRefreshingCalendar = isCalendar && currentCalendar == nil
        tabCanvas(
            for: .listening,
            section: section,
            expectedKey: isCalendar ? calendarKey : overviewKey,
            snapshot: isCalendar ? (currentCalendar ?? retainedCalendar) : displayedOverviewSnapshot,
            spotlight: activeHeadphone?.visualKind
        ) { snapshot, _ in
            ChartsStudioStage(
                section: section,
                chosenCalendarDate: $chosenCalendarDate,
                report: snapshot.report,
                signature: snapshot.signature,
                highlights: snapshot.highlights,
                devices: snapshot.devices,
                allHeadphones: store.headphones,
                deviceZoomNamespace: deviceZoomNS,
                duration: L10n.duration,
                onInspectDay: { day in
                    guard section == .calendar, isCalendarActive, modal == nil else { return }
                    modal = .calendarDay(CalendarDayInspection(
                        day: day,
                        device: snapshot.key.device,
                        averageDaySeconds: snapshot.report.insights.activeDayAverage
                    ))
                },
                onOpenMonthJump: { month in
                    monthJumpAnchor = month
                    modal = .monthJump
                },
                onInspectDevice: { device, origin in
                    openDeviceDetail(device, origin: origin)
                }
            )
            .disabled(isRefreshingCalendar)
            .allowsHitTesting(!isRefreshingCalendar)
            .opacity(isRefreshingCalendar ? 0.5 : 1)
            .overlay {
                if isRefreshingCalendar {
                    calendarLoadingIndicator
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : Motion.fluid, value: isRefreshingCalendar)
        }
        .onChange(of: currentCalendar?.key, initial: true) { _, _ in
            if let currentCalendar { lastCalendarSnapshot = currentCalendar }
        }
    }

    private func calendarDayDetail(_ inspection: CalendarDayInspection) -> some View {
        let report = currentCalendarSnapshot.flatMap { snapshot in
            snapshot.key.device == inspection.device ? snapshot.report : nil
        }
        let day = report?.days.first(where: { $0.date == inspection.day.date }) ?? inspection.day
        return TimelineDaySheet(
            day: day,
            averageDaySeconds: report?.insights.activeDayAverage ?? inspection.averageDaySeconds,
            samples: store.samples,
            samplesRevision: store.revision,
            scopedDeviceID: inspection.device == "all" ? nil : inspection.device,
            allHeadphones: store.headphones,
            calendar: calendar,
            duration: L10n.duration
        )
    }

    private var calendarLoadingIndicator: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text(L10n.tr("loading.stats"))
                .font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("calendar-loading")
    }

    // MARK: - Studio Canvas with Scroll-Aware Frosted Native Liquid Glass Top Header

    @ViewBuilder
    private func tabCanvas<Content: View>(
        for targetSpace: ResonanceSpace,
        section: ChartStudioSection? = nil,
        expectedKey: ReportKey,
        snapshot: ReportSnapshot?,
        spotlight: HeadphoneVisualKind?,
        allowEmptyDeviceReport: Bool = false,
        @ViewBuilder content: @escaping (ReportSnapshot, Bool) -> Content
    ) -> some View {
        let showsEmptyFilter = targetSpace != .today && (snapshot.map {
            $0.key == expectedKey && $0.report.seconds == 0 && (!allowEmptyDeviceReport || $0.devices.isEmpty)
        } ?? false)
        StudioTabChrome(spotlight: spotlight) { isWideHeader in
            VStack(spacing: 6) {
                studioTopBar(for: targetSpace, section: section, snapshot: snapshot, expectedKey: expectedKey, isWideHeader: isWideHeader)
                StudioErrorBanner(store: store)
            }
        } content: { isWideHeader in
            #if targetEnvironment(simulator)
            let previewTodayLoading = targetSpace == .today && ProcessInfo.processInfo.arguments.contains("-ResonancePreviewTodayLoading")
            #else
            let previewTodayLoading = false
            #endif
            if store.allHeadphonesExcluded {
                allExcludedStage
                    .resetStudioScrollHeaderOnAppear()
            } else if previewTodayLoading {
                ScrollView(showsIndicators: false) {
                    TodayLoadingStage(date: todayStart, calendar: calendar)
                        .padding(.top, 4)
                        .padding(.bottom, 34)
                }
                .trackStudioScrollHeader()
            } else if let snapshot {
                if showsEmptyFilter {
                    VStack(spacing: 0) {
                        if targetSpace == .listening && section == nil {
                            ListeningChartLinks(
                                report: nil,
                                signature: nil,
                                chartZoomNamespace: chartZoomNS
                            )
                                .padding(.horizontal, 18)
                                .frame(maxWidth: 580)
                        }
                        emptyFilterStage(for: targetSpace)
                    }
                    .resetStudioScrollHeaderOnAppear()
                } else {
                    content(snapshot, isWideHeader)
                }
            } else if targetSpace == .today {
                ScrollView(showsIndicators: false) {
                    TodayLoadingStage(date: todayStart, calendar: calendar)
                        .padding(.top, 4)
                        .padding(.bottom, 34)
                }
                .trackStudioScrollHeader()
            } else if section == .calendar {
                calendarLoadingIndicator
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .resetStudioScrollHeaderOnAppear()
            } else {
                ScrollView(showsIndicators: false) {
                    DashboardLoadingPlaceholder()
                        .padding(.top, 8)
                        .padding(.bottom, 34)
                }
                .trackStudioScrollHeader()
            }
        }
    }

    @ViewBuilder
    private func headphoneDetailDestination(for presentation: InspectedDevicePresentation) -> some View {
        let inspected = presentation.device
        let snapshot = displayedAllSnapshot
        let scopedDevices = presentation.dayScope == nil ? snapshot?.devices : snapshot?.todayDevices
        let allDevices = scopedDevices.flatMap { $0.isEmpty ? nil : $0 } ?? [inspected]
        let liveDevice = allDevices.first(where: { $0.id == inspected.id }) ?? inspected
        let allSec = allDevices.reduce(0) { $0 + $1.seconds }
        let deviceKey = inspectedDeviceKey
        let resolvedReport = deviceKey.flatMap { deviceReportCache[$0] ?? snapshotCache[$0]?.report }
        let range = deviceKey?.range ?? store.range
        let dates = deviceKey?.custom ?? customDates

        HeadphoneDetailOverlay(
            device: liveDevice,
            totalAllDevicesSeconds: allSec,
            deviceReport: resolvedReport,
            allDevices: allDevices,
            allHeadphones: store.headphones,
            samples: store.samples,
            currentRange: range,
            customStart: dates.lowerBound,
            customEnd: dates.upperBound,
            periodLabel: resolvedReport.map { period($0) } ?? range.label,
            duration: L10n.duration,
            currentOverride: store.override(for: liveDevice.id),
            onSaveOverride: { override in
                store.setHeadphoneOverride(override, for: liveDevice.id)
            },
            onDismiss: {
                inspectedPresentation = nil
            }
        )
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

    private func studioHeaderTitle(_ title: String) -> some View {
        let isCompactHeight = verticalSizeClass == .compact
        return Text(title)
            .font(isCompactHeight ? .title3.weight(.bold) : .title2.weight(.bold))
            .fontDesign(.rounded)
            .tracking(isCompactHeight ? -0.4 : -0.5)
            .foregroundStyle(.primary)
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.80)
            .accessibilityAddTraits(.isHeader)
    }

    private func studioTopBar(
        for targetSpace: ResonanceSpace,
        section: ChartStudioSection?,
        snapshot: ReportSnapshot?,
        expectedKey: ReportKey,
        isWideHeader: Bool
    ) -> some View {
        let poster = posterPresentation(snapshot: snapshot, expectedKey: expectedKey)
        let canShare = poster != nil
        let isCompactHeight = verticalSizeClass == .compact
        let isCalendar = section == .calendar
        let canSelectDevice = targetSpace == .listening && store.headphones.count >= 2
        let pillSize: CGFloat = typeSize.isAccessibilitySize ? 52 : (isCompactHeight ? 36 : 40)
        let iconFont: Font = typeSize.isAccessibilitySize ? .system(size: 24, weight: .semibold) : .subheadline.weight(.semibold)
        let pageTitle: String = {
            if targetSpace == .today { return L10n.tr("widget.today.title") }
            return section?.localizedTitle ?? targetSpace.title
        }()

        let headerLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return ZStack {
            headerLayout {
                HStack(alignment: .center, spacing: 8) {
                    if section != nil {
                        Button {
                            setChartPath([])
                        } label: {
                            Image(systemName: "chevron.backward")
                                .font(iconFont)
                                .foregroundStyle(.primary)
                                .frame(width: pillSize, height: pillSize)
                                .adaptiveGlassSurface(in: .circle, interactive: true)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                        .accessibilityLabel(L10n.tr("common.back"))
                        .accessibilityIdentifier("listening-back")
                    }

                    studioHeaderTitle(pageTitle)
                        .layoutPriority(2)

                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                AdaptiveGlassContainer(spacing: 8) {
                    HStack(spacing: 6) {
                        if targetSpace != .today && (!isCalendar || canSelectDevice) {
                            let deviceIsScoped = canSelectDevice && store.selectedDevice != "all"
                            let rangeIsScoped = !isCalendar && store.range != .all
                            let isFiltered = deviceIsScoped || rangeIsScoped
                            let deviceCompactLabel = activeHeadphone?.compactToolbarName(among: store.headphones) ?? overviewDeviceDisplayName
                            let rangeCompactLabel = shortRangeLabel(store.range)
                            let showCompactLabel = !typeSize.isAccessibilitySize && !(isWideHeader && isCompactHeight)

                            Button {
                                TactileEngine.shared.faderDetent()
                                openFilter()
                            } label: {
                                HStack(spacing: 5) {
                                    ToolbarScopeSymbol(
                                        symbolName: "line.3.horizontal.decrease",
                                        isScoped: isFiltered,
                                        selectionID: "\(store.selectedDevice)-\(isCalendar ? ListeningRange.all.rawValue : store.range.rawValue)",
                                        reduceMotion: reduceMotion
                                    )
                                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                    if showCompactLabel {
                                        if deviceIsScoped && rangeIsScoped {
                                            HStack(spacing: 4) {
                                                Text(deviceCompactLabel)
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(Palette.accent)
                                                    .lineLimit(1)
                                                    .allowsTightening(true)
                                                    .minimumScaleFactor(0.84)
                                                    .truncationMode(.tail)
                                                Text("· \(rangeCompactLabel)")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(Palette.accent)
                                                    .lineLimit(1)
                                                    .fixedSize(horizontal: true, vertical: false)
                                                    .layoutPriority(1)
                                            }
                                        } else {
                                            Text(isCalendar || deviceIsScoped ? deviceCompactLabel : rangeCompactLabel)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(isFiltered ? Palette.accent : .primary)
                                                .lineLimit(1)
                                                .allowsTightening(true)
                                                .minimumScaleFactor(0.84)
                                                .truncationMode(.tail)
                                        }
                                    }
                                }
                                .padding(.horizontal, isCompactHeight ? 10 : 12)
                                .frame(height: pillSize)
                                .adaptiveGlassSurface(in: .capsule, interactive: true)
                                .adaptiveGlassID("unified-filter", in: glassToolbarNamespace)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                            .hoverEffect(.highlight)
                            .layoutPriority(1)
                            .accessibilityLabel(L10n.tr("filter.title"))
                            .accessibilityValue(isCalendar ? overviewDeviceDisplayName : (canSelectDevice ? "\(overviewDeviceDisplayName), \(store.range.label)" : store.range.label))
                            .accessibilityIdentifier("top-filter-button")
                        }

                        Button {
                            guard let poster else { return }
                            TactileEngine.shared.faderDetent()
                            modal = .poster(poster)
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(iconFont)
                                .foregroundStyle(canShare ? Color.primary : Palette.muted)
                                .frame(width: pillSize, height: pillSize)
                                .adaptiveGlassSurface(in: .circle, interactive: true)
                                .adaptiveGlassID("poster-action", in: glassToolbarNamespace)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                        .hoverEffect(.highlight)
                        .disabled(!canShare)
                        .accessibilityLabel(L10n.tr("menu.poster"))
                        .accessibilityIdentifier("open-poster-studio")

                        Button {
                            TactileEngine.shared.faderDetent()
                            modal = .settings
                        } label: {
                            Image(systemName: "gearshape")
                                .font(iconFont)
                                .foregroundStyle(.primary)
                                .frame(width: pillSize, height: pillSize)
                                .adaptiveGlassSurface(in: .circle, interactive: true)
                                .adaptiveGlassID("settings-action", in: glassToolbarNamespace)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                        .hoverEffect(.highlight)
                        .accessibilityLabel(L10n.tr("settings.title"))
                        .accessibilityIdentifier("open-settings-button")
                    }
                }
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, alignment: .trailing)
            }

            if isWideHeader {
                if targetSpace == .headphones, (snapshot?.devices.count ?? 0) >= 2 {
                    TactileSegmentedBar(
                        title: L10n.tr("tab.headphones"),
                        options: HardwareStageMode.allCases,
                        selection: $hardwareMode,
                        usesGlass: true,
                        compactHeight: true,
                        accessibilityId: "hardware-mode-picker",
                        label: \.localizedTitle,
                        optionId: { "hardware-mode-\($0.rawValue)" }
                    )
                    .frame(maxWidth: 230)
                }
            }
        }
    }

    private func openDeviceDetail(_ device: DeviceListeningTotal, origin: DeviceZoomOrigin? = nil, dayScope: Date? = nil) {
        inspectedPresentation = InspectedDevicePresentation(
            device: device,
            origin: origin ?? .carousel(device.id),
            space: space,
            dayScope: dayScope
        )
    }

    private func posterPresentation(snapshot: ReportSnapshot?, expectedKey: ReportKey) -> PosterPresentation? {
        guard let snapshot, snapshot.key == expectedKey, snapshot.report.seconds > 0 else { return nil }
        return PosterPresentation(
            snapshot: snapshot,
            headphones: store.headphones,
            samples: store.samples,
            customDates: snapshot.key.custom ?? customDates
        )
    }

    // MARK: - Studio Onboarding (Pure Vector Living Acoustic Core, Zero Demo Mode)

    private var appleStudioOnboarding: some View {
        GeometryReader { proxy in
            let isWideWelcome = proxy.size.width >= 720
            let heroArtworkAndCopy = VStack(spacing: isWideWelcome ? 24 : 26) {
                LivingAcousticCore(
                    hours: [0.1, 0.05, 0, 0, 0, 0.1, 0.3, 0.65, 0.9, 0.7, 0.85, 1.0,
                            0.75, 0.6, 0.55, 0.68, 0.72, 0.8, 0.6, 0.45, 0.55, 0.82, 0.45, 0.2],
                    badgeText: L10n.tr("app.title"),
                    size: store.didRequest ? 196 : (isWideWelcome ? 260 : 236),
                    animated: true
                )
                .scaleEffect(onboardingRevealed || reduceMotion ? 1.0 : 0.95)
                .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                .animation(reduceMotion ? nil : .spring(duration: 0.46, bounce: 0.14), value: onboardingRevealed)

                VStack(spacing: 10) {
                    Text((store.isLoading && !store.didRequest)
                         ? L10n.tr("onboarding.loading")
                         : (store.didRequest ? L10n.tr("onboarding.empty_title") : L10n.tr("onboarding.hero_title")))
                        .font((isWideWelcome ? Font.largeTitle : Font.title).weight(.bold))
                        .fontDesign(.rounded)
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
                .offset(y: onboardingRevealed || reduceMotion ? 0 : 12)
                .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.10).delay(0.05), value: onboardingRevealed)
            }

            let actionsColumn = VStack(spacing: 22) {
                if !store.didRequest {
                    SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14) {
                        onboardingFeature("airpodspro", Palette.accent, L10n.tr("onboarding.feat1.title"), L10n.tr("onboarding.feat1.desc"))
                        EditorialRule()
                        onboardingFeature("clock", Palette.amber, L10n.tr("onboarding.feat2.title"), L10n.tr("onboarding.feat2.desc"))
                        EditorialRule()
                        onboardingFeature("lock.shield", Palette.teal, L10n.tr("onboarding.feat3.title"), L10n.tr("onboarding.feat3.desc"))
                    }
                    .offset(y: onboardingRevealed || reduceMotion ? 0 : 14)
                    .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.10).delay(0.10), value: onboardingRevealed)
                } else {
                    SculptedBentoCard(padding: 0, cornerRadius: 24, spacing: 0) {
                        Button {
                            TactileEngine.shared.faderDetent()
                            modal = .healthGuide
                        } label: {
                            onboardingActionRow(
                                icon: "book.pages",
                                color: Palette.accent,
                                title: L10n.tr("settings.health.view_guide"),
                                detail: L10n.tr("onboarding.empty.guide_sub"),
                                trailingIcon: "chevron.right"
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("onboarding-health-guide-button")

                        EditorialRule()
                            .padding(.horizontal, 16)

                        Button {
                            TactileEngine.shared.faderDetent()
                            if let url = URL(string: "x-apple-health://") { openURL(url) }
                        } label: {
                            onboardingActionRow(
                                icon: "heart.fill",
                                color: Color(red: 1.0, green: 0.22, blue: 0.37),
                                title: L10n.tr("onboarding.open_health"),
                                detail: L10n.tr("onboarding.empty.open_health_sub"),
                                trailingIcon: "arrow.up.right"
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("onboarding-open-health-button")
                    }
                    .offset(y: onboardingRevealed || reduceMotion ? 0 : 14)
                    .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.10).delay(0.10), value: onboardingRevealed)
                }

                AdaptiveGlassContainer(spacing: 12) {
                    VStack(spacing: 8) {
                        let isChecking = store.isLoading || isRetryingHealth
                        Button {
                            guard !isChecking else { return }
                            TactileEngine.shared.lockConfirm()
                            retryHintTask?.cancel()
                            retryEmptyHintVisible = false
                            isRetryingHealth = true
                            Task {
                                let startTime = ContinuousClock.now
                                if store.needsHealthAuthPrompt {
                                    await store.request()
                                } else {
                                    await store.refresh()
                                }
                                if !store.hasDisplayableData {
                                    let elapsed = startTime.duration(to: .now)
                                    let minDisplay = Duration.milliseconds(550)
                                    if elapsed < minDisplay {
                                        try? await Task.sleep(for: minDisplay - elapsed)
                                    }
                                    isRetryingHealth = false
                                    if !store.hasDisplayableData {
                                        TactileEngine.shared.warningFeedback()
                                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                                            retryEmptyHintVisible = true
                                        }
                                        retryHintTask = Task {
                                            try? await Task.sleep(for: .seconds(3.0))
                                            guard !Task.isCancelled else { return }
                                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                                retryEmptyHintVisible = false
                                            }
                                        }
                                    }
                                } else {
                                    isRetryingHealth = false
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isChecking {
                                    ProgressView()
                                        .controlSize(.small)
                                        .tint(.white)
                                    Text(L10n.tr("onboarding.loading"))
                                } else {
                                    Image(systemName: store.didRequest ? "arrow.clockwise" : "heart.text.square")
                                    Text(store.didRequest ? L10n.tr("onboarding.retry_read") : L10n.tr("menu.connect"))
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .adaptiveGlassButtonStyle(prominent: true)
                        .tint(Palette.accent)
                        .buttonBorderShape(.capsule)
                        .disabled(isChecking)
                        .accessibilityIdentifier("connect-health-button")

                        if store.didRequest {
                            Text(L10n.tr("onboarding.retry_still_empty"))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Palette.muted)
                                .multilineTextAlignment(.center)
                                .padding(.top, 2)
                                .opacity(retryEmptyHintVisible ? 1 : 0)
                                .accessibilityHidden(!retryEmptyHintVisible)
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: retryEmptyHintVisible)
                        }

                        Button(L10n.tr("onboarding.methodology_link")) {
                            modal = .methodology
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.muted)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("onboarding-methodology")
                    }
                }
                .offset(y: onboardingRevealed || reduceMotion ? 0 : 12)
                .opacity(onboardingRevealed || reduceMotion ? 1.0 : 0.0)
                .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.10).delay(0.14), value: onboardingRevealed)
            }

            ZStack(alignment: .topTrailing) {
                ScrollView(showsIndicators: false) {
                    Group {
                        if isWideWelcome {
                            HStack(alignment: .center, spacing: 44) {
                                heroArtworkAndCopy
                                    .frame(maxWidth: 420)
                                actionsColumn
                                    .frame(maxWidth: 420)
                            }
                            .frame(maxWidth: 920)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 36)
                            .padding(.vertical, 28)
                        } else {
                            VStack(spacing: 26) {
                                Spacer(minLength: 18)
                                heroArtworkAndCopy
                                actionsColumn
                                Spacer(minLength: 20)
                            }
                            .frame(maxWidth: 460)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 22)
                        }
                    }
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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 40)
                        .adaptiveGlassSurface(in: .circle, interactive: true)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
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

    private func onboardingActionRow(
        icon: String,
        color: Color,
        title: String,
        detail: String,
        trailingIcon: String
    ) -> some View {
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.13), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: trailingIcon)
                .font(.caption.weight(.bold))
                .foregroundStyle(Palette.subtleInk)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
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
                    AdaptiveGlassContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            Button(L10n.tr("settings.excluded.restore_all")) {
                                TactileEngine.shared.lockConfirm()
                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                    store.restoreAllExcludedHeadphones()
                                }
                            }
                            .adaptiveGlassButtonStyle(prominent: true)
                            .tint(Palette.accent)
                            .buttonBorderShape(.capsule)
                            .accessibilityIdentifier("all-excluded-restore-button")

                            Button(L10n.tr("empty.open_settings")) {
                                TactileEngine.shared.faderDetent()
                                modal = .settings
                            }
                            .adaptiveGlassButtonStyle()
                            .buttonBorderShape(.capsule)
                            .accessibilityIdentifier("all-excluded-open-settings")
                        }
                    }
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
                    AdaptiveGlassContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            if targetSpace == .listening && store.selectedDevice != "all" {
                                Button(L10n.tr("empty.show_all_devices")) {
                                    TactileEngine.shared.lockConfirm()
                                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                                        store.selectedDevice = "all"
                                    }
                                }
                                .adaptiveGlassButtonStyle(prominent: true)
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
                            .adaptiveGlassButtonStyle()
                            .buttonBorderShape(.capsule)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            Spacer()
        }
    }

    // MARK: - Asynchronous Snapshot & Dedicated Headphone Report Builders

    private func storeSnapshot(_ snapshot: ReportSnapshot) {
        if snapshot.today == nil, snapshotCache[snapshot.key]?.today != nil { return }
        snapshotCache[snapshot.key] = snapshot
        snapshotOrder.removeAll { $0 == snapshot.key }
        snapshotOrder.insert(snapshot.key, at: 0)
        if snapshotOrder.count > 24 {
            let evicted = snapshotOrder.dropFirst(24)
            for key in evicted { snapshotCache.removeValue(forKey: key) }
            snapshotOrder = Array(snapshotOrder.prefix(24))
        }
    }

    nonisolated private static func deviceListeningTotals(
        report: ListeningReport,
        secondsByDevice: [String: Double],
        headphones: [Headphones]
    ) -> [DeviceListeningTotal] {
        headphones.compactMap { item -> DeviceListeningTotal? in
            guard let seconds = secondsByDevice[item.id], seconds > 0 else { return nil }
            let summary = report.deviceSummaries[item.id]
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
    }

    private func buildLaunchSnapshotIfNeeded() async {
        guard let cached = store.cachedLaunch else {
            launchSnapshot = nil
            return
        }
        let targetRange = store.range
        let day = todayStart
        let cal = calendar
        let excludedIDs = store.excludedDeviceIDs.sorted()
        let key = allKey
        guard cached.isCompatible(range: targetRange, day: day, calendar: cal, excludedDeviceIDs: excludedIDs) else {
            launchSnapshot = nil
            return
        }
        let built = await Task.detached(priority: .userInitiated) { () -> ReportSnapshot in
            let totals = Self.deviceListeningTotals(report: cached.report, secondsByDevice: cached.deviceTotals, headphones: cached.headphones)
            let cachedTodaySummary: TodayOverviewSummary = {
                let cachedDetail = cached.todayDetail
                let resolvedHourly = cachedDetail?.hourlySeconds ?? Array(repeating: 0.0, count: 24)
                let resolvedPace = cachedDetail?.recentPace ?? .empty(for: key.day)
                if let lastDay = cached.report.days.last, cal.isDate(lastDay.date, inSameDayAs: key.day), lastDay.seconds > 0 {
                    return TodayOverviewSummary(
                        date: key.day,
                        day: lastDay,
                        seconds: lastDay.seconds,
                        decibels: lastDay.decibels,
                        loudShare: lastDay.loudShare,
                        sessions: cachedDetail?.sessions ?? 0,
                        hourlySeconds: resolvedHourly,
                        topDeviceName: cachedDetail?.topDeviceName,
                        referenceAverageSeconds: cached.report.insights.activeDayAverage,
                        breakdown: cachedDetail?.breakdown,
                        pace: resolvedPace
                    )
                }
                return TodayOverviewSummary(
                    date: key.day,
                    day: ListeningDay(date: key.day, seconds: 0, decibels: nil, loudShare: 0, byVolume: VolumeBand.zeroDurations),
                    seconds: 0,
                    decibels: nil,
                    loudShare: 0,
                    sessions: cachedDetail?.sessions ?? 0,
                    hourlySeconds: resolvedHourly,
                    topDeviceName: cachedDetail?.topDeviceName,
                    referenceAverageSeconds: cached.report.insights.activeDayAverage,
                    breakdown: cachedDetail?.breakdown,
                    pace: resolvedPace
                )
            }()
            return ReportSnapshot(
                key: key,
                today: cachedTodaySummary,
                report: cached.report,
                devices: totals,
                signature: ListeningSignature(report: cached.report),
                persona: AcousticPersona(report: cached.report),
                highlights: ListeningHighlights(
                    report: cached.report,
                    devices: totals,
                    allHeadphones: cached.headphones,
                    calendar: cal,
                    duration: L10n.duration
                ),
                isFromLaunchCache: true
            )
        }.value
        guard !Task.isCancelled else { return }
        launchSnapshot = built
    }

    private func buildReport(_ expected: ReportKey, scope: ReportBuildScope) async {
        let isAll = scope == .all
        if scope == .calendar {
            guard currentCalendarSnapshot == nil else { return }
        } else if snapshotOrder.contains(where: { $0.revision != expected.revision }) {
            snapshotOrder.removeAll { $0.revision != expected.revision }
            snapshotCache = snapshotCache.filter { $0.key.revision == expected.revision }
        }
        if let cached = snapshotCache[expected], !isAll || cached.today != nil {
            if isAll { lastAllSnapshot = cached }
            if expected == overviewKey { lastOverviewSnapshot = cached }
            return
        }
        let samples = store.samples
        guard !samples.isEmpty else {
            guard scope != .calendar else { return }
            snapshotCache.removeAll()
            snapshotOrder.removeAll()
            if isAll { lastAllSnapshot = nil }
            lastOverviewSnapshot = nil
            let confirmedEmptyLive = !store.isLoading && !store.isRestoringLaunchCache && !store.isAwaitingInitialLiveRead && !store.isFilteringSamples && !store.hasRawSamples && store.lastRead != nil
            if isAll && (store.allHeadphonesExcluded || confirmedEmptyLive) {
                lastWidgetPublishKey = ""
                WidgetPublication.shared.clear()
            }
            return
        }
        let headphones = store.headphones
        #if targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        let slowsCalendar = isCalendarActive && expected == calendarKey && arguments.contains("-ResonanceUITestSlowCalendarFilter")
        let slowsOverview = scope == .overview && arguments.contains("-ResonanceUITestSlowOverviewFilter")
        if expected.device != "all" && (slowsCalendar || slowsOverview) {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
        }
        #endif
        let task = Task.detached(priority: .userInitiated) { () -> (ReportSnapshot, [String: Double]) in
            let result = ListeningReport.analyze(samples, range: expected.range, device: expected.device,
                today: expected.day, calendar: expected.calendar, custom: expected.custom)
            let totals = Self.deviceListeningTotals(report: result.report, secondsByDevice: result.devices, headphones: headphones)
            let highlights = ListeningHighlights(
                report: result.report,
                devices: totals,
                allHeadphones: headphones,
                calendar: expected.calendar,
                duration: L10n.duration
            )
            let todaySnapshot: (summary: TodayOverviewSummary, devices: [DeviceListeningTotal])? = {
                guard isAll else { return nil }
                let todayRep = ListeningReport.make(
                    samples,
                    range: .custom,
                    device: "all",
                    today: expected.day,
                    calendar: expected.calendar,
                    custom: expected.day...expected.day
                )
                let breakdown = ListeningDayBreakdown.make(
                    for: expected.day,
                    samples: samples,
                    calendar: expected.calendar
                )
                let dayModel = todayRep.days.last ?? ListeningDay(
                    date: expected.day,
                    seconds: todayRep.seconds,
                    decibels: todayRep.decibels,
                    loudShare: todayRep.loudShare,
                    byVolume: todayRep.byVolume
                )
                let topDeviceName: String? = breakdown?.devices.first.flatMap { top in
                    headphones.first(where: { $0.id == top.deviceID })?.disambiguatedName(among: headphones)
                }
                let paceNow = TodayOverviewSummary.resolvePaceNow(
                    day: expected.day,
                    breakdown: breakdown,
                    calendar: expected.calendar
                )
                let pace = TodayPaceComparison.make(
                    now: paceNow,
                    for: expected.day,
                    samples: samples,
                    calendar: expected.calendar
                )
                let summary = TodayOverviewSummary(
                    date: expected.day,
                    day: dayModel,
                    seconds: todayRep.seconds,
                    decibels: todayRep.decibels,
                    loudShare: todayRep.loudShare,
                    sessions: todayRep.sessions,
                    hourlySeconds: breakdown?.hourlySeconds ?? Array(repeating: 0.0, count: 24),
                    topDeviceName: topDeviceName,
                    referenceAverageSeconds: result.report.insights.activeDayAverage,
                    breakdown: breakdown,
                    pace: pace
                )
                let todayDevices = Self.deviceListeningTotals(
                    report: todayRep,
                    secondsByDevice: todayRep.deviceSummaries.mapValues(\.seconds),
                    headphones: headphones
                )
                return (summary, todayDevices)
            }()
            let snap = ReportSnapshot(key: expected, today: todaySnapshot?.summary, report: result.report, devices: totals,
                                      signature: ListeningSignature(report: result.report),
                                      persona: AcousticPersona(report: result.report),
                                      highlights: highlights,
                                      todayDevices: todaySnapshot?.devices ?? [])
            return (snap, result.devices)
        }
        let (result, rawDevices) = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled else { return }
        switch scope {
        case .calendar:
            if calendarBuildKey == expected { storeSnapshot(result) }
            return
        case .all:
            guard allKey == expected else { return }
        case .overview:
            guard overviewKey == expected else { return }
        }
        storeSnapshot(result)
        if isAll { lastAllSnapshot = result }
        if overviewKey == expected { lastOverviewSnapshot = result }
        if let today = result.today, expected.range != .custom {
            let todayDetail = CachedTodayDetail(
                sessions: today.sessions,
                hourlySeconds: today.hourlySeconds,
                topDeviceName: today.topDeviceName,
                breakdown: today.breakdown,
                recentPace: today.pace
            )
            store.persistLaunchCache(
                report: result.report,
                deviceTotals: rawDevices,
                headphones: headphones,
                todayDetail: todayDetail,
                range: expected.range,
                day: expected.day,
                calendar: expected.calendar
            )
        }
        if expected.device == "all" {
            publishWidgetSnapshotIfNeeded(
                revision: expected.revision,
                day: expected.day,
                calendar: expected.calendar,
                samples: samples,
                headphones: headphones,
                allHistoryReport: expected.range == .all ? result.report : nil
            )
            let syncKey = "\(expected.revision)-\(Int(expected.day.timeIntervalSince1970))-\(expected.calendar.timeZone.identifier)"
            if syncKey != lastBriefingSyncKey {
                lastBriefingSyncKey = syncKey
                briefingCenter.scheduleSync(
                    samples: samples,
                    headphones: headphones,
                    calendar: expected.calendar
                )
            }
        }
    }

    private func applyPendingLaunchRoutes() {
        if let action = launchRouter.pendingQuickAction {
            guard store.hasDisplayableData else { return }
            let poster: PosterPresentation?
            if action == .poster {
                guard let snapshot = displayedOverviewSnapshot, snapshot.key == overviewKey else { return }
                guard let ready = posterPresentation(snapshot: snapshot, expectedKey: overviewKey) else {
                    _ = launchRouter.consumeQuickAction()
                    return
                }
                poster = ready
            } else {
                poster = nil
            }
            guard let consumed = launchRouter.consumeQuickAction() else { return }
            let hasOtherModal = modal.map { $0.id != AppModal.poster(nil).id } ?? false
            let hadBlockingSheet = inspectedPresentation != nil || hasOtherModal
            modal = nil
            inspectedPresentation = nil
            switch consumed {
            case .poster:
                openListening()
                if hadBlockingSheet {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(320))
                        modal = .poster(poster)
                    }
                } else {
                    modal = .poster(poster)
                }
            case .clock:
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    openListening(.clock)
                }
            case .trend:
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    openListening(.trend)
                }
            case .headphones:
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    space = .headphones
                }
            }
        }

        if launchRouter.pendingBriefingRoute != nil {
            guard store.hasDisplayableData else { return }
            guard let consumed = launchRouter.consumeBriefingRoute() else { return }
            modal = nil
            inspectedPresentation = nil
            withAnimation(reduceMotion ? nil : Motion.fluid) {
                switch consumed {
                case .daily:
                    openListening(.clock)
                case .weekly:
                    openListening()
                    store.range = .week
                case .monthly:
                    openListening()
                    store.range = .month
                }
            }
        }
    }

    private func publishWidgetSnapshotIfNeeded(
        revision: Int,
        day: Date,
        calendar: Calendar,
        samples: [ListeningSample],
        headphones: [Headphones],
        allHistoryReport: ListeningReport?
    ) {
        let publishKey = "\(revision)-\(Int(day.timeIntervalSince1970))-\(calendar.timeZone.identifier)"
        guard publishKey != lastWidgetPublishKey else { return }
        lastWidgetPublishKey = publishKey
        let themeRaw = appThemeColorRaw

        WidgetPublication.shared.publish {
            let baseReport: ListeningReport
            if let existing = allHistoryReport {
                baseReport = existing
            } else {
                baseReport = ListeningReport.analyze(
                    samples,
                    range: .all,
                    device: "all",
                    today: day,
                    calendar: calendar
                ).report
            }
            guard baseReport.seconds > 0, !Task.isCancelled else { return nil }
            return ResonanceWidgetSnapshot.make(
                report: baseReport,
                samples: samples,
                headphones: headphones,
                today: day,
                calendar: calendar,
                themeColorRaw: themeRaw
            )
        }
    }

    private func openListening(_ section: ChartStudioSection? = nil) {
        space = .listening
        setChartPath(section.map { [$0] } ?? [])
    }

    private func setChartPath(_ path: [ChartStudioSection]) {
        if path.last != .calendar { dismissCalendarDay() }
        chartPath = path
    }

    private func dismissCalendarDay() {
        if case .calendarDay = modal { modal = nil }
    }

    private func handleWidgetDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "resonance" else { return }
        let target = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        modal = nil
        inspectedPresentation = nil
        withAnimation(reduceMotion ? nil : Motion.fluid) {
            switch target {
            case "today":
                space = .today
            case "overview":
                openListening()
            case "trend":
                openListening(.trend)
            case "clock":
                openListening(.clock)
            case "exposure":
                openListening(.trend)
            case "calendar":
                openListening(.calendar)
            case "headphones":
                space = .headphones
            default:
                space = .today
            }
        }
    }

    private func buildInspectedDeviceReport() async {
        guard let target = inspectedPresentation?.device, let targetKey = inspectedDeviceKey else {
            return
        }
        if deviceReportCache.keys.contains(where: { $0.revision != targetKey.revision }) {
            deviceReportCache = deviceReportCache.filter { $0.key.revision == targetKey.revision }
        }
        if deviceReportCache[targetKey] != nil || snapshotCache[targetKey] != nil { return }
        let samples = store.samples
        guard !samples.isEmpty else { return }
        let range = targetKey.range
        let custom = targetKey.custom
        let day = targetKey.day
        let cal = targetKey.calendar
        let task = Task.detached(priority: .userInitiated) {
            ListeningReport.make(samples, range: range, device: target.id, today: day, calendar: cal, custom: custom)
        }
        let report = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled, inspectedDeviceKey == targetKey else { return }
        deviceReportCache[targetKey] = report
    }

    private func prewarmDeviceReport(for deviceID: String) async {
        let targetKey = ReportKey(
            revision: store.revision,
            range: store.range,
            device: deviceID,
            custom: normalizedCustomRange,
            day: todayStart,
            calendar: calendar
        )
        if deviceReportCache[targetKey] != nil || snapshotCache[targetKey] != nil {
            return
        }
        let samples = store.samples
        guard !samples.isEmpty else { return }
        let range = targetKey.range
        let custom = targetKey.custom
        let day = targetKey.day
        let cal = targetKey.calendar
        let task = Task.detached(priority: .utility) {
            ListeningReport.make(samples, range: range, device: deviceID, today: day, calendar: cal, custom: custom)
        }
        let report = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled else { return }
        deviceReportCache[targetKey] = report
    }

    private func period(_ report: ListeningReport) -> String {
        guard let start = report.days.first?.date, let end = report.days.last?.date else { return "" }
        if start == end { return L10n.dateYMD(start) }
        return L10n.intervalYMAbbrD(start, end)
    }
}

// MARK: - Narrowly Scoped Error Banner (Isolates `store.error` Observation from Root `ListeningView`)

private struct StudioErrorBanner: View {
    let store: ListeningStore

    var body: some View {
        if let error = store.error {
            Button {
                TactileEngine.shared.faderDetent()
                Task { await store.refresh() }
            } label: {
                HStack(spacing: 10) {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.volume)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.volume.opacity(0.85))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.volume.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
    }
}

// MARK: - Zero-Invalidation Isolated Scroll-Aware Frosted Studio Header

private struct ToolbarScopeSymbol: View {
    let symbolName: String
    let isScoped: Bool
    let selectionID: String
    let reduceMotion: Bool

    var body: some View {
        let icon = Image(systemName: symbolName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(isScoped ? Palette.accent : Color.primary)
        if !reduceMotion {
            icon.symbolEffect(.bounce.byLayer, value: selectionID)
        } else {
            icon
        }
    }
}

private struct StudioTabChrome<Header: View, Content: View>: View {
    let spotlight: HeadphoneVisualKind?
    @ViewBuilder let header: (Bool) -> Header
    @ViewBuilder let content: (Bool) -> Content

    @State private var scrollState = StudioHeaderScrollState()
    @State private var containerWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let spec = AdaptiveCanvasSpec.resolve(
            outerWidth: containerWidth,
            horizontalSizeClass: horizontalSizeClass,
            verticalSizeClass: verticalSizeClass,
            isAccessibilitySize: typeSize.isAccessibilitySize
        )
        let isCompactHeight = spec.isCompactHeight
        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: spotlight)

            content(spec.useTwoColumns)
                .environment(\.updateStudioHeaderScroll) { step in
                    scrollState.applyQuantizedStep(step)
                }
                .adaptiveTopSafeAreaBar(scrollState: scrollState) {
                    header(spec.useTwoColumns)
                        .padding(.horizontal, spec.horizontalPadding)
                        .frame(maxWidth: spec.maxCanvasWidth)
                        .frame(maxWidth: .infinity)
                        .padding(.top, isCompactHeight ? 2 : 4)
                        .padding(.bottom, isCompactHeight ? 4 : 8)
                } fallbackFill: {
                    StudioScrolledHeaderFill(state: scrollState)
                }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            if abs(newWidth - containerWidth) > 2 {
                containerWidth = newWidth
            }
        }
    }
}

private struct StudioScrolledHeaderFill: View {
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

private struct StudioScrollResetOnAppear: ViewModifier {
    @Environment(\.updateStudioHeaderScroll) private var updateScroll

    func body(content: Content) -> some View {
        content
            .onAppear {
                updateScroll(0)
            }
    }
}

private extension View {
    func resetStudioScrollHeaderOnAppear() -> some View {
        modifier(StudioScrollResetOnAppear())
    }
}
