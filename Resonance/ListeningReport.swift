import Foundation

private func reportLocalized(_ key: String, value: String) -> String { ReportLocalizationCache.localized(key, value: value) }
private var reportActiveLocale: Locale { ReportLocalizationCache.activeLocale }
private func equivalentDecibels(energy: Double, seconds: Double) -> Double? { seconds > 0 && energy > 0 ? 10 * log10(energy / seconds) : nil }

private extension KeyedDecodingContainer {
    func decodeOr<T: Decodable>(_ key: Key, _ fallback: T) throws -> T {
        try decodeIfPresent(T.self, forKey: key) ?? fallback
    }
}

private func loudSeconds(in byVolume: [Double]) -> Double {
    byVolume[VolumeBand.loud.rawValue] + byVolume[VolumeBand.veryLoud.rawValue]
}

private func forEachHourSlice(
    start: Date, end: Date, dayStart: Date, dayEnd: Date, calendar: Calendar,
    body: (_ hour: Int, _ sliceStart: Date, _ sliceEnd: Date, _ isStandard24h: Bool) -> Void
) {
    let isStandard24h = dayEnd.timeIntervalSince(dayStart) == 86400
    var cursor = start
    while cursor < end {
        let hour: Int, nextHour: Date
        if isStandard24h {
            hour = min(max(0, Int(cursor.timeIntervalSince(dayStart) / 3600)), 23)
            nextHour = dayStart.addingTimeInterval(Double(hour + 1) * 3600)
        } else {
            hour = calendar.component(.hour, from: cursor)
            guard let next = calendar.dateInterval(of: .hour, for: cursor)?.end, next > cursor else { break }
            nextHour = min(next, dayEnd)
        }
        let stop = min(end, nextHour)
        body(hour, cursor, stop, isStandard24h)
        cursor = stop
    }
}

struct ListeningSample: Sendable, Equatable {
    let start, end: Date
    let decibels: Double
    let device, name: String
}

struct Headphones: Identifiable, Sendable, Hashable, Codable {
    let id, name: String
    var modelLabel, generationKey, modelCode, bluetoothPID, manufacturer, hardwareVersion, firmwareVersion: String?
    var visualKind: HeadphoneVisualKind = .unknown
    var customAssetName: String? = nil

    var localizedName: String { id == "unknown" ? reportLocalized("common.unknown_headphone", value: "未知耳机") : name }

    var localizedModelLabel: String? {
        if id == "unknown" { return reportLocalized("common.unknown_model_sub", value: "未附带耳机型号") }
        if let generationKey {
            let localized = reportLocalized(generationKey, value: modelLabel ?? "")
            if !localized.isEmpty && !localizedName.localizedCaseInsensitiveContains(localized) { return localized }
        }
        return modelLabel
    }

    var displaySubtitle: String? {
        var parts: [String] = []
        let resolvedLabel = localizedModelLabel
        if let resolvedLabel, !resolvedLabel.isEmpty { parts.append(resolvedLabel) }
        if let modelCode, !modelCode.isEmpty, !(resolvedLabel?.localizedCaseInsensitiveContains(modelCode) ?? false) { parts.append(modelCode) }
        return parts.isEmpty ? manufacturer : parts.joined(separator: " · ")
    }

    private func hasDuplicateName(among all: [Headphones], transform: (String) -> String = { $0 }) -> Bool {
        let target = transform(localizedName)
        var count = 0
        for candidate in all where transform(candidate.localizedName) == target {
            count += 1
            if count > 1 { return true }
        }
        return false
    }

    func disambiguatedName(among all: [Headphones]) -> String {
        let baseName = localizedName
        guard hasDuplicateName(among: all) else { return baseName }
        let label = localizedModelLabel
        guard let suffix = (label?.isEmpty == false ? label : nil) ?? (modelCode?.isEmpty == false ? modelCode : nil) else { return baseName }
        return ReportLocalizationCache.usesCJKPunctuation ? "\(baseName)（\(suffix)）" : "\(baseName) (\(suffix))"
    }

    func shortDisambiguatedName(among all: [Headphones]) -> String {
        let baseName = localizedName
        guard hasDuplicateName(among: all) else { return baseName }
        if let code = modelCode, !code.isEmpty { return "\(baseName) \(code)" }
        if let label = localizedModelLabel, !label.isEmpty { return "\(baseName) · \(label)" }
        return baseName
    }

    func compactToolbarName(among all: [Headphones]) -> String {
        let baseName = localizedName, coreName = Self.stripTrailingParenthetical(baseName)
        guard !coreName.isEmpty, coreName != baseName,
              !hasDuplicateName(among: all, transform: Self.stripTrailingParenthetical) else { return shortDisambiguatedName(among: all) }
        return coreName
    }

    private static func stripTrailingParenthetical(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for (open, close) in [(" (", ")"), ("(", ")"), ("（", "）")] {
            if trimmed.hasSuffix(close), let range = trimmed.range(of: open, options: .backwards) {
                let candidate = trimmed[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty { return candidate }
            }
        }
        return trimmed
    }
}

enum ListeningRange: Int, CaseIterable, Identifiable {
    case week = 7, month = 30, quarter = 90, year = 365, all = 0, custom = -1
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .all: reportLocalized("range.all_full", value: "全部历史")
        case .custom: reportLocalized("range.custom_full", value: "自选日期")
        default: String(format: reportLocalized("range.days_fmt", value: "%d 天"), locale: reportActiveLocale, rawValue)
        }
    }
}

struct ListeningDay: Identifiable, Sendable, Codable, Equatable {
    var id: Date { date }
    let date: Date
    let seconds: Double
    let decibels: Double?
    let loudShare: Double
    let byVolume: [Double]
    var soundDose: Double = 0
}

enum SessionDurationBucket: Int, CaseIterable, Identifiable, Sendable, Codable {
    case brief, short, medium, deep, marathon
    static let zeroCounts = Array(repeating: 0, count: allCases.count)
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .brief: reportLocalized("session.bucket.brief", value: "<10 分")
        case .short: reportLocalized("session.bucket.short", value: "10–30 分")
        case .medium: reportLocalized("session.bucket.medium", value: "30–60 分")
        case .deep: reportLocalized("session.bucket.deep", value: "1–2 小时")
        case .marathon: reportLocalized("session.bucket.marathon", value: "≥2 小时")
        }
    }
    init(seconds: Double) {
        self = seconds < 600 ? .brief : (seconds < 1800 ? .short : (seconds < 3600 ? .medium : (seconds < 7200 ? .deep : .marathon)))
    }
}

struct PeriodDelta: Sendable, Equatable, Codable {
    let windowDays: Int
    let currentSeconds, previousSeconds: Double
    let currentDecibels, previousDecibels: Double?
    var durationChangeRatio: Double? { previousSeconds >= 60 ? (currentSeconds - previousSeconds) / previousSeconds : nil }
    var decibelsChange: Double? { currentDecibels.flatMap { curr in previousDecibels.map { curr - $0 } } }
}

struct ListeningPeriod: Identifiable, Sendable, Codable {
    var id: Date { date }
    let date: Date
    var seconds = 0.0, loudSeconds = 0.0, energy = 0.0
    var activeDays = 0
    var decibels: Double? { equivalentDecibels(energy: energy, seconds: seconds) }
    var loudShare: Double { seconds > 0 ? loudSeconds / seconds : 0 }
}

struct ListeningInsights: Sendable, Codable {
    let activeDays, totalDays: Int
    let activeDayAverage: Double
    let peak: ListeningDay?
    let longestStreak, currentStreak: Int
    let rollingAverage: [Double]
    let minDayDecibels, maxDayDecibels: Double?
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

        var run = 0, longest = 0, total = 0.0
        rollingAverage = days.enumerated().map { index, day in
            run = day.seconds > 0 ? run + 1 : 0
            longest = max(longest, run)
            total += day.seconds
            if index >= 7 { total -= days[index - 7].seconds }
            return max(0, total) / Double(min(index + 1, 7))
        }
        longestStreak = longest

        var cursor = days.count - 1
        if allowTodayGrace && cursor >= 0 && days[cursor].seconds == 0 { cursor -= 1 }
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
        self = level < 60 ? .quiet : (level < 70 ? .moderate : (level < 80 ? .elevated : (level < 90 ? .loud : .veryLoud)))
    }
}

struct DeviceAcousticSummary: Sendable, Equatable, Codable {
    var seconds = 0.0, energy = 0.0, loudSeconds = 0.0, soundDose = 0.0
    var activeDays = 0, sessions = 0
    var countedSessionSeconds = 0.0, longestSession = 0.0
    var hours = Array(repeating: 0.0, count: 24)
    var energyByHour = Array(repeating: 0.0, count: 24)
    var byVolume = VolumeBand.zeroDurations
    var sessionBucketCounts = SessionDurationBucket.zeroCounts
    var firstDate, lastDate: Date?

    var decibels: Double? { equivalentDecibels(energy: energy, seconds: seconds) }
    var loudShare: Double { seconds > 0 ? loudSeconds / seconds : 0 }
    var activeDayAverage: Double { activeDays > 0 ? seconds / Double(activeDays) : 0 }
    var averageSessionSeconds: Double { sessions > 0 ? countedSessionSeconds / Double(sessions) : 0 }

