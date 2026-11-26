import Foundation

private func reportLocalized(_ key: String, value: String) -> String {
    let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    if raw != "system" {
        if let path = Bundle.main.path(forResource: raw, ofType: "lproj"),
           let b = Bundle(path: path) {
            return b.localizedString(forKey: key, value: value, table: nil)
        }
        let lower = raw.lowercased()
        if let path = Bundle.main.path(forResource: lower, ofType: "lproj"),
           let b = Bundle(path: path) {
            return b.localizedString(forKey: key, value: value, table: nil)
        }
        let prefix = String(lower.prefix(2))
        if let path = Bundle.main.path(forResource: prefix, ofType: "lproj"),
           let b = Bundle(path: path) {
            return b.localizedString(forKey: key, value: value, table: nil)
        }
    }
    return NSLocalizedString(key, value: value, comment: "")
}

private var reportActiveLocale: Locale {
    let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    return raw == "system" ? .autoupdatingCurrent : Locale(identifier: raw)
}

struct ListeningSample: Sendable, Equatable {
    let start: Date
    let end: Date
    let decibels: Double
    let device: String
    let name: String
}

struct Headphones: Identifiable, Sendable, Hashable, Codable {
    let id: String
    let name: String
    var modelLabel: String? = nil
    var generationKey: String? = nil
    var modelCode: String? = nil
    var bluetoothPID: String? = nil
    var manufacturer: String? = nil
    var hardwareVersion: String? = nil
    var firmwareVersion: String? = nil
    var visualKind: HeadphoneVisualKind = .unknown

    var localizedName: String {
        id == "unknown" ? reportLocalized("common.unknown_headphone", value: "未知耳机") : name
    }

    var localizedModelLabel: String? {
        if id == "unknown" {
            return reportLocalized("common.unknown_model_sub", value: "未附带耳机型号")
        }
        if let generationKey {
            let localized = reportLocalized(generationKey, value: modelLabel ?? "")
            if !localized.isEmpty && !localizedName.localizedCaseInsensitiveContains(localized) {
                return localized
            }
        }
        return modelLabel
    }

    var displaySubtitle: String? {
        var parts: [String] = []
        let resolvedLabel = localizedModelLabel
        if let resolvedLabel, !resolvedLabel.isEmpty { parts.append(resolvedLabel) }
        if let modelCode, !modelCode.isEmpty,
           !(resolvedLabel?.localizedCaseInsensitiveContains(modelCode) ?? false) {
            parts.append(modelCode)
        }
        return parts.isEmpty ? manufacturer : parts.joined(separator: " · ")
    }

    func disambiguatedName(among all: [Headphones]) -> String {
        let baseName = localizedName
        let sameNameCount = all.filter { $0.localizedName == baseName }.count
        guard sameNameCount > 1 else { return baseName }
        let rawLang = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        let lang = (rawLang == "system" ? (Locale.preferredLanguages.first ?? "zh") : rawLang).lowercased()
        let useCJK = lang.hasPrefix("zh") || lang.hasPrefix("ja")
        let resolvedLabel = localizedModelLabel
        let suffix: String? = (resolvedLabel?.isEmpty == false ? resolvedLabel : nil) ?? (modelCode?.isEmpty == false ? modelCode : nil)
        guard let suffix else { return baseName }
        return useCJK ? "\(baseName)（\(suffix)）" : "\(baseName) (\(suffix))"
    }

    func shortDisambiguatedName(among all: [Headphones]) -> String {
        let baseName = localizedName
        let sameNameCount = all.filter { $0.localizedName == baseName }.count
        guard sameNameCount > 1 else { return baseName }
        if let code = modelCode, !code.isEmpty { return "\(baseName) \(code)" }
        if let label = localizedModelLabel, !label.isEmpty { return "\(baseName) · \(label)" }
        return baseName
    }
}

enum ListeningRange: Int, CaseIterable, Identifiable {
    case week = 7, month = 30, quarter = 90, year = 365, all = 0, custom = -1
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .all: reportLocalized("range.all_full", value: "全部历史")
        case .custom: reportLocalized("range.custom_full", value: "自选日期")
        default:
            String(
                format: reportLocalized("range.days_fmt", value: "%d 天"),
                locale: reportActiveLocale,
                rawValue
            )
        }
    }
}

