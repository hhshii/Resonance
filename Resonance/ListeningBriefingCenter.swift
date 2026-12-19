import Foundation
import Observation
import UserNotifications

enum BriefingNotificationRoute: String, CaseIterable, Identifiable, Sendable {
    case daily, weekly, monthly

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .daily: "notifications.daily.title"
        case .weekly: "notifications.weekly.title"
        case .monthly: "notifications.monthly.title"
        }
    }

    var toggleTitleKey: String {
        switch self {
        case .daily: "notifications.daily.toggle"
        case .weekly: "notifications.weekly.toggle"
        case .monthly: "notifications.monthly.toggle"
        }
    }

    var leadFormatKey: String {
        switch self {
        case .daily: "notifications.lead.today_fmt"
        case .weekly: "notifications.lead.week_fmt"
        case .monthly: "notifications.lead.month_fmt"
        }
    }

    func isEnabled(in preferences: BriefingPreferences) -> Bool {
        switch self {
        case .daily: preferences.dailyEnabled
        case .weekly: preferences.weeklyEnabled
        case .monthly: preferences.monthlyEnabled
        }
    }

    // Use the scheduled day for both the notification and its destination, even on a late tap.
    func interval(for fireDate: Date, calendar: Calendar) -> DateInterval? {
        guard let day = calendar.dateInterval(of: .day, for: fireDate) else { return nil }
        switch self {
        case .daily: return day
        case .weekly:
            guard let first = calendar.date(byAdding: .day, value: -6, to: day.start) else { return nil }
            return DateInterval(start: calendar.startOfDay(for: first), end: day.end)
        case .monthly:
            guard let current = calendar.dateInterval(of: .month, for: fireDate) else { return nil }
            return calendar.dateInterval(of: .month, for: current.start.addingTimeInterval(-1))
        }
    }
}

struct BriefingDestination: Equatable, Sendable {
    let route: BriefingNotificationRoute
    let fireDate: Date

    enum Screen: Equatable { case today, week, dates(ClosedRange<Date>) }

    func screen(now: Date, calendar: Calendar) -> Screen {
        if route == .daily && calendar.isDate(fireDate, inSameDayAs: now) { return .today }
        if route == .weekly && calendar.isDate(fireDate, inSameDayAs: now) { return .week }
        guard let period = route.interval(for: fireDate, calendar: calendar) else { return .today }
        return .dates(period.start...calendar.startOfDay(for: period.end.addingTimeInterval(-1)))
    }
}

struct BriefingPreferences: Equatable, Sendable {
    var masterEnabled = false
    var dailyEnabled = true
    var dailyHour = 21, dailyMinute = 30
    var weeklyEnabled = true
    /// Foundation Calendar weekday (1 = Sunday, 2 = Monday ... 7 = Saturday)
    var weeklyWeekday = 2, weeklyHour = 9, weeklyMinute = 0
    var monthlyEnabled = false
    var monthlyHour = 9, monthlyMinute = 30
    var includeDecibels = true, includeTopHeadphone = true, includeLoudShare = true, quietWhenNoRecord = true

    var activeScheduleCount: Int {
        guard masterEnabled else { return 0 }
        return (dailyEnabled ? 1 : 0) + (weeklyEnabled ? 1 : 0) + (monthlyEnabled ? 1 : 0)
    }
}

struct BriefingPeriodMetrics: Equatable, Sendable {
    let seconds: Double
    let equivalentDB: Double?
    let loudShare: Double
    let topDeviceName: String?
    let activeDays: Int
    var hasRecord: Bool { seconds > 0 }
}

struct BriefingPreviewSource: Equatable, Sendable {
    let metrics: BriefingPeriodMetrics
    let usesSampleData: Bool
}

struct BriefingPreviewSnapshot: Equatable, Sendable {
    let route: BriefingNotificationRoute
    let title: String
    let body: String
    let usesSampleData: Bool
    let wouldBeSilent: Bool
}

struct PlannedBriefingRequest: Equatable, Sendable {
    let identifier: String
    let title: String
    let body: String
    let route: BriefingNotificationRoute
    let fireDate: Date
    let components: DateComponents
}