    func hourDecibels(_ hour: Int) -> Double? {
        guard hours.indices.contains(hour), energyByHour.indices.contains(hour) else { return nil }
        return equivalentDecibels(energy: energyByHour[hour], seconds: hours[hour])
    }
}

extension DeviceAcousticSummary {
    private enum CodingKeys: String, CodingKey {
        case seconds, energy, loudSeconds, soundDose, activeDays, sessions, countedSessionSeconds
        case longestSession, hours, energyByHour, byVolume, sessionBucketCounts, firstDate, lastDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            seconds: try c.decodeOr(.seconds, 0), energy: try c.decodeOr(.energy, 0),
            loudSeconds: try c.decodeOr(.loudSeconds, 0), soundDose: try c.decodeOr(.soundDose, 0),
            activeDays: try c.decodeOr(.activeDays, 0), sessions: try c.decodeOr(.sessions, 0),
            countedSessionSeconds: try c.decodeOr(.countedSessionSeconds, 0), longestSession: try c.decodeOr(.longestSession, 0),
            hours: try c.decodeOr(.hours, Array(repeating: 0.0, count: 24)),
            energyByHour: try c.decodeOr(.energyByHour, Array(repeating: 0.0, count: 24)),
            byVolume: try c.decodeOr(.byVolume, VolumeBand.zeroDurations),
            sessionBucketCounts: try c.decodeOr(.sessionBucketCounts, SessionDurationBucket.zeroCounts),
            firstDate: try c.decodeIfPresent(Date.self, forKey: .firstDate),
            lastDate: try c.decodeIfPresent(Date.self, forKey: .lastDate)
        )
    }
}

struct AcousticPersona: Sendable, Equatable {
    enum Archetype: String, CaseIterable, Identifiable, Sendable, Equatable {
        case nightWanderer, midnightDreamer, dawnListener, commuteDrifter
        case afternoonArchitect, duskPoet, eveningResonator, allDayCompanion
        case velvetGuardian, stageIgniter, deepMarathoner, sparkSnacker
        case gearCurator, monogamousEar, weekendEscapist, weekdayDriver

        var id: String { rawValue }

        private var metadata: (titleKey: String, title: String, mottoKey: String, motto: String, symbol: String) {
            switch self {
            case .nightWanderer: ("persona.arch.night_wanderer.title", "零点漫游者", "persona.arch.night_wanderer.motto", "世界安静下来时，你的声场才刚刚亮起", "moon.stars.fill")
            case .midnightDreamer: ("persona.arch.midnight_dreamer.title", "夜色造梦师", "persona.arch.midnight_dreamer.motto", "在午夜的声浪里，把情绪调到刚刚好的频率", "sparkles")
            case .dawnListener: ("persona.arch.dawn_listener.title", "晨光拾音人", "persona.arch.dawn_listener.motto", "戴上耳机的那一刻，新的一天才算正式开场", "sunrise.fill")
            case .commuteDrifter: ("persona.arch.commute_drifter.title", "城市漫步客", "persona.arch.commute_drifter.motto", "把每一次穿梭与间隙，都剪辑成专属配乐", "figure.walk")
            case .afternoonArchitect: ("persona.arch.afternoon_architect.title", "白日筑梦师", "persona.arch.afternoon_architect.motto", "一段足够长的声音，能为你隔出整片心流结界", "sun.max.fill")
            case .duskPoet: ("persona.arch.dusk_poet.title", "黄昏留声机", "persona.arch.dusk_poet.motto", "不急不躁，用温和的音量接住每个傍晚", "sunset.fill")
            case .eveningResonator: ("persona.arch.evening_resonator.title", "暮色共鸣者", "persona.arch.evening_resonator.motto", "晚风与旋律同频，是最治愈的日常仪式", "waveform.badge.magnifyingglass")
            case .allDayCompanion: ("persona.arch.all_day.title", "全天候声景师", "persona.arch.all_day.motto", "从早到晚都有声波作伴，耳机早已长在生活里", "infinity")
            case .velvetGuardian: ("persona.arch.velvet_guardian.title", "静谧守耳人", "persona.arch.velvet_guardian.motto", "把分贝留给克制与细节，温柔善待每一次聆听", "ear.badge.checkmark")
            case .stageIgniter: ("persona.arch.stage_igniter.title", "声浪燃魂者", "persona.arch.stage_igniter.motto", "偏爱饱满炽热的声压，让每段旋律都有现场感", "flame.fill")
            case .deepMarathoner: ("persona.arch.deep_marathoner.title", "长频马拉松", "persona.arch.deep_marathoner.motto", "一旦按下播放，便是一场酣畅淋漓的长时远航", "hourglass")
            case .sparkSnacker: ("persona.arch.spark_snacker.title", "微光碎片客", "persona.arch.spark_snacker.motto", "见缝插针地捕捉灵感，几分钟也能点亮片刻", "bolt.horizontal.fill")
            case .gearCurator: ("persona.arch.gear_curator.title", "多机声学控", "persona.arch.gear_curator.motto", "不同场景配不同声场，每副耳机各有舞台", "airpodspro")
            case .monogamousEar: ("persona.arch.monogamous_ear.title", "一机伴长情", "persona.arch.monogamous_ear.motto", "认准最合耳的那一副，便一路长情陪伴到底", "heart.fill")
            case .weekendEscapist: ("persona.arch.weekend_escapist.title", "周末沉浸家", "persona.arch.weekend_escapist.motto", "平日克制留白，周末才把整片声音海洋打开", "beach.umbrella.fill")
            case .weekdayDriver: ("persona.arch.weekday_driver.title", "工作日充能手", "persona.arch.weekday_driver.motto", "耳机是工作日最好的效率引擎与专注结界", "briefcase.fill")
            }
        }

        var localizedTitle: String { reportLocalized(metadata.titleKey, value: metadata.title) }
        var localizedMotto: String { reportLocalized(metadata.mottoKey, value: metadata.motto) }
        var symbol: String { metadata.symbol }
    }

    struct TraitAxis: Sendable, Equatable, Identifiable {
        let id, leftLabel, rightLabel: String
        let value: Double
    }

    let archetype: Archetype
    let title, motto, code, subtitle, symbol, levelTag: String
    let tags: [String]
    let axes: [TraitAxis]
    let peakHour: Int
    let decibels: Double?
    let longestSession, activeDayRatio: Double
    let medianStartMinute, medianEndMinute: Int?