struct ListeningDay: Identifiable, Sendable, Codable {
    var id: Date { date }
    let date: Date
    let seconds: Double
    let decibels: Double?
    let loudShare: Double
    let byVolume: [Double]
}

struct ListeningPeriod: Identifiable, Sendable, Codable {
    var id: Date { date }
    let date: Date
    var seconds = 0.0
    var loudSeconds = 0.0
    var energy = 0.0
    var activeDays = 0
    var decibels: Double? { seconds > 0 ? 10 * log10(energy / seconds) : nil }
    var loudShare: Double { seconds > 0 ? loudSeconds / seconds : 0 }
}

struct ListeningInsights: Sendable, Codable {
    let activeDays: Int
    let totalDays: Int
    let activeDayAverage: Double
    let peak: ListeningDay?
    let longestStreak: Int
    let currentStreak: Int
    let rollingAverage: [Double]
    let minDayDecibels: Double?
    let maxDayDecibels: Double?

    var activeDayRatio: Double { totalDays > 0 ? Double(activeDays) / Double(totalDays) : 0 }

    init(days: [ListeningDay], allowTodayGrace: Bool = false) {
        totalDays = days.count
        let used = days.filter { $0.seconds > 0 }
        activeDays = used.count
        activeDayAverage = used.isEmpty ? 0 : used.reduce(0) { $0 + $1.seconds } / Double(used.count)
        peak = used.max { $0.seconds < $1.seconds }
        let levels = used.compactMap(\.decibels)
        minDayDecibels = levels.min()
        maxDayDecibels = levels.max()

        var run = 0
        var longest = 0
        var total = 0.0
        rollingAverage = days.enumerated().map { index, day in
            run = day.seconds > 0 ? run + 1 : 0
            longest = max(longest, run)
            total += day.seconds
            if index >= 7 { total -= days[index - 7].seconds }
            return max(0, total) / Double(min(index + 1, 7))
        }
        longestStreak = longest

        // Current consecutive streak up to the latest day (granting grace only when the last day is today with 0s so far).
        var cursor = days.count - 1
        if allowTodayGrace && cursor >= 0 && days[cursor].seconds == 0 {
            cursor -= 1
        }
        var current = 0
        while cursor >= 0 && days[cursor].seconds > 0 {
            current += 1
            cursor -= 1
        }
        currentStreak = current
    }
}

enum VolumeBand: Int, CaseIterable, Identifiable {
    case quiet, moderate, elevated, loud, veryLoud
    static let zeroDurations = Array(repeating: 0.0, count: allCases.count)
    var id: Int { rawValue }
    var label: String { ["<60", "60–<70", "70–<80", "80–<90", "≥90"][rawValue] }
    init(_ level: Double) {
        if level < 60 { self = .quiet }
        else if level < 70 { self = .moderate }
        else if level < 80 { self = .elevated }
        else if level < 90 { self = .loud }
        else { self = .veryLoud }
    }
}

struct DeviceAcousticSummary: Sendable, Equatable, Codable {
    var seconds = 0.0
    var energy = 0.0
    var loudSeconds = 0.0
    var activeDays = 0
    var sessions = 0
    var countedSessionSeconds = 0.0
    var longestSession = 0.0
    var hours = Array(repeating: 0.0, count: 24)
    var byVolume = VolumeBand.zeroDurations
    var firstDate: Date?
    var lastDate: Date?

    var decibels: Double? { seconds > 0 && energy > 0 ? 10 * log10(energy / seconds) : nil }
    var loudShare: Double { seconds > 0 ? loudSeconds / seconds : 0 }
    var activeDayAverage: Double { activeDays > 0 ? seconds / Double(activeDays) : 0 }
    var averageSessionSeconds: Double { sessions > 0 ? countedSessionSeconds / Double(sessions) : 0 }
}

struct AcousticPersona: Sendable, Equatable {
    let title: String
    let subtitle: String
    let symbol: String
    let levelTag: String

