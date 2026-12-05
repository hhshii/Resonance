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
    var customAssetName: String? = nil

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

    func compactToolbarName(among all: [Headphones]) -> String {
        let baseName = localizedName
        let coreName = Self.stripTrailingParenthetical(baseName)
        guard !coreName.isEmpty, coreName != baseName else {
            return shortDisambiguatedName(among: all)
        }
        var sameCoreCount = 0
        for candidate in all {
            if Self.stripTrailingParenthetical(candidate.localizedName) == coreName {
                sameCoreCount += 1
                if sameCoreCount > 1 { break }
            }
        }
        if sameCoreCount <= 1 {
            return coreName
        }
        return shortDisambiguatedName(among: all)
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
        default:
            String(
                format: reportLocalized("range.days_fmt", value: "%d 天"),
                locale: reportActiveLocale,
                rawValue
            )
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
    case brief      // < 10 min
    case short      // 10 - <30 min
    case medium     // 30 - <60 min
    case deep       // 60 - <120 min
    case marathon   // >= 120 min

    static let zeroCounts = Array(repeating: 0, count: allCases.count)
    static let zeroDurations = Array(repeating: 0.0, count: allCases.count)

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
        if seconds < 600 { self = .brief }
        else if seconds < 1800 { self = .short }
        else if seconds < 3600 { self = .medium }
        else if seconds < 7200 { self = .deep }
        else { self = .marathon }
    }
}

struct PeriodDelta: Sendable, Equatable, Codable {
    let windowDays: Int
    let currentSeconds: Double
    let previousSeconds: Double
    let currentDecibels: Double?
    let previousDecibels: Double?

    var durationChangeRatio: Double? {
        guard previousSeconds >= 60 else { return nil }
        return (currentSeconds - previousSeconds) / previousSeconds
    }

    var decibelsChange: Double? {
        guard let curr = currentDecibels, let prev = previousDecibels else { return nil }
        return curr - prev
    }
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
    var soundDose = 0.0
    var activeDays = 0
    var sessions = 0
    var countedSessionSeconds = 0.0
    var longestSession = 0.0
    var hours = Array(repeating: 0.0, count: 24)
    var energyByHour = Array(repeating: 0.0, count: 24)
    var byVolume = VolumeBand.zeroDurations
    var sessionBucketCounts = SessionDurationBucket.zeroCounts
    var firstDate: Date?
    var lastDate: Date?

    var decibels: Double? { seconds > 0 && energy > 0 ? 10 * log10(energy / seconds) : nil }
    var loudShare: Double { seconds > 0 ? loudSeconds / seconds : 0 }
    var activeDayAverage: Double { activeDays > 0 ? seconds / Double(activeDays) : 0 }
    var averageSessionSeconds: Double { sessions > 0 ? countedSessionSeconds / Double(sessions) : 0 }

    func hourDecibels(_ hour: Int) -> Double? {
        guard hours.indices.contains(hour), energyByHour.indices.contains(hour) else { return nil }
        let sec = hours[hour]
        let eng = energyByHour[hour]
        return sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil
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
            seconds: try c.decodeIfPresent(Double.self, forKey: .seconds) ?? 0,
            energy: try c.decodeIfPresent(Double.self, forKey: .energy) ?? 0,
            loudSeconds: try c.decodeIfPresent(Double.self, forKey: .loudSeconds) ?? 0,
            soundDose: try c.decodeIfPresent(Double.self, forKey: .soundDose) ?? 0,
            activeDays: try c.decodeIfPresent(Int.self, forKey: .activeDays) ?? 0,
            sessions: try c.decodeIfPresent(Int.self, forKey: .sessions) ?? 0,
            countedSessionSeconds: try c.decodeIfPresent(Double.self, forKey: .countedSessionSeconds) ?? 0,
            longestSession: try c.decodeIfPresent(Double.self, forKey: .longestSession) ?? 0,
            hours: try c.decodeIfPresent([Double].self, forKey: .hours) ?? Array(repeating: 0.0, count: 24),
            energyByHour: try c.decodeIfPresent([Double].self, forKey: .energyByHour) ?? Array(repeating: 0.0, count: 24),
            byVolume: try c.decodeIfPresent([Double].self, forKey: .byVolume) ?? VolumeBand.zeroDurations,
            sessionBucketCounts: try c.decodeIfPresent([Int].self, forKey: .sessionBucketCounts) ?? SessionDurationBucket.zeroCounts,
            firstDate: try c.decodeIfPresent(Date.self, forKey: .firstDate),
            lastDate: try c.decodeIfPresent(Date.self, forKey: .lastDate)
        )
    }
}

struct AcousticPersona: Sendable, Equatable {
    enum Archetype: String, CaseIterable, Identifiable, Sendable, Equatable {
        case nightWanderer
        case midnightDreamer
        case dawnListener
        case commuteDrifter
        case afternoonArchitect
        case duskPoet
        case eveningResonator
        case allDayCompanion
        case velvetGuardian
        case stageIgniter
        case deepMarathoner
        case sparkSnacker
        case gearCurator
        case monogamousEar
        case weekendEscapist
        case weekdayDriver

        var id: String { rawValue }

        var localizedTitle: String {
            switch self {
            case .nightWanderer: reportLocalized("persona.arch.night_wanderer.title", value: "零点漫游者")
            case .midnightDreamer: reportLocalized("persona.arch.midnight_dreamer.title", value: "夜色造梦师")
            case .dawnListener: reportLocalized("persona.arch.dawn_listener.title", value: "晨光拾音人")
            case .commuteDrifter: reportLocalized("persona.arch.commute_drifter.title", value: "城市漫步客")
            case .afternoonArchitect: reportLocalized("persona.arch.afternoon_architect.title", value: "白日筑梦师")
            case .duskPoet: reportLocalized("persona.arch.dusk_poet.title", value: "黄昏留声机")
            case .eveningResonator: reportLocalized("persona.arch.evening_resonator.title", value: "暮色共鸣者")
            case .allDayCompanion: reportLocalized("persona.arch.all_day.title", value: "全天候声景师")
            case .velvetGuardian: reportLocalized("persona.arch.velvet_guardian.title", value: "静谧守耳人")
            case .stageIgniter: reportLocalized("persona.arch.stage_igniter.title", value: "声浪燃魂者")
            case .deepMarathoner: reportLocalized("persona.arch.deep_marathoner.title", value: "长频马拉松")
            case .sparkSnacker: reportLocalized("persona.arch.spark_snacker.title", value: "微光碎片客")
            case .gearCurator: reportLocalized("persona.arch.gear_curator.title", value: "多机声学控")
            case .monogamousEar: reportLocalized("persona.arch.monogamous_ear.title", value: "一机伴长情")
            case .weekendEscapist: reportLocalized("persona.arch.weekend_escapist.title", value: "周末沉浸家")
            case .weekdayDriver: reportLocalized("persona.arch.weekday_driver.title", value: "工作日充能手")
            }
        }