    init(report: ListeningReport) {
        var hours = Array(repeating: 0.0, count: 24)
        for (idx, sec) in report.hoursByWeekday.enumerated() { hours[idx % 24] += sec }
        let totalHoursSec = hours.reduce(0, +)
        let blocks = (0..<4).map { b in hours[(b * 6)..<(b * 6 + 6)].reduce(0, +) }
        let peakBlock = blocks.indices.reduce(0) { blocks[$1] > blocks[$0] ? $1 : $0 }
        let peakHr = hours.indices.max(by: { hours[$0] < hours[$1] }) ?? 21
        let maxBlockShare = blocks.map { totalHoursSec > 0 ? $0 / totalHoursSec : 0.25 }.max() ?? 0.25

        let nightSec = hours[0..<6].reduce(0, +) + hours[18..<24].reduce(0, +)
        let nightScore = totalHoursSec > 0 ? min(max(nightSec / totalHoursSec, 0.06), 0.94) : 0.5
        let avgSessionMin = report.averageSessionSeconds / 60.0
        let immersionScore = report.sessions > 0 ? min(max((avgSessionMin - 5.0) / 60.0, 0.10), 0.95) : 0.5
        let intensityScore = report.decibels.map { min(max(($0 - 52.0) / 34.0, 0.08), 0.96) } ?? 0.45
        let companionScore = min(max(report.insights.activeDayRatio, 0.08), 0.96)

        let cal = report.activeCalendar
        var wdDays = 0, weDays = 0, exactWdSec = 0.0, exactWeSec = 0.0
        for day in report.days where day.seconds > 0 {
            if (cal.component(.weekday, from: day.date) + 5) % 7 < 5 {
                wdDays += 1
                exactWdSec += day.seconds
            } else {
                weDays += 1
                exactWeSec += day.seconds
            }
        }
        let wdAvg = wdDays > 0 ? exactWdSec / Double(wdDays) : report.hoursByWeekday[0..<120].reduce(0, +) / 5.0
        let weAvg = weDays > 0 ? exactWeSec / Double(weDays) : report.hoursByWeekday[120..<168].reduce(0, +) / 2.0
        let weekendRatioVal: Double? = (wdAvg > 0 && weAvg > 0) ? (weAvg / wdAvg) : nil
        let weekendScore = (wdAvg + weAvg > 0) ? min(max(weAvg / (wdAvg + weAvg), 0.08), 0.92) : 0.5

        let activeDevs = report.deviceSummaries.values.filter { $0.seconds > 0 }
        let activeDevCount = activeDevs.count
        let devSum = activeDevs.reduce(0.0) { $0 + $1.seconds }
        let topDevShare = devSum > 0 ? (activeDevs.map(\.seconds).max() ?? 0) / devSum : 1.0
        let gearScore: Double = activeDevCount >= 2
            ? min(max(0.22 + (1.0 - topDevShare) * 1.45 + min(Double(activeDevCount - 1) * 0.12, 0.36), 0.12), 0.94)
            : 0.12

        let totalBucketCount = report.sessionBucketCounts.reduce(0, +)
        let briefCountShare = totalBucketCount > 0
            ? Double(report.sessionBucketCounts[SessionDurationBucket.brief.rawValue]) / Double(totalBucketCount) : 0

        let chosen: Archetype
        if let db = report.decibels, report.insights.activeDays >= 5, db < 62.0, report.loudShare < 0.005 { chosen = .velvetGuardian }
        else if let db = report.decibels, report.insights.activeDays >= 5, (db >= 79.0 || report.loudShare >= 0.25) { chosen = .stageIgniter }
        else if report.sessions >= 8, avgSessionMin >= 55.0 { chosen = .deepMarathoner }
        else if report.sessions >= 15, avgSessionMin <= 13.0, briefCountShare >= 0.58 { chosen = .sparkSnacker }
        else if activeDevCount >= 3, topDevShare < 0.68, report.insights.activeDays >= 10 { chosen = .gearCurator }
        else if let wr = weekendRatioVal, wdDays >= 5, weDays >= 3, wr >= 1.45 { chosen = .weekendEscapist }
        else if let wr = weekendRatioVal, wdDays >= 5, weDays >= 3, wr <= (1.0 / 1.45) { chosen = .weekdayDriver }
        else if report.insights.activeDays >= 30, activeDevCount == 1 || (activeDevCount >= 1 && topDevShare >= 0.95) { chosen = .monogamousEar }
        else if totalHoursSec > 0 && maxBlockShare < 0.34 && report.insights.activeDayRatio >= 0.55 { chosen = .allDayCompanion }
        else {
            chosen = switch peakBlock {
            case 0: ((report.decibels ?? 68) >= 74 || immersionScore >= 0.62) ? .midnightDreamer : .nightWanderer
            case 1: .dawnListener
            case 2: avgSessionMin >= 28 ? .afternoonArchitect : .commuteDrifter
            default: ((report.decibels ?? 68) < 70 && report.loudShare < 0.12) ? .duskPoet : .eveningResonator
            }
        }

        (archetype, title, motto, symbol, peakHour, decibels) = (chosen, chosen.localizedTitle, chosen.localizedMotto, chosen.symbol, peakHr, report.decibels)
        (longestSession, activeDayRatio, medianStartMinute, medianEndMinute) = (report.longest, report.insights.activeDayRatio, report.medianStartMinute, report.medianEndMinute)

        if let db = report.decibels {
            levelTag = switch db {
            case ..<65: reportLocalized("persona.level.quiet", value: "轻声细语")
            case 65..<75: reportLocalized("persona.level.balanced", value: "平衡声场")
            case 75..<80: reportLocalized("persona.level.rich", value: "充沛质感")
            default: reportLocalized("persona.level.high", value: "高能声压")
            }
        } else {
            levelTag = reportLocalized("persona.level.silent", value: "静谧无声")
        }

        let rhythmTrait = nightScore >= 0.52 ? reportLocalized("persona.pole.night", value: "夜行") : reportLocalized("persona.pole.day", value: "昼行")
        let focusTrait = immersionScore >= 0.52 ? reportLocalized("persona.pole.immersive", value: "沉浸") : reportLocalized("persona.pole.breezy", value: "随听")
        let volumeTrait = intensityScore >= 0.56 ? reportLocalized("persona.pole.vivid", value: "澎湃") : reportLocalized("persona.pole.gentle", value: "轻柔")
        code = "\(rhythmTrait) · \(focusTrait) · \(volumeTrait)"

        let blockTag = switch peakBlock {
        case 0: reportLocalized("persona.tag.midnight", value: "#深夜电台")
        case 1: reportLocalized("persona.tag.morning", value: "#早安电波")
        case 2: reportLocalized("persona.tag.dayflow", value: "#白日心流")
        default: reportLocalized("persona.tag.evening", value: "#晚风BGM")
        }
        var builtTags = [
            blockTag,
            immersionScore >= 0.58 ? reportLocalized("persona.tag.deep_dive", value: "#长时沉浸") : reportLocalized("persona.tag.quick_charge", value: "#碎片充能"),
            (report.loudShare < 0.01 && (report.decibels ?? 70) < 70) ? reportLocalized("persona.tag.soft_ears", value: "#克制音量")
                : (report.insights.activeDayRatio >= 0.65 ? reportLocalized("persona.tag.loyal", value: "#长情陪伴") : reportLocalized("persona.tag.free_spirit", value: "#随性拾音")),
        ]
        if activeDevCount >= 3 { builtTags.append(reportLocalized("persona.tag.multi_gear", value: "#多机流转")) }
        else if let wr = weekendRatioVal, wr >= 1.3 { builtTags.append(reportLocalized("persona.tag.weekend_party", value: "#周末放飞")) }
        else if let wr = weekendRatioVal, wr <= 0.77 { builtTags.append(reportLocalized("persona.tag.weekday_focus", value: "#工作日搭子")) }
        else if report.quietSafeStreak >= 14 { builtTags.append(reportLocalized("persona.tag.ear_care", value: "#护耳模范")) }
        tags = builtTags

        axes = [
            ("rhythm", "persona.pole.day", "昼行", "persona.pole.night", "夜行", nightScore),
            ("focus", "persona.pole.breezy", "随听", "persona.pole.immersive", "沉浸", immersionScore),
            ("volume", "persona.pole.gentle", "轻柔", "persona.pole.vivid", "澎湃", intensityScore),
            ("companionship", "persona.pole.casual", "偶遇", "persona.pole.loyal", "长情", companionScore),
            ("week", "persona.pole.weekday", "平日", "persona.pole.weekend", "周末", weekendScore),
            ("gear", "persona.pole.single_gear", "专一", "persona.pole.multi_gear", "多栖", gearScore),
        ].map { TraitAxis(id: $0.0, leftLabel: reportLocalized($0.1, value: $0.2), rightLabel: reportLocalized($0.3, value: $0.4), value: $0.5) }
        subtitle = "\(levelTag) · \(report.insights.activeDayRatio.formatted(.percent.precision(.fractionLength(0))))"
    }

    func narrative(duration: (Double) -> String) -> String {
        let hourStr = String(format: "%02d:00", peakHour), longestStr = longestSession > 0 ? duration(longestSession) : "—"
        if let db = decibels {
            let fmt = reportLocalized("persona.narrative_db_fmt", value: "%@ 是你最常戴上耳机的时刻。在 %@ 的声场里，最长一次连续沉浸了 %@。")
            return String(format: fmt, hourStr, "\(Int(db.rounded())) dB", longestStr)
        }
        let fmt = reportLocalized("persona.narrative_simple_fmt", value: "%@ 是你最常戴上耳机的时刻，最长一次连续沉浸了 %@。")
        return String(format: fmt, hourStr, longestStr)
    }
}

struct ListeningReport: Sendable, Codable {
    struct Session {
        var start, end: Date
        var seconds: Double
        var energy: Double = 0
    }

    var seconds = 0.0, countedSessionSeconds = 0.0, longest = 0.0, loudShare = 0.0, weeklySoundDose = 0.0
    var sessions = 0, longSessionCount60m = 0, lateNightDays = 0, quietSafeStreak = 0, currentSafeStreak = 0, longestRestStreak = 0, loudDaysCount = 0
    var longestSessionDate: Date?
    var decibels: Double?
    /// Always contains at least one calendar day bucket covering the resolved range even when `samples` is empty;
    /// check `hasListeningData` (`seconds > 0`) rather than `!days.isEmpty` to detect whether playback exists.
    var days: [ListeningDay] = []
    var hoursByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var energyByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var byVolume = VolumeBand.zeroDurations
    var sessionBucketCounts = SessionDurationBucket.zeroCounts
    var medianStartMinute, medianEndMinute: Int?
    var loudestDay, quietestDay: ListeningDay?
    var periodDelta: PeriodDelta?
    var insights = ListeningInsights(days: [])
    var deviceSummaries: [String: DeviceAcousticSummary] = [:]
    private var reportCalendar = Calendar.current
    private var weeks: [ListeningPeriod] = [], months: [ListeningPeriod] = [], years: [ListeningPeriod] = []

