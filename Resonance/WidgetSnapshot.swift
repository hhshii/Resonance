import Foundation

struct WidgetDayEntry: Codable, Sendable, Equatable {
    let date: Date
    let seconds: Double
    let level: UInt8
}

struct WidgetHeatmap {
    let entries: [WidgetDayEntry]
    let activeDays, longestStreak, currentStreak, leadingPad: Int
    let totalSeconds: Double
    var activeDayAverage: Double { activeDays > 0 ? totalSeconds / Double(activeDays) : 0 }
    var columns: Int { max(1, (leadingPad + entries.count + 6) / 7) }

    init(days: [WidgetDayEntry], weeks: Int, at date: Date, calendar: Calendar) {
        let today = calendar.startOfDay(for: date)
        let limit = weeks * 7
        var window = Array(days.suffix(limit).filter { $0.date <= today })
        if let last = window.last, last.date < today {
            // After a midnight DST jump, 01:00 to the next midnight is still a full calendar day.
            var missing: [WidgetDayEntry] = []
            var cursor = today
            while cursor > last.date && missing.count < limit {
                missing.append(WidgetDayEntry(date: cursor, seconds: 0, level: 0))
                cursor = calendar.startOfDay(for: cursor.addingTimeInterval(-1))
            }
            window.append(contentsOf: missing.reversed())
            window = Array(window.suffix(limit))
        }
        entries = window
        leadingPad = window.first.map { (calendar.component(.weekday, from: $0.date) + 5) % 7 } ?? 0
        var active = 0, run = 0, best = 0, total = 0.0
        for day in window {
            if day.seconds > 0 {
                active += 1
                run += 1
                best = max(best, run)
                total += day.seconds
            } else if day.date != today { run = 0 }
        }
        activeDays = active
        longestStreak = best
        currentStreak = run
        totalSeconds = total
    }
}

struct WidgetWeekdayBar: Sendable, Equatable {
    let date: Date
    let weekdayIndex: Int // Monday = 0 ... Sunday = 6
    let seconds, rollingAverage: Double
}

struct WidgetWeekSummary: Sendable, Equatable {
    let bars: [WidgetWeekdayBar]
    var totalSeconds: Double { bars.reduce(0) { $0 + $1.seconds } }
    var dailyAverage: Double { totalSeconds / 7 }
}

struct WidgetDeviceSummary: Codable, Sendable, Equatable, Identifiable {
    let id, name, shortName: String
    let subtitle: String?
    let assetName, fallbackSymbol: String
    let seconds, share: Double
    let companionshipDays, peakHour: Int?
    let activeDays: Int
    let hours24: [Double]
}

struct ResonanceWidgetSnapshot: Codable, Sendable, Equatable {
    static let currentSchemaVersion = 1

    let schemaVersion, todaySessions, currentStreak, longestStreak, activeDays140, activeDays63, peakHour, totalDevicesCount, allTimeActiveDays: Int
    let generatedAt, dayStart: Date
    let timeZoneIdentifier, personaTitle, personaCode, personaSymbol: String
    var personaArchetypeRaw: String? = nil
    var themeColorRaw: String
    let todaySeconds, todayLoudShare, activeDayAverage, totalSeconds140, totalSeconds63, peakHourShare, allTimeSeconds: Double
    let todayDecibels: Double?
    let todayTopDeviceName: String?
    let todayHours24, allHours24, daypartShares: [Double]
    let recent140Days: [WidgetDayEntry]
    let topDevices: [WidgetDeviceSummary]

    func isSameDay(as referenceDate: Date, calendar: Calendar = .current) -> Bool { calendar.isDate(dayStart, inSameDayAs: referenceDate) }
    func effectiveTodaySeconds(at referenceDate: Date, calendar: Calendar = .current) -> Double { isSameDay(as: referenceDate, calendar: calendar) ? todaySeconds : 0 }
    func effectiveTodayHours24(at referenceDate: Date, calendar: Calendar = .current) -> [Double] {
        isSameDay(as: referenceDate, calendar: calendar) && todayHours24.count == 24 ? todayHours24 : Array(repeating: 0.0, count: 24)
    }
    func effectiveTodayDecibels(at referenceDate: Date, calendar: Calendar = .current) -> Double? { isSameDay(as: referenceDate, calendar: calendar) ? todayDecibels : nil }
    func effectiveTodaySessions(at referenceDate: Date, calendar: Calendar = .current) -> Int { isSameDay(as: referenceDate, calendar: calendar) ? todaySessions : 0 }
    func effectiveTodayTopDeviceName(at referenceDate: Date, calendar: Calendar = .current) -> String? { isSameDay(as: referenceDate, calendar: calendar) ? todayTopDeviceName : nil }
    func effectiveCurrentStreak(at referenceDate: Date, calendar: Calendar = .current) -> Int {
        if isSameDay(as: referenceDate, calendar: calendar) { return currentStreak }
        guard todaySeconds > 0, let nextDay = calendar.dateInterval(of: .day, for: dayStart)?.end,
              calendar.isDate(nextDay, inSameDayAs: referenceDate) else { return 0 }
        return currentStreak
    }

