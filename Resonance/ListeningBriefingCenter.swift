import Foundation
import Observation
import UserNotifications

struct BriefingPreferences: Equatable, Sendable {
    var masterEnabled: Bool = false

    // Schedule switches
    var dailyEnabled: Bool = true
    var dailyHour: Int = 21
    var dailyMinute: Int = 30

    var weeklyEnabled: Bool = true
    /// Foundation Calendar weekday (1 = Sunday, 2 = Monday ... 7 = Saturday)
    var weeklyWeekday: Int = 2
    var weeklyHour: Int = 9
    var weeklyMinute: Int = 0

    var monthlyEnabled: Bool = false
    var monthlyHour: Int = 9
    var monthlyMinute: Int = 30

    // Content detail switches
    var includeDecibels: Bool = true
    var includeTopHeadphone: Bool = true
    var includeLoudShare: Bool = true
    var quietWhenNoRecord: Bool = true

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

enum ListeningBriefingComposer {
    static func todayMetrics(
        samples: [ListeningSample],
        headphones: [Headphones],
        now: Date,
        calendar: Calendar
    ) -> BriefingPeriodMetrics {
        let startOfToday = calendar.startOfDay(for: now)
        return analyzeWindow(
            samples: samples,
            headphones: headphones,
            customRange: startOfToday...startOfToday,
            today: now,
            calendar: calendar
        )
    }

    static func recentWeekMetrics(
        samples: [ListeningSample],
        headphones: [Headphones],
        now: Date,
        calendar: Calendar
    ) -> BriefingPeriodMetrics {
        let startOfToday = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
        return analyzeWindow(
            samples: samples,
            headphones: headphones,
            customRange: start...startOfToday,
            today: now,
            calendar: calendar
        )
    }

    static func previousMonthMetrics(
        samples: [ListeningSample],
        headphones: [Headphones],
        now: Date,
        calendar: Calendar
    ) -> BriefingPeriodMetrics {
        let startOfCurrentMonth = calendar.dateInterval(of: .month, for: now)?.start ?? calendar.startOfDay(for: now)
        let lastDayOfPrevMonth = calendar.date(byAdding: .day, value: -1, to: startOfCurrentMonth) ?? now
        let prevMonthInterval = calendar.dateInterval(of: .month, for: lastDayOfPrevMonth)
        let start = prevMonthInterval?.start ?? calendar.startOfDay(for: lastDayOfPrevMonth)
        let end = calendar.startOfDay(for: lastDayOfPrevMonth)
        return analyzeWindow(
            samples: samples,
            headphones: headphones,
            customRange: min(start, end)...max(start, end),
            today: now,
            calendar: calendar
        )
    }

    static func formatBody(
        leadFormatKey: String,
        metrics: BriefingPeriodMetrics,
        preferences: BriefingPreferences,
        duration: (Double) -> String = L10n.duration
    ) -> String? {
        guard metrics.hasRecord else {
            return preferences.quietWhenNoRecord ? nil : L10n.tr("notifications.body.no_record")
        }

        var parts: [String] = [L10n.fmt(leadFormatKey, duration(metrics.seconds))]

        if preferences.includeDecibels, let db = metrics.equivalentDB {
            parts.append(L10n.fmt("notifications.part.db_fmt", Int(db.rounded())))
        }

        if preferences.includeLoudShare, metrics.loudShare > 0.005 {
            parts.append(L10n.fmt("notifications.part.loud_share_fmt", L10n.sharePercent(metrics.loudShare)))
        }

        if preferences.includeTopHeadphone, let device = metrics.topDeviceName, !device.isEmpty {
            parts.append(L10n.fmt("notifications.part.top_device_fmt", device))
        }

        return parts.joined(separator: " · ")
    }

    private static func analyzeWindow(
        samples: [ListeningSample],
        headphones: [Headphones],
        customRange: ClosedRange<Date>,
        today: Date,
        calendar: Calendar
    ) -> BriefingPeriodMetrics {
        guard !samples.isEmpty else {
            return BriefingPeriodMetrics(seconds: 0, equivalentDB: nil, loudShare: 0, topDeviceName: nil, activeDays: 0)
        }
        let analyzed = ListeningReport.analyze(
            samples,
            range: .custom,
            device: "all",
            today: today,
            calendar: calendar,
            custom: customRange,
            includeAllDeviceSummaries: true
        )
        let report = analyzed.report
        let topID = analyzed.devices
            .filter { $0.value > 0 }
            .max(by: { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value < rhs.value }
                return lhs.key > rhs.key
            })?.key
        let topName: String? = topID.flatMap { id in
            if let found = headphones.first(where: { $0.id == id }) {
                return found.disambiguatedName(among: headphones)
            }
            return nil
        }
        let activeDays = report.days.filter { $0.seconds > 0 }.count
        return BriefingPeriodMetrics(
            seconds: report.seconds,
            equivalentDB: report.decibels,
            loudShare: report.loudShare,
            topDeviceName: topName,
            activeDays: activeDays
        )
    }
}