        var localizedMotto: String {
            switch self {
            case .nightWanderer: reportLocalized("persona.arch.night_wanderer.motto", value: "世界安静下来时，你的声场才刚刚亮起")
            case .midnightDreamer: reportLocalized("persona.arch.midnight_dreamer.motto", value: "在午夜的声浪里，把情绪调到刚刚好的频率")
            case .dawnListener: reportLocalized("persona.arch.dawn_listener.motto", value: "戴上耳机的那一刻，新的一天才算正式开场")
            case .commuteDrifter: reportLocalized("persona.arch.commute_drifter.motto", value: "把每一次穿梭与间隙，都剪辑成专属配乐")
            case .afternoonArchitect: reportLocalized("persona.arch.afternoon_architect.motto", value: "一段足够长的声音，能为你隔出整片心流结界")
            case .duskPoet: reportLocalized("persona.arch.dusk_poet.motto", value: "不急不躁，用温和的音量接住每个傍晚")
            case .eveningResonator: reportLocalized("persona.arch.evening_resonator.motto", value: "晚风与旋律同频，是最治愈的日常仪式")
            case .allDayCompanion: reportLocalized("persona.arch.all_day.motto", value: "从早到晚都有声波作伴，耳机早已长在生活里")
            case .velvetGuardian: reportLocalized("persona.arch.velvet_guardian.motto", value: "把分贝留给克制与细节，温柔善待每一次聆听")
            case .stageIgniter: reportLocalized("persona.arch.stage_igniter.motto", value: "偏爱饱满炽热的声压，让每段旋律都有现场感")
            case .deepMarathoner: reportLocalized("persona.arch.deep_marathoner.motto", value: "一旦按下播放，便是一场酣畅淋漓的长时远航")
            case .sparkSnacker: reportLocalized("persona.arch.spark_snacker.motto", value: "见缝插针地捕捉灵感，几分钟也能点亮片刻")
            case .gearCurator: reportLocalized("persona.arch.gear_curator.motto", value: "不同场景配不同声场，每副耳机各有舞台")
            case .monogamousEar: reportLocalized("persona.arch.monogamous_ear.motto", value: "认准最合耳的那一副，便一路长情陪伴到底")
            case .weekendEscapist: reportLocalized("persona.arch.weekend_escapist.motto", value: "平日克制留白，周末才把整片声音海洋打开")
            case .weekdayDriver: reportLocalized("persona.arch.weekday_driver.motto", value: "耳机是工作日最好的效率引擎与专注结界")
            }
        }

        var localizedHint: String {
            switch self {
            case .nightWanderer: reportLocalized("persona.arch.night_wanderer.hint", value: "凌晨 00–06 点最活跃，且音量温和克制")
            case .midnightDreamer: reportLocalized("persona.arch.midnight_dreamer.hint", value: "凌晨 00–06 点最活跃，且单次沉浸或声压偏高")
            case .dawnListener: reportLocalized("persona.arch.dawn_listener.hint", value: "清晨 06–12 点最常佩戴耳机")
            case .commuteDrifter: reportLocalized("persona.arch.commute_drifter.hint", value: "午后 12–18 点最活跃，单次轻听为主")
            case .afternoonArchitect: reportLocalized("persona.arch.afternoon_architect.hint", value: "午后 12–18 点最活跃，单次平均达 28 分钟以上")
            case .duskPoet: reportLocalized("persona.arch.dusk_poet.hint", value: "傍晚 18–24 点最活跃，且全程音量轻柔")
            case .eveningResonator: reportLocalized("persona.arch.evening_resonator.hint", value: "傍晚 18–24 点最活跃，声场充沛")
            case .allDayCompanion: reportLocalized("persona.arch.all_day.hint", value: "全天四个时段均衡分布，且高频使用")
            case .velvetGuardian: reportLocalized("persona.arch.velvet_guardian.hint", value: "等效音量低于 62 dB 且几乎零高音量片段")
            case .stageIgniter: reportLocalized("persona.arch.stage_igniter.hint", value: "等效音量达 79 dB 以上或高音量占比较高")
            case .deepMarathoner: reportLocalized("persona.arch.deep_marathoner.hint", value: "单次平均时长达 55 分钟以上的深度心流听众")
            case .sparkSnacker: reportLocalized("persona.arch.spark_snacker.hint", value: "短时碎片片段占比高且高频次开启播放")
            case .gearCurator: reportLocalized("persona.arch.gear_curator.hint", value: "同时活跃使用 3 副及以上耳机，多设备轮换")
            case .monogamousEar: reportLocalized("persona.arch.monogamous_ear.hint", value: "长期使用且 95% 以上时长献给同一副主力耳机")
            case .weekendEscapist: reportLocalized("persona.arch.weekend_escapist.hint", value: "周末活跃日均时长明显高于工作日（≥1.45×）")
            case .weekdayDriver: reportLocalized("persona.arch.weekday_driver.hint", value: "工作日活跃日均时长明显高于周末（≥1.45×）")
            }
        }

        var symbol: String {
            switch self {
            case .nightWanderer: "moon.stars.fill"
            case .midnightDreamer: "sparkles"
            case .dawnListener: "sunrise.fill"
            case .commuteDrifter: "figure.walk"
            case .afternoonArchitect: "sun.max.fill"
            case .duskPoet: "sunset.fill"
            case .eveningResonator: "waveform.badge.magnifyingglass"
            case .allDayCompanion: "infinity"
            case .velvetGuardian: "ear.badge.checkmark"
            case .stageIgniter: "flame.fill"
            case .deepMarathoner: "hourglass"
            case .sparkSnacker: "bolt.horizontal.fill"
            case .gearCurator: "airpodspro"
            case .monogamousEar: "heart.fill"
            case .weekendEscapist: "beach.umbrella.fill"
            case .weekdayDriver: "briefcase.fill"
            }
        }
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
    let activeDeviceCount: Int
    let weekendRatio: Double?
    let medianStartMinute: Int?
    let medianEndMinute: Int?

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