    func heatmap(weeks: Int, at referenceDate: Date, calendar: Calendar = .current) -> WidgetHeatmap {
        WidgetHeatmap(days: recent140Days, weeks: weeks, at: referenceDate, calendar: calendar)
    }

    func week(at referenceDate: Date, calendar: Calendar = .current) -> WidgetWeekSummary {
        let referenceDay = calendar.startOfDay(for: referenceDate)
        let secondsByDay = recent140Days.reduce(into: [Date: Double]()) { $0[calendar.startOfDay(for: $1.date), default: 0] += $1.seconds }
        let dates = (-12...0).compactMap { calendar.date(byAdding: .day, value: $0, to: referenceDay).map { calendar.startOfDay(for: $0) } }
        let seconds = dates.map { secondsByDay[$0, default: 0] }
        return WidgetWeekSummary(bars: dates.indices.dropFirst(6).map { i in
            WidgetWeekdayBar(
                date: dates[i], weekdayIndex: (calendar.component(.weekday, from: dates[i]) + 5) % 7,
                seconds: seconds[i], rollingAverage: seconds[(i - 6)...i].reduce(0, +) / 7
            )
        })
    }

    static func make(
        report: ListeningReport, samples: [ListeningSample], headphones: [Headphones],
        breakdown: ListeningDayBreakdown? = nil, today: Date = .now, calendar: Calendar = .current, themeColorRaw: String = "sapphire"
    ) -> ResonanceWidgetSnapshot {
        let dayStart = calendar.startOfDay(for: today)
        let todayDay = report.days.last(where: { calendar.isDate($0.date, inSameDayAs: dayStart) })
        let todayBreakdown = breakdown ?? ListeningDayBreakdown.make(for: dayStart, samples: samples, calendar: calendar)
        let todayHours24 = (todayBreakdown?.hourlySeconds.count == 24 ? todayBreakdown?.hourlySeconds : nil) ?? Array(repeating: 0.0, count: 24)
        let todayTopDeviceName = todayBreakdown?.devices.first.flatMap { top in
            headphones.first(where: { $0.id == top.deviceID })?.shortDisambiguatedName(among: headphones) ?? (top.deviceName.isEmpty ? nil : top.deviceName)
        }

        let slice140 = Array(report.days.suffix(140))
        let nonZero140 = slice140.lazy.map(\.seconds).filter { $0 > 0 }.sorted()
        let q1 = nonZero140.isEmpty ? 900.0 : nonZero140[nonZero140.count / 4]
        let q2 = nonZero140.isEmpty ? 2700.0 : nonZero140[nonZero140.count / 2]
        let q3 = nonZero140.isEmpty ? 5400.0 : nonZero140[(nonZero140.count * 3) / 4]
        let entries140 = slice140.map { day in
            let s = day.seconds
            return WidgetDayEntry(date: day.date, seconds: s, level: s <= 0 ? 0 : (s <= q1 ? 1 : (s <= q2 ? 2 : (s <= q3 ? 3 : 4))))
        }
        let slice63 = slice140.suffix(63)

        var allHours = Array(repeating: 0.0, count: 24)
        for (slot, sec) in report.hoursByWeekday.enumerated() { allHours[slot % 24] += sec }
        let hoursSum = allHours.reduce(0, +)
        let peakHour = allHours.indices.max(by: { allHours[$0] < allHours[$1] }) ?? 0
        let daypartShares = (0..<4).map { part in hoursSum > 0 ? allHours[(part * 6)..<(part * 6 + 6)].reduce(0, +) / hoursSum : 0 }
        let persona = AcousticPersona(report: report)

        let rawPairs = headphones.compactMap { hp -> (Headphones, DeviceAcousticSummary)? in
            guard let summary = report.deviceSummaries[hp.id], summary.seconds > 0 else { return nil }
            return (hp, summary)
        }.sorted { $0.1.seconds == $1.1.seconds ? $0.0.name < $1.0.name : $0.1.seconds > $1.1.seconds }
        let devSum = rawPairs.reduce(0) { $0 + $1.1.seconds }
        let topDevices = rawPairs.prefix(16).map { hp, s -> WidgetDeviceSummary in
            let spanDays = s.firstDate.flatMap { first in
                s.lastDate.map { last in
                    let f = calendar.startOfDay(for: first), l = calendar.startOfDay(for: last)
                    let endDay = (last > first && last == l && l > f) ? (calendar.date(byAdding: .day, value: -1, to: l) ?? f) : l
                    return max(1, (calendar.dateComponents([.day], from: f, to: endDay).day ?? 0) + 1)
                }
            }
            let peakHr = s.hours.indices.max(by: { s.hours[$0] < s.hours[$1] }).flatMap { s.hours[$0] > 0 ? $0 : nil }
            return WidgetDeviceSummary(
                id: hp.id, name: hp.localizedName, shortName: hp.shortDisambiguatedName(among: headphones),
                subtitle: hp.displaySubtitle, assetName: hp.productAssetName, fallbackSymbol: hp.visualKind.fallbackSymbol,
                seconds: s.seconds, share: devSum > 0 ? s.seconds / devSum : 0, companionshipDays: spanDays, peakHour: peakHr,
                activeDays: s.activeDays, hours24: s.hours.count == 24 ? s.hours : Array(repeating: 0.0, count: 24)
            )
        }

        return ResonanceWidgetSnapshot(
            schemaVersion: currentSchemaVersion, todaySessions: todayBreakdown?.crossDeviceSessionCount ?? 0,
            currentStreak: report.insights.currentStreak, longestStreak: report.insights.longestStreak,
            activeDays140: nonZero140.count, activeDays63: slice63.filter { $0.seconds > 0 }.count,
            peakHour: peakHour, totalDevicesCount: rawPairs.count, allTimeActiveDays: report.insights.activeDays,
            generatedAt: .now, dayStart: dayStart, timeZoneIdentifier: calendar.timeZone.identifier,
            personaTitle: persona.title, personaCode: persona.code, personaSymbol: persona.symbol,
            personaArchetypeRaw: persona.archetype.rawValue, themeColorRaw: themeColorRaw,
            todaySeconds: todayDay?.seconds ?? todayBreakdown?.totalSeconds ?? 0,
            todayLoudShare: todayDay?.loudShare ?? 0, activeDayAverage: report.insights.activeDayAverage,
            totalSeconds140: slice140.reduce(0) { $0 + $1.seconds }, totalSeconds63: slice63.reduce(0) { $0 + $1.seconds },
            peakHourShare: hoursSum > 0 ? allHours[peakHour] / hoursSum : 0, allTimeSeconds: report.seconds,
            todayDecibels: todayDay?.decibels, todayTopDeviceName: todayTopDeviceName,
            todayHours24: todayHours24, allHours24: allHours, daypartShares: daypartShares,
            recent140Days: entries140, topDevices: topDevices
        )
    }