@Observable
@MainActor final class ListeningBriefingCenter {
    static let shared = ListeningBriefingCenter()

    private enum Keys {
        static let masterEnabled = "briefing.masterEnabled"
        static let dailyEnabled = "briefing.dailyEnabled"
        static let dailyHour = "briefing.dailyHour"
        static let dailyMinute = "briefing.dailyMinute"
        static let weeklyEnabled = "briefing.weeklyEnabled"
        static let weeklyWeekday = "briefing.weeklyWeekday"
        static let weeklyHour = "briefing.weeklyHour"
        static let weeklyMinute = "briefing.weeklyMinute"
        static let monthlyEnabled = "briefing.monthlyEnabled"
        static let monthlyHour = "briefing.monthlyHour"
        static let monthlyMinute = "briefing.monthlyMinute"
        static let includeDecibels = "briefing.includeDecibels"
        static let includeTopHeadphone = "briefing.includeTopHeadphone"
        static let includeLoudShare = "briefing.includeLoudShare"
        static let quietWhenNoRecord = "briefing.quietWhenNoRecord"
    }

    private enum RequestID {
        static let dailyToday = "resonance.briefing.daily.today"
        static let dailyRecurring = "resonance.briefing.daily.recurring"
        static let weekly = "resonance.briefing.weekly"
        static let monthly = "resonance.briefing.monthly"
        static let preview = "resonance.briefing.preview"

        static let allManaged = [dailyToday, dailyRecurring, weekly, monthly]
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var syncTask: Task<Void, Never>?

    var preferences: BriefingPreferences {
        didSet {
            guard preferences != oldValue else { return }
            persist(preferences)
        }
    }

    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    var isSystemAuthorized: Bool {
        authorizationStatus == .authorized || authorizationStatus == .provisional || authorizationStatus == .ephemeral
    }

    var settingsRowSummary: String {
        if preferences.masterEnabled {
            if authorizationStatus == .denied {
                return L10n.tr("notifications.status.denied")
            }
            let count = preferences.activeScheduleCount
            if count > 0 {
                return L10n.fmt("notifications.status.active_fmt", count)
            }
            return L10n.tr("notifications.status.none_selected")
        }
        return L10n.tr("notifications.status.off")
    }

    private init() {
        var loaded = BriefingPreferences()
        let d = UserDefaults.standard
        if d.object(forKey: Keys.masterEnabled) != nil {
            loaded.masterEnabled = d.bool(forKey: Keys.masterEnabled)
        }
        if d.object(forKey: Keys.dailyEnabled) != nil {
            loaded.dailyEnabled = d.bool(forKey: Keys.dailyEnabled)
        }
        if d.object(forKey: Keys.dailyHour) != nil {
            loaded.dailyHour = min(max(d.integer(forKey: Keys.dailyHour), 0), 23)
        }
        if d.object(forKey: Keys.dailyMinute) != nil {
            loaded.dailyMinute = min(max(d.integer(forKey: Keys.dailyMinute), 0), 59)
        }
        if d.object(forKey: Keys.weeklyEnabled) != nil {
            loaded.weeklyEnabled = d.bool(forKey: Keys.weeklyEnabled)
        }
        if d.object(forKey: Keys.weeklyWeekday) != nil {
            loaded.weeklyWeekday = min(max(d.integer(forKey: Keys.weeklyWeekday), 1), 7)
        }
        if d.object(forKey: Keys.weeklyHour) != nil {
            loaded.weeklyHour = min(max(d.integer(forKey: Keys.weeklyHour), 0), 23)
        }
        if d.object(forKey: Keys.weeklyMinute) != nil {
            loaded.weeklyMinute = min(max(d.integer(forKey: Keys.weeklyMinute), 0), 59)
        }
        if d.object(forKey: Keys.monthlyEnabled) != nil {
            loaded.monthlyEnabled = d.bool(forKey: Keys.monthlyEnabled)
        }
        if d.object(forKey: Keys.monthlyHour) != nil {
            loaded.monthlyHour = min(max(d.integer(forKey: Keys.monthlyHour), 0), 23)
        }
        if d.object(forKey: Keys.monthlyMinute) != nil {
            loaded.monthlyMinute = min(max(d.integer(forKey: Keys.monthlyMinute), 0), 59)
        }
        if d.object(forKey: Keys.includeDecibels) != nil {
            loaded.includeDecibels = d.bool(forKey: Keys.includeDecibels)
        }
        if d.object(forKey: Keys.includeTopHeadphone) != nil {
            loaded.includeTopHeadphone = d.bool(forKey: Keys.includeTopHeadphone)
        }
        if d.object(forKey: Keys.includeLoudShare) != nil {
            loaded.includeLoudShare = d.bool(forKey: Keys.includeLoudShare)
        }
        if d.object(forKey: Keys.quietWhenNoRecord) != nil {
            loaded.quietWhenNoRecord = d.bool(forKey: Keys.quietWhenNoRecord)
        }
        self.preferences = loaded
    }