        // Bipolar axis 1: Chronotype (Day 06-17 vs Night 18-05)
        let nightSec = hours[0..<6].reduce(0, +) + hours[18..<24].reduce(0, +)
        let nightScore = totalHoursSec > 0 ? min(max(nightSec / totalHoursSec, 0.06), 0.94) : 0.5

        // Bipolar axis 2: Immersion (Average session length: 8m -> 0.10, 65m+ -> 0.95)
        let avgSessionMin = report.averageSessionSeconds / 60.0
        let immersionScore = report.sessions > 0
            ? min(max((avgSessionMin - 5.0) / 60.0, 0.10), 0.95)
            : 0.5

        // Bipolar axis 3: Acoustic Intensity (dB: 54 dB -> 0.08, 86 dB -> 0.96)
        let intensityScore: Double = {
            guard let db = report.decibels else { return 0.45 }
            return min(max((db - 52.0) / 34.0, 0.08), 0.96)
        }()

        // Bipolar axis 4: Companionship (Active day ratio)
        let companionScore = min(max(report.insights.activeDayRatio, 0.08), 0.96)

        // Bipolar axis 5: Weekly Rhythm (Weekday avg vs Weekend avg)
        var wdSec = 0.0, wdDays = 0, weSec = 0.0, weDays = 0
        for d in 0..<7 {
            let base = d * 24
            let dayTotal = report.hoursByWeekday[base..<(base + 24)].reduce(0, +)
            if d < 5 { wdSec += dayTotal } else { weSec += dayTotal }
        }
        // Compute active weekday/weekend averages accurately from per-day array when available
        var exactWdSec = 0.0, exactWeSec = 0.0
        let cal = report.activeCalendar
        for day in report.days where day.seconds > 0 {
            let wd = (cal.component(.weekday, from: day.date) + 5) % 7
            if wd < 5 {
                wdDays += 1
                exactWdSec += day.seconds
            } else {
                weDays += 1
                exactWeSec += day.seconds
            }
        }
        let wdAvg = wdDays > 0 ? exactWdSec / Double(wdDays) : wdSec / 5.0
        let weAvg = weDays > 0 ? exactWeSec / Double(weDays) : weSec / 2.0
        let weekendRatioVal: Double? = (wdAvg > 0 && weAvg > 0) ? (weAvg / wdAvg) : nil
        let weekendScore: Double = {
            guard wdAvg + weAvg > 0 else { return 0.5 }
            return min(max(weAvg / (wdAvg + weAvg), 0.08), 0.92)
        }()

        // Bipolar axis 6: Hardware Versatility (Dedicated single device vs Multi-gear rotation)
        let activeDevs = report.deviceSummaries.values.filter { $0.seconds > 0 }
        let activeDevCount = activeDevs.count
        let devSum = activeDevs.reduce(0.0) { $0 + $1.seconds }
        let topDevShare = devSum > 0 ? (activeDevs.map(\.seconds).max() ?? 0) / devSum : 1.0
        let gearScore: Double = {
            guard activeDevCount >= 2 else { return 0.12 }
            let diversity = (1.0 - topDevShare) * 1.45 + min(Double(activeDevCount - 1) * 0.12, 0.36)
            return min(max(0.22 + diversity, 0.12), 0.94)
        }()

        // Session fragmentation ratio (<10 min share of session count)
        let totalBucketCount = report.sessionBucketCounts.reduce(0, +)
        let briefCountShare = totalBucketCount > 0
            ? Double(report.sessionBucketCounts[SessionDurationBucket.brief.rawValue]) / Double(totalBucketCount)
            : 0