    var hasListeningData: Bool { seconds > 0 }
    var activeCalendar: Calendar { reportCalendar }
    var averageSessionSeconds: Double { sessions > 0 ? countedSessionSeconds / Double(sessions) : 0 }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case seconds, sessions, countedSessionSeconds, longest, longestSessionDate, decibels, loudShare
        case days, hoursByWeekday, energyByWeekday, byVolume, weeklySoundDose, sessionBucketCounts, longSessionCount60m
        case medianStartMinute, medianEndMinute, lateNightDays, quietSafeStreak, currentSafeStreak
        case longestRestStreak, loudDaysCount, loudestDay, quietestDay, periodDelta
        case insights, deviceSummaries, weeks, months, years
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        (seconds, sessions, countedSessionSeconds, longest) = (try c.decodeOr(.seconds, 0), try c.decodeOr(.sessions, 0), try c.decodeOr(.countedSessionSeconds, 0), try c.decodeOr(.longest, 0))
        (longestSessionDate, decibels, loudShare) = (try c.decodeIfPresent(Date.self, forKey: .longestSessionDate), try c.decodeIfPresent(Double.self, forKey: .decibels), try c.decodeOr(.loudShare, 0))
        (days, hoursByWeekday, energyByWeekday) = (try c.decodeOr(.days, []), try c.decodeOr(.hoursByWeekday, Array(repeating: 0.0, count: 7 * 24)), try c.decodeOr(.energyByWeekday, Array(repeating: 0.0, count: 7 * 24)))
        (byVolume, weeklySoundDose, sessionBucketCounts, longSessionCount60m) = (try c.decodeOr(.byVolume, VolumeBand.zeroDurations), try c.decodeOr(.weeklySoundDose, 0), try c.decodeOr(.sessionBucketCounts, SessionDurationBucket.zeroCounts), try c.decodeOr(.longSessionCount60m, 0))
        (medianStartMinute, medianEndMinute, lateNightDays) = (try c.decodeIfPresent(Int.self, forKey: .medianStartMinute), try c.decodeIfPresent(Int.self, forKey: .medianEndMinute), try c.decodeOr(.lateNightDays, 0))
        (quietSafeStreak, currentSafeStreak, longestRestStreak, loudDaysCount) = (try c.decodeOr(.quietSafeStreak, 0), try c.decodeOr(.currentSafeStreak, 0), try c.decodeOr(.longestRestStreak, 0), try c.decodeOr(.loudDaysCount, 0))
        (loudestDay, quietestDay, periodDelta) = (try c.decodeIfPresent(ListeningDay.self, forKey: .loudestDay), try c.decodeIfPresent(ListeningDay.self, forKey: .quietestDay), try c.decodeIfPresent(PeriodDelta.self, forKey: .periodDelta))
        (insights, deviceSummaries) = (try c.decodeOr(.insights, ListeningInsights(days: days)), try c.decodeOr(.deviceSummaries, [:]))
        (weeks, months, years) = (try c.decodeOr(.weeks, []), try c.decodeOr(.months, []), try c.decodeOr(.years, []))
    }

    func decibels(weekday: Int, hour: Int) -> Double? {
        let idx = weekday * 24 + hour
        guard hoursByWeekday.indices.contains(idx) else { return nil }
        return equivalentDecibels(energy: energyByWeekday[idx], seconds: hoursByWeekday[idx])
    }

    func hourDecibels(_ hour: Int) -> Double? {
        guard (0..<24).contains(hour) else { return nil }
        var sec = 0.0, eng = 0.0
        for day in 0..<7 {
            let idx = day * 24 + hour
            sec += hoursByWeekday[idx]
            eng += energyByWeekday[idx]
        }
        return equivalentDecibels(energy: eng, seconds: sec)
    }

    private static func window(_ range: ListeningRange, today: Date, calendar: Calendar,
                               firstRecord: Date?, custom: ClosedRange<Date>?) -> DateInterval? {
        let dayStart = calendar.startOfDay(for: today)
        let (start, last): (Date, Date) = switch range {
        case .all: (min(dayStart, calendar.startOfDay(for: firstRecord ?? dayStart)), dayStart)
        case .custom: (min(dayStart, calendar.startOfDay(for: custom?.lowerBound ?? dayStart)), min(dayStart, calendar.startOfDay(for: custom?.upperBound ?? dayStart)))
        default: (calendar.date(byAdding: .day, value: 1 - range.rawValue, to: dayStart) ?? dayStart, dayStart)
        }
        guard let end = calendar.dateInterval(of: .day, for: last)?.end, end > start else { return nil }
        return DateInterval(start: start, end: end)
    }
    static func dayBounds(_ range: ListeningRange, today: Date, calendar: Calendar,
                          firstRecord: Date? = nil, custom: ClosedRange<Date>? = nil) -> [Date] {
        guard let interval = window(range, today: today, calendar: calendar, firstRecord: firstRecord, custom: custom) else { return [] }
        var offsets = [interval.start], day = interval.start
        while day < interval.end {
            guard let next = calendar.dateInterval(of: .day, for: day)?.end, next > day, !Task.isCancelled else { return [] }
            offsets.append(next)
            day = next
        }
        return offsets
    }
    func periods(_ component: Calendar.Component) -> [ListeningPeriod] {
        switch component {
        case .weekOfYear: weeks
        case .month: months
        case .year: years
        default: periods(component, calendar: reportCalendar)
        }
    }

    func periods(_ component: Calendar.Component, calendar: Calendar) -> [ListeningPeriod] {
        var result: [ListeningPeriod] = [], end = Date.distantPast
        for day in days {
            if result.isEmpty || !(day.date < end) {
                guard let interval = calendar.dateInterval(of: component, for: day.date) else { continue }
                result.append(ListeningPeriod(date: interval.start))
                end = interval.end
            }
            let idx = result.count - 1
            result[idx].seconds += day.seconds
            result[idx].loudSeconds += day.loudShare * day.seconds
            if let level = day.decibels {
                result[idx].energy += pow(10, level / 10) * day.seconds
                result[idx].activeDays += 1
            }
        }
        return result
    }

    fileprivate struct SessionAccumulator {
        let retainSessions: Bool
        var current: Session?
        var allSessions: [Session] = []
        var allCount = 0, significantCount = 0
        var allSeconds = 0.0, significantSeconds = 0.0, longest = 0.0
        var longestDate: Date?
        var allBucketCounts = SessionDurationBucket.zeroCounts, sigBucketCounts = SessionDurationBucket.zeroCounts

        init(retainSessions: Bool = false) { self.retainSessions = retainSessions }

        mutating func finishCurrent() {
            guard let session = current else { return }
            if retainSessions { allSessions.append(session) }
            allCount += 1
            allSeconds += session.seconds
            let bucketIdx = SessionDurationBucket(seconds: session.seconds).rawValue
            allBucketCounts[bucketIdx] += 1
            if session.seconds >= 60 {
                significantCount += 1
                significantSeconds += session.seconds
                sigBucketCounts[bucketIdx] += 1
            }
            if session.seconds > longest {
                longest = session.seconds
                longestDate = session.start
            }
            current = nil
        }

        mutating func append(start: Date, end: Date, energy: Double = 0) {
            let added = end.timeIntervalSince(start)
            guard added > 0 else { return }
            if let active = current, start.timeIntervalSince(active.end) <= 180 {
                current = Session(start: active.start, end: max(active.end, end), seconds: active.seconds + added, energy: active.energy + energy)
            } else {
                finishCurrent()
                current = Session(start: start, end: end, seconds: added, energy: energy)
            }
        }

        var finalCount: Int { significantCount > 0 ? significantCount : allCount }
        var finalCountedSeconds: Double { significantCount > 0 ? significantSeconds : allSeconds }
        var finalBucketCounts: [Int] { significantCount > 0 ? sigBucketCounts : allBucketCounts }
        var finalSessions: [Session] { significantCount > 0 ? allSessions.filter { $0.seconds >= 60 } : allSessions }
        var longSessionCount60m: Int {
            let counts = finalBucketCounts
            return counts[SessionDurationBucket.deep.rawValue] + counts[SessionDurationBucket.marathon.rawValue]
        }
    }

    /// WHO / ITU weekly safe listening dose contribution (80 dB(A) for 40h/week = 1.0, +3 dB halves budget).
    static func soundDoseFraction(seconds: Double, decibels: Double) -> Double {
        let reference = weeklyReferenceSeconds(atDecibels: decibels)
        return (seconds > 0 && reference > 0) ? seconds / reference : 0
    }

    fileprivate static func weeklyReferenceSeconds(atDecibels decibels: Double) -> Double {
        guard decibels.isFinite else { return 0 }
        let reference = 40 * 3600 * pow(2.0, (80.0 - decibels) / 3.0)
        return reference.isFinite ? reference : 0
    }

    fileprivate typealias AcousticSegment = (start: Date, end: Date, decibels: Double)

    /// Converts start-sorted, clipped, valid samples into disjoint contiguous segments using max active dB(A).
    fileprivate static func resolveDisjointSegments(_ sortedClipped: [AcousticSegment]) -> [AcousticSegment] {
        guard !sortedClipped.isEmpty else { return [] }
        var result: [AcousticSegment] = []
        result.reserveCapacity(sortedClipped.count)
        var idx = 0, count = sortedClipped.count
        while idx < count {
            let first = sortedClipped[idx]
            var clusterEnd = first.end, j = idx + 1
            while j < count && sortedClipped[j].start < clusterEnd {
                clusterEnd = max(clusterEnd, sortedClipped[j].end)
                j += 1
            }
            if j == idx + 1 {
                result.append(first)
            } else {
                let uniquePoints = Array(Set(sortedClipped[idx..<j].flatMap { [$0.start, $0.end] })).sorted()
                for p in 0..<(uniquePoints.count - 1) {
                    let segStart = uniquePoints[p], segEnd = uniquePoints[p + 1]
                    guard segEnd > segStart else { continue }
                    var maxDB: Double?
                    for k in idx..<j {
                        let item = sortedClipped[k]
                        if item.start <= segStart && item.end >= segEnd { maxDB = maxDB.map { max($0, item.decibels) } ?? item.decibels }
                    }
                    if let db = maxDB {
                        if let last = result.last, last.end == segStart, last.decibels == db {
                            result[result.count - 1] = (last.start, segEnd, db)
                        } else {
                            result.append((segStart, segEnd, db))
                        }
                    }
                }
            }
            idx = j
        }
        return result
    }

    private static func summarizeDeviceSegments(_ segments: [AcousticSegment], offsets: [Date], calendar: Calendar) -> DeviceAcousticSummary {
        var summary = DeviceAcousticSummary(), sessionAcc = SessionAccumulator()
        var dayIndex = 0, lastActiveDay = -1
        for seg in segments {
            let added = seg.end.timeIntervalSince(seg.start)
            guard added > 0 else { continue }
            let segPower = pow(10, seg.decibels / 10)
            summary.seconds += added
            summary.energy += added * segPower
            if seg.decibels >= 80 { summary.loudSeconds += added }
            summary.soundDose += soundDoseFraction(seconds: added, decibels: seg.decibels)
            summary.byVolume[VolumeBand(seg.decibels).rawValue] += added
            if summary.firstDate == nil { summary.firstDate = seg.start }
            summary.lastDate = seg.end
            sessionAcc.append(start: seg.start, end: seg.end)

            if offsets.count > 1 {
                var cursor = seg.start
                while cursor < seg.end, dayIndex + 1 < offsets.count {
                    while dayIndex + 1 < offsets.count && !(cursor < offsets[dayIndex + 1]) { dayIndex += 1 }
                    guard dayIndex + 1 < offsets.count else { break }
                    if dayIndex != lastActiveDay {
                        summary.activeDays += 1
                        lastActiveDay = dayIndex
                    }
                    let dayStart = offsets[dayIndex], dayEnd = offsets[dayIndex + 1], dayStop = min(seg.end, dayEnd)
                    forEachHourSlice(start: cursor, end: dayStop, dayStart: dayStart, dayEnd: dayEnd, calendar: calendar) { hour, s, e, _ in
                        let dt = e.timeIntervalSince(s)
                        summary.hours[hour] += dt
                        summary.energyByHour[hour] += dt * segPower
                    }
                    cursor = dayStop
                }
            }
        }
        sessionAcc.finishCurrent()
        (summary.sessions, summary.countedSessionSeconds, summary.longestSession, summary.sessionBucketCounts) = (sessionAcc.finalCount, sessionAcc.finalCountedSeconds, sessionAcc.longest, sessionAcc.finalBucketCounts)
        return summary
    }

    static func deviceSeconds(_ samples: [ListeningSample], range: ListeningRange,
                              today: Date = .now, calendar: Calendar = .current,
                              custom: ClosedRange<Date>? = nil) -> [String: Double] {
        let first = range == .all ? samples.lazy.filter(isValid).map(\.start).min() : nil
        guard let interval = window(range, today: today, calendar: calendar, firstRecord: first, custom: custom) else { return [:] }
        var perDeviceEnds: [String: Date] = [:], totals: [String: Double] = [:]
        for (index, sample) in orderedSamples(samples, in: interval).enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return [:] }
            let start = max(sample.start, interval.start), end = min(sample.end, interval.end)
            let uncovered = max(start, perDeviceEnds[sample.device] ?? start)
            guard uncovered < end else { continue }
            totals[sample.device, default: 0] += end.timeIntervalSince(uncovered)
            perDeviceEnds[sample.device] = end
        }
        return totals
    }

    static func isValid(_ sample: ListeningSample) -> Bool {
        sample.end > sample.start && sample.start.timeIntervalSinceReferenceDate.isFinite
            && sample.end.timeIntervalSinceReferenceDate.isFinite && (0...200).contains(sample.decibels)
    }

    fileprivate static func orderedSamples(_ samples: [ListeningSample], in window: DateInterval) -> [ListeningSample] {
        var filtered: [ListeningSample] = []
        filtered.reserveCapacity(min(samples.count, 4096))
        var isSorted = true, previous: ListeningSample?
        for (index, sample) in samples.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return [] }
            guard sample.end > window.start && sample.start < window.end && isValid(sample) else { continue }
            if isSorted, let prev = previous,
               sample.start < prev.start || (sample.start == prev.start && (sample.end < prev.end || (sample.end == prev.end && sample.decibels > prev.decibels))) {
                isSorted = false
            }
            filtered.append(sample)
            previous = sample
        }
        return isSorted ? filtered : filtered.sorted { a, b in
            a.start != b.start ? a.start < b.start : (a.end != b.end ? a.end < b.end : a.decibels > b.decibels)
        }
    }

    private struct DayBucket {
        var seconds = 0.0, energy = 0.0, soundDose = 0.0
        var byVolume = VolumeBand.zeroDurations
        var firstMinute, lastMinute: Int?
        var hasLateNight = false
    }

    static func make(
        _ samples: [ListeningSample], range: ListeningRange, device: String,
        today: Date = .now, calendar: Calendar = .current, custom: ClosedRange<Date>? = nil
    ) -> Self {
        analyze(samples, range: range, device: device, today: today, calendar: calendar,
                custom: custom, includeAllDeviceSummaries: device == "all").report
    }

    static func analyze(
        _ samples: [ListeningSample], range: ListeningRange, device: String,
        today: Date = .now, calendar: Calendar = .current, custom: ClosedRange<Date>? = nil,
        includeAllDeviceSummaries: Bool = true
    ) -> (report: Self, devices: [String: Double]) {
        let filterFirstByDevice = (device != "all" && !includeAllDeviceSummaries)
        let first = range == .all ? samples.lazy.filter { isValid($0) && (!filterFirstByDevice || $0.device == device) }.map(\.start).min() : nil
        let offsets = dayBounds(range, today: today, calendar: calendar, firstRecord: first, custom: custom)
        guard let lower = offsets.first, let upper = offsets.last, upper > lower else { return (.init(), [:]) }
        let interval = DateInterval(start: lower, end: upper)
        let ordered = orderedSamples(samples, in: interval)
        if Task.isCancelled { return (.init(), [:]) }

        var perDeviceClipped: [String: [AcousticSegment]] = [:], targetClipped: [AcousticSegment] = []
        targetClipped.reserveCapacity(device == "all" ? ordered.count : min(ordered.count, 1024))
        for (index, sample) in ordered.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return (.init(), [:]) }
            let start = max(interval.start, sample.start), end = min(interval.end, sample.end)
            guard end > start else { continue }
            let clipped: AcousticSegment = (start, end, sample.decibels)
            if includeAllDeviceSummaries { perDeviceClipped[sample.device, default: []].append(clipped) }
            if device == "all" || sample.device == device { targetClipped.append(clipped) }
        }

        let targetSegments = resolveDisjointSegments(targetClipped)
        var buckets = Array(repeating: DayBucket(), count: offsets.count - 1)
        var report = Self(), energy = 0.0, loud = 0.0, sessionAcc = SessionAccumulator()
        var dayIndex = 0, weekday = (calendar.component(.weekday, from: offsets[0]) + 5) % 7

        for (index, seg) in targetSegments.enumerated() {
            if index.isMultiple(of: 512), Task.isCancelled { return (.init(), [:]) }
            var cursor = seg.start
            let added = seg.end.timeIntervalSince(seg.start), power = pow(10, seg.decibels / 10), band = VolumeBand(seg.decibels)
            while cursor < seg.end {
                if !(cursor < offsets[dayIndex + 1]) {
                    repeat { dayIndex += 1 } while !(cursor < offsets[dayIndex + 1])
                    weekday = (calendar.component(.weekday, from: offsets[dayIndex]) + 5) % 7
                }
                let dayStart = offsets[dayIndex], dayEnd = offsets[dayIndex + 1], dayStop = min(seg.end, dayEnd)
                forEachHourSlice(start: cursor, end: dayStop, dayStart: dayStart, dayEnd: dayEnd, calendar: calendar) { hour, sliceStart, sliceEnd, isStandard24h in
                    let seconds = sliceEnd.timeIntervalSince(sliceStart), slot = weekday * 24 + hour
                    buckets[dayIndex].seconds += seconds
                    buckets[dayIndex].energy += seconds * power
                    buckets[dayIndex].byVolume[band.rawValue] += seconds
                    buckets[dayIndex].soundDose += soundDoseFraction(seconds: seconds, decibels: seg.decibels)
                    if hour < 5 && seconds >= 1 { buckets[dayIndex].hasLateNight = true }
                    let lastInstant = max(sliceStart, Date(timeIntervalSinceReferenceDate: sliceEnd.timeIntervalSinceReferenceDate.nextDown))
                    let startMin = isStandard24h ? Int(sliceStart.timeIntervalSince(dayStart) / 60.0) : hour * 60 + calendar.component(.minute, from: sliceStart)
                    let endMin = isStandard24h ? Int(lastInstant.timeIntervalSince(dayStart) / 60.0) : hour * 60 + calendar.component(.minute, from: lastInstant)
                    if buckets[dayIndex].firstMinute == nil { buckets[dayIndex].firstMinute = startMin }
                    buckets[dayIndex].lastMinute = endMin
                    report.hoursByWeekday[slot] += seconds
                    report.energyByWeekday[slot] += seconds * power
                }
                cursor = dayStop
            }
            report.seconds += added
            energy += added * power
            if seg.decibels >= 80 { loud += added }
            report.byVolume[band.rawValue] += added
            sessionAcc.append(start: seg.start, end: seg.end)
        }
        sessionAcc.finishCurrent()

        var deviceTotals: [String: Double] = [:], deviceSummaries: [String: DeviceAcousticSummary] = [:]
        for (devID, devRows) in perDeviceClipped {
            if Task.isCancelled { return (.init(), [:]) }
            let summary = summarizeDeviceSegments(resolveDisjointSegments(devRows), offsets: offsets, calendar: calendar)
            if summary.seconds > 0 {
                deviceTotals[devID] = summary.seconds
                deviceSummaries[devID] = summary
            }
        }

        (report.sessions, report.countedSessionSeconds, report.longest, report.longestSessionDate) = (sessionAcc.finalCount, sessionAcc.finalCountedSeconds, sessionAcc.longest, sessionAcc.longestDate)
        (report.sessionBucketCounts, report.longSessionCount60m) = (sessionAcc.finalBucketCounts, sessionAcc.longSessionCount60m)
        (report.decibels, report.loudShare) = (equivalentDecibels(energy: energy, seconds: report.seconds), report.seconds > 0 ? loud / report.seconds : 0)
        report.days = zip(offsets, buckets).map { date, bucket in
            let dayLoud = loudSeconds(in: bucket.byVolume)
            return .init(
                date: date, seconds: bucket.seconds, decibels: equivalentDecibels(energy: bucket.energy, seconds: bucket.seconds),
                loudShare: bucket.seconds > 0 ? dayLoud / bucket.seconds : 0, byVolume: bucket.byVolume, soundDose: bucket.soundDose
            )
        }
        report.weeklySoundDose = report.days.suffix(7).reduce(0.0) { $0 + $1.soundDose }

        let allowTodayGrace = report.days.last.map { $0.date == calendar.startOfDay(for: today) } ?? false
        var startMinutes: [Int] = [], endMinutes: [Int] = []
        var lateNights = 0, loudDays = 0, safeRun = 0, maxSafeRun = 0, restRun = 0, maxRestRun = 0, seenFirstActive = false
        for (idx, bucket) in buckets.enumerated() {
            if bucket.seconds > 0 {
                seenFirstActive = true
                restRun = 0
                if let sm = bucket.firstMinute { startMinutes.append(sm) }
                if let em = bucket.lastMinute { endMinutes.append(em) }
                if bucket.hasLateNight { lateNights += 1 }
                if loudSeconds(in: bucket.byVolume) > 0 {
                    loudDays += 1
                    safeRun = 0
                } else {
                    safeRun += 1
                    maxSafeRun = max(maxSafeRun, safeRun)
                }
            } else {
                safeRun = 0
                if seenFirstActive && !(allowTodayGrace && idx == buckets.count - 1) {
                    restRun += 1
                    maxRestRun = max(maxRestRun, restRun)
                }
            }
        }
        var currentSafe = 0, safeCursor = buckets.count - 1
        if allowTodayGrace && safeCursor >= 0 && buckets[safeCursor].seconds == 0 { safeCursor -= 1 }
        while safeCursor >= 0, buckets[safeCursor].seconds > 0, loudSeconds(in: buckets[safeCursor].byVolume) <= 0 {
            currentSafe += 1
            safeCursor -= 1
        }
        startMinutes.sort()
        endMinutes.sort()
        (report.medianStartMinute, report.medianEndMinute) = (startMinutes.isEmpty ? nil : startMinutes[startMinutes.count / 2], endMinutes.isEmpty ? nil : endMinutes[endMinutes.count / 2])
        (report.lateNightDays, report.loudDaysCount, report.quietSafeStreak, report.currentSafeStreak, report.longestRestStreak) = (lateNights, loudDays, maxSafeRun, currentSafe, maxRestRun)

        let daysWithDb = report.days.filter { $0.seconds >= 60 && $0.decibels != nil }
        report.loudestDay = daysWithDb.max { ($0.decibels ?? -1) < ($1.decibels ?? -1) }
        report.quietestDay = daysWithDb.min { ($0.decibels ?? 999) < ($1.decibels ?? 999) }
        report.periodDelta = computePeriodDelta(
            samples: samples, range: range, device: device, currentInterval: interval,
            currentDays: report.days, currentSeconds: report.seconds, currentDecibels: report.decibels, calendar: calendar
        )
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

    private static func computePeriodDelta(
        samples: [ListeningSample], range: ListeningRange, device: String,
        currentInterval: DateInterval, currentDays: [ListeningDay],
        currentSeconds: Double, currentDecibels: Double?, calendar: Calendar
    ) -> PeriodDelta? {
        if range == .all {
            let totalCount = currentDays.count
            guard totalCount >= 14 else { return nil }
            let winDays = totalCount >= 60 ? 30 : max(7, totalCount / 2)
            let prevSlice = currentDays.dropLast(winDays).suffix(winDays)
            guard !prevSlice.isEmpty else { return nil }
            func aggregate(_ slice: ArraySlice<ListeningDay>) -> (Double, Double?) {
                var sec = 0.0, eng = 0.0
                for d in slice where d.seconds > 0 {
                    sec += d.seconds
                    if let db = d.decibels { eng += d.seconds * pow(10, db / 10) }
                }
                return (sec, equivalentDecibels(energy: eng, seconds: sec))
            }
            let (cSec, cDb) = aggregate(currentDays.suffix(winDays)), (pSec, pDb) = aggregate(prevSlice)
            guard pSec >= 60 else { return nil }
            return PeriodDelta(windowDays: winDays, currentSeconds: cSec, previousSeconds: pSec, currentDecibels: cDb, previousDecibels: pDb)
        }
        let dayCount = max(1, currentDays.count)
        guard let prevStart = calendar.date(byAdding: .day, value: -dayCount, to: currentInterval.start),
              prevStart < currentInterval.start else { return nil }
        let prevInterval = DateInterval(start: prevStart, end: currentInterval.start)
        let prevClipped = orderedSamples(samples, in: prevInterval).compactMap { s -> (start: Date, end: Date, decibels: Double)? in
            guard device == "all" || s.device == device else { return nil }
            let st = max(prevInterval.start, s.start), en = min(prevInterval.end, s.end)
            return en > st ? (st, en, s.decibels) : nil
        }
        var pSec = 0.0, pEng = 0.0
        for seg in resolveDisjointSegments(prevClipped) {
            let dur = seg.end.timeIntervalSince(seg.start)
            pSec += dur
            pEng += dur * pow(10, seg.decibels / 10)
        }
        guard pSec >= 60 else { return nil }
        return PeriodDelta(
            windowDays: dayCount, currentSeconds: currentSeconds, previousSeconds: pSec,
            currentDecibels: currentDecibels, previousDecibels: equivalentDecibels(energy: pEng, seconds: pSec)
        )
    }
}