    init(report: ListeningReport) {
        var hours = Array(repeating: 0.0, count: 24)
        for (idx, sec) in report.hoursByWeekday.enumerated() {
            hours[idx % 24] += sec
        }
        let blocks = (0..<4).map { b in hours[(b * 6)..<(b * 6 + 6)].reduce(0, +) }
        let peakBlock = blocks.indices.reduce(0) { blocks[$1] > blocks[$0] ? $1 : $0 }

        switch peakBlock {
        case 0:
            title = reportLocalized("persona.night", value: "深夜常听")
            symbol = "moon.stars.fill"
        case 1:
            title = reportLocalized("persona.morning", value: "早间常听")
            symbol = "sunrise.fill"
        case 2:
            title = reportLocalized("persona.afternoon", value: "午后常听")
            symbol = "sun.max.fill"
        default:
            title = reportLocalized("persona.evening", value: "晚间常听")
            symbol = "sparkles"
        }

        if let db = report.decibels {
            switch db {
            case ..<65: levelTag = reportLocalized("persona.level.quiet", value: "轻声细语")
            case 65..<75: levelTag = reportLocalized("persona.level.balanced", value: "平衡声场")
            case 75..<80: levelTag = reportLocalized("persona.level.rich", value: "充沛质感")
            default: levelTag = reportLocalized("persona.level.high", value: "高能声压")
            }
        } else {
            levelTag = reportLocalized("persona.level.silent", value: "静谧无声")
        }

        let ratioText = report.insights.activeDayRatio.formatted(.percent.precision(.fractionLength(0)))
        subtitle = "\(levelTag) · \(ratioText)"
    }
}

struct ListeningReport: Sendable, Codable {
    struct Session {
        var start: Date
        var end: Date
        var seconds: Double
    }

    var seconds = 0.0
    var sessions = 0
    var countedSessionSeconds = 0.0
    var longest = 0.0
    var longestSessionDate: Date?
    var decibels: Double?
    var loudShare = 0.0
    var days: [ListeningDay] = []
    var hoursByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var energyByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var loudByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var byVolume = VolumeBand.zeroDurations
    var insights = ListeningInsights(days: [])
    var deviceSummaries: [String: DeviceAcousticSummary] = [:]
    private var reportCalendar = Calendar.current
    private var weeks: [ListeningPeriod] = []
    private var months: [ListeningPeriod] = []
    private var years: [ListeningPeriod] = []

    private enum CodingKeys: String, CodingKey {
        case seconds, sessions, countedSessionSeconds, longest, longestSessionDate, decibels, loudShare
        case days, hoursByWeekday, energyByWeekday, loudByWeekday, byVolume
        case insights, deviceSummaries, weeks, months, years
    }

    var averageSessionSeconds: Double {
        sessions > 0 ? countedSessionSeconds / Double(sessions) : 0
    }

    func decibels(weekday: Int, hour: Int) -> Double? {
        let idx = weekday * 24 + hour
        guard hoursByWeekday.indices.contains(idx) else { return nil }
        let sec = hoursByWeekday[idx]
        let eng = energyByWeekday[idx]
        return sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil
    }

    func hourDecibels(_ hour: Int) -> Double? {
        guard (0..<24).contains(hour) else { return nil }
        var sec = 0.0
        var eng = 0.0
        for day in 0..<7 {
            let idx = day * 24 + hour
            sec += hoursByWeekday[idx]
            eng += energyByWeekday[idx]
        }
        return sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil
    }

    func weekdayBlockDecibels(day: Int, part: Int) -> Double? {
        guard (0..<7).contains(day), (0..<4).contains(part) else { return nil }
        let lower = day * 24 + part * 6
        var sec = 0.0
        var eng = 0.0
        for idx in lower..<(lower + 6) {
            sec += hoursByWeekday[idx]
            eng += energyByWeekday[idx]
        }
        return sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil
    }

    func groupDecibels(weekend: Bool) -> Double? {
        let dayRange = weekend ? (5..<7) : (0..<5)
        var sec = 0.0
        var eng = 0.0
        for day in dayRange {
            let base = day * 24
            for h in 0..<24 {
                sec += hoursByWeekday[base + h]
                eng += energyByWeekday[base + h]
            }
        }
        return sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil
    }