        // Multi-dimensional archetype selection (distinctive behavioural signatures take priority, then circadian baseline)
        let chosen: Archetype
        if let db = report.decibels, report.insights.activeDays >= 5, db < 62.0, report.loudShare < 0.005 {
            chosen = .velvetGuardian
        } else if let db = report.decibels, report.insights.activeDays >= 5, (db >= 79.0 || report.loudShare >= 0.25) {
            chosen = .stageIgniter
        } else if report.sessions >= 8, avgSessionMin >= 55.0 {
            chosen = .deepMarathoner
        } else if report.sessions >= 15, avgSessionMin <= 13.0, briefCountShare >= 0.58 {
            chosen = .sparkSnacker
        } else if activeDevCount >= 3, topDevShare < 0.68, report.insights.activeDays >= 10 {
            chosen = .gearCurator
        } else if let wr = weekendRatioVal, wdDays >= 5, weDays >= 3, wr >= 1.45 {
            chosen = .weekendEscapist
        } else if let wr = weekendRatioVal, wdDays >= 5, weDays >= 3, wr <= (1.0 / 1.45) {
            chosen = .weekdayDriver
        } else if report.insights.activeDays >= 30, activeDevCount == 1 || (activeDevCount >= 1 && topDevShare >= 0.95) {
            chosen = .monogamousEar
        } else if totalHoursSec > 0 && maxBlockShare < 0.34 && report.insights.activeDayRatio >= 0.55 {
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
        self.title = chosen.localizedTitle
        self.motto = chosen.localizedMotto
        self.symbol = chosen.symbol
        self.peakHour = peakHr
        self.decibels = report.decibels
        self.longestSession = report.longest
        self.activeDayRatio = report.insights.activeDayRatio
        self.activeDeviceCount = activeDevCount
        self.weekendRatio = weekendRatioVal
        self.medianStartMinute = report.medianStartMinute
        self.medianEndMinute = report.medianEndMinute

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

        // Concise 3-trait code badge (e.g. "夜行 · 沉浸 · 轻柔")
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

        // 4 rich data-derived #hashtags across circadian, session, volume/ear-care, and weekly/hardware dimensions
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
        if report.loudShare < 0.01 && (report.decibels ?? 70) < 70 {
            builtTags.append(reportLocalized("persona.tag.soft_ears", value: "#克制音量"))
        } else if report.insights.activeDayRatio >= 0.65 {
            builtTags.append(reportLocalized("persona.tag.loyal", value: "#长情陪伴"))
        } else {
            builtTags.append(reportLocalized("persona.tag.free_spirit", value: "#随性拾音"))
        }
        if activeDevCount >= 3 {
            builtTags.append(reportLocalized("persona.tag.multi_gear", value: "#多机流转"))
        } else if let wr = weekendRatioVal, wr >= 1.3 {
            builtTags.append(reportLocalized("persona.tag.weekend_party", value: "#周末放飞"))
        } else if let wr = weekendRatioVal, wr <= 0.77 {
            builtTags.append(reportLocalized("persona.tag.weekday_focus", value: "#工作日搭子"))
        } else if report.quietSafeStreak >= 14 {
            builtTags.append(reportLocalized("persona.tag.ear_care", value: "#护耳模范"))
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
            TraitAxis(
                id: "week",
                leftLabel: reportLocalized("persona.pole.weekday", value: "平日"),
                rightLabel: reportLocalized("persona.pole.weekend", value: "周末"),
                value: weekendScore
            ),
            TraitAxis(
                id: "gear",
                leftLabel: reportLocalized("persona.pole.single_gear", value: "专一"),
                rightLabel: reportLocalized("persona.pole.multi_gear", value: "多栖"),
                value: gearScore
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
    /// Always contains at least one calendar day bucket covering the resolved range even when `samples` is empty;
    /// check `hasListeningData` (`seconds > 0`) rather than `!days.isEmpty` to detect whether playback exists.
    var days: [ListeningDay] = []
    var hoursByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var hasListeningData: Bool { seconds > 0 }
    var energyByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var loudByWeekday = Array(repeating: 0.0, count: 7 * 24)
    var byVolume = VolumeBand.zeroDurations
    var weeklySoundDose = 0.0
    var sessionBucketCounts = SessionDurationBucket.zeroCounts
    var sessionBucketSeconds = SessionDurationBucket.zeroDurations
    var longSessionCount60m = 0
    var medianStartMinute: Int? = nil
    var medianEndMinute: Int? = nil
    var lateNightDays = 0
    var quietSafeStreak = 0
    var currentSafeStreak = 0
    var longestRestStreak = 0
    var loudDaysCount = 0
    var loudestDay: ListeningDay? = nil
    var quietestDay: ListeningDay? = nil
    var periodDelta: PeriodDelta? = nil
    var insights = ListeningInsights(days: [])
    var deviceSummaries: [String: DeviceAcousticSummary] = [:]
    private var reportCalendar = Calendar.current
    private var weeks: [ListeningPeriod] = []
    private var months: [ListeningPeriod] = []
    private var years: [ListeningPeriod] = []

    var activeCalendar: Calendar { reportCalendar }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case seconds, sessions, countedSessionSeconds, longest, longestSessionDate, decibels, loudShare
        case days, hoursByWeekday, energyByWeekday, loudByWeekday, byVolume
        case weeklySoundDose, sessionBucketCounts, sessionBucketSeconds, longSessionCount60m
        case medianStartMinute, medianEndMinute, lateNightDays, quietSafeStreak, currentSafeStreak
        case longestRestStreak, loudDaysCount, loudestDay, quietestDay, periodDelta
        case insights, deviceSummaries, weeks, months, years
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seconds = try c.decodeIfPresent(Double.self, forKey: .seconds) ?? 0
        sessions = try c.decodeIfPresent(Int.self, forKey: .sessions) ?? 0
        countedSessionSeconds = try c.decodeIfPresent(Double.self, forKey: .countedSessionSeconds) ?? 0
        longest = try c.decodeIfPresent(Double.self, forKey: .longest) ?? 0
        longestSessionDate = try c.decodeIfPresent(Date.self, forKey: .longestSessionDate)
        decibels = try c.decodeIfPresent(Double.self, forKey: .decibels)
        loudShare = try c.decodeIfPresent(Double.self, forKey: .loudShare) ?? 0
        days = try c.decodeIfPresent([ListeningDay].self, forKey: .days) ?? []
        hoursByWeekday = try c.decodeIfPresent([Double].self, forKey: .hoursByWeekday) ?? Array(repeating: 0.0, count: 7 * 24)
        energyByWeekday = try c.decodeIfPresent([Double].self, forKey: .energyByWeekday) ?? Array(repeating: 0.0, count: 7 * 24)
        loudByWeekday = try c.decodeIfPresent([Double].self, forKey: .loudByWeekday) ?? Array(repeating: 0.0, count: 7 * 24)
        byVolume = try c.decodeIfPresent([Double].self, forKey: .byVolume) ?? VolumeBand.zeroDurations
        weeklySoundDose = try c.decodeIfPresent(Double.self, forKey: .weeklySoundDose) ?? 0
        sessionBucketCounts = try c.decodeIfPresent([Int].self, forKey: .sessionBucketCounts) ?? SessionDurationBucket.zeroCounts
        sessionBucketSeconds = try c.decodeIfPresent([Double].self, forKey: .sessionBucketSeconds) ?? SessionDurationBucket.zeroDurations
        longSessionCount60m = try c.decodeIfPresent(Int.self, forKey: .longSessionCount60m) ?? 0
        medianStartMinute = try c.decodeIfPresent(Int.self, forKey: .medianStartMinute)
        medianEndMinute = try c.decodeIfPresent(Int.self, forKey: .medianEndMinute)
        lateNightDays = try c.decodeIfPresent(Int.self, forKey: .lateNightDays) ?? 0
        quietSafeStreak = try c.decodeIfPresent(Int.self, forKey: .quietSafeStreak) ?? 0
        currentSafeStreak = try c.decodeIfPresent(Int.self, forKey: .currentSafeStreak) ?? 0
        longestRestStreak = try c.decodeIfPresent(Int.self, forKey: .longestRestStreak) ?? 0
        loudDaysCount = try c.decodeIfPresent(Int.self, forKey: .loudDaysCount) ?? 0
        loudestDay = try c.decodeIfPresent(ListeningDay.self, forKey: .loudestDay)
        quietestDay = try c.decodeIfPresent(ListeningDay.self, forKey: .quietestDay)
        periodDelta = try c.decodeIfPresent(PeriodDelta.self, forKey: .periodDelta)
        insights = try c.decodeIfPresent(ListeningInsights.self, forKey: .insights) ?? ListeningInsights(days: days)
        deviceSummaries = try c.decodeIfPresent([String: DeviceAcousticSummary].self, forKey: .deviceSummaries) ?? [:]
        weeks = try c.decodeIfPresent([ListeningPeriod].self, forKey: .weeks) ?? []
        months = try c.decodeIfPresent([ListeningPeriod].self, forKey: .months) ?? []
        years = try c.decodeIfPresent([ListeningPeriod].self, forKey: .years) ?? []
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

    fileprivate struct SessionAccumulator {
        var current: Session?
        var allCount = 0
        var allSeconds = 0.0
        var significantCount = 0
        var significantSeconds = 0.0
        var longest = 0.0
        var longestDate: Date?
        var allBucketCounts = SessionDurationBucket.zeroCounts
        var allBucketSeconds = SessionDurationBucket.zeroDurations
        var sigBucketCounts = SessionDurationBucket.zeroCounts
        var sigBucketSeconds = SessionDurationBucket.zeroDurations

        mutating func finishCurrent() {
            guard let session = current else { return }
            allCount += 1
            allSeconds += session.seconds
            let bucketIdx = SessionDurationBucket(seconds: session.seconds).rawValue
            allBucketCounts[bucketIdx] += 1
            allBucketSeconds[bucketIdx] += session.seconds
            if session.seconds >= 60 {
                significantCount += 1
                significantSeconds += session.seconds
                sigBucketCounts[bucketIdx] += 1
                sigBucketSeconds[bucketIdx] += session.seconds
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

        var finalBucketCounts: [Int] {
            significantCount > 0 ? sigBucketCounts : allBucketCounts
        }

        var finalBucketSeconds: [Double] {
            significantCount > 0 ? sigBucketSeconds : allBucketSeconds
        }

        var longSessionCount60m: Int {
            let counts = finalBucketCounts
            return counts[SessionDurationBucket.deep.rawValue] + counts[SessionDurationBucket.marathon.rawValue]
        }
    }

    /// WHO / ITU weekly safe listening dose contribution (fraction of 1.0 = 100% weekly reference budget):
    /// 80 dB(A) for 40 hours/week = 1.0, halving allowed duration for every +3 dB(A).
    static func soundDoseFraction(seconds: Double, decibels: Double) -> Double {
        let reference = weeklyReferenceSeconds(atDecibels: decibels)
        guard seconds > 0, reference > 0 else { return 0 }
        return seconds / reference
    }

    fileprivate static func weeklyReferenceSeconds(atDecibels decibels: Double) -> Double {
        guard decibels.isFinite else { return 0 }
        let reference = 40 * 3600 * pow(2.0, (80.0 - decibels) / 3.0)
        return reference.isFinite ? reference : 0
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
                    let dt = stop.timeIntervalSince(cursor)
                    summary.hours[hour] += dt
                    summary.energyByHour[hour] += dt * segPower
                    cursor = stop
                }
            }
        }
        sessionAcc.finishCurrent()
        summary.sessions = sessionAcc.finalCount
        summary.countedSessionSeconds = sessionAcc.finalCountedSeconds
        summary.longestSession = sessionAcc.longest
        summary.sessionBucketCounts = sessionAcc.finalBucketCounts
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
        for (index, sample) in orderedSamples(samples, in: interval).enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return [:] }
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

        for (index, sample) in samples.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return [] }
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
        var soundDose = 0.0
        var hours = Array(repeating: 0.0, count: 24)
        var firstMinute: Int? = nil
        var lastMinute: Int? = nil
        var hasLateNight = false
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
                buckets[dayIndex].soundDose += soundDoseFraction(seconds: seconds, decibels: seg.decibels)
                buckets[dayIndex].hours[hour] += seconds
                if hour < 5 && seconds >= 1 {
                    buckets[dayIndex].hasLateNight = true
                }
                let startMin: Int
                let endMin: Int
                let lastInstant = max(cursor, Date(timeIntervalSinceReferenceDate: stop.timeIntervalSinceReferenceDate.nextDown))
                if dayEnd.timeIntervalSince(dayStart) == 86400 {
                    startMin = Int(cursor.timeIntervalSince(dayStart) / 60.0)
                    endMin = Int(lastInstant.timeIntervalSince(dayStart) / 60.0)
                } else {
                    startMin = hour * 60 + calendar.component(.minute, from: cursor)
                    endMin = hour * 60 + calendar.component(.minute, from: lastInstant)
                }
                if buckets[dayIndex].firstMinute == nil { buckets[dayIndex].firstMinute = startMin }
                buckets[dayIndex].lastMinute = endMin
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
        report.sessionBucketCounts = sessionAcc.finalBucketCounts
        report.sessionBucketSeconds = sessionAcc.finalBucketSeconds
        report.longSessionCount60m = sessionAcc.longSessionCount60m
        report.decibels = report.seconds > 0 && energy > 0 ? 10 * log10(energy / report.seconds) : nil
        report.loudShare = report.seconds > 0 ? loud / report.seconds : 0
        report.days = zip(offsets, buckets).map { date, bucket in
            let loud = bucket.byVolume[VolumeBand.loud.rawValue] + bucket.byVolume[VolumeBand.veryLoud.rawValue]
            return .init(date: date, seconds: bucket.seconds,
                         decibels: bucket.seconds > 0 && bucket.energy > 0 ? 10 * log10(bucket.energy / bucket.seconds) : nil,
                         loudShare: bucket.seconds > 0 ? loud / bucket.seconds : 0,
                         byVolume: bucket.byVolume,
                         soundDose: bucket.soundDose)
        }
        report.weeklySoundDose = report.days.suffix(7).reduce(0.0) { $0 + $1.soundDose }

        // Circadian clock times and consecutive calendar-day runs.
        let todayStart = calendar.startOfDay(for: today)
        let allowTodayGrace = report.days.last.map { $0.date == todayStart } ?? false
        var startMinutes: [Int] = []
        var endMinutes: [Int] = []
        var lateNights = 0
        var loudDays = 0
        var safeRun = 0
        var maxSafeRun = 0
        var restRun = 0
        var maxRestRun = 0
        var seenFirstActive = false
        for (idx, bucket) in buckets.enumerated() {
            if bucket.seconds > 0 {
                seenFirstActive = true
                restRun = 0
                if let sm = bucket.firstMinute { startMinutes.append(sm) }
                if let em = bucket.lastMinute { endMinutes.append(em) }
                if bucket.hasLateNight { lateNights += 1 }
                let dayLoud = bucket.byVolume[VolumeBand.loud.rawValue] + bucket.byVolume[VolumeBand.veryLoud.rawValue]
                if dayLoud > 0 {
                    loudDays += 1
                    safeRun = 0
                } else {
                    safeRun += 1
                    if safeRun > maxSafeRun { maxSafeRun = safeRun }
                }
            } else {
                safeRun = 0
                if seenFirstActive && !(allowTodayGrace && idx == buckets.count - 1) {
                    restRun += 1
                    maxRestRun = max(maxRestRun, restRun)
                }
            }
        }
        // Current safe streak walking backward from latest active day (only counts days with listening & 0 loud seconds)
        var currentSafe = 0
        var safeCursor = buckets.count - 1
        if allowTodayGrace && safeCursor >= 0 && buckets[safeCursor].seconds == 0 {
            safeCursor -= 1
        }
        while safeCursor >= 0 {
            let b = buckets[safeCursor]
            if b.seconds <= 0 { break }
            let dayLoud = b.byVolume[VolumeBand.loud.rawValue] + b.byVolume[VolumeBand.veryLoud.rawValue]
            if dayLoud > 0 { break }
            currentSafe += 1
            safeCursor -= 1
        }
        startMinutes.sort()
        endMinutes.sort()
        report.medianStartMinute = startMinutes.isEmpty ? nil : startMinutes[startMinutes.count / 2]
        report.medianEndMinute = endMinutes.isEmpty ? nil : endMinutes[endMinutes.count / 2]
        report.lateNightDays = lateNights
        report.loudDaysCount = loudDays
        report.quietSafeStreak = maxSafeRun
        report.currentSafeStreak = currentSafe
        report.longestRestStreak = maxRestRun

        let daysWithDb = report.days.filter { $0.seconds >= 60 && $0.decibels != nil }
        report.loudestDay = daysWithDb.max { ($0.decibels ?? -1) < ($1.decibels ?? -1) }
        report.quietestDay = daysWithDb.min { ($0.decibels ?? 999) < ($1.decibels ?? 999) }

        // Period-over-period delta (compares current range against immediate prior window of equal length)
        report.periodDelta = computePeriodDelta(
            samples: samples,
            range: range,
            device: device,
            currentInterval: interval,
            currentDays: report.days,
            currentSeconds: report.seconds,
            currentDecibels: report.decibels,
            calendar: calendar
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
        samples: [ListeningSample],
        range: ListeningRange,
        device: String,
        currentInterval: DateInterval,
        currentDays: [ListeningDay],
        currentSeconds: Double,
        currentDecibels: Double?,
        calendar: Calendar
    ) -> PeriodDelta? {
        if range == .all {
            let totalCount = currentDays.count
            guard totalCount >= 14 else { return nil }
            let winDays = totalCount >= 60 ? 30 : max(7, totalCount / 2)
            let currSlice = currentDays.suffix(winDays)
            let prevSlice = currentDays.dropLast(winDays).suffix(winDays)
            guard !prevSlice.isEmpty else { return nil }
            func aggregate(_ slice: ArraySlice<ListeningDay>) -> (Double, Double?) {
                var sec = 0.0, eng = 0.0
                for d in slice where d.seconds > 0 {
                    sec += d.seconds
                    if let db = d.decibels {
                        eng += d.seconds * pow(10, db / 10)
                    }
                }
                return (sec, sec > 0 && eng > 0 ? 10 * log10(eng / sec) : nil)
            }
            let (cSec, cDb) = aggregate(currSlice)
            let (pSec, pDb) = aggregate(prevSlice)
            guard pSec >= 60 else { return nil }
            return PeriodDelta(
                windowDays: winDays,
                currentSeconds: cSec,
                previousSeconds: pSec,
                currentDecibels: cDb,
                previousDecibels: pDb
            )
        }
        let dayCount = max(1, currentDays.count)
        guard let prevStart = calendar.date(byAdding: .day, value: -dayCount, to: currentInterval.start),
              prevStart < currentInterval.start else {
            return nil
        }
        let prevInterval = DateInterval(start: prevStart, end: currentInterval.start)
        let prevOrdered = orderedSamples(samples, in: prevInterval)
        var prevClipped: [(start: Date, end: Date, decibels: Double)] = []
        for s in prevOrdered where device == "all" || s.device == device {
            let st = max(prevInterval.start, s.start)
            let en = min(prevInterval.end, s.end)
            if en > st { prevClipped.append((st, en, s.decibels)) }
        }
        let prevSegs = resolveDisjointSegments(prevClipped)
        var pSec = 0.0, pEng = 0.0
        for seg in prevSegs {
            let dur = seg.end.timeIntervalSince(seg.start)
            pSec += dur
            pEng += dur * pow(10, seg.decibels / 10)
        }
        guard pSec >= 60 else { return nil }
        let pDb = pSec > 0 && pEng > 0 ? 10 * log10(pEng / pSec) : nil
        return PeriodDelta(
            windowDays: dayCount,
            currentSeconds: currentSeconds,
            previousSeconds: pSec,
            currentDecibels: currentDecibels,
            previousDecibels: pDb
        )
    }
}

// MARK: - Per-Day Headphone & Chronological Session Breakdown (Pure Logic, DST & Overlap Safe)

struct ListeningDaySession: Identifiable, Codable, Sendable, Equatable {
    let id: String
    let deviceID: String
    let deviceName: String
    let start: Date
    let end: Date
    let seconds: Double
    let decibels: Double?
}

struct ListeningDayDeviceUsage: Identifiable, Codable, Sendable, Equatable {
    var id: String { deviceID }
    let deviceID: String
    let deviceName: String
    let seconds: Double
    let decibels: Double?
    let sessionCount: Int
    let firstStart: Date
    let lastEnd: Date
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

