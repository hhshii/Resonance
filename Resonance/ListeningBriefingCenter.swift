import Foundation
import Observation
import UserNotifications

enum BriefingNotificationRoute: String, Sendable { case daily, weekly, monthly }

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

struct PlannedBriefingRequest: Equatable, Sendable {
    let identifier: String
    let title: String
    let body: String
    let route: BriefingNotificationRoute
    let fireDate: Date
    let components: DateComponents
}

enum ListeningBriefingComposer {
    static func todayMetrics(samples: [ListeningSample], headphones: [Headphones], now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let day = calendar.startOfDay(for: now)
        return analyzeWindow(samples: samples, headphones: headphones, customRange: day...day, today: now, calendar: calendar)
    }

    static func recentWeekMetrics(samples: [ListeningSample], headphones: [Headphones], now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let day = calendar.startOfDay(for: now)
        return analyzeWindow(samples: samples, headphones: headphones, customRange: (calendar.date(byAdding: .day, value: -6, to: day) ?? day)...day, today: now, calendar: calendar)
    }

    /// Computes metrics for the completed (or in-progress) calendar month immediately preceding `fireDate`.
    /// When `fireDate` is the 1st of month M, this always analyzes month M-1 — even if refreshed on the morning of the 1st.
    static func targetMonthMetrics(samples: [ListeningSample], headphones: [Headphones], fireDate: Date, now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let targetAnchor = calendar.date(byAdding: .month, value: -1, to: calendar.startOfDay(for: fireDate)) ?? now
        let monthInterval = calendar.dateInterval(of: .month, for: targetAnchor)
        let start = monthInterval?.start ?? calendar.startOfDay(for: now)
        let lastDayOfTarget = monthInterval.flatMap { calendar.date(byAdding: .day, value: -1, to: $0.end) } ?? calendar.startOfDay(for: now)
        let end = min(calendar.startOfDay(for: now), calendar.startOfDay(for: lastDayOfTarget))
        return analyzeWindow(samples: samples, headphones: headphones, customRange: min(start, end)...max(start, end), today: now, calendar: calendar)
    }

    static func currentMonthMetrics(samples: [ListeningSample], headphones: [Headphones], now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let end = calendar.startOfDay(for: now), start = calendar.dateInterval(of: .month, for: now)?.start ?? end
        return analyzeWindow(samples: samples, headphones: headphones, customRange: min(start, end)...max(start, end), today: now, calendar: calendar)
    }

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

    private static func analyzeWindow(
        samples: [ListeningSample], headphones: [Headphones], customRange: ClosedRange<Date>, today: Date, calendar: Calendar
    ) -> BriefingPeriodMetrics {
        guard !samples.isEmpty else {
            return BriefingPeriodMetrics(seconds: 0, equivalentDB: nil, loudShare: 0, topDeviceName: nil, activeDays: 0)
        }
        let analyzed = ListeningReport.analyze(
            samples, range: .custom, device: "all", today: today, calendar: calendar,
            custom: customRange, includeAllDeviceSummaries: true
        )
        let topID = analyzed.devices.filter { $0.value > 0 }.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key
        let topName = topID.flatMap { id in headphones.first(where: { $0.id == id })?.disambiguatedName(among: headphones) }
        return BriefingPeriodMetrics(
            seconds: analyzed.report.seconds, equivalentDB: analyzed.report.decibels, loudShare: analyzed.report.loudShare,
            topDeviceName: topName, activeDays: analyzed.report.days.filter { $0.seconds > 0 }.count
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
        samples: [ListeningSample],
        headphones: [Headphones],
        now: Date,
        calendar: Calendar,
        duration: (Double) -> String = L10n.duration
    ) -> [PlannedBriefingRequest] {
        guard preferences.masterEnabled else { return [] }
        let minFire = now.addingTimeInterval(30)
        var planned: [PlannedBriefingRequest] = []
        let hasHistory = !samples.isEmpty

        if preferences.dailyEnabled {
            let todayMetrics = ListeningBriefingComposer.todayMetrics(samples: samples, headphones: headphones, now: now, calendar: calendar)
            var todayComps = calendar.dateComponents([.year, .month, .day], from: now)
            todayComps.hour = preferences.dailyHour
            todayComps.minute = preferences.dailyMinute
            let todayFire = calendar.date(from: todayComps)
            let isAhead = (todayFire ?? .distantPast) > minFire

            var scheduledToday = false
            if isAhead, let fire = todayFire,
               let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.today_fmt", metrics: todayMetrics, preferences: preferences, duration: duration) {
                planned.append(makePlanned(id: RequestID.dailyToday, title: L10n.tr("notifications.daily.title"), body: body, route: .daily, fireDate: fire, calendar: calendar))
                scheduledToday = true
            }

            // Rolling follow-ups for upcoming days when not silenced on empty records,
            // preventing daily reminders from going silent if iOS delays background wakeups.
            if !preferences.quietWhenNoRecord {
                let firstDayOffset = (isAhead && !scheduledToday) ? 0 : 1
                let followupIDs = [RequestID.dailyRecurring, RequestID.dailyFollowup1, RequestID.dailyFollowup2]
                for (idx, reqID) in followupIDs.enumerated() {
                    let dayOffset = firstDayOffset + idx
                    guard let targetDay = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                    var comps = calendar.dateComponents([.year, .month, .day], from: targetDay)
                    comps.hour = preferences.dailyHour
                    comps.minute = preferences.dailyMinute
                    if let fire = calendar.date(from: comps), fire > minFire {
                        planned.append(makePlanned(id: reqID, title: L10n.tr("notifications.daily.title"), body: L10n.tr("notifications.daily.generic_body"), route: .daily, fireDate: fire, calendar: calendar))
                    }
                }
            }
        }

        if preferences.weeklyEnabled {
            let weeklyTarget = DateComponents(hour: preferences.weeklyHour, minute: preferences.weeklyMinute, weekday: preferences.weeklyWeekday)
            if let nextFire = nextFireDate(matching: weeklyTarget, after: minFire, calendar: calendar) {
                let weekMetrics = ListeningBriefingComposer.recentWeekMetrics(samples: samples, headphones: headphones, now: now, calendar: calendar)
                if let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.week_fmt", metrics: weekMetrics, preferences: preferences, duration: duration) {
                    planned.append(makePlanned(id: RequestID.weekly, title: L10n.tr("notifications.weekly.title"), body: body, route: .weekly, fireDate: nextFire, calendar: calendar))
                }
                if (!preferences.quietWhenNoRecord || hasHistory),
                   let followingFire = nextFireDate(matching: weeklyTarget, after: nextFire.addingTimeInterval(60), calendar: calendar) {
                    planned.append(makePlanned(id: RequestID.weeklyNext, title: L10n.tr("notifications.weekly.title"), body: L10n.tr("notifications.weekly.generic_body"), route: .weekly, fireDate: followingFire, calendar: calendar))
                }
            }
        }