    private static func window(_ range: ListeningRange, today: Date, calendar: Calendar,
                               firstRecord: Date?, custom: ClosedRange<Date>?) -> DateInterval? {
        let today = calendar.startOfDay(for: today)
        let start: Date
        let last: Date
        switch range {
        case .all:
            start = min(today, calendar.startOfDay(for: firstRecord ?? today))
            last = today
        case .custom:
            start = min(today, calendar.startOfDay(for: custom?.lowerBound ?? today))
            last = min(today, calendar.startOfDay(for: custom?.upperBound ?? today))
        default:
            start = calendar.date(byAdding: .day, value: 1 - range.rawValue, to: today) ?? today
            last = today
        }
        guard let end = calendar.dateInterval(of: .day, for: last)?.end, end > start else { return nil }
        return DateInterval(start: start, end: end)
    }

    static func dayBounds(_ range: ListeningRange, today: Date, calendar: Calendar,
                          firstRecord: Date? = nil, custom: ClosedRange<Date>? = nil) -> [Date] {
        guard let interval = window(range, today: today, calendar: calendar, firstRecord: firstRecord, custom: custom)
        else { return [] }
        var offsets = [interval.start]
        var day = interval.start
        while day < interval.end {
            guard let next = calendar.dateInterval(of: .day, for: day)?.end, next > day, !Task.isCancelled
            else { return [] }
            offsets.append(next)
            day = next
        }
        return offsets
    }

    // These aggregates are reused across chart selections and month navigation.
    func periods(_ component: Calendar.Component) -> [ListeningPeriod] {
        switch component {
        case .weekOfYear: weeks
        case .month: months
        case .year: years
        default: periods(component, calendar: reportCalendar)
        }
    }

    func periods(_ component: Calendar.Component, calendar: Calendar) -> [ListeningPeriod] {
        var result: [ListeningPeriod] = []
        var end = Date.distantPast
        for day in days {
            if result.isEmpty || !(day.date < end) {
                guard let interval = calendar.dateInterval(of: component, for: day.date) else { continue }
                result.append(ListeningPeriod(date: interval.start))
                end = interval.end
            }
            let index = result.count - 1
            result[index].seconds += day.seconds
            result[index].loudSeconds += day.loudShare * day.seconds
            if let level = day.decibels {
                result[index].energy += pow(10, level / 10) * day.seconds
                result[index].activeDays += 1
            }
        }
        return result
    }

    private struct SessionAccumulator {
        var current: Session?
        var allCount = 0
        var allSeconds = 0.0
        var significantCount = 0
        var significantSeconds = 0.0
        var longest = 0.0
        var longestDate: Date?

        mutating func finishCurrent() {
            guard let session = current else { return }
            allCount += 1
            allSeconds += session.seconds
            if session.seconds >= 60 {
                significantCount += 1
                significantSeconds += session.seconds
            }
            if session.seconds > longest {
                longest = session.seconds
                longestDate = session.start
            }
            current = nil
        }

        mutating func append(start: Date, end: Date) {
            let added = end.timeIntervalSince(start)
            guard added > 0 else { return }
            if let active = current, start.timeIntervalSince(active.end) <= 180 {
                current = Session(start: active.start, end: max(active.end, end), seconds: active.seconds + added)
            } else {
                finishCurrent()
                current = Session(start: start, end: end, seconds: added)
            }
        }

        var finalCount: Int {
            significantCount > 0 ? significantCount : allCount
        }

        var finalCountedSeconds: Double {
            significantCount > 0 ? significantSeconds : allSeconds
        }
    }

    /// Disjoint time segment produced by sweeping overlapping samples with deterministic max-dB attribution.
    /// Ensures duration, equivalent dB(A), loud share, and volume bands are 100% invariant to sample fragmentation.
    private struct AcousticSegment {
        let start: Date
        let end: Date
        let decibels: Double
    }