// MARK: - Per-Day Headphone & Chronological Session Breakdown (Pure Logic, DST & Overlap Safe)

struct ListeningDaySession: Identifiable, Codable, Sendable, Equatable {
    let id, deviceID, deviceName: String
    let start, end: Date
    let seconds: Double
    let decibels: Double?
}

struct ListeningDayDeviceUsage: Identifiable, Codable, Sendable, Equatable {
    var id: String { deviceID }
    let deviceID, deviceName: String
    let seconds: Double
    let decibels: Double?
    let sessionCount: Int
    let firstStart, lastEnd: Date
}

struct ListeningDayBreakdown: Codable, Sendable, Equatable {
    let dayInterval: DateInterval
    let totalSeconds: Double
    let devices: [ListeningDayDeviceUsage]
    let sessions: [ListeningDaySession]
    let hourlySeconds: [Double]
    var hourlyDecibels: [Double?] = Array(repeating: nil, count: 24)
    var crossDeviceSessionCount: Int? = nil

    static func timelineGuideFractions(in day: DateInterval, calendar: Calendar) -> [Double] {
        [6, 12, 18].map { hour in
            let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day.start)
            guard day.duration > 0, let time, day.contains(time) else { return Double(hour) / 24 }
            return time.timeIntervalSince(day.start) / day.duration
        }
    }

    var deviceSumSeconds: Double { devices.reduce(0) { $0 + $1.seconds } }

    static func make(for date: Date, samples: [ListeningSample], calendar: Calendar = .current) -> ListeningDayBreakdown? {
        guard let dayInterval = calendar.dateInterval(of: .day, for: date), dayInterval.duration > 0 else { return nil }
        let ordered = ListeningReport.orderedSamples(samples, in: dayInterval)
        var allClipped: [ListeningReport.AcousticSegment] = []
        allClipped.reserveCapacity(ordered.count)
        var perDeviceClipped: [String: [ListeningReport.AcousticSegment]] = [:], deviceNames: [String: String] = [:]
        for sample in ordered {
            let start = max(dayInterval.start, sample.start), end = min(dayInterval.end, sample.end)
            guard end > start else { continue }
            let clipped: ListeningReport.AcousticSegment = (start, end, sample.decibels)
            allClipped.append(clipped)
            perDeviceClipped[sample.device, default: []].append(clipped)
            if deviceNames[sample.device]?.isEmpty ?? true { deviceNames[sample.device] = sample.name }
        }
        guard !allClipped.isEmpty else {
            return ListeningDayBreakdown(dayInterval: dayInterval, totalSeconds: 0, devices: [], sessions: [], hourlySeconds: Array(repeating: 0.0, count: 24))
        }

        var totalSeconds = 0.0, hourly = Array(repeating: 0.0, count: 24), hourlyEnergy = Array(repeating: 0.0, count: 24)
        var sessionCount = ListeningReport.SessionAccumulator()
        for seg in ListeningReport.resolveDisjointSegments(allClipped) {
            let dur = seg.end.timeIntervalSince(seg.start)
            guard dur > 0 else { continue }
            totalSeconds += dur
            let power = pow(10.0, seg.decibels / 10.0)
            forEachHourSlice(start: seg.start, end: seg.end, dayStart: dayInterval.start, dayEnd: dayInterval.end, calendar: calendar) { hour, s, e, _ in
                let dt = e.timeIntervalSince(s)
                if (0..<24).contains(hour) {
                    hourly[hour] += dt
                    hourlyEnergy[hour] += dt * power
                }
            }
            sessionCount.append(start: seg.start, end: seg.end)
        }
        sessionCount.finishCurrent()
        let hourlyDecibels = (0..<24).map { equivalentDecibels(energy: hourlyEnergy[$0], seconds: hourly[$0]) }

        var deviceUsages: [ListeningDayDeviceUsage] = [], allSessions: [ListeningDaySession] = []
        for (devID, rows) in perDeviceClipped {
            let devSegments = ListeningReport.resolveDisjointSegments(rows)
            guard let firstStart = devSegments.first?.start, let lastEnd = devSegments.last?.end else { continue }
            let fallbackName = deviceNames[devID] ?? ""
            var devSeconds = 0.0, devEnergy = 0.0, devAcc = ListeningReport.SessionAccumulator(retainSessions: true)
            for seg in devSegments {
                let added = seg.end.timeIntervalSince(seg.start)
                guard added > 0 else { continue }
                let segEnergy = added * pow(10, seg.decibels / 10)
                devSeconds += added
                devEnergy += segEnergy
                devAcc.append(start: seg.start, end: seg.end, energy: segEnergy)
            }
            devAcc.finishCurrent()
            guard devSeconds > 0 else { continue }
            let kept = devAcc.finalSessions
            allSessions.append(contentsOf: kept.enumerated().map { idx, sess in
                ListeningDaySession(
                    id: "\(devID)-\(Int(sess.start.timeIntervalSinceReferenceDate))-\(idx)",
                    deviceID: devID, deviceName: fallbackName, start: sess.start, end: sess.end,
                    seconds: sess.seconds, decibels: equivalentDecibels(energy: sess.energy, seconds: sess.seconds)
                )
            })
            deviceUsages.append(ListeningDayDeviceUsage(
                deviceID: devID, deviceName: fallbackName, seconds: devSeconds,
                decibels: equivalentDecibels(energy: devEnergy, seconds: devSeconds),
                sessionCount: kept.count, firstStart: firstStart, lastEnd: lastEnd
            ))
        }
        deviceUsages.sort { $0.seconds != $1.seconds ? $0.seconds > $1.seconds : $0.deviceID < $1.deviceID }
        allSessions.sort { a, b in a.start != b.start ? a.start < b.start : (a.end != b.end ? a.end < b.end : a.deviceID < b.deviceID) }
        return ListeningDayBreakdown(
            dayInterval: dayInterval, totalSeconds: totalSeconds, devices: deviceUsages, sessions: allSessions,
            hourlySeconds: hourly, hourlyDecibels: hourlyDecibels, crossDeviceSessionCount: sessionCount.finalCount
        )
    }
}