enum ListeningBriefingComposer {
    static func formatBody(
        leadFormatKey: String, metrics: BriefingPeriodMetrics, preferences: BriefingPreferences,
        duration: (Double) -> String = L10n.duration
    ) -> String? {
        guard metrics.hasRecord else { return preferences.quietWhenNoRecord ? nil : L10n.tr("notifications.body.no_record") }
        var parts = [L10n.fmt(leadFormatKey, duration(metrics.seconds))]
        if preferences.includeDecibels, let db = metrics.equivalentDB { parts.append(L10n.fmt("notifications.part.db_fmt", Int(db.rounded()))) }
        if preferences.includeLoudShare, metrics.loudShare > 0.005 { parts.append(L10n.fmt("notifications.part.loud_share_fmt", L10n.sharePercent(metrics.loudShare))) }
        if preferences.includeTopHeadphone, let device = metrics.topDeviceName, !device.isEmpty { parts.append(L10n.fmt("notifications.part.top_device_fmt", device)) }
        return parts.joined(separator: " · ")
    }

    static func metrics(
        index: ListeningSampleIndex, headphones: [Headphones], period: DateInterval, now: Date, calendar: Calendar
    ) -> BriefingPeriodMetrics {
        guard !index.samples.isEmpty, period.start <= now else {
            return BriefingPeriodMetrics(seconds: 0, equivalentDB: nil, loudShare: 0, topDeviceName: nil, activeDays: 0)
        }
        let analyzed = ListeningReport.analyze(
            index, range: .custom, device: "all", today: now, calendar: calendar,
            custom: period.start...calendar.startOfDay(for: period.end.addingTimeInterval(-1)), includeAllDeviceSummaries: true
        )
        let topID = analyzed.devices.filter { $0.value > 0 }.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key
        let topName = topID.flatMap { id in headphones.first(where: { $0.id == id })?.disambiguatedName(among: headphones) }
        return BriefingPeriodMetrics(
            seconds: analyzed.report.seconds, equivalentDB: analyzed.report.decibels, loudShare: analyzed.report.loudShare,
            topDeviceName: topName, activeDays: analyzed.report.days.filter { $0.seconds > 0 }.count
        )
    }

    static func sampleMetrics(for route: BriefingNotificationRoute, headphones: [Headphones]) -> BriefingPeriodMetrics {
        let deviceName = headphones.first?.disambiguatedName(among: headphones) ?? "AirPods Pro"
        switch route {
        case .daily:
            return BriefingPeriodMetrics(seconds: 2 * 3600 + 18 * 60, equivalentDB: 72, loudShare: 0.12, topDeviceName: deviceName, activeDays: 1)
        case .weekly:
            return BriefingPeriodMetrics(seconds: 14 * 3600 + 35 * 60, equivalentDB: 73, loudShare: 0.15, topDeviceName: deviceName, activeDays: 6)
        case .monthly:
            return BriefingPeriodMetrics(seconds: 58 * 3600 + 20 * 60, equivalentDB: 71, loudShare: 0.11, topDeviceName: deviceName, activeDays: 24)
        }
    }

    static func previewSource(
        for route: BriefingNotificationRoute,
        index: ListeningSampleIndex,
        headphones: [Headphones],
        now: Date,
        calendar: Calendar
    ) -> BriefingPreviewSource {
        if let period = route.interval(for: now, calendar: calendar) {
            let live = metrics(index: index, headphones: headphones, period: period, now: now, calendar: calendar)
            if live.hasRecord {
                return BriefingPreviewSource(metrics: live, usesSampleData: false)
            }
        }
        return BriefingPreviewSource(metrics: sampleMetrics(for: route, headphones: headphones), usesSampleData: true)
    }

    static func makePreview(
        route: BriefingNotificationRoute,
        preferences: BriefingPreferences,
        source: BriefingPreviewSource,
        duration: (Double) -> String = L10n.duration
    ) -> BriefingPreviewSnapshot {
        let body = formatBody(
            leadFormatKey: route.leadFormatKey,
            metrics: source.metrics,
            preferences: preferences,
            duration: duration
        ) ?? L10n.tr("notifications.body.no_record")
        return BriefingPreviewSnapshot(
            route: route,
            title: L10n.tr(route.titleKey),
            body: body,
            usesSampleData: source.usesSampleData,
            wouldBeSilent: source.usesSampleData && preferences.quietWhenNoRecord
        )
    }
}