    /// Converts start-sorted, clipped, valid samples into disjoint contiguous segments using max active dB(A).
    /// Non-overlapping samples take an O(1) fast path without extra allocations.
    private static func resolveDisjointSegments(_ sortedClipped: [(start: Date, end: Date, decibels: Double)]) -> [AcousticSegment] {
        guard !sortedClipped.isEmpty else { return [] }
        var result: [AcousticSegment] = []
        result.reserveCapacity(sortedClipped.count)

        var idx = 0
        let count = sortedClipped.count
        while idx < count {
            let first = sortedClipped[idx]
            var clusterEnd = first.end
            var j = idx + 1
            while j < count && sortedClipped[j].start < clusterEnd {
                if sortedClipped[j].end > clusterEnd { clusterEnd = sortedClipped[j].end }
                j += 1
            }

            if j == idx + 1 {
                // Fast path: isolated non-overlapping sample
                result.append(AcousticSegment(start: first.start, end: first.end, decibels: first.decibels))
            } else {
                // Sweep connected overlapping cluster into disjoint elementary intervals with max active dB
                var points: [Date] = []
                points.reserveCapacity((j - idx) * 2)
                for k in idx..<j {
                    points.append(sortedClipped[k].start)
                    points.append(sortedClipped[k].end)
                }
                points.sort()
                var uniquePoints: [Date] = []
                uniquePoints.reserveCapacity(points.count)
                for pt in points where uniquePoints.last != pt {
                    uniquePoints.append(pt)
                }
                for p in 0..<(uniquePoints.count - 1) {
                    let segStart = uniquePoints[p]
                    let segEnd = uniquePoints[p + 1]
                    guard segEnd > segStart else { continue }
                    var maxDB: Double?
                    for k in idx..<j {
                        let item = sortedClipped[k]
                        if item.start <= segStart && item.end >= segEnd {
                            if let cur = maxDB {
                                if item.decibels > cur { maxDB = item.decibels }
                            } else {
                                maxDB = item.decibels
                            }
                        }
                    }
                    if let db = maxDB {
                        if let last = result.last, last.end == segStart, last.decibels == db {
                            result[result.count - 1] = AcousticSegment(start: last.start, end: segEnd, decibels: db)
                        } else {
                            result.append(AcousticSegment(start: segStart, end: segEnd, decibels: db))
                        }
                    }
                }
            }
            idx = j
        }
        return result
    }

    private static func summarizeDeviceSegments(
        _ segments: [AcousticSegment],
        offsets: [Date],
        calendar: Calendar
    ) -> DeviceAcousticSummary {
        var summary = DeviceAcousticSummary()
        var sessionAcc = SessionAccumulator()
        var dayIndex = 0
        var lastActiveDay = -1

        for seg in segments {
            let added = seg.end.timeIntervalSince(seg.start)
            guard added > 0 else { continue }
            summary.seconds += added
            summary.energy += added * pow(10, seg.decibels / 10)
            if seg.decibels >= 80 { summary.loudSeconds += added }
            summary.byVolume[VolumeBand(seg.decibels).rawValue] += added
            if summary.firstDate == nil { summary.firstDate = seg.start }
            summary.lastDate = seg.end
            sessionAcc.append(start: seg.start, end: seg.end)

            if offsets.count > 1 {
                var cursor = seg.start
                while cursor < seg.end, dayIndex + 1 < offsets.count {
                    while dayIndex + 1 < offsets.count && !(cursor < offsets[dayIndex + 1]) {
                        dayIndex += 1
                    }
                    guard dayIndex + 1 < offsets.count else { break }
                    if dayIndex != lastActiveDay {
                        summary.activeDays += 1
                        lastActiveDay = dayIndex
                    }
                    let dayStart = offsets[dayIndex]
                    let dayEnd = offsets[dayIndex + 1]
                    let nextHour: Date
                    let hour: Int
                    if dayEnd.timeIntervalSince(dayStart) == 86400 {
                        hour = min(Int(cursor.timeIntervalSince(dayStart) / 3600), 23)
                        nextHour = dayStart.addingTimeInterval(Double(hour + 1) * 3600)
                    } else if let interval = calendar.dateInterval(of: .hour, for: cursor), interval.end > cursor {
                        hour = calendar.component(.hour, from: cursor)
                        nextHour = min(interval.end, dayEnd)
                    } else {
                        cursor = min(seg.end, dayEnd)
                        continue
                    }
                    let stop = min(seg.end, nextHour)
                    summary.hours[hour] += stop.timeIntervalSince(cursor)
                    cursor = stop
                }
            }
        }
        sessionAcc.finishCurrent()
        summary.sessions = sessionAcc.finalCount
        summary.countedSessionSeconds = sessionAcc.finalCountedSeconds
        summary.longestSession = sessionAcc.longest
        return summary
    }