    private func persist(_ prefs: BriefingPreferences) {
        defaults.set(prefs.masterEnabled, forKey: Keys.masterEnabled)
        defaults.set(prefs.dailyEnabled, forKey: Keys.dailyEnabled)
        defaults.set(prefs.dailyHour, forKey: Keys.dailyHour)
        defaults.set(prefs.dailyMinute, forKey: Keys.dailyMinute)
        defaults.set(prefs.weeklyEnabled, forKey: Keys.weeklyEnabled)
        defaults.set(prefs.weeklyWeekday, forKey: Keys.weeklyWeekday)
        defaults.set(prefs.weeklyHour, forKey: Keys.weeklyHour)
        defaults.set(prefs.weeklyMinute, forKey: Keys.weeklyMinute)
        defaults.set(prefs.monthlyEnabled, forKey: Keys.monthlyEnabled)
        defaults.set(prefs.monthlyHour, forKey: Keys.monthlyHour)
        defaults.set(prefs.monthlyMinute, forKey: Keys.monthlyMinute)
        defaults.set(prefs.includeDecibels, forKey: Keys.includeDecibels)
        defaults.set(prefs.includeTopHeadphone, forKey: Keys.includeTopHeadphone)
        defaults.set(prefs.includeLoudShare, forKey: Keys.includeLoudShare)
        defaults.set(prefs.quietWhenNoRecord, forKey: Keys.quietWhenNoRecord)
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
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

    func scheduleSync(
        samples: [ListeningSample],
        headphones: [Headphones],
        calendar: Calendar = .current
    ) {
        syncTask?.cancel()
        let currentPrefs = preferences
        let snapshotSamples = samples
        let snapshotHeadphones = headphones
        let cal = calendar

        syncTask = Task { [weak self] in
            guard let self else { return }
            await self.refreshAuthorizationStatus()
            guard !Task.isCancelled else { return }
            await self.applySchedules(
                preferences: currentPrefs,
                samples: snapshotSamples,
                headphones: snapshotHeadphones,
                calendar: cal
            )
        }
    }

    @discardableResult
    func sendPreviewNotification(
        samples: [ListeningSample],
        headphones: [Headphones],
        calendar: Calendar = .current
    ) async -> Bool {
        let granted = await requestAuthorizationIfNeeded()
        guard granted else { return false }

        let now = Date.now
        let prefs = preferences
        let body: String = await Task.detached(priority: .utility) {
            let today = ListeningBriefingComposer.todayMetrics(
                samples: samples,
                headphones: headphones,
                now: now,
                calendar: calendar
            )
            if today.hasRecord,
               let formatted = ListeningBriefingComposer.formatBody(
                    leadFormatKey: "notifications.lead.today_fmt",
                    metrics: today,
                    preferences: prefs
               ) {
                return formatted
            }
            let week = ListeningBriefingComposer.recentWeekMetrics(
                samples: samples,
                headphones: headphones,
                now: now,
                calendar: calendar
            )
            if week.hasRecord,
               let formatted = ListeningBriefingComposer.formatBody(
                    leadFormatKey: "notifications.lead.week_fmt",
                    metrics: week,
                    preferences: prefs
               ) {
                return formatted
            }
            let demo = BriefingPeriodMetrics(
                seconds: 2 * 3600 + 18 * 60,
                equivalentDB: 69,
                loudShare: 0.08,
                topDeviceName: "AirPods Pro",
                activeDays: 1
            )
            return ListeningBriefingComposer.formatBody(
                leadFormatKey: "notifications.lead.today_fmt",
                metrics: demo,
                preferences: prefs
            ) ?? L10n.tr("notifications.preview.fallback")
        }.value

        let content = UNMutableNotificationContent()
        content.title = L10n.tr("notifications.preview.title")
        content.body = body
        content.sound = .default
        content.userInfo = ["resonanceBriefingRoute": BriefingNotificationRoute.preview.rawValue]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
        let request = UNNotificationRequest(identifier: RequestID.preview, content: content, trigger: trigger)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [RequestID.preview])
        try? await center.add(request)
        return true
    }

