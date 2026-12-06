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

#if targetEnvironment(simulator)
private func launchArg(_ flag: String) -> String? {
    let args = ProcessInfo.processInfo.arguments
    return args.firstIndex(of: flag).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
}
private func hasLaunchFlag(_ flag: String) -> Bool { ProcessInfo.processInfo.arguments.contains(flag) }
#else
private func launchArg(_ flag: String) -> String? { nil }
private func hasLaunchFlag(_ flag: String) -> Bool { false }
#endif

@main struct ResonanceApp: App {
    @UIApplicationDelegateAdaptor(ResonanceAppDelegate.self) private var appDelegate
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("appThemeColor") private var appThemeColorRaw: String = AppThemeColor.sapphire.rawValue

    init() {
        UserDefaults.standard.removeObject(forKey: "appLanguage")
        UserDefaults.standard.removeObject(forKey: "overviewTodayPresentation")
        Palette.setTheme(AppThemeColor.resolved(rawValue: UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue))
    }

    private var resolvedAppearance: AppAppearancePreference { AppAppearancePreference.resolved(rawValue: appearanceRaw) }

    var body: some Scene {
        let theme = AppThemeColor.resolved(rawValue: appThemeColorRaw)
        WindowGroup {
            ListeningView()
                .environment(\.appThemeColor, theme)
                .tint(theme.accent)
                .onAppear {
                    Palette.setTheme(theme)
                    AppAppearancePreference.applyToWindows(resolvedAppearance)
                }
                .onChange(of: appearanceRaw) { _, _ in AppAppearancePreference.applyToWindows(resolvedAppearance) }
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
            let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            if var snapshot = result {
                snapshot.themeColorRaw = UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue
                ResonanceWidgetBridge.save(snapshot)
            } else { ResonanceWidgetBridge.clear() }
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
    var isFromLaunchCache = false
}

private enum ReportBuildScope { case all, overview, calendar }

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
        switch launchArg("-ResonanceStartTab") {
        case "listening", "overview", "trend", "clock", "exposure", "calendar": .listening
        case "gear", "headphones", "compare": .headphones
        default: .today
        }
    }()
    @State private var chartPath: [ChartStudioSection] = {
        switch launchArg("-ResonanceStartTab") {
        case "trend", "exposure": [.trend]
        case "clock": [.clock]
        case "calendar": [.calendar]
        default: []
        }
    }()
    @State private var hardwareMode: HardwareStageMode = launchArg("-ResonanceStartTab") == "compare" ? .compare : .gallery
    @State private var chosenCalendarDate: Date?
    @State private var monthJumpAnchor: Date?
    @State private var modal: AppModal? = {
        switch launchArg("-ResonanceStartModal") {
        case "poster": .poster(nil)
        case "settings": .settings
        default: nil
        }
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
    @State private var lastWidgetPublishKey = ""
    @State private var launchRouter = AppLaunchRouter.shared
    @State private var briefingCenter = ListeningBriefingCenter.shared

    private var normalizedCustomRange: ClosedRange<Date>? { store.range == .custom ? customDates : nil }

    private func makeReportKey(range: ListeningRange, device: String, custom: ClosedRange<Date>?) -> ReportKey {
        ReportKey(revision: store.revision, range: range, device: device, custom: custom, day: todayStart, calendar: calendar)
    }

    private var allKey: ReportKey { makeReportKey(range: store.range, device: "all", custom: normalizedCustomRange) }
    private var overviewKey: ReportKey { makeReportKey(range: store.range, device: store.selectedDevice, custom: normalizedCustomRange) }
    private var calendarKey: ReportKey { makeReportKey(range: .all, device: store.selectedDevice, custom: nil) }
    private var isCalendarActive: Bool { space == .listening && chartPath.last == .calendar }

    private var calendarBuildKey: ReportKey? {
        let key = calendarKey
        return isCalendarActive && key != allKey && key != overviewKey ? key : nil
    }

    private var currentCalendarSnapshot: ReportSnapshot? {
        let key = calendarKey
        if let current = snapshotCache[key] { return current }
        if lastCalendarSnapshot?.key == key { return lastCalendarSnapshot }
        return launchSnapshot?.key == key ? launchSnapshot : nil
    }

    private var inspectedDeviceKey: ReportKey? {
        guard let presentation = inspectedPresentation else { return nil }
        return makeReportKey(
            range: presentation.dayScope == nil ? store.range : .custom,
            device: presentation.device.id,
            custom: presentation.dayScope.map { $0...$0 } ?? normalizedCustomRange
        )
    }

    private var currentAll: ReportSnapshot? { snapshotCache[allKey].flatMap { $0.today != nil ? $0 : nil } }
    private var displayedAllSnapshot: ReportSnapshot? { currentAll ?? lastAllSnapshot ?? launchSnapshot }
    private var displayedOverviewSnapshot: ReportSnapshot? {
        store.selectedDevice == "all" ? displayedAllSnapshot : (snapshotCache[overviewKey] ?? lastOverviewSnapshot ?? displayedAllSnapshot)
    }
    private var activeHeadphone: Headphones? { store.headphones.first { $0.id == store.selectedDevice } }
    private var overviewDeviceDisplayName: String {
        guard store.selectedDevice != "all", let found = activeHeadphone else { return L10n.tr("common.all_headphones") }
        return found.disambiguatedName(among: store.headphones)
    }
    private var isTodaySyncingLive: Bool {
        store.isLoading || store.isAwaitingInitialLiveRead || store.isRestoringLaunchCache || store.isFilteringSamples
            || (currentAll == nil && !store.samples.isEmpty)
    }

    private func withFluidAnimation(_ updates: () -> Void) { withAnimation(reduceMotion ? nil : Motion.fluid, updates) }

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
                            let detailsLoading = isTodaySyncingLive && snapshot.isFromLaunchCache && snapshot.today?.breakdown == nil
                            let today = snapshot.today ?? .empty(for: todayStart)
                            let rangeDevices = snapshot.key == allKey ? snapshot.devices : []
                            let rangeDeviceIDs = Set(rangeDevices.map(\.id))
                            let todayProfiles = rangeDevices + snapshot.todayDevices.filter { !rangeDeviceIDs.contains($0.id) }
                            ScrollView(showsIndicators: false) {
                                TodayFullScreenStage(
                                    summary: detailsLoading && !today.hasRecord
                                        ? .empty(for: today.date, referenceAverageSeconds: today.referenceAverageSeconds, pace: today.pace)
                                        : today,
                                    allHeadphones: store.headphones, allDevices: todayProfiles, deviceZoomNamespace: deviceZoomNS,
                                    calendar: calendar, duration: L10n.duration, isDetailsLoading: detailsLoading, isSyncingLive: isTodaySyncingLive,
                                    onInspectDevice: { openDeviceDetail($0, origin: $1, dayScope: rangeDeviceIDs.contains($0.id) ? nil : today.date) }
                                )
                                .padding(.top, 4).padding(.bottom, 34)
                            }
                            .trackStudioScrollHeader()
                            .refreshable { await store.pullToRefresh() }
                        }
                    }

                    Tab(ResonanceSpace.listening.title, systemImage: "waveform", value: ResonanceSpace.listening) { listeningNavigation }

                    Tab(L10n.tr("tab.headphones"), systemImage: "airpodspro", value: ResonanceSpace.headphones) {
                        tabCanvas(for: .headphones, expectedKey: allKey, snapshot: displayedAllSnapshot, spotlight: nil, allowEmptyDeviceReport: true) { snapshot, isWideHeader in
                            HeadphonesStudioStage(
                                mode: $hardwareMode, devices: snapshot.devices, awards: snapshot.highlights.awards,
                                allHeadphones: store.headphones, showsModeInHeader: isWideHeader, deviceZoomNamespace: deviceZoomNS,
                                duration: L10n.duration, onInspectDevice: { openDeviceDetail($0, origin: $1) },
                                onRefresh: { await store.pullToRefresh() }
                            )
                        }
                    }
                }
                .tabViewStyle(.tabBarOnly)
                .adaptiveTabBarMinimizeOnScrollDown()
                .background {
                    Group {
                        Button("") { space = .today }.keyboardShortcut("1", modifiers: .command)
                        Button("") { space = .listening }.keyboardShortcut("2", modifiers: .command)
                        Button("") { space = .headphones }.keyboardShortcut("3", modifiers: .command)
                        Button("") { modal = .settings }.keyboardShortcut(",", modifiers: .command)
                        Button("") { Task { await store.pullToRefresh() } }.keyboardShortcut("r", modifiers: .command)
                    }
                    .hidden().accessibilityHidden(true)
                }
            }
        }
        .tint(activeTheme.accent)
        .task(id: store.cachedLaunch?.savedAt) { await buildLaunchSnapshotIfNeeded() }
        .task(id: allKey) { await buildReport(allKey, scope: .all) }
        .task(id: overviewKey) { if overviewKey != allKey { await buildReport(overviewKey, scope: .overview) } }
        .task(id: calendarBuildKey) { if let key = calendarBuildKey { await buildReport(key, scope: .calendar) } }
        .task(id: inspectedDeviceKey) { if let key = inspectedDeviceKey { await loadDeviceReport(for: key, priority: .userInitiated, verifyCurrent: true) } }
        .task(id: space == .headphones ? "\(allKey.revision)-\(allKey.range.rawValue)-\(displayedAllSnapshot?.devices.first?.id ?? "")" : "") {
            guard space == .headphones, let topDevice = displayedAllSnapshot?.devices.first else { return }
            await loadDeviceReport(for: makeReportKey(range: store.range, device: topDevice.id, custom: normalizedCustomRange), priority: .utility, verifyCurrent: false)
        }
        .task {
            TactileEngine.shared.prepare()
            launchRouter.registerHomeScreenShortcuts()
            await store.restoreSource()
            applyPendingLaunchRoutes()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            syncActiveDayAndRefresh()
            TactileEngine.shared.prepare()
            launchRouter.registerHomeScreenShortcuts()
            applyPendingLaunchRoutes()
            if !store.samples.isEmpty { briefingCenter.scheduleSync(samples: store.samples, headphones: store.headphones, calendar: calendar) }
        }
        .onChange(of: launchRouter.pendingQuickAction) { _, _ in applyPendingLaunchRoutes() }
        .onChange(of: launchRouter.pendingBriefingRoute) { _, _ in applyPendingLaunchRoutes() }
        .onChange(of: displayedAllSnapshot?.key) { _, _ in applyPendingLaunchRoutes() }
        .onChange(of: snapshotCache[overviewKey]?.key) { _, _ in if launchRouter.pendingQuickAction == .poster { applyPendingLaunchRoutes() } }
        .onChange(of: space) { _, _ in ChartCardAnchorRegistry.shared.clearActivePopOverlay() }
        .onChange(of: isCalendarActive) { _, isActive in if !isActive { dismissCalendarModal() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in if scenePhase == .active { syncActiveDayAndRefresh() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in if scenePhase == .active { Task { await store.refreshWhenProtectedDataAvailable() } } }
        .onOpenURL { handleWidgetDeepLink($0) }
        .fullScreenCover(item: $inspectedPresentation) { presentation in
            headphoneDetailDestination(for: presentation)
                .modifier(DetailZoomModifier(sourceID: presentation.origin, namespace: deviceZoomNS, reduceMotion: reduceMotion))
        }
        .sheet(item: $modal) { modalSheet(for: $0) }
    }

    @ViewBuilder
    private func modalSheet(for route: AppModal) -> some View {
        switch route {
        case let .poster(presentation):
            if let source = presentation ?? posterPresentation(snapshot: displayedAllSnapshot, expectedKey: allKey) {
                let snap = source.snapshot, deviceID = snap.key.device
                let posterDevice = deviceID == "all" ? snap.devices.first : snap.devices.first(where: { $0.id == deviceID })
                PosterStudioSheet(
                    report: snap.report, signature: snap.signature, persona: snap.persona,
                    initialHighlights: snap.highlights, topDevice: posterDevice, devices: snap.devices,
                    allHeadphones: source.headphones, samples: source.samples, initialRange: snap.key.range,
                    initialCustomStart: source.customDates.lowerBound, initialCustomEnd: source.customDates.upperBound,
                    targetDeviceID: deviceID, periodLabel: period(snap.report),
                    deviceLabel: deviceID == "all" ? L10n.tr("common.all_headphones") : posterDevice?.headphone.disambiguatedName(among: source.headphones) ?? deviceID,
                    duration: L10n.duration
                )
            } else { ProgressView() }
        case let .filter(draft):
            UnifiedFilterSheet(
                draft: draft, samples: store.samples, revision: store.revision, today: todayStart,
                initialDeviceTotals: displayedAllSnapshot?.devices ?? [], allHeadphones: store.headphones,
                appliesDeviceToActiveSpace: space == .listening, shortRangeLabel: shortRangeLabel,
                duration: L10n.duration, onApply: { applyFilterDraft(draft) }
            )
        case .methodology: MethodologySheet()
        case .healthGuide: HealthAuthGuideModalSheet(activeIcon: .from(alternateIconName: UIApplication.shared.alternateIconName))
        case let .calendarDay(inspection):
            let report = currentCalendarSnapshot.flatMap { $0.key.device == inspection.device ? $0.report : nil }
            let day = report?.days.first(where: { $0.date == inspection.day.date }) ?? inspection.day
            TimelineDaySheet(
                day: day, averageDaySeconds: report?.insights.activeDayAverage ?? inspection.averageDaySeconds,
                samples: store.samples, samplesRevision: store.revision,
                scopedDeviceID: inspection.device == "all" ? nil : inspection.device,
                allHeadphones: store.headphones, calendar: calendar, duration: L10n.duration
            )
        case .monthJump:
            if let rep = currentCalendarSnapshot?.report {
                MonthJumpSheet(
                    months: rep.periods(.month),
                    selectedMonth: monthJumpAnchor ?? chosenCalendarDate ?? rep.days.last?.date ?? .now,
                    calendar: calendar, duration: L10n.duration
                ) { picked in
                    let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: picked) ?? picked
                    let days = rep.days.drop(while: { $0.date < picked }).prefix(while: { $0.date < nextMonthStart })
                    chosenCalendarDate = days.last(where: { $0.seconds > 0 })?.date ?? days.last?.date ?? picked
                }
            } else { ProgressView() }
        case .settings:
            SettingsSheet(
                store: store, hasActiveFilter: store.range != .all || store.selectedDevice != "all",
                onResetFilters: {
                    withFluidAnimation {
                        store.range = .all
                        store.selectedDevice = "all"
                    }
                },
                onApplyDefaultRange: { target in withFluidAnimation { store.range = target } }
            )
        }
    }

    private func syncActiveDayAndRefresh() {
        let start = calendar.startOfDay(for: .now)
        if start != todayStart { todayStart = start }
        Task { await store.refreshWhenActive() }
    }

    private func applyFilterDraft(_ draft: ListeningFilterDraft) {
        if draft.showsRange {
            if customDates != draft.dates { customDates = draft.dates }
            if store.range != draft.range { store.range = draft.range }
        }
        let device = store.headphones.contains { $0.id == draft.selectedDevice } ? draft.selectedDevice : "all"
        guard store.selectedDevice != device else { return }
        if !draft.showsRange, chosenCalendarDate == nil, let days = (currentCalendarSnapshot ?? lastCalendarSnapshot)?.report.days {
            chosenCalendarDate = days.last(where: { $0.seconds > 0 })?.date ?? days.last?.date
        }
        store.selectedDevice = device
    }

    private var listeningNavigation: some View {
        NavigationStack(path: Binding(get: { chartPath }, set: setChartPath)) {
            tabCanvas(for: .listening, expectedKey: overviewKey, snapshot: displayedOverviewSnapshot, spotlight: activeHeadphone?.visualKind) { snapshot, _ in
                OverviewStage(
                    report: snapshot.report, signature: snapshot.signature, persona: snapshot.persona,
                    devices: snapshot.devices, selectedHeadphone: activeHeadphone,
                    deviceZoomNamespace: deviceZoomNS, chartZoomNamespace: chartZoomNS, duration: L10n.duration,
                    onInspectDevice: { openDeviceDetail($0, origin: $1) },
                    onRefresh: { await store.pullToRefresh() }
                )
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ChartStudioSection.self) { section in
                ListeningChartDestinationView(
                    section: section, reduceMotion: reduceMotion,
                    onPopStart: { if section == .calendar { dismissCalendarModal() } },
                    onPopWithoutAnimation: {
                        var tx = Transaction(animation: nil)
                        tx.disablesAnimations = true
                        withTransaction(tx) { setChartPath([]) }
                    }
                ) { gate, dismissDestination in
                    listeningChart(section, gate: gate, onBack: dismissDestination)
                        .modifier(ListeningChartBackSwipe(isEnabled: modal == nil && !gate.isDismissing) {
                            guard space == .listening, chartPath.last == section, modal == nil, !gate.isDismissing else { return }
                            dismissDestination()
                        })
                        .accessibilityAction(.escape) { dismissDestination() }
                }
                .toolbar(.hidden, for: .navigationBar)
                .modifier(DetailZoomModifier(sourceID: section, namespace: chartZoomNS, reduceMotion: reduceMotion))
            }
        }
    }

    @ViewBuilder
    private func listeningChart(_ section: ChartStudioSection, gate: ChartDestinationInteractionGate, onBack: @escaping () -> Void) -> some View {
        let isCalendar = section == .calendar
        let currentCalendar = isCalendar ? currentCalendarSnapshot : nil
        let retainedCalendar = lastCalendarSnapshot.flatMap { $0.report.seconds > 0 ? $0 : nil }
        let isRefreshingCalendar = isCalendar && currentCalendar == nil
        tabCanvas(
            for: .listening, section: section, expectedKey: isCalendar ? calendarKey : overviewKey,
            snapshot: isCalendar ? (currentCalendar ?? retainedCalendar) : displayedOverviewSnapshot,
            spotlight: activeHeadphone?.visualKind, onBack: onBack
        ) { snapshot, _ in
            ChartsStudioStage(
                section: section, chosenCalendarDate: $chosenCalendarDate, report: snapshot.report,
                signature: snapshot.signature, highlights: snapshot.highlights, devices: snapshot.devices,
                allHeadphones: store.headphones, deviceZoomNamespace: deviceZoomNS, duration: L10n.duration,
                onInspectDay: { day in
                    guard section == .calendar, isCalendarActive, modal == nil, gate.canTriggerModalAction else { return }
                    modal = .calendarDay(CalendarDayInspection(day: day, device: snapshot.key.device, averageDaySeconds: snapshot.report.insights.activeDayAverage))
                },
                onOpenMonthJump: { month in
                    guard section == .calendar, isCalendarActive, modal == nil, gate.canTriggerModalAction else { return }
                    monthJumpAnchor = month
                    modal = .monthJump
                },
                onInspectDevice: { device, origin in
                    guard gate.canTriggerModalAction else { return }
                    openDeviceDetail(device, origin: origin)
                }
            )
            .disabled(isRefreshingCalendar)
            .allowsHitTesting(!isRefreshingCalendar && !gate.isDismissing)
            .opacity(isRefreshingCalendar ? 0.5 : 1)
            .overlay { if isRefreshingCalendar { calendarLoadingIndicator.transition(.opacity) } }
            .animation(reduceMotion ? nil : Motion.fluid, value: isRefreshingCalendar)
        }
        .onChange(of: currentCalendar?.key, initial: true) { _, _ in
            if let currentCalendar { lastCalendarSnapshot = currentCalendar }
        }
    }

    private var calendarLoadingIndicator: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(L10n.tr("loading.stats")).font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 14).padding(.vertical, 9).background(.regularMaterial, in: Capsule())
        .accessibilityElement(children: .combine).accessibilityIdentifier("calendar-loading")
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
        onBack: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (ReportSnapshot, Bool) -> Content
    ) -> some View {
        let showsEmptyFilter = targetSpace != .today && (snapshot.map {
            $0.key == expectedKey && $0.report.seconds == 0 && (!allowEmptyDeviceReport || $0.devices.isEmpty)
        } ?? false)
        StudioTabChrome(spotlight: spotlight) { isWideHeader in
            VStack(spacing: 6) {
                studioTopBar(for: targetSpace, section: section, snapshot: snapshot, expectedKey: expectedKey, isWideHeader: isWideHeader, onBack: onBack)
                StudioErrorBanner(store: store)
            }
        } content: { isWideHeader, resetScroll in
            let previewTodayLoading = targetSpace == .today && hasLaunchFlag("-ResonancePreviewTodayLoading")
            if store.allHeadphonesExcluded {
                emptyStateCard(title: L10n.tr("empty.all_excluded_title"), systemImage: "eye.slash", description: L10n.tr("empty.all_excluded_desc")) {
                    Button(L10n.tr("settings.excluded.restore_all")) {
                        TactileEngine.shared.lockConfirm()
                        withFluidAnimation { store.restoreAllExcludedHeadphones() }
                    }
                    .adaptiveGlassButtonStyle(prominent: true).tint(Palette.accent).buttonBorderShape(.capsule)
                    .accessibilityIdentifier("all-excluded-restore-button")
                    Button(L10n.tr("empty.open_settings")) {
                        TactileEngine.shared.faderDetent()
                        modal = .settings
                    }
                    .adaptiveGlassButtonStyle().buttonBorderShape(.capsule)
                    .accessibilityIdentifier("all-excluded-open-settings")
                }
                .onAppear(perform: resetScroll)
            } else if previewTodayLoading || (snapshot == nil && targetSpace == .today) {
                ScrollView(showsIndicators: false) {
                    TodayLoadingStage(date: todayStart, calendar: calendar).padding(.top, 4).padding(.bottom, 34)
                }
                .trackStudioScrollHeader()
            } else if let snapshot {
                if showsEmptyFilter {
                    VStack(spacing: 0) {
                        if targetSpace == .listening && section == nil {
                            ListeningChartLinks(report: nil, signature: nil, chartZoomNamespace: chartZoomNS)
                                .padding(.horizontal, 18).frame(maxWidth: 580)
                        }
                        emptyStateCard(title: L10n.tr("empty.title"), systemImage: "waveform", description: L10n.tr("empty.desc")) {
                            if targetSpace == .listening && store.selectedDevice != "all" {
                                Button(L10n.tr("empty.show_all_devices")) {
                                    TactileEngine.shared.lockConfirm()
                                    withFluidAnimation { store.selectedDevice = "all" }
                                }
                                .adaptiveGlassButtonStyle(prominent: true).tint(Palette.accent).buttonBorderShape(.capsule)
                            }
                            Button(L10n.tr("empty.reset_history")) {
                                TactileEngine.shared.lockConfirm()
                                withFluidAnimation {
                                    store.range = .all
                                    store.selectedDevice = "all"
                                }
                            }
                            .adaptiveGlassButtonStyle().buttonBorderShape(.capsule)
                        }
                    }
                    .onAppear(perform: resetScroll)
                } else {
                    content(snapshot, isWideHeader)
                }
            } else if section == .calendar {
                calendarLoadingIndicator.frame(maxWidth: .infinity, maxHeight: .infinity).onAppear(perform: resetScroll)
            } else {
                ScrollView(showsIndicators: false) {
                    DashboardLoadingPlaceholder().padding(.top, 8).padding(.bottom, 34)
                }
                .trackStudioScrollHeader()
            }
        }
    }

    @ViewBuilder
    private func headphoneDetailDestination(for presentation: InspectedDevicePresentation) -> some View {
        let inspected = presentation.device
        let scopedDevices = presentation.dayScope == nil ? displayedAllSnapshot?.devices : displayedAllSnapshot?.todayDevices
        let allDevices = scopedDevices.flatMap { $0.isEmpty ? nil : $0 } ?? [inspected]
        let liveDevice = allDevices.first(where: { $0.id == inspected.id }) ?? inspected
        let deviceKey = inspectedDeviceKey
        let resolvedReport = deviceKey.flatMap { deviceReportCache[$0] ?? snapshotCache[$0]?.report }
        let range = deviceKey?.range ?? store.range
        let dates = deviceKey?.custom ?? customDates

        HeadphoneDetailOverlay(
            device: liveDevice, totalAllDevicesSeconds: allDevices.reduce(0) { $0 + $1.seconds },
            deviceReport: resolvedReport, allDevices: allDevices, allHeadphones: store.headphones,
            samples: store.samples, currentRange: range, customStart: dates.lowerBound, customEnd: dates.upperBound,
            periodLabel: resolvedReport.map { period($0) } ?? range.label, duration: L10n.duration,
            currentOverride: store.override(for: liveDevice.id),
            onSaveOverride: { store.setHeadphoneOverride($0, for: liveDevice.id) },
            onDismiss: { inspectedPresentation = nil }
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

    @ViewBuilder
    private func studioCircleButton(
        symbol: String, font: Font, size: CGFloat, tint: Color = .primary, glassID: String? = nil,
        rectHitArea: Bool = false, hoverHighlight: Bool = true, usePressStyle: Bool = true,
        isEnabled: Bool = true, accessibilityLabel: String, accessibilityId: String, action: @escaping () -> Void
    ) -> some View {
        let icon = Image(systemName: symbol).font(font).foregroundStyle(tint)
            .frame(width: size, height: size).adaptiveGlassSurface(in: .circle, interactive: true)
        let labeled = Button(action: action) {
            Group { if let glassID { icon.adaptiveGlassID(glassID, in: glassToolbarNamespace) } else { icon } }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(rectHitArea ? AnyShape(Rectangle()) : AnyShape(Circle()))
        }
        .disabled(!isEnabled).accessibilityLabel(accessibilityLabel).accessibilityIdentifier(accessibilityId)

        if usePressStyle && hoverHighlight {
            labeled.buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94)).hoverEffect(.highlight)
        } else if usePressStyle {
            labeled.buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
        } else {
            labeled.buttonStyle(.plain)
        }
    }

    private func studioTopBar(
        for targetSpace: ResonanceSpace, section: ChartStudioSection?, snapshot: ReportSnapshot?,
        expectedKey: ReportKey, isWideHeader: Bool, onBack: (() -> Void)? = nil
    ) -> some View {
        let poster = posterPresentation(snapshot: snapshot, expectedKey: expectedKey)
        let isCompactHeight = verticalSizeClass == .compact, isCalendar = section == .calendar
        let canSelectDevice = targetSpace == .listening && store.headphones.count >= 2
        let pillSize: CGFloat = typeSize.isAccessibilitySize ? 52 : (isCompactHeight ? 36 : 40)
        let iconFont: Font = typeSize.isAccessibilitySize ? .system(size: 24, weight: .semibold) : .subheadline.weight(.semibold)
        let pageTitle = targetSpace == .today ? L10n.tr("widget.today.title") : (section?.localizedTitle ?? targetSpace.title)

        return ZStack {
            AccessibleHStack(alignment: .center, spacing: 8, vSpacing: 4) {
                HStack(alignment: .center, spacing: 8) {
                    if section != nil {
                        studioCircleButton(
                            symbol: "chevron.backward", font: iconFont, size: pillSize, rectHitArea: true, hoverHighlight: false,
                            accessibilityLabel: L10n.tr("common.back"), accessibilityId: "listening-back",
                            action: { if let onBack { onBack() } else { setChartPath([]) } }
                        )
                    }
                    Text(pageTitle)
                        .font(isCompactHeight ? .title3.weight(.bold) : .title2.weight(.bold))
                        .fontDesign(.rounded).tracking(isCompactHeight ? -0.4 : -0.5).foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.80)
                        .accessibilityAddTraits(.isHeader).layoutPriority(2)
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }

                AdaptiveGlassContainer(spacing: 8) {
                    HStack(spacing: 6) {
                        if targetSpace != .today && (!isCalendar || canSelectDevice) {
                            let deviceIsScoped = canSelectDevice && store.selectedDevice != "all", rangeIsScoped = !isCalendar && store.range != .all
                            let isFiltered = deviceIsScoped || rangeIsScoped
                            let deviceCompactLabel = activeHeadphone?.compactToolbarName(among: store.headphones) ?? overviewDeviceDisplayName
                            let rangeCompactLabel = shortRangeLabel(store.range)
                            let selectionID = "\(store.selectedDevice)-\(isCalendar ? ListeningRange.all.rawValue : store.range.rawValue)"

                            Button {
                                TactileEngine.shared.faderDetent()
                                modal = .filter(ListeningFilterDraft(range: store.range, dates: customDates, selectedDevice: store.selectedDevice, showsRange: !isCalendarActive))
                            } label: {
                                HStack(spacing: 5) {
                                    let icon = Image(systemName: "line.3.horizontal.decrease")
                                        .font(.caption.weight(.semibold)).foregroundStyle(isFiltered ? Palette.accent : Color.primary)
                                    Group { if reduceMotion { icon } else { icon.symbolEffect(.bounce.byLayer, value: selectionID) } }
                                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

                                    if !typeSize.isAccessibilitySize && !(isWideHeader && isCompactHeight) {
                                        HStack(spacing: 4) {
                                            Text(isCalendar || deviceIsScoped ? deviceCompactLabel : rangeCompactLabel)
                                                .font(.caption.weight(.semibold)).foregroundStyle(isFiltered ? Palette.accent : .primary)
                                                .lineLimit(1).allowsTightening(true).minimumScaleFactor(0.84).truncationMode(.tail)
                                            if deviceIsScoped && rangeIsScoped {
                                                Text("· \(rangeCompactLabel)")
                                                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
                                                    .lineLimit(1).fixedSize(horizontal: true, vertical: false).layoutPriority(1)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, isCompactHeight ? 10 : 12).frame(height: pillSize)
                                .adaptiveGlassSurface(in: .capsule, interactive: true)
                                .adaptiveGlassID("unified-filter", in: glassToolbarNamespace)
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
                            .hoverEffect(.highlight).layoutPriority(1)
                            .accessibilityLabel(L10n.tr("filter.title"))
                            .accessibilityValue(isCalendar ? overviewDeviceDisplayName : (canSelectDevice ? "\(overviewDeviceDisplayName), \(store.range.label)" : store.range.label))
                            .accessibilityIdentifier("top-filter-button")
                        }

                        studioCircleButton(
                            symbol: "square.and.arrow.up", font: iconFont, size: pillSize,
                            tint: poster != nil ? Color.primary : Palette.muted, glassID: "poster-action", isEnabled: poster != nil,
                            accessibilityLabel: L10n.tr("menu.poster"), accessibilityId: "open-poster-studio"
                        ) {
                            guard let poster else { return }
                            TactileEngine.shared.faderDetent()
                            modal = .poster(poster)
                        }

                        studioCircleButton(
                            symbol: "gearshape", font: iconFont, size: pillSize, glassID: "settings-action",
                            accessibilityLabel: L10n.tr("settings.title"), accessibilityId: "open-settings-button"
                        ) {
                            TactileEngine.shared.faderDetent()
                            modal = .settings
                        }
                    }
                }
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, alignment: .trailing)
            }

            if isWideHeader, targetSpace == .headphones, (snapshot?.devices.count ?? 0) >= 2 {
                TactileSegmentedBar(
                    title: L10n.tr("tab.headphones"), options: HardwareStageMode.allCases, selection: $hardwareMode,
                    usesGlass: true, compactHeight: true, accessibilityId: "hardware-mode-picker",
                    label: \.localizedTitle, optionId: { "hardware-mode-\($0.rawValue)" }
                )
                .frame(maxWidth: 230)
            }
        }
    }

    private func openDeviceDetail(_ device: DeviceListeningTotal, origin: DeviceZoomOrigin? = nil, dayScope: Date? = nil) {
        inspectedPresentation = InspectedDevicePresentation(device: device, origin: origin ?? .carousel(device.id), space: space, dayScope: dayScope)
    }

    private func posterPresentation(snapshot: ReportSnapshot?, expectedKey: ReportKey) -> PosterPresentation? {
        guard let snapshot, snapshot.key == expectedKey, snapshot.report.seconds > 0 else { return nil }
        return PosterPresentation(snapshot: snapshot, headphones: store.headphones, samples: store.samples, customDates: snapshot.key.custom ?? customDates)
    }

    // MARK: - Studio Onboarding (Pure Vector Living Acoustic Core, Zero Demo Mode)

    private func onboardingActionRow(icon: String, color: Color, title: String, detail: String, trailingIcon: String, id: String, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            onboardingRow(icon: icon, color: color, title: title, detail: detail, trailingIcon: trailingIcon)
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }

    private var appleStudioOnboarding: some View {
        GeometryReader { proxy in
            let isWideWelcome = proxy.size.width >= 720
            let heroArtworkAndCopy = VStack(spacing: isWideWelcome ? 24 : 26) {
                LivingAcousticCore(
                    hours: [0.1, 0.05, 0, 0, 0, 0.1, 0.3, 0.65, 0.9, 0.7, 0.85, 1.0, 0.75, 0.6, 0.55, 0.68, 0.72, 0.8, 0.6, 0.45, 0.55, 0.82, 0.45, 0.2],
                    badgeText: L10n.tr("app.title"), size: store.didRequest ? 196 : (isWideWelcome ? 260 : 236), animated: true
                )
                .onboardingReveal(revealed: onboardingRevealed, reduceMotion: reduceMotion, offset: 0, scale: 0.95, duration: 0.46, bounce: 0.14)

                VStack(spacing: 10) {
                    Text((store.isLoading && !store.didRequest) ? L10n.tr("onboarding.loading") : (store.didRequest ? L10n.tr("onboarding.empty_title") : L10n.tr("onboarding.hero_title")))
                        .font((isWideWelcome ? Font.largeTitle : Font.title).weight(.bold)).fontDesign(.rounded).tracking(-0.6)
                        .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)

                    Text(store.didRequest ? L10n.tr("onboarding.empty_desc") : L10n.tr("onboarding.hero_desc"))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).lineSpacing(3).padding(.horizontal, 8)
                }
                .onboardingReveal(revealed: onboardingRevealed, reduceMotion: reduceMotion, offset: 12, delay: 0.05)
            }

            let actionsColumn = VStack(spacing: 22) {
                Group {
                    if !store.didRequest {
                        SculptedBentoCard(padding: 18, cornerRadius: 26, spacing: 14) {
                            onboardingRow(icon: "airpodspro", color: Palette.accent, title: L10n.tr("onboarding.feat1.title"), detail: L10n.tr("onboarding.feat1.desc"))
                            EditorialRule()
                            onboardingRow(icon: "clock", color: Palette.amber, title: L10n.tr("onboarding.feat2.title"), detail: L10n.tr("onboarding.feat2.desc"))
                            EditorialRule()
                            onboardingRow(icon: "lock.shield", color: Palette.teal, title: L10n.tr("onboarding.feat3.title"), detail: L10n.tr("onboarding.feat3.desc"))
                        }
                    } else {
                        SculptedBentoCard(padding: 0, cornerRadius: 24, spacing: 0) {
                            onboardingActionRow(icon: "book.pages", color: Palette.accent, title: L10n.tr("settings.health.view_guide"), detail: L10n.tr("onboarding.empty.guide_sub"), trailingIcon: "chevron.right", id: "onboarding-health-guide-button") { modal = .healthGuide }
                            EditorialRule().padding(.horizontal, 16)
                            onboardingActionRow(icon: "heart.fill", color: Color(red: 1.0, green: 0.22, blue: 0.37), title: L10n.tr("onboarding.open_health"), detail: L10n.tr("onboarding.empty.open_health_sub"), trailingIcon: "arrow.up.right", id: "onboarding-open-health-button") {
                                if let url = URL(string: "x-apple-health://") { openURL(url) }
                            }
                        }
                    }
                }
                .onboardingReveal(revealed: onboardingRevealed, reduceMotion: reduceMotion, offset: 14, delay: 0.10)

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
                                if store.needsHealthAuthPrompt { await store.request() } else { await store.refresh() }
                                if !store.hasDisplayableData {
                                    let remaining = Duration.milliseconds(550) - startTime.duration(to: .now)
                                    if remaining > .zero { try? await Task.sleep(for: remaining) }
                                }
                                isRetryingHealth = false
                                guard !store.hasDisplayableData else { return }
                                TactileEngine.shared.warningFeedback()
                                withAnimation(reduceMotion ? nil : Motion.snappy) { retryEmptyHintVisible = true }
                                retryHintTask = Task {
                                    try? await Task.sleep(for: .seconds(3.0))
                                    guard !Task.isCancelled else { return }
                                    withFluidAnimation { retryEmptyHintVisible = false }
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isChecking {
                                    ProgressView().controlSize(.small).tint(.white)
                                    Text(L10n.tr("onboarding.loading"))
                                } else {
                                    Image(systemName: store.didRequest ? "arrow.clockwise" : "heart.text.square")
                                    Text(store.didRequest ? L10n.tr("onboarding.retry_read") : L10n.tr("menu.connect"))
                                }
                            }
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .adaptiveGlassButtonStyle(prominent: true).tint(Palette.accent).buttonBorderShape(.capsule)
                        .disabled(isChecking).accessibilityIdentifier("connect-health-button")

                        if store.didRequest {
                            Text(L10n.tr("onboarding.retry_still_empty"))
                                .font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                                .multilineTextAlignment(.center).padding(.top, 2)
                                .opacity(retryEmptyHintVisible ? 1 : 0).accessibilityHidden(!retryEmptyHintVisible)
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: retryEmptyHintVisible)
                        }

                        Button(L10n.tr("onboarding.methodology_link")) { modal = .methodology }
                            .font(.footnote.weight(.medium)).foregroundStyle(Palette.muted).frame(minHeight: 44)
                            .accessibilityIdentifier("onboarding-methodology")
                    }
                }
                .onboardingReveal(revealed: onboardingRevealed, reduceMotion: reduceMotion, offset: 12, delay: 0.14)
            }

            ZStack(alignment: .topTrailing) {
                ScrollView(showsIndicators: false) {
                    Group {
                        if isWideWelcome {
                            HStack(alignment: .center, spacing: 44) {
                                heroArtworkAndCopy.frame(maxWidth: 420)
                                actionsColumn.frame(maxWidth: 420)
                            }
                            .frame(maxWidth: 920).frame(maxWidth: .infinity).padding(.horizontal, 36).padding(.vertical, 28)
                        } else {
                            VStack(spacing: 26) {
                                Spacer(minLength: 18)
                                heroArtworkAndCopy
                                actionsColumn
                                Spacer(minLength: 20)
                            }
                            .frame(maxWidth: 460).frame(maxWidth: .infinity).padding(.horizontal, 22)
                        }
                    }
                    .frame(minHeight: proxy.size.height)
                    .onAppear { onboardingRevealed = true }
                }

                studioCircleButton(
                    symbol: "gearshape", font: .subheadline.weight(.semibold), size: 40,
                    hoverHighlight: false, usePressStyle: false,
                    accessibilityLabel: L10n.tr("settings.title"), accessibilityId: "onboarding-settings-button"
                ) {
                    TactileEngine.shared.faderDetent()
                    modal = .settings
                }
                .padding(.trailing, 18).padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private func onboardingRow(icon: String, color: Color, title: String, detail: String, trailingIcon: String? = nil) -> some View {
        let row = HStack(alignment: .center, spacing: 13) {
            Image(systemName: icon).font(.subheadline.weight(.semibold)).foregroundStyle(color)
                .frame(width: 34, height: 34).background(color.opacity(0.13), in: Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(detail).font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
            if let trailingIcon {
                Spacer(minLength: 8)
                Image(systemName: trailingIcon).font(.caption.weight(.bold)).foregroundStyle(Palette.subtleInk)
            }
        }
        if trailingIcon != nil { row.padding(16).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }
        else { row }
    }

    private func emptyStateCard<Actions: View>(title: String, systemImage: String, description: String, @ViewBuilder actions: () -> Actions) -> some View {
        let actionButtons = actions()
        return VStack(spacing: 16) {
            Spacer()
            SculptedBentoCard(padding: 24, cornerRadius: 28) {
                ContentUnavailableView {
                    Label(title, systemImage: systemImage)
                } description: {
                    Text(description)
                } actions: {
                    AdaptiveGlassContainer(spacing: 10) { HStack(spacing: 10) { actionButtons } }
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
            for key in snapshotOrder.dropFirst(24) { snapshotCache.removeValue(forKey: key) }
            snapshotOrder = Array(snapshotOrder.prefix(24))
        }
    }

    private func buildLaunchSnapshotIfNeeded() async {
        guard let cached = store.cachedLaunch else {
            launchSnapshot = nil
            return
        }
        let cal = calendar, key = allKey
        guard cached.isCompatible(range: store.range, day: todayStart, calendar: cal, excludedDeviceIDs: store.excludedDeviceIDs.sorted()) else {
            launchSnapshot = nil
            return
        }
        let built = await Task.detached(priority: .userInitiated) { () -> ReportSnapshot in
            let totals = DeviceListeningTotal.buildAll(from: cached.deviceTotals, allHeadphones: cached.headphones) { cached.report.deviceSummaries[$0] }
            let detail = cached.todayDetail
            let matchedDay = cached.report.days.last.flatMap { cal.isDate($0.date, inSameDayAs: key.day) && $0.seconds > 0 ? $0 : nil }
            let dayModel = matchedDay ?? ListeningDay(date: key.day, seconds: 0, decibels: nil, loudShare: 0, byVolume: VolumeBand.zeroDurations)
            return ReportSnapshot(
                key: key,
                today: TodayOverviewSummary(
                    date: key.day, day: dayModel, seconds: dayModel.seconds, decibels: dayModel.decibels, loudShare: dayModel.loudShare,
                    sessions: detail?.sessions ?? 0, hourlySeconds: detail?.hourlySeconds ?? Array(repeating: 0.0, count: 24),
                    topDeviceName: detail?.topDeviceName, referenceAverageSeconds: cached.report.insights.activeDayAverage,
                    breakdown: detail?.breakdown, pace: detail?.recentPace ?? .empty(for: key.day)
                ),
                report: cached.report, devices: totals, signature: ListeningSignature(report: cached.report),
                persona: AcousticPersona(report: cached.report),
                highlights: ListeningHighlights(report: cached.report, devices: totals, allHeadphones: cached.headphones, calendar: cal, duration: L10n.duration),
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
        let slowsCalendar = isCalendarActive && expected == calendarKey && hasLaunchFlag("-ResonanceUITestSlowCalendarFilter")
        let slowsOverview = scope == .overview && hasLaunchFlag("-ResonanceUITestSlowOverviewFilter")
        if expected.device != "all" && (slowsCalendar || slowsOverview) {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
        }

        let task = Task.detached(priority: .userInitiated) { () -> (ReportSnapshot, [String: Double]) in
            let result = ListeningReport.analyze(samples, range: expected.range, device: expected.device, today: expected.day, calendar: expected.calendar, custom: expected.custom)
            let totals = DeviceListeningTotal.buildAll(from: result.devices, allHeadphones: headphones) { result.report.deviceSummaries[$0] }
            let todaySnapshot: (summary: TodayOverviewSummary, devices: [DeviceListeningTotal])? = {
                guard isAll else { return nil }
                let todayRep = ListeningReport.make(samples, range: .custom, device: "all", today: expected.day, calendar: expected.calendar, custom: expected.day...expected.day)
                let breakdown = ListeningDayBreakdown.make(for: expected.day, samples: samples, calendar: expected.calendar)
                let dayModel = todayRep.days.last ?? ListeningDay(date: expected.day, seconds: todayRep.seconds, decibels: todayRep.decibels, loudShare: todayRep.loudShare, byVolume: todayRep.byVolume)
                let topDeviceName = breakdown?.devices.first.flatMap { top in headphones.first(where: { $0.id == top.deviceID })?.disambiguatedName(among: headphones) }
                let pace = TodayPaceComparison.make(now: TodayOverviewSummary.resolvePaceNow(day: expected.day, breakdown: breakdown, calendar: expected.calendar), for: expected.day, samples: samples, calendar: expected.calendar)
                return (
                    TodayOverviewSummary(
                        date: expected.day, day: dayModel, seconds: todayRep.seconds, decibels: todayRep.decibels, loudShare: todayRep.loudShare,
                        sessions: todayRep.sessions, hourlySeconds: breakdown?.hourlySeconds ?? Array(repeating: 0.0, count: 24),
                        topDeviceName: topDeviceName, referenceAverageSeconds: result.report.insights.activeDayAverage, breakdown: breakdown, pace: pace
                    ),
                    DeviceListeningTotal.buildAll(from: todayRep.deviceSummaries.mapValues(\.seconds), allHeadphones: headphones) { todayRep.deviceSummaries[$0] }
                )
            }()
            return (
                ReportSnapshot(
                    key: expected, today: todaySnapshot?.summary, report: result.report, devices: totals,
                    signature: ListeningSignature(report: result.report), persona: AcousticPersona(report: result.report),
                    highlights: ListeningHighlights(report: result.report, devices: totals, allHeadphones: headphones, calendar: expected.calendar, duration: L10n.duration),
                    todayDevices: todaySnapshot?.devices ?? []
                ),
                result.devices
            )
        }
        let (result, rawDevices) = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled else { return }
        switch scope {
        case .calendar:
            if calendarBuildKey == expected { storeSnapshot(result) }
            return
        case .all: guard allKey == expected else { return }
        case .overview: guard overviewKey == expected else { return }
        }
        storeSnapshot(result)
        if isAll { lastAllSnapshot = result }
        if overviewKey == expected { lastOverviewSnapshot = result }
        if let today = result.today, expected.range != .custom {
            store.persistLaunchCache(
                report: result.report, deviceTotals: rawDevices, headphones: headphones,
                todayDetail: CachedTodayDetail(sessions: today.sessions, hourlySeconds: today.hourlySeconds, topDeviceName: today.topDeviceName, breakdown: today.breakdown, recentPace: today.pace),
                range: expected.range, day: expected.day, calendar: expected.calendar
            )
        }
        if expected.device == "all" {
            let syncKey = "\(expected.revision)-\(Int(expected.day.timeIntervalSince1970))-\(expected.calendar.timeZone.identifier)"
            if syncKey != lastWidgetPublishKey {
                lastWidgetPublishKey = syncKey
                let themeRaw = appThemeColorRaw, allHistory = expected.range == .all ? result.report : nil
                WidgetPublication.shared.publish {
                    let baseReport = allHistory ?? ListeningReport.analyze(samples, range: .all, device: "all", today: expected.day, calendar: expected.calendar).report
                    guard baseReport.seconds > 0, !Task.isCancelled else { return nil }
                    return ResonanceWidgetSnapshot.make(report: baseReport, samples: samples, headphones: headphones, today: expected.day, calendar: expected.calendar, themeColorRaw: themeRaw)
                }
            }
            if syncKey != lastBriefingSyncKey {
                lastBriefingSyncKey = syncKey
                briefingCenter.scheduleSync(samples: samples, headphones: headphones, calendar: expected.calendar)
            }
        }
    }

    private func applyPendingLaunchRoutes() {
        guard store.hasDisplayableData else { return }
        if let action = launchRouter.pendingQuickAction {
            var poster: PosterPresentation?
            if action == .poster {
                guard let snapshot = displayedOverviewSnapshot, snapshot.key == overviewKey else { return }
                guard let ready = posterPresentation(snapshot: snapshot, expectedKey: overviewKey) else {
                    _ = launchRouter.consumeQuickAction()
                    return
                }
                poster = ready
            }
            guard let consumed = launchRouter.consumeQuickAction() else { return }
            let hadBlockingSheet = inspectedPresentation != nil || (modal.map { $0.id != AppModal.poster(nil).id } ?? false)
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
                } else { modal = .poster(poster) }
            case .clock: withFluidAnimation { openListening(.clock) }
            case .trend: withFluidAnimation { openListening(.trend) }
            case .headphones: withFluidAnimation { space = .headphones }
            }
        }
        if launchRouter.pendingBriefingRoute != nil, let consumed = launchRouter.consumeBriefingRoute() {
            modal = nil
            inspectedPresentation = nil
            withFluidAnimation {
                switch consumed {
                case .daily: openListening(.clock)
                case .weekly, .monthly:
                    openListening()
                    store.range = consumed == .weekly ? .week : .month
                }
            }
        }
    }

    private func openListening(_ section: ChartStudioSection? = nil) {
        space = .listening
        setChartPath(section.map { [$0] } ?? [])
    }

    private func setChartPath(_ path: [ChartStudioSection]) {
        let normalized = path.last.map { [$0] } ?? []
        if !normalized.isEmpty { ChartCardAnchorRegistry.shared.clearActivePopOverlay() }
        if normalized.last != .calendar { dismissCalendarModal() }
        chartPath = normalized
    }

    private func dismissCalendarModal() {
        switch modal {
        case .calendarDay, .monthJump: modal = nil
        default: break
        }
    }

    private func handleWidgetDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "resonance" else { return }
        let target = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        modal = nil
        inspectedPresentation = nil
        withFluidAnimation {
            switch target {
            case "overview": openListening()
            case "trend", "exposure": openListening(.trend)
            case "clock": openListening(.clock)
            case "calendar": openListening(.calendar)
            case "headphones": space = .headphones
            default: space = .today
            }
        }
    }

    private func loadDeviceReport(for targetKey: ReportKey, priority: TaskPriority, verifyCurrent: Bool) async {
        if verifyCurrent, deviceReportCache.keys.contains(where: { $0.revision != targetKey.revision }) {
            deviceReportCache = deviceReportCache.filter { $0.key.revision == targetKey.revision }
        }
        guard deviceReportCache[targetKey] == nil, snapshotCache[targetKey] == nil else { return }
        let samples = store.samples
        guard !samples.isEmpty else { return }
        let task = Task.detached(priority: priority) {
            ListeningReport.make(samples, range: targetKey.range, device: targetKey.device, today: targetKey.day, calendar: targetKey.calendar, custom: targetKey.custom)
        }
        let report = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled, (!verifyCurrent || inspectedDeviceKey == targetKey) else { return }
        deviceReportCache[targetKey] = report
    }

    private func period(_ report: ListeningReport) -> String {
        guard let start = report.days.first?.date, let end = report.days.last?.date else { return "" }
        return start == end ? L10n.dateYMD(start) : L10n.intervalYMAbbrD(start, end)
    }
}

private extension View {
    func onboardingReveal(revealed: Bool, reduceMotion: Bool, offset: CGFloat, scale: CGFloat = 1.0, duration: Double = 0.42, bounce: Double = 0.10, delay: Double = 0) -> some View {
        let visible = revealed || reduceMotion
        return scaleEffect(visible ? 1.0 : scale).offset(y: visible ? 0 : offset).opacity(visible ? 1.0 : 0.0)
            .animation(reduceMotion ? nil : .spring(duration: duration, bounce: bounce).delay(delay), value: revealed)
    }
}

// MARK: - Narrowly Scoped Error Banner & Scroll-Aware Frosted Studio Header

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
                        .font(.footnote.weight(.medium)).foregroundStyle(Palette.volume).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: "arrow.clockwise").font(.caption.weight(.semibold)).foregroundStyle(Palette.volume.opacity(0.85))
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.volume.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain).padding(.top, 2)
        }
    }
}

