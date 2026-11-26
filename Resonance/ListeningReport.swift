import Foundation

private func reportLocalized(_ key: String, value: String) -> String {
    ReportLocalizationCache.localized(key, value: value)
}

private var reportActiveLocale: Locale {
    ReportLocalizationCache.activeLocale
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
        var sameNameCount = 0
        for candidate in all {
            if candidate.localizedName == baseName {
                sameNameCount += 1
                if sameNameCount > 1 { break }
            }
        }
        guard sameNameCount > 1 else { return baseName }
        let useCJK = ReportLocalizationCache.usesCJKPunctuation
        let resolvedLabel = localizedModelLabel
        let suffix: String? = (resolvedLabel?.isEmpty == false ? resolvedLabel : nil) ?? (modelCode?.isEmpty == false ? modelCode : nil)
        guard let suffix else { return baseName }
        return useCJK ? "\(baseName)（\(suffix)）" : "\(baseName) (\(suffix))"
    }

    func shortDisambiguatedName(among all: [Headphones]) -> String {
        let baseName = localizedName
        var sameNameCount = 0
        for candidate in all {
            if candidate.localizedName == baseName {
                sameNameCount += 1
                if sameNameCount > 1 { break }
            }
        }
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
    var decibels: Double? { seconds > 0 && energy > 0 ? 10 * log10(energy / seconds) : nil }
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
    enum Archetype: String, Sendable, Equatable {
        case nightWanderer
        case midnightDreamer
        case dawnListener
        case commuteDrifter
        case afternoonArchitect
        case duskPoet
        case eveningResonator
        case allDayCompanion
    }

    struct TraitAxis: Sendable, Equatable, Identifiable {
        let id: String
        let leftLabel: String
        let rightLabel: String
        /// Normalized position in 0...1 (0 = left pole, 1 = right pole)
        let value: Double
    }

    let archetype: Archetype
    let title: String
    let motto: String
    let code: String
    let subtitle: String
    let symbol: String
    let levelTag: String
    let tags: [String]
    let axes: [TraitAxis]
    let peakHour: Int
    let decibels: Double?
    let longestSession: Double
    let activeDayRatio: Double

    init(report: ListeningReport) {
        var hours = Array(repeating: 0.0, count: 24)
        for (idx, sec) in report.hoursByWeekday.enumerated() {
            hours[idx % 24] += sec
        }
        let totalHoursSec = hours.reduce(0, +)
        let blocks = (0..<4).map { b in hours[(b * 6)..<(b * 6 + 6)].reduce(0, +) }
        let peakBlock = blocks.indices.reduce(0) { blocks[$1] > blocks[$0] ? $1 : $0 }
        let peakHr = hours.indices.max(by: { hours[$0] < hours[$1] }) ?? 21

        let blockShares = blocks.map { totalHoursSec > 0 ? $0 / totalHoursSec : 0.25 }
        let maxBlockShare = blockShares.max() ?? 0.25

        // Bipolar axis 1: Chronotype (Morning 06-17 vs Night 18-05)
        let nightSec = hours[0..<6].reduce(0, +) + hours[18..<24].reduce(0, +)
        let nightScore = totalHoursSec > 0 ? min(max(nightSec / totalHoursSec, 0.06), 0.94) : 0.5

        // Bipolar axis 2: Immersion (Average session length: 8m -> 0.12, 65m+ -> 0.94)
        let avgSessionMin = report.averageSessionSeconds / 60.0
        let immersionScore = report.sessions > 0
            ? min(max((avgSessionMin - 5.0) / 60.0, 0.10), 0.95)
            : 0.5

        // Bipolar axis 3: Acoustic Intensity (dB: 54 dB -> 0.10, 84 dB -> 0.95)
        let intensityScore: Double = {
            guard let db = report.decibels else { return 0.45 }
            return min(max((db - 52.0) / 34.0, 0.08), 0.96)
        }()

        // Bipolar axis 4: Companionship (Active day ratio)
        let companionScore = min(max(report.insights.activeDayRatio, 0.08), 0.96)

        // Choose one of 8 NetEase-style evocative archetypes driven by real listening habits
        let chosen: Archetype
        if totalHoursSec > 0 && maxBlockShare < 0.34 && report.insights.activeDayRatio >= 0.55 {
            chosen = .allDayCompanion
        } else {
            switch peakBlock {
            case 0:
                if (report.decibels ?? 68) >= 74 || immersionScore >= 0.62 {
                    chosen = .midnightDreamer
                } else {
                    chosen = .nightWanderer
                }
            case 1:
                chosen = .dawnListener
            case 2:
                if avgSessionMin >= 28 {
                    chosen = .afternoonArchitect
                } else {
                    chosen = .commuteDrifter
                }
            default:
                if (report.decibels ?? 68) < 70 && report.loudShare < 0.12 {
                    chosen = .duskPoet
                } else {
                    chosen = .eveningResonator
                }
            }
        }

        self.archetype = chosen
        self.peakHour = peakHr
        self.decibels = report.decibels
        self.longestSession = report.longest
        self.activeDayRatio = report.insights.activeDayRatio

        switch chosen {
        case .nightWanderer:
            title = reportLocalized("persona.arch.night_wanderer.title", value: "零点漫游者")
            motto = reportLocalized("persona.arch.night_wanderer.motto", value: "世界安静下来时，你的声场才刚刚亮起")
            symbol = "moon.stars.fill"
        case .midnightDreamer:
            title = reportLocalized("persona.arch.midnight_dreamer.title", value: "夜色造梦师")
            motto = reportLocalized("persona.arch.midnight_dreamer.motto", value: "在午夜的声浪里，把情绪调到刚刚好的频率")
            symbol = "sparkles"
        case .dawnListener:
            title = reportLocalized("persona.arch.dawn_listener.title", value: "晨光拾音人")
            motto = reportLocalized("persona.arch.dawn_listener.motto", value: "戴上耳机的那一刻，新的一天才算正式开场")
            symbol = "sunrise.fill"
        case .commuteDrifter:
            title = reportLocalized("persona.arch.commute_drifter.title", value: "城市漫步客")
            motto = reportLocalized("persona.arch.commute_drifter.motto", value: "把每一次穿梭与间隙，都剪辑成专属配乐")
            symbol = "figure.walk"
        case .afternoonArchitect:
            title = reportLocalized("persona.arch.afternoon_architect.title", value: "白日筑梦师")
            motto = reportLocalized("persona.arch.afternoon_architect.motto", value: "一段足够长的声音，能为你隔出整片心流结界")
            symbol = "sun.max.fill"
        case .duskPoet:
            title = reportLocalized("persona.arch.dusk_poet.title", value: "黄昏留声机")
            motto = reportLocalized("persona.arch.dusk_poet.motto", value: "不急不躁，用温和的音量接住每个傍晚")
            symbol = "sunset.fill"
        case .eveningResonator:
            title = reportLocalized("persona.arch.evening_resonator.title", value: "暮色共鸣者")
            motto = reportLocalized("persona.arch.evening_resonator.motto", value: "晚风与旋律同频，是最治愈的日常仪式")
            symbol = "waveform.badge.magnifyingglass"
        case .allDayCompanion:
            title = reportLocalized("persona.arch.all_day.title", value: "全天候声景师")
            motto = reportLocalized("persona.arch.all_day.motto", value: "从早到晚都有声波作伴，耳机早已长在生活里")
            symbol = "infinity"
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

        // Concise 3-trait code badge (e.g. "夜行 · 沉浸 · 温和")
        let rhythmTrait = nightScore >= 0.52
            ? reportLocalized("persona.pole.night", value: "夜行")
            : reportLocalized("persona.pole.day", value: "昼行")
        let focusTrait = immersionScore >= 0.52
            ? reportLocalized("persona.pole.immersive", value: "沉浸")
            : reportLocalized("persona.pole.breezy", value: "随听")
        let volumeTrait = intensityScore >= 0.56
            ? reportLocalized("persona.pole.vivid", value: "澎湃")
            : reportLocalized("persona.pole.gentle", value: "轻柔")
        self.code = "\(rhythmTrait) · \(focusTrait) · \(volumeTrait)"

        // 3 NetEase-style #hashtags derived from actual stats
        var builtTags: [String] = []
        switch peakBlock {
        case 0: builtTags.append(reportLocalized("persona.tag.midnight", value: "#深夜电台"))
        case 1: builtTags.append(reportLocalized("persona.tag.morning", value: "#早安电波"))
        case 2: builtTags.append(reportLocalized("persona.tag.dayflow", value: "#白日心流"))
        default: builtTags.append(reportLocalized("persona.tag.evening", value: "#晚风BGM"))
        }
        if immersionScore >= 0.58 {
            builtTags.append(reportLocalized("persona.tag.deep_dive", value: "#长时沉浸"))
        } else {
            builtTags.append(reportLocalized("persona.tag.quick_charge", value: "#碎片充能"))
        }
        if report.insights.activeDayRatio >= 0.65 {
            builtTags.append(reportLocalized("persona.tag.loyal", value: "#长情陪伴"))
        } else if (report.decibels ?? 70) < 68 {
            builtTags.append(reportLocalized("persona.tag.soft_ears", value: "#克制音量"))
        } else {
            builtTags.append(reportLocalized("persona.tag.free_spirit", value: "#随性拾音"))
        }
        self.tags = builtTags

        self.axes = [
            TraitAxis(
                id: "rhythm",
                leftLabel: reportLocalized("persona.pole.day", value: "昼行"),
                rightLabel: reportLocalized("persona.pole.night", value: "夜行"),
                value: nightScore
            ),
            TraitAxis(
                id: "focus",
                leftLabel: reportLocalized("persona.pole.breezy", value: "随听"),
                rightLabel: reportLocalized("persona.pole.immersive", value: "沉浸"),
                value: immersionScore
            ),
            TraitAxis(
                id: "volume",
                leftLabel: reportLocalized("persona.pole.gentle", value: "轻柔"),
                rightLabel: reportLocalized("persona.pole.vivid", value: "澎湃"),
                value: intensityScore
            ),
            TraitAxis(
                id: "companionship",
                leftLabel: reportLocalized("persona.pole.casual", value: "偶遇"),
                rightLabel: reportLocalized("persona.pole.loyal", value: "长情"),
                value: companionScore
            ),
        ]

        let ratioText = report.insights.activeDayRatio.formatted(.percent.precision(.fractionLength(0)))
        subtitle = "\(levelTag) · \(ratioText)"
    }

    func narrative(duration: (Double) -> String) -> String {
        let hourStr = String(format: "%02d:00", peakHour)
        let longestStr = longestSession > 0 ? duration(longestSession) : "—"
        if let db = decibels {
            let dbStr = "\(Int(db.rounded())) dB"
            let fmt = reportLocalized(
                "persona.narrative_db_fmt",
                value: "%@ 是你最常戴上耳机的时刻。在 %@ 的声场里，最长一次连续沉浸了 %@。"
            )
            return String(format: fmt, hourStr, dbStr, longestStr)
        } else {
            let fmt = reportLocalized(
                "persona.narrative_simple_fmt",
                value: "%@ 是你最常戴上耳机的时刻，最长一次连续沉浸了 %@。"
            )
            return String(format: fmt, hourStr, longestStr)
        }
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
    fileprivate struct AcousticSegment {
        let start: Date
        let end: Date
        let decibels: Double
    }

    /// Converts start-sorted, clipped, valid samples into disjoint contiguous segments using max active dB(A).
    /// Non-overlapping samples take an O(1) fast path without extra allocations.
    fileprivate static func resolveDisjointSegments(_ sortedClipped: [(start: Date, end: Date, decibels: Double)]) -> [AcousticSegment] {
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

    fileprivate static func orderedSamples(_ samples: [ListeningSample], in window: DateInterval) -> [ListeningSample] {
        var filtered: [ListeningSample] = []
        filtered.reserveCapacity(min(samples.count, 4096))
        var isSorted = true
        var previous: ListeningSample?

        for sample in samples {
            guard sample.end > window.start && sample.start < window.end && isValid(sample) else { continue }
            if isSorted, let prev = previous {
                if sample.start < prev.start
                    || (sample.start == prev.start && (sample.end < prev.end || (sample.end == prev.end && sample.decibels > prev.decibels))) {
                    isSorted = false
                }
            }
            filtered.append(sample)
            previous = sample
        }

        if isSorted {
            return filtered
        }
        return filtered.sorted { a, b in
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
        analyze(
            samples,
            range: range,
            device: device,
            today: today,
            calendar: calendar,
            custom: custom,
            includeAllDeviceSummaries: device == "all"
        ).report
    }

    static func analyze(
        _ samples: [ListeningSample], range: ListeningRange, device: String,
        today: Date = .now, calendar: Calendar = .current, custom: ClosedRange<Date>? = nil,
        includeAllDeviceSummaries: Bool = true
    ) -> (report: Self, devices: [String: Double]) {
        let filterFirstByDevice = (device != "all" && !includeAllDeviceSummaries)
        let first: Date? = range == .all
            ? samples.lazy.filter { isValid($0) && (!filterFirstByDevice || $0.device == device) }.map(\.start).min()
            : nil
        let offsets = dayBounds(range, today: today, calendar: calendar, firstRecord: first, custom: custom)
        guard let lower = offsets.first, let upper = offsets.last, upper > lower else { return (.init(), [:]) }
        let interval = DateInterval(start: lower, end: upper)
        let ordered = orderedSamples(samples, in: interval)
        if Task.isCancelled { return (.init(), [:]) }

        var perDeviceClipped: [String: [(start: Date, end: Date, decibels: Double)]] = [:]
        var targetClipped: [(start: Date, end: Date, decibels: Double)] = []
        targetClipped.reserveCapacity(device == "all" ? ordered.count : min(ordered.count, 1024))

        for (index, sample) in ordered.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return (.init(), [:]) }
            let start = max(interval.start, sample.start)
            let end = min(interval.end, sample.end)
            guard end > start else { continue }
            let clipped = (start: start, end: end, decibels: sample.decibels)
            if includeAllDeviceSummaries {
                perDeviceClipped[sample.device, default: []].append(clipped)
            }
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
                         decibels: bucket.seconds > 0 && bucket.energy > 0 ? 10 * log10(bucket.energy / bucket.seconds) : nil,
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

// MARK: - Per-Day Headphone & Chronological Session Breakdown (Pure Logic, DST & Overlap Safe)

struct ListeningDaySession: Identifiable, Sendable, Equatable {
    let id: String
    let deviceID: String
    let deviceName: String
    let start: Date
    let end: Date
    let seconds: Double
    let decibels: Double?
}

struct ListeningDayDeviceUsage: Identifiable, Sendable, Equatable {
    var id: String { deviceID }
    let deviceID: String
    let deviceName: String
    let seconds: Double
    let decibels: Double?
    let sessionCount: Int
    let firstStart: Date
    let lastEnd: Date
}

struct ListeningDayBreakdown: Sendable, Equatable {
    let dayInterval: DateInterval
    let totalSeconds: Double
    let devices: [ListeningDayDeviceUsage]
    let sessions: [ListeningDaySession]
    let hourlySeconds: [Double]

    /// Denominator for per-device shares (sum of each device's deduplicated play time on this day).
    var deviceSumSeconds: Double {
        devices.reduce(0) { $0 + $1.seconds }
    }

    static func make(
        for date: Date,
        samples: [ListeningSample],
        calendar: Calendar = .current
    ) -> ListeningDayBreakdown? {
        guard let dayInterval = calendar.dateInterval(of: .day, for: date), dayInterval.duration > 0 else {
            return nil
        }
        let ordered = ListeningReport.orderedSamples(samples, in: dayInterval)
        guard !ordered.isEmpty else {
            return ListeningDayBreakdown(
                dayInterval: dayInterval,
                totalSeconds: 0,
                devices: [],
                sessions: [],
                hourlySeconds: Array(repeating: 0.0, count: 24)
            )
        }

        var allClipped: [(start: Date, end: Date, decibels: Double)] = []
        allClipped.reserveCapacity(ordered.count)
        var perDeviceClipped: [String: [(start: Date, end: Date, decibels: Double)]] = [:]
        var deviceNames: [String: String] = [:]

        for sample in ordered {
            let start = max(dayInterval.start, sample.start)
            let end = min(dayInterval.end, sample.end)
            guard end > start else { continue }
            let clipped = (start: start, end: end, decibels: sample.decibels)
            allClipped.append(clipped)
            perDeviceClipped[sample.device, default: []].append(clipped)
            if deviceNames[sample.device] == nil || (deviceNames[sample.device]?.isEmpty ?? true) {
                deviceNames[sample.device] = sample.name
            }
        }

        guard !allClipped.isEmpty else {
            return ListeningDayBreakdown(
                dayInterval: dayInterval,
                totalSeconds: 0,
                devices: [],
                sessions: [],
                hourlySeconds: Array(repeating: 0.0, count: 24)
            )
        }

        // Cross-device deduplicated total & DST-safe hourly distribution
        let mergedAll = ListeningReport.resolveDisjointSegments(allClipped)
        var totalSeconds = 0.0
        var hourly = Array(repeating: 0.0, count: 24)
        let isStandard24h = dayInterval.duration == 86400

        for seg in mergedAll {
            totalSeconds += seg.end.timeIntervalSince(seg.start)
            var cursor = seg.start
            while cursor < seg.end {
                let hour: Int
                let nextHour: Date
                if isStandard24h {
                    hour = min(max(0, Int(cursor.timeIntervalSince(dayInterval.start) / 3600)), 23)
                    nextHour = dayInterval.start.addingTimeInterval(Double(hour + 1) * 3600)
                } else {
                    hour = calendar.component(.hour, from: cursor)
                    guard let interval = calendar.dateInterval(of: .hour, for: cursor), interval.end > cursor else {
                        break
                    }
                    nextHour = min(interval.end, dayInterval.end)
                }
                let stop = min(seg.end, nextHour)
                hourly[hour] += stop.timeIntervalSince(cursor)
                cursor = stop
            }
        }

        // Per-device deduplication & session grouping (gap <= 180s merges; gap itself not counted; >=60s preferred with fallback)
        var deviceUsages: [ListeningDayDeviceUsage] = []
        var allSessions: [ListeningDaySession] = []

        for (devID, rows) in perDeviceClipped {
            let devSegments = ListeningReport.resolveDisjointSegments(rows)
            guard !devSegments.isEmpty else { continue }

            var devSeconds = 0.0
            var devEnergy = 0.0
            let firstStart = devSegments[0].start
            let lastEnd = devSegments[devSegments.count - 1].end
            let fallbackName = deviceNames[devID] ?? ""

            struct RawSession {
                var start: Date
                var end: Date
                var seconds: Double
                var energy: Double
            }

            var rawSessions: [RawSession] = []
            for seg in devSegments {
                let added = seg.end.timeIntervalSince(seg.start)
                guard added > 0 else { continue }
                let segEnergy = added * pow(10, seg.decibels / 10)
                devSeconds += added
                devEnergy += segEnergy

                if var last = rawSessions.last, seg.start.timeIntervalSince(last.end) <= 180 {
                    last.end = max(last.end, seg.end)
                    last.seconds += added
                    last.energy += segEnergy
                    rawSessions[rawSessions.count - 1] = last
                } else {
                    rawSessions.append(RawSession(start: seg.start, end: seg.end, seconds: added, energy: segEnergy))
                }
            }

            guard devSeconds > 0 else { continue }
            let significant = rawSessions.filter { $0.seconds >= 60 }
            let keptSessions = significant.isEmpty ? rawSessions : significant

            for (idx, sess) in keptSessions.enumerated() {
                let sessDB: Double? = sess.seconds > 0 && sess.energy > 0 ? 10 * log10(sess.energy / sess.seconds) : nil
                allSessions.append(ListeningDaySession(
                    id: "\(devID)-\(Int(sess.start.timeIntervalSinceReferenceDate))-\(idx)",
                    deviceID: devID,
                    deviceName: fallbackName,
                    start: sess.start,
                    end: sess.end,
                    seconds: sess.seconds,
                    decibels: sessDB
                ))
            }

            let devDB: Double? = devEnergy > 0 ? 10 * log10(devEnergy / devSeconds) : nil
            deviceUsages.append(ListeningDayDeviceUsage(
                deviceID: devID,
                deviceName: fallbackName,
                seconds: devSeconds,
                decibels: devDB,
                sessionCount: keptSessions.count,
                firstStart: firstStart,
                lastEnd: lastEnd
            ))
        }

        deviceUsages.sort { a, b in
            if a.seconds != b.seconds { return a.seconds > b.seconds }
            return a.deviceID < b.deviceID
        }

        allSessions.sort { a, b in
            if a.start != b.start { return a.start < b.start }
            if a.end != b.end { return a.end < b.end }
            return a.deviceID < b.deviceID
        }

        return ListeningDayBreakdown(
            dayInterval: dayInterval,
            totalSeconds: totalSeconds,
            devices: deviceUsages,
            sessions: allSessions,
            hourlySeconds: hourly
        )
    }
}