// MARK: - Today listening pace

enum PaceBaselineKind: String, Sendable, Equatable, Codable { case weekday, weekend, allActive, none }
enum PaceState: Sendable, Equatable { case quieter, steady, busier, noBaseline }

struct TodayPacePoint: Sendable, Equatable, Codable {
    let hourPosition, todayCumulativeSeconds, baselineCumulativeSeconds, baselineLowCumulativeSeconds, baselineHighCumulativeSeconds: Double

    func interpolated(to end: Self, at hour: Double) -> Self {
        let f = (hour - hourPosition) / (end.hourPosition - hourPosition)
        func lerp(_ a: Double, _ b: Double) -> Double { a + (b - a) * f }
        return Self(
            hourPosition: hour,
            todayCumulativeSeconds: lerp(todayCumulativeSeconds, end.todayCumulativeSeconds),
            baselineCumulativeSeconds: lerp(baselineCumulativeSeconds, end.baselineCumulativeSeconds),
            baselineLowCumulativeSeconds: lerp(baselineLowCumulativeSeconds, end.baselineLowCumulativeSeconds),
            baselineHighCumulativeSeconds: lerp(baselineHighCumulativeSeconds, end.baselineHighCumulativeSeconds)
        )
    }

    var deltaFromRangeSeconds: Double {
        if todayCumulativeSeconds > baselineHighCumulativeSeconds + 1e-6 { return todayCumulativeSeconds - baselineHighCumulativeSeconds }
        if todayCumulativeSeconds < baselineLowCumulativeSeconds - 1e-6 { return todayCumulativeSeconds - baselineLowCumulativeSeconds }
        return 0
    }
}