    static func placeholder(calendar: Calendar = .current, now: Date = .now, themeColorRaw: String = "sapphire") -> ResonanceWidgetSnapshot {
        let base = calendar.startOfDay(for: now)
        let todayHours: [Double] = [0, 0, 0, 0, 0, 0, 0, 420, 1440, 1020, 240, 180, 960, 480, 720, 1200, 780, 1560, 1080, 900, 1320, 1800, 600, 0]
        let allHours: [Double] = [6400, 2800, 900, 120, 0, 180, 1800, 14800, 26000, 19800, 13200, 17400, 23800, 14400, 21000, 23200, 18900, 28200, 24600, 26800, 31800, 36200, 29600, 16200]
        let weekValues: [Double] = [7560, 5760, 11520, 9000, 14760, 10080, 8280]
        var seed: UInt64 = 42
        let days140 = stride(from: 139, through: 0, by: -1).map { offset -> WidgetDayEntry in
            let dt = calendar.date(byAdding: .day, value: -offset, to: base) ?? base
            seed = seed &* 1664525 &+ 1013904223
            let v = Double(seed % 100) / 100.0 + (offset < 14 ? 0.35 : 0.0)
            let lvl: UInt8 = v < 0.16 ? 0 : (v < 0.40 ? 1 : (v < 0.66 ? 2 : (v < 0.88 ? 3 : 4)))
            let sec = offset < weekValues.count ? weekValues[weekValues.count - 1 - offset] : (lvl == 0 ? 0 : Double(lvl) * 2400 + Double(seed % 1800))
            return WidgetDayEntry(date: dt, seconds: sec, level: lvl)
        }
        let devices = [
            ("placeholder-pro2", "AirPods Pro 2", "USB-C · A3048", "HardwareAirPodsPro2", "airpodspro", 642.0, 0.62, 428, 312, 21),
            ("placeholder-max", "AirPods Max", "USB-C · A3184", "HardwareAirPodsMax", "airpodsmax", 286.0, 0.28, 245, 164, 22),
            ("placeholder-ap4", "AirPods 4", "A3053", "HardwareAirPodsOpen", "airpods.gen3", 102.0, 0.10, 98, 56, 8),
        ].map {
            WidgetDeviceSummary(
                id: $0.0, name: $0.1, shortName: $0.1, subtitle: $0.2, assetName: $0.3, fallbackSymbol: $0.4,
                seconds: $0.5 * 3600, share: $0.6, companionshipDays: $0.7, peakHour: $0.9, activeDays: $0.8, hours24: allHours
            )
        }
        let loc = ReportLocalizationCache.localized, last63 = days140.suffix(63)
        return ResonanceWidgetSnapshot(
            schemaVersion: currentSchemaVersion, todaySessions: 4, currentStreak: 14, longestStreak: 28,
            activeDays140: days140.filter { $0.seconds > 0 }.count, activeDays63: last63.filter { $0.seconds > 0 }.count,
            peakHour: 21, totalDevicesCount: devices.count, allTimeActiveDays: 412,
            generatedAt: now, dayStart: base, timeZoneIdentifier: calendar.timeZone.identifier,
            personaTitle: loc("persona.arch.evening_resonator.title", "暮色共鸣者"),
            personaCode: "\(loc("persona.pole.night", "夜行")) · \(loc("persona.pole.immersive", "沉浸")) · \(loc("persona.pole.gentle", "轻柔"))",
            personaSymbol: "waveform.badge.magnifyingglass",
            personaArchetypeRaw: AcousticPersona.Archetype.eveningResonator.rawValue, themeColorRaw: themeColorRaw,
            todaySeconds: 8280, todayLoudShare: 0.04, activeDayAverage: 6680,
            totalSeconds140: days140.reduce(0) { $0 + $1.seconds }, totalSeconds63: last63.reduce(0) { $0 + $1.seconds },
            peakHourShare: 0.14, allTimeSeconds: 1030 * 3600, todayDecibels: 68.4, todayTopDeviceName: "AirPods Pro 2",
            todayHours24: todayHours, allHours24: allHours, daypartShares: [0.12, 0.22, 0.28, 0.38],
            recent140Days: days140, topDevices: devices
        )
    }
}

