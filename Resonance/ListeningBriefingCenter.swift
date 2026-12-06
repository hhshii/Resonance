import Foundation
import Observation
import UserNotifications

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

enum ListeningBriefingComposer {
    static func todayMetrics(samples: [ListeningSample], headphones: [Headphones], now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let day = calendar.startOfDay(for: now)
        return analyzeWindow(samples: samples, headphones: headphones, customRange: day...day, today: now, calendar: calendar)
    }

    static func recentWeekMetrics(samples: [ListeningSample], headphones: [Headphones], now: Date, calendar: Calendar) -> BriefingPeriodMetrics {
        let day = calendar.startOfDay(for: now)
        return analyzeWindow(samples: samples, headphones: headphones, customRange: (calendar.date(byAdding: .day, value: -6, to: day) ?? day)...day, today: now, calendar: calendar)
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
    private enum RequestID {
        static let dailyToday = "resonance.briefing.daily.today", dailyRecurring = "resonance.briefing.daily.recurring"
        static let weekly = "resonance.briefing.weekly", monthly = "resonance.briefing.monthly"
        static let allManaged = [dailyToday, dailyRecurring, weekly, monthly]
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var scheduleCommitTask: Task<Void, Never>?

    var preferences: BriefingPreferences {
        didSet { if preferences != oldValue { persist(preferences) } }
    }
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    var isSystemAuthorized: Bool {
        authorizationStatus == .authorized || authorizationStatus == .provisional || authorizationStatus == .ephemeral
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
        let currentPrefs = preferences
        syncTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            if currentPrefs.masterEnabled { await self.refreshAuthorizationStatus() }
            guard !Task.isCancelled else { return }
            guard currentPrefs.masterEnabled, self.isSystemAuthorized else {
                self.commitSchedules([])
                return
            }
            let requests = await self.makeScheduleRequests(preferences: currentPrefs, samples: samples, headphones: headphones, calendar: calendar)
            if !Task.isCancelled { self.commitSchedules(requests) }
        }
    }

    private func commitSchedules(_ requests: [UNNotificationRequest]) {
        let previousCommit = scheduleCommitTask
        scheduleCommitTask = Task {
            await previousCommit?.value
            guard !Task.isCancelled else { return }
            let center = UNUserNotificationCenter.current(), desiredIDs = Set(requests.map(\.identifier))
            center.removePendingNotificationRequests(withIdentifiers: RequestID.allManaged.filter { !desiredIDs.contains($0) })
            for request in requests {
                guard !Task.isCancelled else { return }
                do { try await center.add(request) }
                catch { center.removePendingNotificationRequests(withIdentifiers: [request.identifier]) }
            }
        }
    }

    private func makeScheduleRequests(
        preferences: BriefingPreferences, samples: [ListeningSample], headphones: [Headphones], calendar: Calendar
    ) async -> [UNNotificationRequest] {
        let now = Date.now
        let metrics = await Task.detached(priority: .utility) {
            (
                today: ListeningBriefingComposer.todayMetrics(samples: samples, headphones: headphones, now: now, calendar: calendar),
                week: ListeningBriefingComposer.recentWeekMetrics(samples: samples, headphones: headphones, now: now, calendar: calendar),
                month: preferences.monthlyEnabled
                    ? ListeningBriefingComposer.currentMonthMetrics(samples: samples, headphones: headphones, now: now, calendar: calendar) : nil
            )
        }.value

        guard !Task.isCancelled else { return [] }
        var requests: [UNNotificationRequest] = []
        let minFire = now.addingTimeInterval(30)

        if preferences.dailyEnabled {
            var todayComps = calendar.dateComponents([.year, .month, .day], from: now)
            todayComps.hour = preferences.dailyHour
            todayComps.minute = preferences.dailyMinute
            let isAhead = (calendar.date(from: todayComps) ?? .distantPast) > minFire
            if isAhead, let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.today_fmt", metrics: metrics.today, preferences: preferences) {
                requests.append(makeRequest(id: RequestID.dailyToday, title: L10n.tr("notifications.daily.title"), body: body, route: .daily, components: todayComps))
            } else if !preferences.quietWhenNoRecord {
                let targetDay = calendar.date(byAdding: .day, value: isAhead ? 0 : 1, to: now) ?? now
                var nextComps = calendar.dateComponents([.year, .month, .day], from: targetDay)
                nextComps.hour = preferences.dailyHour
                nextComps.minute = preferences.dailyMinute
                requests.append(makeRequest(id: RequestID.dailyRecurring, title: L10n.tr("notifications.daily.title"), body: L10n.tr("notifications.daily.generic_body"), route: .daily, components: nextComps))
            }
        }

        if preferences.weeklyEnabled,
           let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.week_fmt", metrics: metrics.week, preferences: preferences),
           let req = makeNextRequest(id: RequestID.weekly, title: L10n.tr("notifications.weekly.title"), body: body, route: .weekly,
                                     matching: DateComponents(hour: preferences.weeklyHour, minute: preferences.weeklyMinute, weekday: preferences.weeklyWeekday),
                                     after: minFire, calendar: calendar) {
            requests.append(req)
        }

        if let monthMetrics = metrics.month,
           let body = ListeningBriefingComposer.formatBody(leadFormatKey: "notifications.lead.month_fmt", metrics: monthMetrics, preferences: preferences),
           let req = makeNextRequest(id: RequestID.monthly, title: L10n.tr("notifications.monthly.title"), body: body, route: .monthly,
                                     matching: DateComponents(day: 1, hour: preferences.monthlyHour, minute: preferences.monthlyMinute),
                                     after: minFire, calendar: calendar) {
            requests.append(req)
        }
        return requests
    }

    private func makeNextRequest(
        id: String, title: String, body: String, route: BriefingNotificationRoute,
        matching target: DateComponents, after minFire: Date, calendar: Calendar
    ) -> UNNotificationRequest? {
        guard let nextFire = calendar.nextDate(after: minFire, matching: target, matchingPolicy: .nextTime) else { return nil }
        return makeRequest(id: id, title: title, body: body, route: route, components: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: nextFire))
    }

    private func makeRequest(id: String, title: String, body: String, route: BriefingNotificationRoute, components: DateComponents) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["resonanceBriefingRoute": route.rawValue]
        return UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
    }
}
