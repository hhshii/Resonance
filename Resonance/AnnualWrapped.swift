import Foundation

enum AnnualWrappedConfig {
    static let targetYear = 2026

    static func gregorianCalendar(from calendar: Calendar) -> Calendar {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        g.locale = calendar.locale
        return g
    }

    static func isSeasonalBannerVisible(now: Date = .now, calendar: Calendar = .current) -> Bool {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-ResonanceForceWrapped2026") { return true }
        #endif
        let g = gregorianCalendar(from: calendar)
        let c = g.dateComponents([.year, .month], from: now)
        guard let y = c.year, let m = c.month else { return false }
        return (y == targetYear && m == 12) || (y == targetYear + 1 && m == 1)
    }

    static func yearRange(now: Date = .now, calendar: Calendar = .current) -> ClosedRange<Date>? {
        let g = gregorianCalendar(from: calendar)
        guard let jan1 = g.date(from: DateComponents(year: targetYear, month: 1, day: 1)),
              let dec31 = g.date(from: DateComponents(year: targetYear, month: 12, day: 31)) else { return nil }
        let upper = min(g.startOfDay(for: now), dec31)
        return upper >= jan1 ? jan1...upper : nil
    }
}

enum AnnualWrappedChapter: String, CaseIterable, Identifiable, Sendable, Equatable {
    case intro, total, monthly, weeklyRhythm, peakDay, streak, circadian, volumeTexture, headphones, persona
    var id: String { rawValue }
    var autoPlayDuration: TimeInterval {
        switch self {
        case .intro: 5.0
        case .peakDay: 5.5
        case .weeklyRhythm, .circadian, .volumeTexture: 6.0
        case .total, .monthly, .headphones, .persona: 6.5
        case .streak: 8.0
        }
    }
}

struct AnnualWrappedDeviceEntry: Identifiable, Sendable, Equatable {
    let id: String
    let headphone: Headphones
    let displayName: String
    let seconds: Double
    let activeDays: Int
    let share: Double
}

struct AnnualWrappedReport: Sendable {
    enum RhythmStyle: Sendable, Equatable { case weekendMore, weekdayMore, balanced }

    let year, activeDays, totalDaysInRange, sessions, equivalentAlbums: Int
    let startDate, endDate: Date
    let report: ListeningReport
    let persona: AcousticPersona
    let totalSeconds: Double
    let heatmapLevels: [Int]
    let monthlySeconds, weekdaySeconds, hourlySeconds: [Double]
    let peakMonthIndex, activeMonthCount, favoriteWeekdayIndex, longestStreak, goldenHour: Int
    let weekendShare, longestSessionSeconds, gentleShare, balancedShare, vividShare: Double
    let rhythmStyle: RhythmStyle
    let peakDay: ListeningDay?
    let longestSessionDate, longestStreakStart, longestStreakEnd, latestNightDate, earliestMorningDate: Date?
    let equivalentDecibels: Double?
    let topDevices: [AnnualWrappedDeviceEntry]
    let chapters: [AnnualWrappedChapter]

    var hasData: Bool { totalSeconds > 0 && activeDays > 0 }
    var activeDayRatio: Double { totalDaysInRange > 0 ? Double(activeDays) / Double(totalDaysInRange) : 0 }