        // Cross-device deduplicated total & DST-safe hourly distribution (duration + energy-weighted dB)
        let mergedAll = ListeningReport.resolveDisjointSegments(allClipped)
        let split = ListeningReport.splitHourlySegments(mergedAll, dayInterval: dayInterval, calendar: calendar)
        let totalSeconds = split.totalSeconds
        let hourly = split.hourly
        var sessionCount = ListeningReport.SessionAccumulator()
        for segment in mergedAll { sessionCount.append(start: segment.start, end: segment.end) }
        sessionCount.finishCurrent()
        let hourlyEnergy = split.hourlyEnergy
        let hourlyDecibels: [Double?] = (0..<24).map { h in
            hourly[h] > 0 && hourlyEnergy[h] > 0 ? 10.0 * log10(hourlyEnergy[h] / hourly[h]) : nil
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
            hourlySeconds: hourly,
            hourlyDecibels: hourlyDecibels,
            crossDeviceSessionCount: sessionCount.finalCount
        )
    }
}

extension ListeningReport {
    fileprivate static func splitHourlySegments(
        _ segments: [AcousticSegment],
        dayInterval: DateInterval,
        calendar: Calendar
    ) -> (totalSeconds: Double, hourly: [Double], hourlyEnergy: [Double]) {
        var totalSeconds = 0.0
        var hourly = Array(repeating: 0.0, count: 24)
        var hourlyEnergy = Array(repeating: 0.0, count: 24)
        let isStandard24h = dayInterval.duration == 86400

        for seg in segments {
            let segDur = seg.end.timeIntervalSince(seg.start)
            guard segDur > 0 else { continue }
            totalSeconds += segDur
            let power = pow(10.0, seg.decibels / 10.0)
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
                let dt = stop.timeIntervalSince(cursor)
                if (0..<24).contains(hour) {
                    hourly[hour] += dt
                    hourlyEnergy[hour] += dt * power
                }
                cursor = stop
            }
        }
        return (totalSeconds, hourly, hourlyEnergy)
    }

}