        if preferences.monthlyEnabled {
            let monthlyTarget = DateComponents(day: 1, hour: preferences.monthlyHour, minute: preferences.monthlyMinute)
            if let nextFire = nextFireDate(matching: monthlyTarget, after: minFire, calendar: calendar) {
                let monthMetrics = ListeningBriefingComposer.targetMonthMetrics(samples: samples, headphones: headphones, fireDate: nextFire, now: now, calendar: calendar)
                if let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.month_fmt", metrics: monthMetrics, preferences: preferences, duration: duration) {
                    planned.append(makePlanned(id: RequestID.monthly, title: L10n.tr("notifications.monthly.title"), body: body, route: .monthly, fireDate: nextFire, calendar: calendar))
                }
                if (!preferences.quietWhenNoRecord || hasHistory),
                   let followingFire = nextFireDate(matching: monthlyTarget, after: nextFire.addingTimeInterval(60), calendar: calendar) {
                    planned.append(makePlanned(id: RequestID.monthlyNext, title: L10n.tr("notifications.monthly.title"), body: L10n.tr("notifications.monthly.generic_body"), route: .monthly, fireDate: followingFire, calendar: calendar))
                }
            }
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
            components: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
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

    func scheduleSync(samples: [ListeningSample], headphones: [Headphones], calendar: Calendar = .current) {
        syncTask?.cancel()
        scheduleCommitTask?.cancel()
        syncTask = Task { [weak self] in
            guard let self else { return }
            await self.syncNow(samples: samples, headphones: headphones, calendar: calendar)
        }
    }

    func syncNow(samples: [ListeningSample], headphones: [Headphones], calendar: Calendar = .current) async {
        let currentPrefs = preferences
        guard !Task.isCancelled else { return }
        if currentPrefs.masterEnabled { await refreshAuthorizationStatus() }
        guard !Task.isCancelled else { return }
        guard currentPrefs.masterEnabled, isSystemAuthorized else {
            await commitSchedulesAndWait([])
            return
        }
        let now = Date.now
        let planned = await Task.detached(priority: .utility) {
            ListeningBriefingPlanner.planRequests(
                preferences: currentPrefs,
                samples: samples,
                headphones: headphones,
                now: now,
                calendar: calendar
            )
        }.value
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

    private func makeRequest(_ item: PlannedBriefingRequest) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        content.userInfo = ["resonanceBriefingRoute": item.route.rawValue]
        return UNNotificationRequest(
            identifier: item.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: item.components, repeats: false)
        )
    }
}