    static func deviceSeconds(_ samples: [ListeningSample], range: ListeningRange,
                              today: Date = .now, calendar: Calendar = .current,
                              custom: ClosedRange<Date>? = nil) -> [String: Double] {
        let first = range == .all ? samples.lazy.filter(isValid).map(\.start).min() : nil
        guard let interval = window(range, today: today, calendar: calendar, firstRecord: first, custom: custom)
        else { return [:] }
        var perDeviceEnds: [String: Date] = [:]
        var totals: [String: Double] = [:]
        for sample in orderedSamples(samples, in: interval) {
            let start = max(sample.start, interval.start)
            let end = min(sample.end, interval.end)
            let uncovered = max(start, perDeviceEnds[sample.device] ?? start)
            guard uncovered < end else { continue }
            totals[sample.device, default: 0] += end.timeIntervalSince(uncovered)
            perDeviceEnds[sample.device] = end
        }
        return totals
    }

    static func isValid(_ sample: ListeningSample) -> Bool {
        sample.end > sample.start && sample.start.timeIntervalSinceReferenceDate.isFinite &&
        sample.end.timeIntervalSinceReferenceDate.isFinite && (0...200).contains(sample.decibels)
    }

    private static func orderedSamples(_ samples: [ListeningSample], in window: DateInterval) -> [ListeningSample] {
        samples.filter { $0.end > window.start && $0.start < window.end && isValid($0) }
            .sorted { a, b in
                if a.start != b.start { return a.start < b.start }
                if a.end != b.end { return a.end < b.end }
                return a.decibels > b.decibels
            }
    }

    private struct DayBucket {
        var seconds = 0.0
        var energy = 0.0
        var byVolume = VolumeBand.zeroDurations
    }

    static func make(
        _ samples: [ListeningSample], range: ListeningRange, device: String,
        today: Date = .now, calendar: Calendar = .current, custom: ClosedRange<Date>? = nil
    ) -> Self {
        analyze(samples, range: range, device: device, today: today, calendar: calendar, custom: custom).report
    }