    static func build(
        samples: [ListeningSample], headphones: [Headphones],
        now: Date = .now, calendar: Calendar = .current
    ) -> AnnualWrappedReport? {
        let cal = AnnualWrappedConfig.gregorianCalendar(from: calendar)
        guard let range = AnnualWrappedConfig.yearRange(now: now, calendar: cal),
              let endExcl = cal.dateInterval(of: .day, for: range.upperBound)?.end else { return nil }
        let start = range.lowerBound
        var yearSamples: [ListeningSample] = []
        for (index, sample) in samples.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return nil }
            if sample.end > start, sample.start < endExcl, ListeningReport.isValid(sample) {
                yearSamples.append(sample)
            }
        }
        guard !yearSamples.isEmpty, !Task.isCancelled else { return nil }

        let analysis = ListeningReport.analyze(
            yearSamples, range: .custom, device: "all", today: range.upperBound,
            calendar: cal, custom: range, includeAllDeviceSummaries: true
        )
        let report = analysis.report
        guard report.seconds > 0, !Task.isCancelled else { return nil }

        // 1. 26×7 quantile heatmap levels
        let activeSecs = report.days.map(\.seconds).filter { $0 > 0 }.sorted()
        let p90 = activeSecs.isEmpty ? 3600.0 : max(600.0, activeSecs[min(activeSecs.count - 1, Int(Double(activeSecs.count - 1) * 0.90))])
        let raw = report.days.map { d -> Int in
            guard d.seconds > 0 else { return 0 }
            let r = d.seconds / p90
            return r < 0.25 ? 1 : (r < 0.55 ? 2 : (r < 0.85 ? 3 : 4))
        }
        let targetCells = 182
        let heatmapLevels: [Int] = raw.isEmpty ? Array(repeating: 0, count: targetCells)
            : raw.count <= targetCells ? Array(repeating: 0, count: targetCells - raw.count) + raw
            : (0..<targetCells).map { slot in
                let lo = Int(Double(slot) / Double(targetCells) * Double(raw.count))
                let hi = max(lo + 1, Int(Double(slot + 1) / Double(targetCells) * Double(raw.count)))
                return raw[lo..<min(hi, raw.count)].max() ?? 0
            }

        // 2. Monthly totals, weekday/weekend split & longest streak
        var monthly = Array(repeating: 0.0, count: 12)
        var wdSum = 0.0, wdCnt = 0, weSum = 0.0, weCnt = 0
        var bestRun = 0, curRun = 0
        var bestStart: Date?, bestEnd: Date?, curStart: Date?

        for day in report.days {
            if day.seconds > 0 {
                let m = cal.component(.month, from: day.date)
                if (1...12).contains(m) { monthly[m - 1] += day.seconds }
                if (cal.component(.weekday, from: day.date) + 5) % 7 < 5 { wdSum += day.seconds; wdCnt += 1 }
                else { weSum += day.seconds; weCnt += 1 }
                if curRun == 0 { curStart = day.date }
                curRun += 1
                if curRun >= bestRun { bestRun = curRun; bestStart = curStart; bestEnd = day.date }
            } else { curRun = 0; curStart = nil }
        }

        let activeMonths = monthly.filter { $0 > 0 }.count
        let peakMonth = monthly.indices.max { monthly[$0] < monthly[$1] } ?? 0
        let weekdays = (0..<7).map { d in report.hoursByWeekday[(d * 24)..<(d * 24 + 24)].reduce(0, +) }
        let wdTotal = weekdays.reduce(0, +)
        let activeWds = weekdays.indices.filter { weekdays[$0] > 0 }
        let favWd = activeWds.max { weekdays[$0] < weekdays[$1] } ?? 0
        let wdAvg = wdCnt > 0 ? wdSum / Double(wdCnt) : 0, weAvg = weCnt > 0 ? weSum / Double(weCnt) : 0
        let rhythm: RhythmStyle = weAvg >= wdAvg * 1.12 ? .weekendMore
            : (wdAvg >= weAvg * 1.12 ? .weekdayMore : .balanced)

        // 3. 24-hour distribution + nocturnal/dawn bounds
        var hourly = Array(repeating: 0.0, count: 24)
        for (slot, sec) in report.hoursByWeekday.enumerated() { hourly[slot % 24] += sec }
        let goldenHour = hourly.indices.max { hourly[$0] < hourly[$1] } ?? 21

        // Use the report's actual local midnights. A 24-hour estimate can miss
        // the day near a DST change, so validate the interval before using it.
        let midnights = report.days.map(\.date) + [endExcl]
        func minuteOfDay(_ date: Date) -> Int? {
            let index = Int(date.timeIntervalSince(start) / 86_400)
            if report.days.indices.contains(index) {
                let midnight = midnights[index]
                let elapsed = date.timeIntervalSince(midnight)
                if elapsed >= 0, elapsed < 86_400, midnights[index + 1].timeIntervalSince(midnight) == 86_400 {
                    let seconds = Int(elapsed)
                    // Leave fractional instants bordering the next minute to Calendar.
                    if seconds % 60 != 59 || elapsed == Double(seconds) { return seconds / 60 }
                }
            }
            let parts = cal.dateComponents([.hour, .minute], from: date)
            guard let hour = parts.hour, let minute = parts.minute else { return nil }
            return hour * 60 + minute
        }

        var latestNight: Date?, earliestMorning: Date?
        var latestMin = -1, earliestMin = Int.max
        for (index, sample) in yearSamples.enumerated() {
            if index.isMultiple(of: 1024), Task.isCancelled { return nil }
            let endPt = min(sample.end, endExcl).addingTimeInterval(-1)
            if let minute = minuteOfDay(endPt), minute < 5 * 60, minute > latestMin {
                latestMin = minute
                latestNight = endPt
            }
            let s = max(sample.start, start)
            if let minute = minuteOfDay(s), (5 * 60..<9 * 60).contains(minute), minute < earliestMin {
                earliestMin = minute
                earliestMorning = s
            }
            if latestMin == 5 * 60 - 1, earliestMin == 5 * 60 { break }
        }

        // 4. Volume texture & ranked headphones
        let volTotal = report.byVolume.reduce(0, +)
        let gentle = volTotal > 0 ? report.byVolume[VolumeBand.quiet.rawValue] / volTotal : 0
        let balanced = volTotal > 0 ? (report.byVolume[VolumeBand.moderate.rawValue] + report.byVolume[VolumeBand.elevated.rawValue]) / volTotal : 0
        let vivid = volTotal > 0 ? (report.byVolume[VolumeBand.loud.rawValue] + report.byVolume[VolumeBand.veryLoud.rawValue]) / volTotal : 0

        let byID = Dictionary(uniqueKeysWithValues: headphones.map { ($0.id, $0) })
        let totalDev = analysis.devices.values.reduce(0, +)
        let topDevices = analysis.devices.filter { $0.value > 0 }.sorted { $0.value > $1.value }.map { id, sec in
            let hp = byID[id] ?? Headphones(id: id, name: id)
            return AnnualWrappedDeviceEntry(
                id: id, headphone: hp, displayName: hp.shortDisambiguatedName(among: headphones),
                seconds: sec, activeDays: report.deviceSummaries[id]?.activeDays ?? 0,
                share: totalDev > 0 ? sec / totalDev : 0
            )
        }

        // 5. Dynamic chapter pruning for sparse data
        var chapters: [AnnualWrappedChapter] = [.intro, .total]
        if activeMonths >= 2 { chapters.append(.monthly) }
        if activeWds.count >= 2 { chapters.append(.weeklyRhythm) }
        if report.insights.peak != nil { chapters.append(.peakDay) }
        if bestRun >= 2 { chapters.append(.streak) }
        if (hourly.max() ?? 0) > 0 { chapters.append(.circadian) }
        if report.decibels != nil && volTotal > 0 { chapters.append(.volumeTexture) }
        if !topDevices.isEmpty { chapters.append(.headphones) }
        chapters.append(.persona)

        return AnnualWrappedReport(
            year: AnnualWrappedConfig.targetYear, activeDays: report.insights.activeDays,
            totalDaysInRange: report.days.count, sessions: report.sessions,
            equivalentAlbums: max(1, Int(round(report.seconds / 2400.0))),
            startDate: report.days.first?.date ?? start, endDate: report.days.last?.date ?? range.upperBound,
            report: report, persona: AcousticPersona(report: report), totalSeconds: report.seconds,
            heatmapLevels: heatmapLevels, monthlySeconds: monthly, weekdaySeconds: weekdays, hourlySeconds: hourly,
            peakMonthIndex: peakMonth, activeMonthCount: activeMonths, favoriteWeekdayIndex: favWd,
            longestStreak: bestRun, goldenHour: goldenHour,
            weekendShare: wdTotal > 0 ? (weekdays[5] + weekdays[6]) / wdTotal : 0,
            longestSessionSeconds: report.longest, gentleShare: gentle, balancedShare: balanced, vividShare: vivid,
            rhythmStyle: rhythm, peakDay: report.insights.peak,
            longestSessionDate: report.longestSessionDate, longestStreakStart: bestStart, longestStreakEnd: bestEnd,
            latestNightDate: latestNight, earliestMorningDate: earliestMorning, equivalentDecibels: report.decibels,
            topDevices: topDevices, chapters: chapters
        )
    }
}