enum ListeningBriefingPlanner {
    enum RequestID {
        static let dailyToday = "resonance.briefing.daily.today"
        static let dailyRecurring = "resonance.briefing.daily.recurring"
        static let dailyFollowup1 = "resonance.briefing.daily.followup.1"
        static let dailyFollowup2 = "resonance.briefing.daily.followup.2"
        static let weekly = "resonance.briefing.weekly"
        static let weeklyNext = "resonance.briefing.weekly.next"
        static let monthly = "resonance.briefing.monthly"
        static let monthlyNext = "resonance.briefing.monthly.next"
        static let allManaged = [dailyToday, dailyRecurring, dailyFollowup1, dailyFollowup2, weekly, weeklyNext, monthly, monthlyNext]
    }

    /// Computes the next optimal background refresh date considering daytime freshness, midnight rollover,
    /// and pre-warming metrics 15 minutes before the next scheduled briefing.
    static func nextRefreshDate(preferences: BriefingPreferences, now: Date, calendar: Calendar) -> Date {
        let minAllowed = now.addingTimeInterval(15 * 60)
        var candidates: [Date] = [now.addingTimeInterval(45 * 60)]

        if let nextDayStart = calendar.dateInterval(of: .day, for: now)?.end {
            let postMidnight = nextDayStart.addingTimeInterval(5 * 60)
            if postMidnight > minAllowed { candidates.append(postMidnight) }
        }

        if preferences.masterEnabled {
            let leadTime: TimeInterval = 15 * 60
            if preferences.dailyEnabled {
                if let fire = nextFireDate(matching: DateComponents(hour: preferences.dailyHour, minute: preferences.dailyMinute), after: now, calendar: calendar) {
                    let warm = fire.addingTimeInterval(-leadTime)
                    if warm > minAllowed { candidates.append(warm) }
                }
            }
            if preferences.weeklyEnabled {
                if let fire = nextFireDate(matching: DateComponents(hour: preferences.weeklyHour, minute: preferences.weeklyMinute, weekday: preferences.weeklyWeekday), after: now, calendar: calendar) {
                    let warm = fire.addingTimeInterval(-leadTime)
                    if warm > minAllowed { candidates.append(warm) }
                }
            }
            if preferences.monthlyEnabled {
                if let fire = nextFireDate(matching: DateComponents(day: 1, hour: preferences.monthlyHour, minute: preferences.monthlyMinute), after: now, calendar: calendar) {
                    let warm = fire.addingTimeInterval(-leadTime)
                    if warm > minAllowed { candidates.append(warm) }
                }
            }
        }

        return candidates.min() ?? now.addingTimeInterval(45 * 60)
    }