    static func analyze(
        _ samples: [ListeningSample], range: ListeningRange, device: String,
        today: Date = .now, calendar: Calendar = .current, custom: ClosedRange<Date>? = nil
    ) -> (report: Self, devices: [String: Double]) {
        let first = range == .all ? samples.lazy.filter(isValid).map(\.start).min() : nil
        let offsets = dayBounds(range, today: today, calendar: calendar, firstRecord: first, custom: custom)
        guard let lower = offsets.first, let upper = offsets.last, upper > lower else { return (.init(), [:]) }
        let interval = DateInterval(start: lower, end: upper)
        let ordered = orderedSamples(samples, in: interval)
        if Task.isCancelled { return (.init(), [:]) }

        var perDeviceClipped: [String: [(start: Date, end: Date, decibels: Double)]] = [:]
        var targetClipped: [(start: Date, end: Date, decibels: Double)] = []
        targetClipped.reserveCapacity(ordered.count)

        for (index, sample) in ordered.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return (.init(), [:]) }
            let start = max(interval.start, sample.start)
            let end = min(interval.end, sample.end)
            guard end > start else { continue }
            let clipped = (start: start, end: end, decibels: sample.decibels)
            perDeviceClipped[sample.device, default: []].append(clipped)
            if device == "all" || sample.device == device {
                targetClipped.append(clipped)
            }
        }

        let targetSegments = resolveDisjointSegments(targetClipped)
        var buckets = Array(repeating: DayBucket(), count: offsets.count - 1)
        var report = Self()
        var energy = 0.0
        var loud = 0.0
        var sessionAcc = SessionAccumulator()
        var dayIndex = 0
        var weekday = (calendar.component(.weekday, from: offsets[0]) + 5) % 7

        for (index, seg) in targetSegments.enumerated() {
            if index.isMultiple(of: 512), Task.isCancelled { return (.init(), [:]) }
            var cursor = seg.start
            let added = seg.end.timeIntervalSince(seg.start)
            let power = pow(10, seg.decibels / 10)
            let isLoud = seg.decibels >= 80
            let band = VolumeBand(seg.decibels)
            while cursor < seg.end {
                if !(cursor < offsets[dayIndex + 1]) {
                    repeat { dayIndex += 1 } while !(cursor < offsets[dayIndex + 1])
                    weekday = (calendar.component(.weekday, from: offsets[dayIndex]) + 5) % 7
                }
                let dayStart = offsets[dayIndex]
                let dayEnd = offsets[dayIndex + 1]
                let nextHour: Date
                let hour: Int
                if dayEnd.timeIntervalSince(dayStart) == 86400 {
                    hour = min(Int(cursor.timeIntervalSince(dayStart) / 3600), 23)
                    nextHour = dayStart.addingTimeInterval(Double(hour + 1) * 3600)
                } else {
                    // A local hour may be skipped, repeated, or only 30 minutes long.
                    hour = calendar.component(.hour, from: cursor)
                    guard let next = calendar.dateInterval(of: .hour, for: cursor)?.end, next > cursor
                    else { break }
                    nextHour = min(next, dayEnd)
                }
                let stop = min(seg.end, nextHour)
                let seconds = stop.timeIntervalSince(cursor)
                let slot = weekday * 24 + hour
                buckets[dayIndex].seconds += seconds
                buckets[dayIndex].energy += seconds * power
                buckets[dayIndex].byVolume[band.rawValue] += seconds
                report.hoursByWeekday[slot] += seconds
                report.energyByWeekday[slot] += seconds * power
                if isLoud { report.loudByWeekday[slot] += seconds }
                cursor = stop
            }
            report.seconds += added
            energy += added * power
            if isLoud { loud += added }
            report.byVolume[band.rawValue] += added
            sessionAcc.append(start: seg.start, end: seg.end)
        }
        sessionAcc.finishCurrent()

        var deviceTotals: [String: Double] = [:]
        var deviceSummaries: [String: DeviceAcousticSummary] = [:]
        for (devID, devRows) in perDeviceClipped {
            if Task.isCancelled { return (.init(), [:]) }
            let devSegments = resolveDisjointSegments(devRows)
            let summary = summarizeDeviceSegments(devSegments, offsets: offsets, calendar: calendar)
            if summary.seconds > 0 {
                deviceTotals[devID] = summary.seconds
                deviceSummaries[devID] = summary
            }
        }

        report.sessions = sessionAcc.finalCount
        report.countedSessionSeconds = sessionAcc.finalCountedSeconds
        report.longest = sessionAcc.longest
        report.longestSessionDate = sessionAcc.longestDate
        report.decibels = report.seconds > 0 && energy > 0 ? 10 * log10(energy / report.seconds) : nil
        report.loudShare = report.seconds > 0 ? loud / report.seconds : 0
        report.days = zip(offsets, buckets).map { date, bucket in
            let loud = bucket.byVolume[VolumeBand.loud.rawValue] + bucket.byVolume[VolumeBand.veryLoud.rawValue]
            return .init(date: date, seconds: bucket.seconds,
                         decibels: bucket.seconds > 0 ? 10 * log10(bucket.energy / bucket.seconds) : nil,
                         loudShare: bucket.seconds > 0 ? loud / bucket.seconds : 0,
                         byVolume: bucket.byVolume)
        }
        let todayStart = calendar.startOfDay(for: today)
        let allowTodayGrace = report.days.last.map { calendar.isDate($0.date, inSameDayAs: todayStart) } ?? false
        report.insights = ListeningInsights(days: report.days, allowTodayGrace: allowTodayGrace)
        report.reportCalendar = calendar
        var weeklyCalendar = calendar
        weeklyCalendar.firstWeekday = 2
        weeklyCalendar.minimumDaysInFirstWeek = 4
        report.weeks = report.periods(.weekOfYear, calendar: weeklyCalendar)
        report.months = report.periods(.month, calendar: calendar)
        report.years = report.periods(.year, calendar: calendar)
        report.deviceSummaries = deviceSummaries
        return (report, deviceTotals)
    }
}