// MARK: - Today listening pace

enum PaceBaselineKind: String, Sendable, Equatable, Codable {
    case weekday, weekend, allActive, none
}

enum PaceState: Sendable, Equatable {
    case quieter, steady, busier, noBaseline
}

struct TodayPacePoint: Sendable, Equatable, Codable {
    let hourPosition: Double
    let todayCumulativeSeconds: Double
    let baselineCumulativeSeconds: Double
    let baselineLowCumulativeSeconds: Double
    let baselineHighCumulativeSeconds: Double

    func interpolated(to end: Self, at hour: Double) -> Self {
        let fraction = (hour - hourPosition) / (end.hourPosition - hourPosition)
        func interpolate(_ a: Double, _ b: Double) -> Double {
            a + (b - a) * fraction
        }
        return Self(
            hourPosition: hour,
            todayCumulativeSeconds: interpolate(todayCumulativeSeconds, end.todayCumulativeSeconds),
            baselineCumulativeSeconds: interpolate(baselineCumulativeSeconds, end.baselineCumulativeSeconds),
            baselineLowCumulativeSeconds: interpolate(baselineLowCumulativeSeconds, end.baselineLowCumulativeSeconds),
            baselineHighCumulativeSeconds: interpolate(baselineHighCumulativeSeconds, end.baselineHighCumulativeSeconds)
        )
    }