    private func applySchedules(
        preferences: BriefingPreferences,
        samples: [ListeningSample],
        headphones: [Headphones],
        calendar: Calendar
    ) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: RequestID.allManaged)

        guard preferences.masterEnabled, isSystemAuthorized else { return }

        let now = Date.now
        let metricsBundle = await Task.detached(priority: .utility) {
            (
                today: ListeningBriefingComposer.todayMetrics(
                    samples: samples,
                    headphones: headphones,
                    now: now,
                    calendar: calendar
                ),
                week: ListeningBriefingComposer.recentWeekMetrics(
                    samples: samples,
                    headphones: headphones,
                    now: now,
                    calendar: calendar
                ),
                month: ListeningBriefingComposer.previousMonthMetrics(
                    samples: samples,
                    headphones: headphones,
                    now: now,
                    calendar: calendar
                )
            )
        }.value

        guard !Task.isCancelled else { return }

        // 1. Daily briefing
        if preferences.dailyEnabled {
            var todayFireComponents = calendar.dateComponents([.year, .month, .day], from: now)
            todayFireComponents.hour = preferences.dailyHour
            todayFireComponents.minute = preferences.dailyMinute

            let todayFireDate = calendar.date(from: todayFireComponents)
            let isTodayFireStillAhead = (todayFireDate ?? .distantPast) > now.addingTimeInterval(30)

            if isTodayFireStillAhead,
               let body = ListeningBriefingComposer.formatBody(
                    leadFormatKey: "notifications.lead.today_fmt",
                    metrics: metricsBundle.today,
                    preferences: preferences
               ) {
                let content = makeContent(
                    title: L10n.tr("notifications.daily.title"),
                    body: body,
                    route: .daily
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: todayFireComponents, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: RequestID.dailyToday, content: content, trigger: trigger))
            } else if !preferences.quietWhenNoRecord {
                // Schedule a gentle next-day prompt without ever quoting stale numbers
                let tomorrow = calendar.date(byAdding: .day, value: isTodayFireStillAhead ? 0 : 1, to: now) ?? now
                var nextComponents = calendar.dateComponents([.year, .month, .day], from: tomorrow)
                nextComponents.hour = preferences.dailyHour
                nextComponents.minute = preferences.dailyMinute

                let content = makeContent(
                    title: L10n.tr("notifications.daily.title"),
                    body: L10n.tr("notifications.daily.generic_body"),
                    route: .daily
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: nextComponents, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: RequestID.dailyRecurring, content: content, trigger: trigger))
            }
        }

        // 2. Weekly briefing
        if preferences.weeklyEnabled {
            if let body = ListeningBriefingComposer.formatBody(
                leadFormatKey: "notifications.lead.week_fmt",
                metrics: metricsBundle.week,
                preferences: preferences
            ) {
                var components = DateComponents()
                components.weekday = preferences.weeklyWeekday
                components.hour = preferences.weeklyHour
                components.minute = preferences.weeklyMinute

                let content = makeContent(
                    title: L10n.tr("notifications.weekly.title"),
                    body: body,
                    route: .weekly
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: RequestID.weekly, content: content, trigger: trigger))
            }
        }

        // 3. Monthly briefing (1st of each month)
        if preferences.monthlyEnabled {
            if let body = ListeningBriefingComposer.formatBody(
                leadFormatKey: "notifications.lead.month_fmt",
                metrics: metricsBundle.month,
                preferences: preferences
            ) {
                var components = DateComponents()
                components.day = 1
                components.hour = preferences.monthlyHour
                components.minute = preferences.monthlyMinute

                let content = makeContent(
                    title: L10n.tr("notifications.monthly.title"),
                    body: body,
                    route: .monthly
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                try? await center.add(UNNotificationRequest(identifier: RequestID.monthly, content: content, trigger: trigger))
            }
        }
    }

    private func makeContent(title: String, body: String, route: BriefingNotificationRoute) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["resonanceBriefingRoute": route.rawValue]
        return content
    }
}