    static func planRequests(
        preferences: BriefingPreferences,
        index: ListeningSampleIndex,
        headphones: [Headphones],
        now: Date,
        calendar: Calendar,
        duration: (Double) -> String = L10n.duration
    ) -> [PlannedBriefingRequest] {
        guard preferences.masterEnabled else { return [] }
        var planned: [PlannedBriefingRequest] = []

        func schedule(_ route: BriefingNotificationRoute, matching time: DateComponents, ids: [String],
                      title: String, lead: String, generic: String) {
            var cursor = now
            for id in ids {
                guard let fire = nextFireDate(matching: time, after: cursor, calendar: calendar),
                      let period = route.interval(for: fire, calendar: calendar) else { break }
                cursor = fire
                let body: String
                if calendar.isDate(fire, inSameDayAs: now) {
                    let metrics = ListeningBriefingComposer.metrics(
                        index: index, headphones: headphones, period: period, now: now, calendar: calendar
                    )
                    guard let detail = ListeningBriefingComposer.formatBody(
                        leadFormatKey: lead, metrics: metrics, preferences: preferences, duration: duration
                    ) else { continue }
                    body = detail
                } else {
                    // A background refresh on the delivery day may replace this reminder with actual totals.
                    if preferences.quietWhenNoRecord {
                        let knownEnd = min(period.end, now)
                        guard period.start < knownEnd,
                              index.containsListening(in: DateInterval(start: period.start, end: knownEnd)) else { continue }
                    }
                    body = generic
                }
                planned.append(makePlanned(id: id, title: title, body: body, route: route, fireDate: fire, calendar: calendar))
            }
        }

        if preferences.dailyEnabled {
            let time = DateComponents(hour: preferences.dailyHour, minute: preferences.dailyMinute)
            var ids = [RequestID.dailyRecurring, RequestID.dailyFollowup1, RequestID.dailyFollowup2]
            if let fire = nextFireDate(matching: time, after: now, calendar: calendar),
               calendar.isDate(fire, inSameDayAs: now) { ids.insert(RequestID.dailyToday, at: 0) }
            schedule(.daily, matching: time, ids: ids, title: L10n.tr("notifications.daily.title"),
                     lead: "notifications.lead.today_fmt", generic: L10n.tr("notifications.daily.generic_body"))
        }
        if preferences.weeklyEnabled {
            let time = DateComponents(hour: preferences.weeklyHour, minute: preferences.weeklyMinute, weekday: preferences.weeklyWeekday)
            schedule(.weekly, matching: time, ids: [RequestID.weekly, RequestID.weeklyNext],
                     title: L10n.tr("notifications.weekly.title"), lead: "notifications.lead.week_fmt",
                     generic: L10n.tr("notifications.weekly.generic_body"))
        }
        if preferences.monthlyEnabled {
            let time = DateComponents(day: 1, hour: preferences.monthlyHour, minute: preferences.monthlyMinute)
            schedule(.monthly, matching: time, ids: [RequestID.monthly, RequestID.monthlyNext],
                     title: L10n.tr("notifications.monthly.title"), lead: "notifications.lead.month_fmt",
                     generic: L10n.tr("notifications.monthly.generic_body"))
        }
        return planned
    }

    private static func nextFireDate(matching target: DateComponents, after date: Date, calendar: Calendar) -> Date? {
        calendar.nextDate(after: date, matching: target, matchingPolicy: .nextTime)
    }

    private static func makePlanned(
        id: String, title: String, body: String, route: BriefingNotificationRoute, fireDate: Date, calendar: Calendar
    ) -> PlannedBriefingRequest {
        PlannedBriefingRequest(
            identifier: id,
            title: title,
            body: body,
            route: route,
            fireDate: fireDate,
            components: calendar.dateComponents([.calendar, .era, .year, .month, .day, .hour, .minute], from: fireDate)
        )
    }
}

@Observable
@MainActor final class ListeningBriefingCenter {
    static let shared = ListeningBriefingCenter()

    private static let boolBindings: [(String, WritableKeyPath<BriefingPreferences, Bool>)] = [
        ("briefing.masterEnabled", \.masterEnabled), ("briefing.dailyEnabled", \.dailyEnabled),
        ("briefing.weeklyEnabled", \.weeklyEnabled), ("briefing.monthlyEnabled", \.monthlyEnabled),
        ("briefing.includeDecibels", \.includeDecibels), ("briefing.includeTopHeadphone", \.includeTopHeadphone),
        ("briefing.includeLoudShare", \.includeLoudShare), ("briefing.quietWhenNoRecord", \.quietWhenNoRecord),
    ]
    private static let intBindings: [(String, WritableKeyPath<BriefingPreferences, Int>, ClosedRange<Int>)] = [
        ("briefing.dailyHour", \.dailyHour, 0...23), ("briefing.dailyMinute", \.dailyMinute, 0...59),
        ("briefing.weeklyWeekday", \.weeklyWeekday, 1...7), ("briefing.weeklyHour", \.weeklyHour, 0...23),
        ("briefing.weeklyMinute", \.weeklyMinute, 0...59), ("briefing.monthlyHour", \.monthlyHour, 0...23),
        ("briefing.monthlyMinute", \.monthlyMinute, 0...59),
    ]

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private(set) var syncGeneration = 0
    @ObservationIgnored private var scheduleCommitTask: Task<Void, Never>?