    var deltaFromRangeSeconds: Double {
        if todayCumulativeSeconds > baselineHighCumulativeSeconds + 0.000001 {
            return todayCumulativeSeconds - baselineHighCumulativeSeconds
        }
        if todayCumulativeSeconds < baselineLowCumulativeSeconds - 0.000001 {
            return todayCumulativeSeconds - baselineLowCumulativeSeconds
        }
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
        if delta > 0 { return .busier }
        if delta < 0 { return .quieter }
        return .steady
    }

    func point(atHourPosition x: Double) -> TodayPacePoint {
        guard let first = points.first, let last = points.last else {
            return TodayPacePoint(hourPosition: x, todayCumulativeSeconds: 0, baselineCumulativeSeconds: 0,
                                  baselineLowCumulativeSeconds: 0, baselineHighCumulativeSeconds: 0)
        }
        if x <= first.hourPosition { return first }
        if x >= last.hourPosition { return last }
        var lo = 0
        var hi = points.count - 1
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
        let clock = PaceDayClock(interval: interval, calendar: calendar)
        let hour = Int(position)
        guard clock.hourBoundaries[hour + 1].timeIntervalSince(clock.hourBoundaries[hour]) > 3600 else {
            return nominalMinute
        }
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
        Self(date: date, nowHourPosition: 0, baselineKind: .none,
             baselineDaysCount: 0, baselineWeekendsCount: nil, points: [])
    }

    static func make(now: Date, for day: Date? = nil, samples: [ListeningSample], calendar: Calendar = .current) -> Self {
        guard let today = calendar.dateInterval(of: .day, for: day ?? now),
              let start = calendar.date(byAdding: .day, value: -56, to: today.start) else {
            return .empty(for: day ?? now)
        }
        let todayClock = PaceDayClock(interval: today, calendar: calendar)
        let nowPosition = todayClock.hourPosition(of: now)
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
                let start = max(interval.start, segment.start)
                let end = min(interval.end, segment.end)
                if end > start {
                    if let last = spans.last, last.end == start {
                        spans[spans.count - 1] = DateInterval(start: last.start, end: end)
                    } else {
                        spans.append(DateInterval(start: start, end: end))
                    }
                }
                guard segment.end <= interval.end else { break }
                intervalIndex += 1
            }
            return PaceDayTimeline(clock: PaceDayClock(interval: interval, calendar: calendar), spans: spans)
        }

        let isWeekend = { (date: Date) in
            (calendar.component(.weekday, from: date) + 5) % 7 >= 5
        }
        let todayIsWeekend = isWeekend(today.start)
        var history: [PaceDayTimeline] = []
        var cursor = start
        while cursor < today.start,
              let interval = calendar.dateInterval(of: .day, for: cursor), interval.end > cursor {
            if Task.isCancelled { return .empty(for: today.start) }
            let day = timeline(for: interval)
            if day.spans.reduce(0, { $0 + $1.duration }) >= 60 { history.append(day) }
            cursor = interval.end
        }
        let matched = history.filter { isWeekend($0.clock.interval.start) == todayIsWeekend }
        let referenceDays: [PaceDayTimeline]
        let kind: PaceBaselineKind
        if matched.count >= 4 {
            referenceDays = matched
            kind = todayIsWeekend ? .weekend : .weekday
        } else if history.count >= 2 {
            referenceDays = history
            kind = .allActive
        } else {
            referenceDays = []
            kind = .none
        }

        let weekendCount: Int?
        if kind == .weekend {
            let weekendStarts = referenceDays.map { day in
                let start = day.clock.interval.start
                guard calendar.component(.weekday, from: start) == 1,
                      let saturday = calendar.date(byAdding: .day, value: -1, to: start) else { return start }
                return calendar.startOfDay(for: saturday)
            }
            weekendCount = Set(weekendStarts).count
        } else {
            weekendCount = nil
        }

        let todayTimeline = timeline(for: today)
        var positions = (0...1440).map { Double($0) / 60 }
        // Preserve actual session edges on the chart and the exact initial comparison time.
        positions.append(nowPosition)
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

        func quantile(_ percentile: Double) -> Double {
            guard !sorted.isEmpty else { return 0 }
            let index = percentile * Double(sorted.count - 1)
            let low = Int(index.rounded(.down))
            let high = Int(index.rounded(.up))
            return sorted[low] + (sorted[high] - sorted[low]) * (index - Double(low))
        }

        var points: [TodayPacePoint] = []
        for i in positions.indices {
            for day in historyCumulative.indices { sorted[day] = historyCumulative[day][i] }
            sorted.sort()
            let point = TodayPacePoint(
                hourPosition: positions[i],
                todayCumulativeSeconds: todayCumulative[i],
                baselineCumulativeSeconds: quantile(0.5),
                baselineLowCumulativeSeconds: quantile(0.25),
                baselineHighCumulativeSeconds: quantile(0.75)
            )
            if points.count >= 2 {
                let middle = points[points.count - 1]
                let interpolated = points[points.count - 2].interpolated(to: point, at: middle.hourPosition)
                if abs(interpolated.todayCumulativeSeconds - middle.todayCumulativeSeconds) < 0.000001,
                   abs(interpolated.baselineCumulativeSeconds - middle.baselineCumulativeSeconds) < 0.000001,
                   abs(interpolated.baselineLowCumulativeSeconds - middle.baselineLowCumulativeSeconds) < 0.000001,
                   abs(interpolated.baselineHighCumulativeSeconds - middle.baselineHighCumulativeSeconds) < 0.000001 {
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
        if interval.duration == 86400 {
            hourBoundaries = []
        } else {
            hourBoundaries = [interval.start] + (1..<24).map { hour in
                calendar.date(bySettingHour: hour, minute: 0, second: 0, of: interval.start,
                              matchingPolicy: .nextTime, repeatedTimePolicy: .first) ?? interval.end
            } + [interval.end]
        }
    }

    func cutoff(at position: Double) -> Date {
        if position <= 0 { return interval.start }
        if position >= 24 { return interval.end }
        if hourBoundaries.isEmpty { return interval.start.addingTimeInterval(position * 3600) }
        let hour = Int(position)
        let start = hourBoundaries[hour]
        let end = hourBoundaries[hour + 1]
        let fraction = position - Double(hour)
        let duration = end.timeIntervalSince(start)
        if duration >= 3600 {
            return start.addingTimeInterval(fraction * duration)
        }
        // A skipped local hour stays flat. In a shortened hour only its remaining clock minutes contribute.
        return max(start, end.addingTimeInterval((fraction - 1) * 3600))
    }

    func hourPosition(of time: Date) -> Double {
        if time <= interval.start { return 0 }
        if time >= interval.end { return 24 }
        if hourBoundaries.isEmpty { return time.timeIntervalSince(interval.start) / 3600 }
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: time)
        let hour = parts.hour ?? 0
        let start = hourBoundaries[hour]
        let duration = hourBoundaries[hour + 1].timeIntervalSince(start)
        if duration > 3600 {
            // Spread both occurrences of a repeated wall-clock hour across one chart hour.
            return Double(hour) + time.timeIntervalSince(start) / duration
        }
        return Double(hour) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
            + Double(parts.nanosecond ?? 0) / 3_600_000_000_000
    }
}