enum ResonanceWidgetBridge {
    static let appGroupID = "group.app.fawen.resonance"
    private static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?.appendingPathComponent("resonance_widget_snapshot_v1.json")
    }

    static func load() -> ResonanceWidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(ResonanceWidgetSnapshot.self, from: data),
              decoded.schemaVersion == ResonanceWidgetSnapshot.currentSchemaVersion else { return nil }
        return decoded
    }

    static func save(_ snapshot: ResonanceWidgetSnapshot) {
        guard let url = fileURL, let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(values)
    }

    static func updateThemeColor(_ rawValue: String) {
        guard var existing = load(), existing.themeColorRaw != rawValue else { return }
        existing.themeColorRaw = rawValue
        save(existing)
    }

    static func clear() { if let url = fileURL { try? FileManager.default.removeItem(at: url) } }

    private static let pendingDestinationKey = "pendingIntentDestination"

    static func savePendingIntentDestination(_ rawValue: String) {
        UserDefaults(suiteName: appGroupID)?.set(rawValue, forKey: pendingDestinationKey)
    }

    static func consumePendingIntentDestination() -> String? {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let value = defaults.string(forKey: pendingDestinationKey) else { return nil }
        defaults.removeObject(forKey: pendingDestinationKey)
        return value
    }
}