    var preferences: BriefingPreferences {
        didSet { if preferences != oldValue { persist(preferences) } }
    }
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    var isSystemAuthorized: Bool {
        #if os(iOS)
        authorizationStatus == .authorized || authorizationStatus == .provisional || authorizationStatus == .ephemeral
        #else
        authorizationStatus == .authorized || authorizationStatus == .provisional
        #endif
    }

    var settingsRowSummary: String {
        guard preferences.masterEnabled else { return L10n.tr("notifications.status.off") }
        if authorizationStatus == .denied { return L10n.tr("notifications.status.denied") }
        let count = preferences.activeScheduleCount
        return count > 0 ? L10n.fmt("notifications.status.active_fmt", count) : L10n.tr("notifications.status.none_selected")
    }

    private init() {
        var loaded = BriefingPreferences()
        let d = UserDefaults.standard
        for (key, path) in Self.boolBindings where d.object(forKey: key) != nil { loaded[keyPath: path] = d.bool(forKey: key) }
        for (key, path, bounds) in Self.intBindings where d.object(forKey: key) != nil {
            loaded[keyPath: path] = min(max(d.integer(forKey: key), bounds.lowerBound), bounds.upperBound)
        }
        preferences = loaded
    }

    private func persist(_ prefs: BriefingPreferences) {
        for (key, path) in Self.boolBindings { defaults.set(prefs[keyPath: path], forKey: key) }
        for (key, path, _) in Self.intBindings { defaults.set(prefs[keyPath: path], forKey: key) }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        if !Task.isCancelled { authorizationStatus = settings.authorizationStatus }
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        await refreshAuthorizationStatus()
        if isSystemAuthorized { return true }
        if authorizationStatus == .denied { return false }
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        await refreshAuthorizationStatus()
        return granted
    }

    @discardableResult
    func scheduleSync(index: ListeningSampleIndex, headphones: [Headphones], calendar: Calendar = .current) -> Task<Void, Never> {
        syncGeneration += 1
        syncTask?.cancel()
        scheduleCommitTask?.cancel()
        let task = Task { [weak self] in
            guard let self else { return }
            await self.syncNow(index: index, headphones: headphones, calendar: calendar)
        }
        syncTask = task
        return task
    }

    private func syncNow(index: ListeningSampleIndex, headphones: [Headphones], calendar: Calendar = .current) async {
        let currentPrefs = preferences
        guard !Task.isCancelled else { return }
        if currentPrefs.masterEnabled { await refreshAuthorizationStatus() }
        guard !Task.isCancelled else { return }
        guard currentPrefs.masterEnabled, isSystemAuthorized else {
            await commitSchedulesAndWait([])
            return
        }
        let now = Date.now
        let worker = Task.detached(priority: .utility) {
            ListeningBriefingPlanner.planRequests(
                preferences: currentPrefs,
                index: index,
                headphones: headphones,
                now: now,
                calendar: calendar
            )
        }
        let planned = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { return }
        let requests = planned.map(makeRequest)
        await commitSchedulesAndWait(requests)
    }

    private func commitSchedulesAndWait(_ requests: [UNNotificationRequest]) async {
        let previousCommit = scheduleCommitTask
        let commitTask = Task {
            await previousCommit?.value
            guard !Task.isCancelled else { return }
            let center = UNUserNotificationCenter.current(), desiredIDs = Set(requests.map(\.identifier))
            center.removePendingNotificationRequests(withIdentifiers: ListeningBriefingPlanner.RequestID.allManaged.filter { !desiredIDs.contains($0) })
            for request in requests {
                guard !Task.isCancelled else { return }
                do { try await center.add(request) }
                catch { center.removePendingNotificationRequests(withIdentifiers: [request.identifier]) }
            }
        }
        scheduleCommitTask = commitTask
        await commitTask.value
    }

    func sendTestNotification(title: String, body: String) async -> Bool {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return false }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["resonanceBriefingPreview": true]
        let request = UNNotificationRequest(
            identifier: "resonance.briefing.preview.test",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    private func makeRequest(_ item: PlannedBriefingRequest) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        content.userInfo = ["resonanceBriefingRoute": item.route.rawValue, "resonanceBriefingFireDate": item.fireDate.timeIntervalSince1970]
        return UNNotificationRequest(
            identifier: item.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: item.components, repeats: false)
        )
    }
}