private struct StudioTabChrome<Header: View, Content: View>: View {
    let spotlight: HeadphoneVisualKind?
    @ViewBuilder let header: (Bool) -> Header
    @ViewBuilder let content: (Bool, @escaping () -> Void) -> Content

    @State private var scrollState = StudioHeaderScrollState()
    @State private var containerWidth: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let spec = AdaptiveCanvasSpec.resolve(
            outerWidth: containerWidth, horizontalSizeClass: horizontalSizeClass,
            verticalSizeClass: verticalSizeClass, isAccessibilitySize: typeSize.isAccessibilitySize
        )
        ZStack {
            StudioAtmosphereBackdrop(spotlightKind: spotlight)

            content(spec.useTwoColumns) { scrollState.applyQuantizedStep(0) }
                .environment(\.updateStudioHeaderScroll) { scrollState.applyQuantizedStep($0) }
                .adaptiveTopSafeAreaBar(scrollState: scrollState) {
                    header(spec.useTwoColumns)
                        .padding(.horizontal, spec.horizontalPadding).frame(maxWidth: spec.maxCanvasWidth).frame(maxWidth: .infinity)
                        .padding(.top, spec.isCompactHeight ? 2 : 4).padding(.bottom, spec.isCompactHeight ? 4 : 8)
                } fallbackFill: {
                    StudioHeaderScrollFill(state: scrollState)
                }
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { if abs($0 - containerWidth) > 2 { containerWidth = $0 } }
    }
}

