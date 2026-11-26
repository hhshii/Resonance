import Foundation

struct WidgetDayEntry: Codable, Sendable, Equatable {
    let date: Date
    let seconds: Double
    let level: UInt8
}

struct WidgetWeekdayBar: Codable, Sendable, Equatable {
    let date: Date
    let weekdayIndex: Int // Monday = 0 ... Sunday = 6
    let seconds: Double
    let rollingAverage: Double
}

struct WidgetDeviceSummary: Codable, Sendable, Equatable, Identifiable {
    let id: String
    let name: String
    let shortName: String
    let subtitle: String?
    let assetName: String
    let fallbackSymbol: String
    let seconds: Double
    let share: Double
    let companionshipDays: Int?
    let activeDays: Int
    let peakHour: Int?
    let hours24: [Double]
}

struct ResonanceWidgetSnapshot: Codable, Sendable, Equatable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let generatedAt: Date
    let dayStart: Date
    let timeZoneIdentifier: String
    var themeColorRaw: String

    // Proposal A · Today Pulse
    let todaySeconds: Double
    let todayDecibels: Double?
    let todayLoudShare: Double
    let todaySessions: Int
    let todayHours24: [Double]
    let todayTopDeviceName: String?
    let activeDayAverage: Double
    let currentStreak: Int
    let longestStreak: Int

    // Proposal B · Listening Heatmap Wall (up to 140 days = 20 weeks)
    let recent140Days: [WidgetDayEntry]
    let activeDays140: Int
    let totalSeconds140: Double
    let activeDays63: Int
    let totalSeconds63: Double

    // Proposal C · 24h Chronometer & Persona
    let allHours24: [Double]
    let peakHour: Int
    let peakHourShare: Double
    let daypartShares: [Double] // [00-06, 06-12, 12-18, 18-24]
    let personaTitle: String
    let personaCode: String
    let personaSymbol: String

    // Proposal D · Hardware Spotlight
    let topDevices: [WidgetDeviceSummary]
    let totalDevicesCount: Int

    // Proposal E · Weekly Rhythm (last 7 days)
    let last7Days: [WidgetWeekdayBar]
    let last7TotalSeconds: Double
    let last7DailyAverage: Double

    // Summary Totals
    let allTimeSeconds: Double
    let allTimeActiveDays: Int

    /// Returns whether `referenceDate` is on the same local calendar day as when this snapshot was generated.
    func isSameDay(as referenceDate: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(dayStart, inSameDayAs: referenceDate)
    }

    func effectiveTodaySeconds(at referenceDate: Date, calendar: Calendar = .current) -> Double {
        isSameDay(as: referenceDate, calendar: calendar) ? todaySeconds : 0
    }

    func effectiveTodayHours24(at referenceDate: Date, calendar: Calendar = .current) -> [Double] {
        if isSameDay(as: referenceDate, calendar: calendar), todayHours24.count == 24 {
            return todayHours24
        }
        return Array(repeating: 0.0, count: 24)
    }

    func effectiveTodayDecibels(at referenceDate: Date, calendar: Calendar = .current) -> Double? {
        isSameDay(as: referenceDate, calendar: calendar) ? todayDecibels : nil
    }

    func effectiveTodaySessions(at referenceDate: Date, calendar: Calendar = .current) -> Int {
        isSameDay(as: referenceDate, calendar: calendar) ? todaySessions : 0
    }

    func effectiveTodayTopDeviceName(at referenceDate: Date, calendar: Calendar = .current) -> String? {
        isSameDay(as: referenceDate, calendar: calendar) ? todayTopDeviceName : nil
    }

    static func make(
        report: ListeningReport,
        samples: [ListeningSample],
        headphones: [Headphones],
        today: Date = .now,
        calendar: Calendar = .current,
        themeColorRaw: String = "sapphire"
    ) -> ResonanceWidgetSnapshot {
        let dayStart = calendar.startOfDay(for: today)

        // Today's exact breakdown (cross-device deduplicated hourly profile + sessions + top device)
        let todayDay = report.days.last(where: { calendar.isDate($0.date, inSameDayAs: dayStart) })
        let todayBreakdown = ListeningDayBreakdown.make(for: dayStart, samples: samples, calendar: calendar)
        let todaySeconds = todayDay?.seconds ?? todayBreakdown?.totalSeconds ?? 0
        let todayHours24: [Double] = {
            if let h = todayBreakdown?.hourlySeconds, h.count == 24 { return h }
            return Array(repeating: 0.0, count: 24)
        }()
        let todaySessions = todayBreakdown?.sessions.count ?? 0
        let todayTopDeviceName: String? = {
            guard let topUsage = todayBreakdown?.devices.first else { return nil }
            if let match = headphones.first(where: { $0.id == topUsage.deviceID }) {
                return match.shortDisambiguatedName(among: headphones)
            }
            return topUsage.deviceName.isEmpty ? nil : topUsage.deviceName
        }()

        // Heatmap Wall: up to 140 days (20 weeks) with exact quartile level ramp matching GitHubListeningHeatmap
        let slice140 = Array(report.days.suffix(140))
        let nonZero140 = slice140.lazy.map(\.seconds).filter { $0 > 0 }.sorted()
        let q1 = nonZero140.isEmpty ? 900.0 : nonZero140[nonZero140.count / 4]
        let q2 = nonZero140.isEmpty ? 2700.0 : nonZero140[nonZero140.count / 2]
        let q3 = nonZero140.isEmpty ? 5400.0 : nonZero140[(nonZero140.count * 3) / 4]

        let entries140: [WidgetDayEntry] = slice140.map { day in
            let sec = day.seconds
            let lvl: UInt8
            if sec <= 0 { lvl = 0 }
            else if sec <= q1 { lvl = 1 }
            else if sec <= q2 { lvl = 2 }
            else if sec <= q3 { lvl = 3 }
            else { lvl = 4 }
            return WidgetDayEntry(date: day.date, seconds: sec, level: lvl)
        }
        let activeDays140 = nonZero140.count
        let totalSeconds140 = slice140.reduce(0) { $0 + $1.seconds }

        let slice63 = slice140.suffix(63)
        let activeDays63 = slice63.filter { $0.seconds > 0 }.count
        let totalSeconds63 = slice63.reduce(0) { $0 + $1.seconds }

        // 24h Chronometer & Persona
        var allHours = Array(repeating: 0.0, count: 24)
        for (slot, sec) in report.hoursByWeekday.enumerated() {
            allHours[slot % 24] += sec
        }
        let hoursSum = allHours.reduce(0, +)
        let peakHour = allHours.indices.max(by: { allHours[$0] < allHours[$1] }) ?? 0
        let peakHourShare = hoursSum > 0 ? allHours[peakHour] / hoursSum : 0
        let daypartShares = (0..<4).map { part -> Double in
            let sec = allHours[(part * 6)..<(part * 6 + 6)].reduce(0, +)
            return hoursSum > 0 ? sec / hoursSum : 0
        }
        let persona = AcousticPersona(report: report)

        // Top Devices (per-device deduplicated share denominator matching app convention)
        let rawDevicePairs: [(headphone: Headphones, summary: DeviceAcousticSummary)] = headphones.compactMap { hp in
            guard let summary = report.deviceSummaries[hp.id], summary.seconds > 0 else { return nil }
            return (hp, summary)
        }.sorted {
            if $0.summary.seconds == $1.summary.seconds { return $0.headphone.name < $1.headphone.name }
            return $0.summary.seconds > $1.summary.seconds
        }
        let devSumSeconds = rawDevicePairs.reduce(0) { $0 + $1.summary.seconds }
        let topDevices: [WidgetDeviceSummary] = rawDevicePairs.prefix(4).map { pair in
            let s = pair.summary
            let spanDays: Int? = {
                guard let first = s.firstDate, let last = s.lastDate else { return nil }
                let firstDay = calendar.startOfDay(for: first)
                let lastDay = calendar.startOfDay(for: last)
                let endDay: Date
                if last > first && last == lastDay && lastDay > firstDay {
                    endDay = calendar.date(byAdding: .day, value: -1, to: lastDay) ?? firstDay
                } else {
                    endDay = lastDay
                }
                return max(1, (calendar.dateComponents([.day], from: firstDay, to: endDay).day ?? 0) + 1)
            }()
            let peakHr = s.hours.indices.max(by: { s.hours[$0] < s.hours[$1] }).flatMap { s.hours[$0] > 0 ? $0 : nil }
            return WidgetDeviceSummary(
                id: pair.headphone.id,
                name: pair.headphone.localizedName,
                shortName: pair.headphone.shortDisambiguatedName(among: headphones),
                subtitle: pair.headphone.displaySubtitle,
                assetName: pair.headphone.productAssetName,
                fallbackSymbol: pair.headphone.visualKind.fallbackSymbol,
                seconds: s.seconds,
                share: devSumSeconds > 0 ? s.seconds / devSumSeconds : 0,
                companionshipDays: spanDays,
                activeDays: s.activeDays,
                peakHour: peakHr,
                hours24: s.hours.count == 24 ? s.hours : Array(repeating: 0.0, count: 24)
            )
        }

        // Last 7 days (padded to 7 bars if history is shorter)
        let last7Slice = Array(report.days.suffix(7))
        let rollingSlice = Array(report.insights.rollingAverage.suffix(last7Slice.count))
        var weekBars: [WidgetWeekdayBar] = []
        weekBars.reserveCapacity(7)
        if last7Slice.count < 7 {
            let missing = 7 - last7Slice.count
            let anchor = last7Slice.first?.date ?? dayStart
            for offset in stride(from: missing, through: 1, by: -1) {
                let dt = calendar.date(byAdding: .day, value: -offset, to: anchor) ?? anchor
                let wd = (calendar.component(.weekday, from: dt) + 5) % 7
                weekBars.append(WidgetWeekdayBar(date: dt, weekdayIndex: wd, seconds: 0, rollingAverage: 0))
            }
        }
        for (idx, day) in last7Slice.enumerated() {
            let wd = (calendar.component(.weekday, from: day.date) + 5) % 7
            let ma = rollingSlice.indices.contains(idx) ? rollingSlice[idx] : 0
            weekBars.append(WidgetWeekdayBar(date: day.date, weekdayIndex: wd, seconds: day.seconds, rollingAverage: ma))
        }
        let last7Total = weekBars.reduce(0) { $0 + $1.seconds }
        let last7Active = weekBars.filter { $0.seconds > 0 }.count
        let last7DailyAvg = last7Active > 0 ? last7Total / Double(last7Active) : 0

        return ResonanceWidgetSnapshot(
            schemaVersion: currentSchemaVersion,
            generatedAt: .now,
            dayStart: dayStart,
            timeZoneIdentifier: calendar.timeZone.identifier,
            themeColorRaw: themeColorRaw,
            todaySeconds: todaySeconds,
            todayDecibels: todayDay?.decibels,
            todayLoudShare: todayDay?.loudShare ?? 0,
            todaySessions: todaySessions,
            todayHours24: todayHours24,
            todayTopDeviceName: todayTopDeviceName,
            activeDayAverage: report.insights.activeDayAverage,
            currentStreak: report.insights.currentStreak,
            longestStreak: report.insights.longestStreak,
            recent140Days: entries140,
            activeDays140: activeDays140,
            totalSeconds140: totalSeconds140,
            activeDays63: activeDays63,
            totalSeconds63: totalSeconds63,
            allHours24: allHours,
            peakHour: peakHour,
            peakHourShare: peakHourShare,
            daypartShares: daypartShares,
            personaTitle: persona.title,
            personaCode: persona.code,
            personaSymbol: persona.symbol,
            topDevices: topDevices,
            totalDevicesCount: rawDevicePairs.count,
            last7Days: weekBars,
            last7TotalSeconds: last7Total,
            last7DailyAverage: last7DailyAvg,
            allTimeSeconds: report.seconds,
            allTimeActiveDays: report.insights.activeDays
        )
    }

    /// Rich deterministic placeholder for the iOS Widget Gallery & redacted state.
    static func placeholder(calendar: Calendar = .current, now: Date = .now, themeColorRaw: String = "sapphire") -> ResonanceWidgetSnapshot {
        let base = calendar.startOfDay(for: now)
        let todayHours: [Double] = [
            0, 0, 0, 0, 0, 0, 0, 420, 1440, 1020, 240, 180,
            960, 480, 720, 1200, 780, 1560, 1080, 900, 1320, 1800, 600, 0
        ]
        let allHours: [Double] = [
            6400, 2800, 900, 120, 0, 180, 1800, 14800, 26000, 19800, 13200, 17400,
            23800, 14400, 21000, 23200, 18900, 28200, 24600, 26800, 31800, 36200, 29600, 16200
        ]
        var days140: [WidgetDayEntry] = []
        days140.reserveCapacity(140)
        var seed: UInt64 = 42
        for offset in stride(from: 139, through: 0, by: -1) {
            let dt = calendar.date(byAdding: .day, value: -offset, to: base) ?? base
            seed = seed &* 1664525 &+ 1013904223
            let r = Double(seed % 100) / 100.0
            let boost = offset < 14 ? 0.35 : 0.0
            let v = r + boost
            let lvl: UInt8 = v < 0.16 ? 0 : (v < 0.40 ? 1 : (v < 0.66 ? 2 : (v < 0.88 ? 3 : 4)))
            let sec: Double = lvl == 0 ? 0 : Double(lvl) * 2400 + Double(seed % 1800)
            days140.append(WidgetDayEntry(date: dt, seconds: sec, level: lvl))
        }
        let weekValues: [Double] = [7560, 5760, 11520, 9000, 14760, 10080, 8280]
        let weekBars: [WidgetWeekdayBar] = (0..<7).map { idx in
            let dt = calendar.date(byAdding: .day, value: idx - 6, to: base) ?? base
            let wd = (calendar.component(.weekday, from: dt) + 5) % 7
            let ma = 8600 + Double(idx) * 280
            return WidgetWeekdayBar(date: dt, weekdayIndex: wd, seconds: weekValues[idx], rollingAverage: ma)
        }
        let pro2 = WidgetDeviceSummary(
            id: "placeholder-pro2",
            name: "AirPods Pro 2",
            shortName: "AirPods Pro 2",
            subtitle: "USB-C · A3048",
            assetName: "HardwareAirPodsPro2",
            fallbackSymbol: "airpodspro",
            seconds: 642 * 3600,
            share: 0.62,
            companionshipDays: 428,
            activeDays: 312,
            peakHour: 21,
            hours24: allHours
        )
        let max = WidgetDeviceSummary(
            id: "placeholder-max",
            name: "AirPods Max",
            shortName: "AirPods Max",
            subtitle: "USB-C · A3184",
            assetName: "HardwareAirPodsMax",
            fallbackSymbol: "airpodsmax",
            seconds: 286 * 3600,
            share: 0.28,
            companionshipDays: 245,
            activeDays: 164,
            peakHour: 22,
            hours24: allHours
        )
        let airpods4 = WidgetDeviceSummary(
            id: "placeholder-ap4",
            name: "AirPods 4",
            shortName: "AirPods 4",
            subtitle: "A3053",
            assetName: "HardwareAirPodsOpen",
            fallbackSymbol: "airpods.gen3",
            seconds: 102 * 3600,
            share: 0.10,
            companionshipDays: 98,
            activeDays: 56,
            peakHour: 8,
            hours24: allHours
        )
        return ResonanceWidgetSnapshot(
            schemaVersion: currentSchemaVersion,
            generatedAt: now,
            dayStart: base,
            timeZoneIdentifier: calendar.timeZone.identifier,
            themeColorRaw: themeColorRaw,
            todaySeconds: 8280,
            todayDecibels: 68.4,
            todayLoudShare: 0.04,
            todaySessions: 4,
            todayHours24: todayHours,
            todayTopDeviceName: "AirPods Pro 2",
            activeDayAverage: 6680,
            currentStreak: 14,
            longestStreak: 28,
            recent140Days: days140,
            activeDays140: days140.filter { $0.seconds > 0 }.count,
            totalSeconds140: days140.reduce(0) { $0 + $1.seconds },
            activeDays63: days140.suffix(63).filter { $0.seconds > 0 }.count,
            totalSeconds63: days140.suffix(63).reduce(0) { $0 + $1.seconds },
            allHours24: allHours,
            peakHour: 21,
            peakHourShare: 0.14,
            daypartShares: [0.12, 0.22, 0.28, 0.38],
            personaTitle: ReportLocalizationCache.localized("persona.arch.evening_resonator.title", value: "暮色共鸣者"),
            personaCode: "\(ReportLocalizationCache.localized("persona.pole.night", value: "夜行")) · \(ReportLocalizationCache.localized("persona.pole.immersive", value: "沉浸")) · \(ReportLocalizationCache.localized("persona.pole.gentle", value: "轻柔"))",
            personaSymbol: "waveform.badge.magnifyingglass",
            topDevices: [pro2, max, airpods4],
            totalDevicesCount: 3,
            last7Days: weekBars,
            last7TotalSeconds: weekValues.reduce(0, +),
            last7DailyAverage: weekValues.reduce(0, +) / 7.0,
            allTimeSeconds: 1030 * 3600,
            allTimeActiveDays: 412
        )
    }
}

enum ResonanceWidgetBridge {
    static let appGroupID = "group.app.fawen.resonance"
    private static let fileName = "resonance_widget_snapshot_v1.json"

    private static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent(fileName)
    }

    static func load() -> ResonanceWidgetSnapshot? {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(ResonanceWidgetSnapshot.self, from: data),
              decoded.schemaVersion == ResonanceWidgetSnapshot.currentSchemaVersion else {
            return nil
        }
        return decoded
    }

    static func save(_ snapshot: ResonanceWidgetSnapshot) {
        guard let url = fileURL,
              let data = try? JSONEncoder().encode(snapshot) else { return }
        // Use completeFileProtectionUntilFirstUserAuthentication so Lock Screen & background widget reloads succeed while locked.
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(resourceValues)
    }

    static func updateThemeColor(_ rawValue: String) {
        guard var existing = load(), existing.themeColorRaw != rawValue else { return }
        existing.themeColorRaw = rawValue
        save(existing)
    }

    static func clear() {
        guard let url = fileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