private struct PaceDayTimeline {
    let clock: PaceDayClock
    let spans: [DateInterval]

    func cumulativeSeconds(at positions: [Double]) -> [Double] {
        var completed = 0.0
        var spanIndex = 0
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
    let loudShare: Double
    let soundDose: Double
    var id: String { deviceID }
    var safeShare: Double { max(0.0, 1.0 - loudShare) }
}

struct VolumeExposureSummary: Sendable, Equatable {
    let totalSeconds: Double
    let equivalentDB: Double?
    let weeklySoundDose: Double
    let loudSeconds: Double
    let safeSeconds: Double
    let safeShare: Double
    let loudShare: Double
    let bandSeconds: [Double]
    let bandShares: [Double]
    let sessionBucketCounts: [Int]
    let sessionBucketSeconds: [Double]
    let longSessionCount60m: Int
    let currentSafeStreak: Int
    let quietSafeStreak: Int
    let longestRestStreak: Int
    let medianStartMinute: Int?
    let medianEndMinute: Int?
    let lateNightDays: Int
    let loudestDay: ListeningDay?
    let quietestDay: ListeningDay?
    let loudDaysCount: Int
    let devicesByGentleness: [VolumeDeviceHygiene]

    /// Duration equivalent to one weekly reference dose at a constant level.
    static func weeklyAllowanceHours(atDecibels db: Double) -> Double {
        ListeningReport.weeklyReferenceSeconds(atDecibels: db) / 3600
    }

    /// Duration equivalent to the unused portion of the weekly reference dose.
    static func remainingWeeklyHours(atDecibels db: Double, consumedDose: Double) -> Double {
        let remaining = max(0.0, 1.0 - max(0.0, consumedDose))
        return weeklyAllowanceHours(atDecibels: db) * remaining
    }

    init(report: ListeningReport) {
        totalSeconds = report.seconds
        equivalentDB = report.decibels
        weeklySoundDose = report.weeklySoundDose
        let clippedLoud = min(report.seconds, max(0.0, report.seconds * report.loudShare))
        loudSeconds = clippedLoud
        safeSeconds = max(0.0, report.seconds - clippedLoud)
        loudShare = report.seconds > 0 ? clippedLoud / report.seconds : 0
        safeShare = report.seconds > 0 ? max(0.0, 1.0 - (clippedLoud / report.seconds)) : 1.0
        let paddedBands = Array(report.byVolume.prefix(VolumeBand.allCases.count))
            + Array(repeating: 0.0, count: max(0, VolumeBand.allCases.count - report.byVolume.count))
        bandSeconds = paddedBands
        bandShares = report.seconds > 0 ? paddedBands.map { $0 / report.seconds } : VolumeBand.zeroDurations
        sessionBucketCounts = report.sessionBucketCounts
        sessionBucketSeconds = report.sessionBucketSeconds
        longSessionCount60m = report.longSessionCount60m
        currentSafeStreak = report.currentSafeStreak
        quietSafeStreak = report.quietSafeStreak
        longestRestStreak = report.longestRestStreak
        medianStartMinute = report.medianStartMinute
        medianEndMinute = report.medianEndMinute
        lateNightDays = report.lateNightDays
        loudestDay = report.loudestDay
        quietestDay = report.quietestDay
        loudDaysCount = report.loudDaysCount
        devicesByGentleness = report.deviceSummaries
            .filter { $0.value.seconds > 0 }
            .map { devID, summary in
                VolumeDeviceHygiene(
                    deviceID: devID,
                    seconds: summary.seconds,
                    decibels: summary.decibels,
                    loudShare: summary.loudShare,
                    soundDose: summary.soundDose
                )
            }
            .sorted { a, b in
                let dbA = a.decibels ?? 999.0
                let dbB = b.decibels ?? 999.0
                if dbA != dbB { return dbA < dbB }
                if a.loudShare != b.loudShare { return a.loudShare < b.loudShare }
                if a.seconds != b.seconds { return a.seconds > b.seconds }
                return a.deviceID < b.deviceID
            }
    }
}