// MARK: - Per-Destination Navigation Transition Interaction Gate

@MainActor
@Observable
private final class ChartDestinationInteractionGate {
    private(set) var isDismissing = false

    @ObservationIgnored var performSmoothPop: (() -> Bool)?
    @ObservationIgnored private var isSettledForModalActions = false
    @ObservationIgnored private var hasAppearedOnce = false
    @ObservationIgnored private var awaitingCancelSettle = false
    @ObservationIgnored private var settleTask: Task<Void, Never>?
    @ObservationIgnored private var generation = 0

    var canTriggerModalAction: Bool { !isDismissing && isSettledForModalActions }

    func willAppear(transitionCoordinator: UIViewControllerTransitionCoordinator?) {
        let currentGen = resetTransition(dismissing: isDismissing)
        if isDismissing { return }
        if hasAppearedOnce || transitionCoordinator == nil {
            hasAppearedOnce = true
            markSettled()
            return
        }
        transitionCoordinator?.animate(alongsideTransition: nil) { [weak self] context in
            if let self, self.generation == currentGen, !self.isDismissing, !context.isCancelled { self.markSettled() }
        }
        scheduleSettle(after: 360, generation: currentGen)
    }

    func didAppear() {
        hasAppearedOnce = true
        if isDismissing { restoreAfterCancelledDismiss() } else if !awaitingCancelSettle { markSettled() }
    }