struct TodayPaceComparison: Sendable, Equatable, Codable {
    let date: Date
    private(set) var nowHourPosition: Double
    let baselineKind: PaceBaselineKind
    let baselineDaysCount: Int
    let baselineWeekendsCount: Int?
    let points: [TodayPacePoint]

    var nowPoint: TodayPacePoint { point(atHourPosition: nowHourPosition) }
    var todayElapsedSeconds: Double { nowPoint.todayCumulativeSeconds }
    var baselineAtNowSeconds: Double { nowPoint.baselineCumulativeSeconds }
    var baselineLowAtNowSeconds: Double { nowPoint.baselineLowCumulativeSeconds }
    var baselineHighAtNowSeconds: Double { nowPoint.baselineHighCumulativeSeconds }
    var baselineFullDaySeconds: Double { points.last?.baselineCumulativeSeconds ?? 0 }
    var baselineFullDayHighSeconds: Double { points.last?.baselineHighCumulativeSeconds ?? 0 }
    var deltaFromRangeSeconds: Double { nowPoint.deltaFromRangeSeconds }
    var state: PaceState {
        guard baselineKind != .none else { return .noBaseline }
        let delta = deltaFromRangeSeconds
        return delta > 0 ? .busier : (delta < 0 ? .quieter : .steady)
    }