    func willDisappearForPop(transitionCoordinator: UIViewControllerTransitionCoordinator?, onPopStart: () -> Void) {
        beginDismissing(onPopStart: onPopStart)
        transitionCoordinator?.animate(alongsideTransition: nil) { [weak self] context in
            if let self, context.isCancelled, self.isDismissing { self.restoreAfterCancelledDismiss() }
        }
    }

    func beginDismissing(onPopStart: () -> Void = {}) {
        _ = resetTransition(dismissing: true)
        onPopStart()
    }

    private func restoreAfterCancelledDismiss() {
        scheduleSettle(after: 220, generation: resetTransition(dismissing: false, awaitingCancel: true))
    }

    private func resetTransition(dismissing: Bool, awaitingCancel: Bool = false) -> Int {
        generation += 1
        settleTask?.cancel()
        settleTask = nil
        isDismissing = dismissing
        isSettledForModalActions = false
        awaitingCancelSettle = awaitingCancel
        return generation
    }

    private func scheduleSettle(after milliseconds: Int, generation currentGen: Int) {
        settleTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(milliseconds))
            if !Task.isCancelled, let self, self.generation == currentGen, !self.isDismissing { self.markSettled() }
        }
    }

    private func markSettled() {
        settleTask?.cancel()
        settleTask = nil
        awaitingCancelSettle = false
        isSettledForModalActions = true
    }
}

private struct ListeningChartDestinationView<Content: View>: View {
    let section: ChartStudioSection
    let reduceMotion: Bool
    let onPopStart: () -> Void
    let onPopWithoutAnimation: () -> Void
    @ViewBuilder let content: (ChartDestinationInteractionGate, @escaping () -> Void) -> Content

    @Environment(\.dismiss) private var dismiss
    @State private var gate = ChartDestinationInteractionGate()

    var body: some View {
        content(gate) {
            guard !gate.isDismissing else { return }
            if !reduceMotion, gate.performSmoothPop?() == true { return }
            dismiss()
        }
        .background {
            ChartDestinationLifecycleObserver(
                config: .init(section: section, gate: gate, onPopStart: onPopStart, onPopWithoutAnimation: onPopWithoutAnimation)
            )
        }
    }
}

private struct ChartDestinationLifecycleObserver: UIViewControllerRepresentable {
    struct Config {
        let section: ChartStudioSection
        let gate: ChartDestinationInteractionGate
        let onPopStart: () -> Void
        let onPopWithoutAnimation: () -> Void
    }

    let config: Config

    func makeUIViewController(context: Context) -> ObserverViewController { ObserverViewController(config: config) }

    func updateUIViewController(_ uiViewController: ObserverViewController, context: Context) {
        uiViewController.config = config
        uiViewController.bindPopHandler()
    }