    func point(atHourPosition x: Double) -> TodayPacePoint {
        guard let first = points.first, let last = points.last else {
            return TodayPacePoint(hourPosition: x, todayCumulativeSeconds: 0, baselineCumulativeSeconds: 0,
                                  baselineLowCumulativeSeconds: 0, baselineHighCumulativeSeconds: 0)
        }
        if x <= first.hourPosition { return first }
        if x >= last.hourPosition { return last }
        var lo = 0, hi = points.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if points[mid].hourPosition <= x { lo = mid } else { hi = mid }
        }
        return points[lo].interpolated(to: points[hi], at: x)
    }

    func todaySeconds(atHourPosition x: Double) -> Double? {
        x <= nowHourPosition ? point(atHourPosition: x).todayCumulativeSeconds : nil
    }

    func clockMinute(atHourPosition position: Double, calendar: Calendar) -> Int {
        let nominalMinute = Int((position * 60).rounded())
        guard let interval = calendar.dateInterval(of: .day, for: date), interval.duration != 86400,
              position >= 0, position < 24 else { return nominalMinute }
        let clock = PaceDayClock(interval: interval, calendar: calendar), hour = Int(position)
        guard clock.hourBoundaries[hour + 1].timeIntervalSince(clock.hourBoundaries[hour]) > 3600 else { return nominalMinute }
        let parts = calendar.dateComponents([.hour, .minute, .second], from: clock.cutoff(at: position))
        return (parts.hour ?? hour) * 60 + (parts.minute ?? 0) + ((parts.second ?? 0) >= 30 ? 1 : 0)
    }

    func advancing(to time: Date, calendar: Calendar) -> Self {
        guard !points.isEmpty, let interval = calendar.dateInterval(of: .day, for: date),
              interval.start <= time, time < interval.end else { return self }
        let position = PaceDayClock(interval: interval, calendar: calendar).hourPosition(of: time)
        guard position > nowHourPosition else { return self }
        var result = self
        result.nowHourPosition = position
        return result
    }

    static func empty(for date: Date) -> Self {
        Self(date: date, nowHourPosition: 0, baselineKind: .none, baselineDaysCount: 0, baselineWeekendsCount: nil, points: [])
    }

    static func make(now: Date, for day: Date? = nil, samples: [ListeningSample], calendar: Calendar = .current) -> Self {
        guard let today = calendar.dateInterval(of: .day, for: day ?? now),
              let start = calendar.date(byAdding: .day, value: -56, to: today.start) else { return .empty(for: day ?? now) }
        let nowPosition = PaceDayClock(interval: today, calendar: calendar).hourPosition(of: now)
        let window = DateInterval(start: start, end: today.end)
        let segments = ListeningReport.resolveDisjointSegments(
            ListeningReport.orderedSamples(samples, in: window).map {
                (start: max($0.start, window.start), end: min($0.end, window.end), decibels: $0.decibels)
            }
        )

        var intervalIndex = 0
        func timeline(for interval: DateInterval) -> PaceDayTimeline {
            var spans: [DateInterval] = []
            while intervalIndex < segments.count {
                let segment = segments[intervalIndex]
                guard segment.start < interval.end else { break }
                let s = max(interval.start, segment.start), e = min(interval.end, segment.end)
                if e > s {
                    if let last = spans.last, last.end == s { spans[spans.count - 1] = DateInterval(start: last.start, end: e) }
                    else { spans.append(DateInterval(start: s, end: e)) }
                }
                guard segment.end <= interval.end else { break }
                intervalIndex += 1
            }
            return PaceDayTimeline(clock: PaceDayClock(interval: interval, calendar: calendar), spans: spans)
        }

        let isWeekend = { (date: Date) in (calendar.component(.weekday, from: date) + 5) % 7 >= 5 }
        let todayIsWeekend = isWeekend(today.start)
        var history: [PaceDayTimeline] = [], cursor = start
        while cursor < today.start, let interval = calendar.dateInterval(of: .day, for: cursor), interval.end > cursor {
            if Task.isCancelled { return .empty(for: today.start) }
            let dayTimeline = timeline(for: interval)
            if dayTimeline.spans.reduce(0, { $0 + $1.duration }) >= 60 { history.append(dayTimeline) }
            cursor = interval.end
        }
        let matched = history.filter { isWeekend($0.clock.interval.start) == todayIsWeekend }
        let (referenceDays, kind): ([PaceDayTimeline], PaceBaselineKind) = matched.count >= 4
            ? (matched, todayIsWeekend ? .weekend : .weekday)
            : (history.count >= 2 ? (history, .allActive) : ([], .none))
        let weekendCount: Int? = kind == .weekend ? Set(referenceDays.map { day -> Date in
            let s = day.clock.interval.start
            guard calendar.component(.weekday, from: s) == 1, let sat = calendar.date(byAdding: .day, value: -1, to: s) else { return s }
            return calendar.startOfDay(for: sat)
        }).count : nil

        let todayTimeline = timeline(for: today)
        var positions = (0...1440).map { Double($0) / 60 } + [nowPosition]
        for day in referenceDays + [todayTimeline] {
            for span in day.spans {
                positions.append(day.clock.hourPosition(of: span.start))
                positions.append(day.clock.hourPosition(of: span.end))
            }
        }
        positions = Array(Set(positions)).sorted()
        let todayCumulative = todayTimeline.cumulativeSeconds(at: positions)
        let historyCumulative = referenceDays.map { $0.cumulativeSeconds(at: positions) }
        var sorted = Array(repeating: 0.0, count: historyCumulative.count)

        func quantile(_ p: Double) -> Double {
            guard !sorted.isEmpty else { return 0 }
            let index = p * Double(sorted.count - 1), lo = Int(index.rounded(.down)), hi = Int(index.rounded(.up))
            return sorted[lo] + (sorted[hi] - sorted[lo]) * (index - Double(lo))
        }

        var points: [TodayPacePoint] = []
        for i in positions.indices {
            for day in historyCumulative.indices { sorted[day] = historyCumulative[day][i] }
            sorted.sort()
            let point = TodayPacePoint(
                hourPosition: positions[i], todayCumulativeSeconds: todayCumulative[i],
                baselineCumulativeSeconds: quantile(0.5), baselineLowCumulativeSeconds: quantile(0.25), baselineHighCumulativeSeconds: quantile(0.75)
            )
            if points.count >= 2 {
                let middle = points[points.count - 1], interp = points[points.count - 2].interpolated(to: point, at: middle.hourPosition)
                if abs(interp.todayCumulativeSeconds - middle.todayCumulativeSeconds) < 1e-6,
                   abs(interp.baselineCumulativeSeconds - middle.baselineCumulativeSeconds) < 1e-6,
                   abs(interp.baselineLowCumulativeSeconds - middle.baselineLowCumulativeSeconds) < 1e-6,
                   abs(interp.baselineHighCumulativeSeconds - middle.baselineHighCumulativeSeconds) < 1e-6 {
                    points.removeLast()
                }
            }
            points.append(point)
        }
        return Self(date: today.start, nowHourPosition: nowPosition, baselineKind: kind,
                    baselineDaysCount: referenceDays.count, baselineWeekendsCount: weekendCount, points: points)
    }
}

private struct PaceDayClock {
    let interval: DateInterval
    let calendar: Calendar
    let hourBoundaries: [Date]

    init(interval: DateInterval, calendar: Calendar) {
        self.interval = interval
        self.calendar = calendar
        hourBoundaries = interval.duration == 86400 ? [] : [interval.start] + (1..<24).map { hour in
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: interval.start,
                          matchingPolicy: .nextTime, repeatedTimePolicy: .first) ?? interval.end
        } + [interval.end]
    }

    func cutoff(at position: Double) -> Date {
        if position <= 0 { return interval.start }
        if position >= 24 { return interval.end }
        if hourBoundaries.isEmpty { return interval.start.addingTimeInterval(position * 3600) }
        let hour = Int(position), start = hourBoundaries[hour], end = hourBoundaries[hour + 1]
        let fraction = position - Double(hour), duration = end.timeIntervalSince(start)
        return duration >= 3600 ? start.addingTimeInterval(fraction * duration) : max(start, end.addingTimeInterval((fraction - 1) * 3600))
    }

    func hourPosition(of time: Date) -> Double {
        if time <= interval.start { return 0 }
        if time >= interval.end { return 24 }
        if hourBoundaries.isEmpty { return time.timeIntervalSince(interval.start) / 3600 }
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: time)
        let hour = parts.hour ?? 0, start = hourBoundaries[hour], duration = hourBoundaries[hour + 1].timeIntervalSince(start)
        if duration > 3600 { return Double(hour) + time.timeIntervalSince(start) / duration }
        return Double(hour) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600 + Double(parts.nanosecond ?? 0) / 3_600_000_000_000
    }
}

private struct PaceDayTimeline {
    let clock: PaceDayClock
    let spans: [DateInterval]

    func cumulativeSeconds(at positions: [Double]) -> [Double] {
        var completed = 0.0, spanIndex = 0
        return positions.map { position in
            let cutoff = clock.cutoff(at: position)
            while spanIndex < spans.count, spans[spanIndex].end <= cutoff {
                completed += spans[spanIndex].duration
                spanIndex += 1
            }
            guard spanIndex < spans.count else { return completed }
            return completed + max(0, cutoff.timeIntervalSince(spans[spanIndex].start))
        }
    }
}

struct VolumeDeviceHygiene: Identifiable, Sendable, Equatable {
    let deviceID: String
    let seconds: Double
    let decibels: Double?
    let loudShare, soundDose: Double
    var id: String { deviceID }
    var safeShare: Double { max(0.0, 1.0 - loudShare) }
}

struct VolumeExposureSummary: Sendable, Equatable {
    let totalSeconds: Double
    let equivalentDB: Double?
    let weeklySoundDose, loudSeconds, safeSeconds, safeShare, loudShare: Double
    let bandSeconds, bandShares: [Double]
    let sessionBucketCounts: [Int]
    let longSessionCount60m, currentSafeStreak, quietSafeStreak, longestRestStreak, lateNightDays, loudDaysCount: Int
    let medianStartMinute, medianEndMinute: Int?
    let loudestDay, quietestDay: ListeningDay?
    let devicesByGentleness: [VolumeDeviceHygiene]

    static func weeklyAllowanceHours(atDecibels db: Double) -> Double { ListeningReport.weeklyReferenceSeconds(atDecibels: db) / 3600 }
    static func remainingWeeklyHours(atDecibels db: Double, consumedDose: Double) -> Double {
        weeklyAllowanceHours(atDecibels: db) * max(0.0, 1.0 - max(0.0, consumedDose))
    }

    init(report: ListeningReport) {
        let paddedBands = Array(report.byVolume.prefix(VolumeBand.allCases.count)) + Array(repeating: 0.0, count: max(0, VolumeBand.allCases.count - report.byVolume.count))
        (totalSeconds, equivalentDB, weeklySoundDose) = (report.seconds, report.decibels, report.weeklySoundDose)
        loudSeconds = min(report.seconds, max(0.0, report.seconds * report.loudShare))
        safeSeconds = max(0.0, report.seconds - loudSeconds)
        loudShare = report.seconds > 0 ? loudSeconds / report.seconds : 0
        safeShare = report.seconds > 0 ? max(0.0, 1.0 - loudShare) : 1.0
        (bandSeconds, bandShares) = (paddedBands, report.seconds > 0 ? paddedBands.map { $0 / report.seconds } : VolumeBand.zeroDurations)
        (sessionBucketCounts, longSessionCount60m) = (report.sessionBucketCounts, report.longSessionCount60m)
        (currentSafeStreak, quietSafeStreak, longestRestStreak) = (report.currentSafeStreak, report.quietSafeStreak, report.longestRestStreak)
        (medianStartMinute, medianEndMinute, lateNightDays) = (report.medianStartMinute, report.medianEndMinute, report.lateNightDays)
        (loudestDay, quietestDay, loudDaysCount) = (report.loudestDay, report.quietestDay, report.loudDaysCount)
        devicesByGentleness = report.deviceSummaries
            .filter { $0.value.seconds > 0 }
            .map { VolumeDeviceHygiene(deviceID: $0.key, seconds: $0.value.seconds, decibels: $0.value.decibels, loudShare: $0.value.loudShare, soundDose: $0.value.soundDose) }
            .sorted { a, b in
                let dbA = a.decibels ?? 999.0, dbB = b.decibels ?? 999.0
                if dbA != dbB { return dbA < dbB }
                if a.loudShare != b.loudShare { return a.loudShare < b.loudShare }
                return a.seconds != b.seconds ? a.seconds > b.seconds : a.deviceID < b.deviceID
            }
    }
}