    @MainActor final class ObserverViewController: UIViewController {
        var config: Config
        private weak var observedDestination: UIViewController?
        private weak var observedNavigation: UINavigationController?

        init(config: Config) {
            self.config = config
            super.init(nibName: nil, bundle: nil)
            bindPopHandler()
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        func bindPopHandler() { config.gate.performSmoothPop = { [weak self] in self?.performSmoothZoomPop() ?? false } }

        override func loadView() {
            let host = UIView(frame: .zero)
            host.isUserInteractionEnabled = false
            host.backgroundColor = .clear
            view = host
        }
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            refreshNavigationContext()
        }
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            ChartCardAnchorRegistry.shared.clearActivePopOverlay()
            refreshNavigationContext()
            config.gate.willAppear(transitionCoordinator: observedDestination?.transitionCoordinator ?? transitionCoordinator)
        }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            refreshNavigationContext()
            config.gate.didAppear()
        }
        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            refreshNavigationContext()
            let tc = observedDestination?.transitionCoordinator ?? transitionCoordinator
            if isPoppingFromNavigation(transitionCoordinator: tc) { config.gate.willDisappearForPop(transitionCoordinator: tc, onPopStart: config.onPopStart) }
        }
        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            if isPoppingFromNavigation(transitionCoordinator: nil) { config.gate.beginDismissing() }
        }

        private func performSmoothZoomPop() -> Bool {
            refreshNavigationContext()
            guard let nav = observedNavigation, let dest = observedDestination, nav.topViewController === dest,
                  nav.viewControllers.count >= 2,
                  let root = nav.viewControllers[nav.viewControllers.count - 2] as UIViewController?,
                  let destView = dest.view, destView.window != nil,
                  destView.bounds.width > 1, destView.bounds.height > 1,
                  let destSnapshot = destView.snapshotView(afterScreenUpdates: false) else { return false }

            config.gate.beginDismissing(onPopStart: config.onPopStart)
            UIView.performWithoutAnimation {
                if nav.topViewController === dest { nav.popViewController(animated: false) }
                config.onPopWithoutAnimation()
                nav.view.layoutIfNeeded()
            }

            guard let rootView = root.view, let containerView = rootView.superview ?? nav.view else { return true }
            let startFrame = rootView.frame, startBounds = CGRect(origin: .zero, size: startFrame.size)
            let isDark = containerView.traitCollection.userInterfaceStyle == .dark

            func makeFullView(frame: CGRect, bg: UIColor) -> UIView {
                let v = UIView(frame: frame)
                v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                v.backgroundColor = bg
                return v
            }
            let overlayRoot = makeFullView(frame: containerView.bounds, bg: .clear)
            overlayRoot.isUserInteractionEnabled = false
            let scrimView = makeFullView(frame: overlayRoot.bounds, bg: UIColor.black.withAlphaComponent(isDark ? 0.22 : 0.08))
            overlayRoot.addSubview(scrimView)

            let shadowContainer = UIView(frame: startFrame)
            shadowContainer.backgroundColor = .clear
            shadowContainer.layer.shadowColor = UIColor.black.cgColor
            shadowContainer.layer.shadowOpacity = isDark ? 0.28 : 0.12
            shadowContainer.layer.shadowRadius = 20
            shadowContainer.layer.shadowOffset = CGSize(width: 0, height: 8)
            overlayRoot.addSubview(shadowContainer)

            let clipContainer = UIView(frame: startBounds)
            clipContainer.clipsToBounds = true
            clipContainer.backgroundColor = UIColor(Palette.surface).resolvedColor(with: containerView.traitCollection)
            clipContainer.layer.cornerCurve = .continuous
            clipContainer.layer.cornerRadius = rootView.safeAreaInsets.bottom > 0 ? 48 : 0
            shadowContainer.addSubview(clipContainer)
            destSnapshot.frame = startBounds
            clipContainer.addSubview(destSnapshot)
            containerView.addSubview(overlayRoot)

            let anchorView = ChartCardAnchorRegistry.shared.anchorView(for: config.section)
            let targetFrame = anchorView.map { $0.convert($0.bounds, to: containerView) } ?? .zero
            let animators: [UIViewPropertyAnimator]
            if let anchorView, targetFrame.width > 12, targetFrame.height > 12, targetFrame.intersects(containerView.bounds) {
                let targetBounds = CGRect(origin: .zero, size: targetFrame.size)
                let cardSnapshot = rootView.resizableSnapshotView(from: anchorView.convert(anchorView.bounds, to: rootView), afterScreenUpdates: true, withCapInsets: .zero)
                if let cardSnapshot {
                    cardSnapshot.frame = CGRect(x: 0, y: 0, width: startFrame.width, height: targetFrame.height * (startFrame.width / targetFrame.width))
                    cardSnapshot.alpha = 0
                    clipContainer.insertSubview(cardSnapshot, belowSubview: destSnapshot)
                }
                let geometryAnimator = UIViewPropertyAnimator(duration: 0, timingParameters: UISpringTimingParameters(duration: 0.34, bounce: 0))
                geometryAnimator.addAnimations {
                    shadowContainer.frame = targetFrame
                    clipContainer.frame = targetBounds
                    clipContainer.layer.cornerRadius = 20
                    destSnapshot.frame = CGRect(x: 0, y: 0, width: targetFrame.width, height: startFrame.height * (targetFrame.width / startFrame.width))
                    cardSnapshot?.frame = targetBounds
                }
                let fadeAnimator = UIViewPropertyAnimator(duration: 0.22, curve: .easeOut) {
                    scrimView.alpha = 0
                    destSnapshot.alpha = 0
                    cardSnapshot?.alpha = 1
                    shadowContainer.layer.shadowOpacity = 0
                }
                animators = [geometryAnimator, fadeAnimator]
            } else {
                animators = [UIViewPropertyAnimator(duration: 0.22, curve: .easeOut) {
                    scrimView.alpha = 0
                    shadowContainer.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
                    shadowContainer.alpha = 0
                }]
            }
            animators[0].addCompletion { _ in ChartCardAnchorRegistry.shared.finishPopOverlay(overlayRoot) }
            ChartCardAnchorRegistry.shared.registerActivePopOverlay(overlayRoot, animators: animators)
            animators.forEach { $0.startAnimation() }
            return true
        }

        private func refreshNavigationContext() {
            var current: UIViewController? = self
            while let parent = current?.parent {
                if let nav = parent as? UINavigationController, let destination = current {
                    observedDestination = destination
                    observedNavigation = nav
                    return
                }
                current = parent
            }
        }

        private func isPoppingFromNavigation(transitionCoordinator tc: UIViewControllerTransitionCoordinator?) -> Bool {
            guard let destination = observedDestination else { return isMovingFromParent }
            if destination.isMovingFromParent || observedNavigation?.viewControllers.contains(destination) == false { return true }
            if let tc, tc.viewController(forKey: .from) === destination,
               let toVC = tc.viewController(forKey: .to), observedNavigation?.viewControllers.contains(toVC) == true { return true }
            return false
        }
    }
}
