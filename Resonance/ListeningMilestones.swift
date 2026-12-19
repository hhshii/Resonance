import Foundation

enum MilestoneCategory: String, CaseIterable, Identifiable, Sendable {
    case duration, streak, hearing, gear, habit, moments
    var id: String { rawValue }
    var titleKey: String { "milestones.cat.\(rawValue)" }
}

enum MilestoneShape: String, Sendable, Hashable { case hexagon, octagon, shield, scallop, disc, diamond }
enum MilestoneMetal: String, Sendable, Hashable { case sapphire, gold, emerald, copper, amethyst, titanium }
enum MilestoneGlyph: String, Sendable, Hashable {
    case wave, flame, earSafe, shieldCheck, feather, headphones, crown, moon, sun, bolt, clock
    case footprint, calendar, pause, balance, dualForm, switchGear, reunion, dial24, commute, sparkle, seasons, rings
}

struct ListeningMilestone: Identifiable, Sendable, Equatable {
    let id: String
    let category: MilestoneCategory
    let shape: MilestoneShape
    let metal: MilestoneMetal
    let glyph: MilestoneGlyph
    let badgeNum, badgeUnit, titleKey, descKey: String
    let unlocked: Bool
    let progress: Double
    let achievedDate: Date?
    let currentMetric: String
    let remainingMetric: String?
    let engraving: String
}

struct ListeningMilestonesSnapshot: Sendable, Equatable {
    static let empty = ListeningMilestonesSnapshot(items: [])

    let items: [ListeningMilestone]
    let litHours: [Bool]
    let soundAgeDays, totalActiveDays, distinctBrandCount: Int
    let inEarSeconds, overEarSeconds, openEarSeconds: Double
    var litHoursCount: Int { litHours.reduce(0) { $0 + ($1 ? 1 : 0) } }
    var unlockedCount: Int { items.reduce(0) { $0 + ($1.unlocked ? 1 : 0) } }
    var totalCount: Int { items.count }
    var nextMilestone: ListeningMilestone? { locked.first }

    var unlocked: [ListeningMilestone] {
        items.filter(\.unlocked).sorted {
            switch ($0.achievedDate, $1.achievedDate) {
            case let (l?, r?) where l != r: l > r
            default: false
            }
        }
    }
    var locked: [ListeningMilestone] {
        items.filter { !$0.unlocked }.sorted { $0.progress != $1.progress ? $0.progress > $1.progress : $0.id < $1.id }
    }

    init(
        items: [ListeningMilestone],
        litHours: [Bool] = Array(repeating: false, count: 24),
        soundAgeDays: Int = 0, totalActiveDays: Int = 0, distinctBrandCount: Int = 0,
        inEarSeconds: Double = 0, overEarSeconds: Double = 0, openEarSeconds: Double = 0
    ) {
        self.items = items
        self.litHours = litHours.count == 24 ? litHours : Array(repeating: false, count: 24)
        self.soundAgeDays = soundAgeDays
        self.totalActiveDays = totalActiveDays
        self.distinctBrandCount = distinctBrandCount
        self.inEarSeconds = inEarSeconds
        self.overEarSeconds = overEarSeconds
        self.openEarSeconds = openEarSeconds
    }

    private enum FormFactor { case inEar, overEar, openEar, unknown }

    private struct RunTracker {
        var run = 0, best = 0
        var achieved: Date?
        mutating func step(_ active: Bool, goal: Int, on date: Date) {
            if active {
                run += 1
                best = max(best, run)
                if achieved == nil, run >= goal { achieved = date }
            } else {
                run = 0
            }
        }
    }

    /// Cached per-calendar-day boundaries so 99.5%+ of chronological samples evaluate with ZERO ICU Calendar calls.
    private struct DayCache {
        let cal: Calendar
        var anchor: Date?
        var startT: Double = .infinity
        var endT: Double = -.infinity
        var date: Date = .distantPast
        var dayNum: Int = 0
        var isNormal24h = true
        var year = 0, month = 0, day = 0
        var nightS = 0.0, nightE = 0.0
        var dawnS = 0.0, dawnE = 0.0
        var qmEarlyE = 0.0, qmLateS = 0.0
        var amS = 0.0, amE = 0.0
        var pmS = 0.0, pmE = 0.0

        init(cal: Calendar) { self.cal = cal }

        mutating func load(for t: Double) {
            if t >= startT && t < endT { return }
            let d = Date(timeIntervalSinceReferenceDate: t)
            let interval = cal.dateInterval(of: .day, for: d)
            let sDate = interval?.start ?? cal.startOfDay(for: d)
            let eDate = interval?.end ?? sDate.addingTimeInterval(86400)
            let newStart = sDate.timeIntervalSinceReferenceDate
            let newEnd = eDate.timeIntervalSinceReferenceDate
            if let a = anchor {
                if abs(newStart - endT) < 1e-3 { dayNum += 1 }
                else { dayNum = cal.dateComponents([.day], from: a, to: sDate).day ?? 0 }
            } else {
                anchor = sDate
                dayNum = 0
            }
            (startT, endT, date) = (newStart, newEnd, sDate)
            let comps = cal.dateComponents([.year, .month, .day], from: sDate)
            (year, month, day) = (comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
            isNormal24h = abs((newEnd - newStart) - 86400) < 1e-3
            if isNormal24h {
                (nightS, nightE) = (newStart + 7200, newStart + 18000)
                (dawnS, dawnE) = (newStart + 18000, newStart + 25200)
                (qmEarlyE, qmLateS) = (newStart + 18000, newStart + 82800)
                (amS, amE) = (newStart + 27000, newStart + 34200)
                (pmS, pmE) = (newStart + 63000, newStart + 70200)
            } else {
                func ts(_ h: Int, _ m: Int) -> Double {
                    cal.date(bySettingHour: h, minute: m, second: 0, of: sDate)?.timeIntervalSinceReferenceDate ?? newStart
                }
                (nightS, nightE) = (ts(2, 0), ts(5, 0))
                (dawnS, dawnE) = (ts(5, 0), ts(7, 0))
                (qmEarlyE, qmLateS) = (ts(5, 0), ts(23, 0))
                (amS, amE) = (ts(7, 30), ts(9, 30))
                (pmS, pmE) = (ts(17, 30), ts(19, 30))
            }
        }
    }

    @inline(__always)
    private static func spanOverlap(_ s: Double, _ e: Double, _ ws: Double, _ we: Double) -> Double {
        let a = s > ws ? s : ws, b = e < we ? e : we
        return b > a ? b - a : 0
    }

    private static func formFactor(for kind: HeadphoneVisualKind) -> FormFactor {
        switch kind {
        case .airPodsMax, .studioOverEar: .overEar
        case .airPodsProCase, .airPodsPro, .airPodsOpen, .airPodsClassic, .genericInEar: .inEar
        case .genericOpenEar, .genericEarClip: .openEar
        case .unknown: .unknown
        }
    }

    static func evaluate(
        index: ListeningSampleIndex,
        headphones: [Headphones],
        now: Date = .now,
        calendar: Calendar = .current,
        duration: (Double) -> String = L10n.duration,
        precomputedAllReport: ListeningReport? = nil
    ) -> ListeningMilestonesSnapshot {
        let report = precomputedAllReport ?? ListeningReport.analyze(
            index, range: .all, device: "all", today: now, calendar: calendar, includeAllDeviceSummaries: true
        ).report
        let days = report.days

        // 1. Daily pass: cumulative hours, active days, streaks, weeks, months, hearing health, WHO dose & seasons
        let hourSpecs: [(id: String, hours: Double, num: String, shape: MilestoneShape, metal: MilestoneMetal, glyph: MilestoneGlyph)] = [
            ("hours10", 10, "10", .disc, .copper, .wave),
            ("hours100", 100, "100", .hexagon, .titanium, .wave),
            ("hours500", 500, "500", .hexagon, .sapphire, .wave),
            ("hours1000", 1000, "1K", .hexagon, .gold, .crown),
        ]
        let streakSpecs: [(id: String, days: Int, num: String, metal: MilestoneMetal)] = [
            ("streak7", 7, "7", .copper), ("streak30", 30, "30", .gold), ("streak100", 100, "100", .amethyst),
        ]
        var hourAchieved: [String: Date] = [:], streakAchieved: [String: Date] = [:]
        var runningSec = 0.0, totalActiveDays = 0, bestDaySec = 0.0, run = 0
        var active100Date: Date?, active365Date: Date?, day8hDate: Date?, peakWeekDate: Date?

        var isoCal = calendar; isoCal.firstWeekday = 2; isoCal.minimumDaysInFirstWeek = 4
        var weekEnd = Date.distantPast, weekSec = 0.0, bestWeekSec = 0.0
        var monthEnd = Date.distantPast, monthTotal = 30, monthActive = 0, curMonth = 1
        var bestMonthRatio = 0.0, bestMonthActive = 0, bestMonthTotal = 30, perfectMonthDays = 0
        var perfectMonthDate: Date?

        var priorActive = 0, zeroGap = 0, bestRestReturn = 0, bestPendingRest = 0
        var earHolidayDate: Date?

        var safeRun = RunTracker(), zeroLoudRun = RunTracker()
        var safeCalmDays = 0, gentleMonthDate: Date?
        var gentleSecRun = 0.0, velvetEarDate: Date?, whisperSecRun = 0.0, whisper20hDate: Date?
        var activeDBDays: [(date: Date, db: Double)] = []
        activeDBDays.reserveCapacity(days.count)

        var dayWHO = [Double](), activePrefix = [0]
        dayWHO.reserveCapacity(days.count); activePrefix.reserveCapacity(days.count + 1)
        var rolling7WHO = 0.0, whoRun = 0, bestWhoDays = 0
        var whoMonthDate: Date?
        let whoBudget = 40.0 * 3600.0

        var bestWeekendSec = 0.0, satSec = 0.0
        var weekendDate: Date?, satDate: Date?
        var seasonSec = [0.0, 0.0, 0.0, 0.0], fourSeasonsDate: Date?
        let seasonGoal = 30.0 * 3600.0
        var weekday = days.first.map { calendar.component(.weekday, from: $0.date) } ?? 1

        for (i, day) in days.enumerated() {
            if !(day.date < weekEnd) {
                weekEnd = isoCal.dateInterval(of: .weekOfYear, for: day.date)?.end ?? weekEnd
                weekSec = 0
            }
            weekSec += day.seconds
            bestWeekSec = max(bestWeekSec, weekSec)
            if peakWeekDate == nil, weekSec >= 40 * 3600 { peakWeekDate = day.date }

            if !(day.date < monthEnd) {
                monthEnd = calendar.dateInterval(of: .month, for: day.date)?.end ?? monthEnd
                monthTotal = calendar.range(of: .day, in: .month, for: day.date)?.count ?? 30
                curMonth = calendar.component(.month, from: day.date)
                monthActive = 0
            }

            if day.seconds > 0 {
                totalActiveDays += 1
                if active100Date == nil, totalActiveDays >= 100 { active100Date = day.date }
                if active365Date == nil, totalActiveDays >= 365 { active365Date = day.date }
                bestDaySec = max(bestDaySec, day.seconds)
                if day8hDate == nil, day.seconds >= 8 * 3600 { day8hDate = day.date }

                runningSec += day.seconds
                for s in hourSpecs where hourAchieved[s.id] == nil && runningSec >= s.hours * 3600 { hourAchieved[s.id] = day.date }

                seasonSec[curMonth >= 3 && curMonth <= 5 ? 0 : curMonth >= 6 && curMonth <= 8 ? 1 : curMonth >= 9 && curMonth <= 11 ? 2 : 3] += day.seconds
                if fourSeasonsDate == nil, seasonSec.allSatisfy({ $0 >= seasonGoal }) { fourSeasonsDate = day.date }

                monthActive += 1
                if monthTotal >= 28 {
                    let ratio = Double(monthActive) / Double(monthTotal)
                    if ratio > bestMonthRatio || (ratio == bestMonthRatio && monthActive > bestMonthActive) {
                        (bestMonthRatio, bestMonthActive, bestMonthTotal) = (ratio, monthActive, monthTotal)
                    }
                    if perfectMonthDate == nil, monthActive >= monthTotal {
                        (perfectMonthDate, perfectMonthDays) = (day.date, monthTotal)
                    }
                }

                if priorActive >= 7 {
                    bestRestReturn = max(bestRestReturn, zeroGap)
                    if earHolidayDate == nil, zeroGap >= 3 { earHolidayDate = day.date }
                }
                priorActive += 1; zeroGap = 0

                run += 1
                for s in streakSpecs where streakAchieved[s.id] == nil && run >= s.days { streakAchieved[s.id] = day.date }

                let db = day.decibels
                if let db { activeDBDays.append((day.date, db)) }
                let loud = day.byVolume[VolumeBand.loud.rawValue] + day.byVolume[VolumeBand.veryLoud.rawValue]
                safeRun.step(db.map { $0 < 80 } ?? false, goal: 7, on: day.date)
                zeroLoudRun.step(db != nil && loud < 1, goal: 7, on: day.date)
                if db.map({ $0 < 75 }) ?? false {
                    safeCalmDays += 1
                    if gentleMonthDate == nil, safeCalmDays >= 30 { gentleMonthDate = day.date }
                }
                let quiet = day.byVolume[VolumeBand.quiet.rawValue]
                whisperSecRun += quiet
                if whisper20hDate == nil, whisperSecRun >= 20 * 3600 { whisper20hDate = day.date }
                gentleSecRun += quiet + day.byVolume[VolumeBand.moderate.rawValue]
                if velvetEarDate == nil, gentleSecRun >= 50 * 3600 { velvetEarDate = day.date }
            } else {
                run = 0
                zeroLoudRun.run = 0
                if priorActive >= 7 { zeroGap += 1; bestPendingRest = max(bestPendingRest, zeroGap) }
            }

            let dailyEnergy = (day.seconds > 0 ? day.decibels.map { day.seconds * pow(10, ($0 - 80) / 10) } : nil) ?? 0
            dayWHO.append(dailyEnergy)
            rolling7WHO += dailyEnergy - (i >= 7 ? dayWHO[i - 7] : 0)
            activePrefix.append(activePrefix[i] + (day.seconds > 0 ? 1 : 0))
            if max(0, rolling7WHO) / whoBudget <= 1.0 + 1e-9 {
                whoRun += 1
                let win = min(whoRun, 30)
                let actWin = activePrefix[i + 1] - activePrefix[i + 1 - win]
                if whoRun >= 30, actWin >= 10 {
                    bestWhoDays = 30
                    if whoMonthDate == nil { whoMonthDate = day.date }
                } else if whoMonthDate == nil {
                    bestWhoDays = max(bestWhoDays, min(min(win, actWin * 3), 29))
                }
            } else {
                whoRun = 0
            }

            if i > 0 { weekday = (weekday % 7) + 1 }
            if weekday == 7 {
                (satDate, satSec) = (day.date, day.seconds)
                bestWeekendSec = max(bestWeekendSec, day.seconds)
                if weekendDate == nil, day.seconds >= 6 * 3600 { weekendDate = day.date }
            } else if weekday == 1 {
                let adj = satDate != nil && abs(day.date.timeIntervalSince(satDate!) - 86400) < 7200
                let sum = (adj ? satSec : 0) + day.seconds
                bestWeekendSec = max(bestWeekendSec, sum)
                if weekendDate == nil, sum >= 6 * 3600 { weekendDate = day.date }
                (satDate, satSec) = (nil, 0)
            } else {
                (satDate, satSec) = (nil, 0)
            }
        }

        // O(N) monotonic-queue window for steadyEar (14 active days within 6.0 dB spread)
        var minQ = [Int](), maxQ = [Int](), minH = 0, maxH = 0, left = 0, bestSteady = 0
        var steadyDate: Date?
        for r in activeDBDays.indices {
            let v = activeDBDays[r].db
            while minQ.count > minH && activeDBDays[minQ.last!].db >= v { minQ.removeLast() }
            while maxQ.count > maxH && activeDBDays[maxQ.last!].db <= v { maxQ.removeLast() }
            minQ.append(r); maxQ.append(r)
            while activeDBDays[maxQ[maxH]].db - activeDBDays[minQ[minH]].db > 6.0 + 1e-9 {
                left += 1
                if minQ[minH] < left { minH += 1 }
                if maxQ[maxH] < left { maxH += 1 }
            }
            let len = r - left + 1
            bestSteady = max(bestSteady, len)
            if steadyDate == nil, len >= 14 { steadyDate = activeDBDays[r].date }
        }

        // 2. Ultra-fast zero-Calendar-per-sample chronological scan with integer device indexing
        let nameByID = Dictionary(uniqueKeysWithValues: headphones.map { ($0.id, $0.shortDisambiguatedName(among: headphones)) })
        let ffByID = Dictionary(uniqueKeysWithValues: headphones.map { ($0.id, formFactor(for: resolvedVisualKind(for: $0))) })

        var devIndex: [String: Int] = [:]
        devIndex.reserveCapacity(headphones.count + 4)
        var devIDs: [String] = []
        var devFF: [FormFactor] = []
        var devBrand: [String?] = []
        var devModelKey: [String] = []
        for hp in headphones {
            guard hp.id != "unknown", devIndex[hp.id] == nil else { continue }
            devIndex[hp.id] = devIDs.count
            devIDs.append(hp.id)
            devFF.append(ffByID[hp.id] ?? .unknown)
            devBrand.append(resolvedBrandName(for: hp))
            devModelKey.append(distinctModelKey(for: hp))
        }
        var seenDevArr = Array(repeating: false, count: devIDs.count)
        var perDevSec = Array(repeating: 0.0, count: devIDs.count)
        var lastDevDay = Array(repeating: Int.min, count: devIDs.count)
        var unknownSec = 0.0
        var seenDevCount = 0

        func resolveDevIdx(_ id: String) -> Int {
            if id == "unknown" { return -1 }
            if let idx = devIndex[id] { return idx }
            let idx = devIDs.count
            devIndex[id] = idx
            devIDs.append(id); devFF.append(.unknown); devBrand.append(nil); devModelKey.append(id)
            seenDevArr.append(false); perDevSec.append(0); lastDevDay.append(Int.min)
            return idx
        }

        let samples = index.isChronological ? index.samples : index.samples.filter(ListeningReport.isValid).sorted { $0.start != $1.start ? $0.start < $1.start : $0.end < $1.end }

        var brandModels: [String: Set<String>] = [:], brandDates: [Int: (Date, String)] = [:]
        var fifthDevDate: Date?, crossBrandDate: Date?, dev100Date: Date?, dev500Date: Date?, dualFormDate: Date?
        var dev100ID: String?, dev500ID: String?
        var runInEar = 0.0, runOverEar = 0.0, maxDevDay = 0, maxReunion = 0
        var dailySwitchDate: Date?, oldFriendDate: Date?

        // Per-day compact trackers (keyed by integer dayNum -> zero Date hashing!)
        var devMaskByDay: [Int: Set<Int>] = [:]
        var curDayIdx = Int.min, curDayDevs: UInt64 = 0, curDayDevCount = 0
        var curNightDay = Int.min, curNightSec = 0.0, nightOverflow: [Int: Double] = [:]
        var curDawnDay = Int.min, curDawnSec = 0.0, dawnOverflow: [Int: Double] = [:]

        var litMask: UInt32 = 0
        var all24Date: Date?
        var earliestStartT = Double.infinity, earliestDayNum = 0, latestEndT = -Double.infinity, latestDayNum = 0
        var soundRingsDate: Date?
        let soundAgeGoal = 365 * 3

        var maxNight = 0.0, maxDawn = 0.0, quietMidSec = 0.0, amCommute = 0.0, pmCommute = 0.0
        var firstNightDate: Date?, firstDawnDate: Date?, quietMidDate: Date?, commuteDate: Date?

        var sEndT = -Double.infinity, sSec = 0.0, sStartDayNum = 0, sStartDate = Date.distantPast
        var marathonDate: Date?, midCrossDate: Date?, nyeDate: Date?
        var bestMidCross = 0.0, nyeSec = 0.0, nyeYear = 0, nyePre = false, nyePost = false

        var dayCache = DayCache(cal: calendar)
        var lastDevStr = "", lastDevIdx = -2

        for (offset, sample) in samples.enumerated() {
            if offset.isMultiple(of: 4096), Task.isCancelled { return .empty }
            let sT = sample.start.timeIntervalSinceReferenceDate
            let eT = sample.end.timeIntervalSinceReferenceDate
            let dur = eT - sT
            guard dur > 0 && sample.decibels.isFinite && sample.decibels >= 0 && sample.decibels <= 140 else { continue }

            dayCache.load(for: sT)
            let sDayNum = dayCache.dayNum
            let sDayDate = dayCache.date
            let singleDay = eT <= dayCache.endT

            if sT < earliestStartT { earliestStartT = sT; earliestDayNum = sDayNum }
            let effEndT = eT - 1e-6 > sT ? eT - 1e-6 : sT

            // Device index (1-element cache hits ~98% of consecutive samples!)
            let dIdx: Int
            if sample.device == lastDevStr {
                dIdx = lastDevIdx
            } else {
                dIdx = resolveDevIdx(sample.device)
                lastDevStr = sample.device; lastDevIdx = dIdx
            }

            if singleDay {
                if eT > latestEndT { latestEndT = eT; latestDayNum = sDayNum }
                if soundRingsDate == nil, (sDayNum - earliestDayNum) + 1 >= soundAgeGoal { soundRingsDate = sDayDate }

                // 24h bitmask: pure O(1) integer math on normal 24h days!
                if litMask != 0x00FF_FFFF {
                    if dayCache.isNormal24h {
                        let h0 = max(0, min(23, Int((sT - dayCache.startT) / 3600)))
                        let h1 = max(h0, min(23, Int((effEndT - dayCache.startT) / 3600)))
                        let bits: UInt32 = (UInt32(1) << (h1 - h0 + 1) &- 1) << h0
                        litMask |= bits
                        if litMask == 0x00FF_FFFF, all24Date == nil { all24Date = sDayDate }
                    } else {
                        var cur = sample.start
                        while cur < sample.end {
                            let h = calendar.component(.hour, from: cur)
                            if (0..<24).contains(h) { litMask |= (1 << h) }
                            if litMask == 0x00FF_FFFF, all24Date == nil { all24Date = sDayDate; break }
                            guard let nx = calendar.dateInterval(of: .hour, for: cur)?.end, nx > cur else { break }
                            cur = nx
                        }
                    }
                }

                // Device stats (flat array access, ZERO String hashing!)
                if dIdx >= 0 {
                    if !seenDevArr[dIdx] {
                        seenDevArr[dIdx] = true
                        seenDevCount += 1
                        if seenDevCount == 5 { fifthDevDate = sDayDate }
                        if let brand = devBrand[dIdx] {
                            let isNew = brandModels[brand] == nil
                            var models = brandModels[brand, default: []]
                            if models.insert(devModelKey[dIdx]).inserted {
                                brandModels[brand] = models
                                if isNew, brandModels.count == 3, crossBrandDate == nil { crossBrandDate = sDayDate }
                                for tier in [3, 5, 8] where brandDates[tier] == nil && models.count >= tier { brandDates[tier] = (sDayDate, brand) }
                            }
                        }
                    }
                    let prev = lastDevDay[dIdx]
                    if prev != Int.min {
                        let gap = sDayNum - prev
                        if gap > maxReunion { maxReunion = gap }
                        if oldFriendDate == nil, gap >= 180 { oldFriendDate = sDayDate }
                        if sDayNum > prev { lastDevDay[dIdx] = sDayNum }
                    } else {
                        lastDevDay[dIdx] = sDayNum
                    }
                    let dSec = perDevSec[dIdx] + dur
                    perDevSec[dIdx] = dSec
                    if dev100Date == nil, dSec >= 100 * 3600 { (dev100Date, dev100ID) = (sDayDate, devIDs[dIdx]) }
                    if dev500Date == nil, dSec >= 500 * 3600 { (dev500Date, dev500ID) = (sDayDate, devIDs[dIdx]) }
                    if dualFormDate == nil {
                        let ff = devFF[dIdx]
                        if ff == .inEar { runInEar += dur } else if ff == .overEar { runOverEar += dur }
                        if runInEar >= 5 * 3600, runOverEar >= 5 * 3600 { dualFormDate = sDayDate }
                    }
                    // Daily switcher: 64-bit bitmask fast path (zero allocations for <=64 devices!)
                    if dIdx < 64 && devMaskByDay[sDayNum] == nil {
                        if sDayNum != curDayIdx { curDayIdx = sDayNum; curDayDevs = 0; curDayDevCount = 0 }
                        let bit = UInt64(1) << dIdx
                        if (curDayDevs & bit) == 0 {
                            curDayDevs |= bit; curDayDevCount += 1
                            if curDayDevCount > maxDevDay { maxDevDay = curDayDevCount }
                            if dailySwitchDate == nil, curDayDevCount >= 3 { dailySwitchDate = sDayDate }
                        }
                    } else {
                        var set = devMaskByDay[sDayNum, default: []]
                        if sDayNum == curDayIdx && curDayDevs != 0 {
                            var m = curDayDevs; while m != 0 { set.insert(m.trailingZeroBitCount); m &= m &- 1 }; curDayDevs = 0
                        }
                        if set.insert(dIdx).inserted {
                            devMaskByDay[sDayNum] = set
                            if set.count > maxDevDay { maxDevDay = set.count }
                            if dailySwitchDate == nil, set.count >= 3 { dailySwitchDate = sDayDate }
                        }
                    }
                } else {
                    unknownSec += dur
                    if dev100Date == nil, unknownSec >= 100 * 3600 { (dev100Date, dev100ID) = (sDayDate, "unknown") }
                    if dev500Date == nil, unknownSec >= 500 * 3600 { (dev500Date, dev500ID) = (sDayDate, "unknown") }
                }

                // Continuous session (<= 20 min gap)
                if sT - sEndT <= 1200 {
                    let effS = sT > sEndT ? sT : sEndT
                    if eT > effS { sSec += eT - effS }
                    if eT > sEndT { sEndT = eT }
                } else {
                    (sEndT, sSec, sStartDayNum, sStartDate, nyeYear, nyePre, nyePost) = (eT, dur, sDayNum, sDayDate, 0, false, false)
                }
                if marathonDate == nil, sSec >= 3 * 3600 { marathonDate = sStartDate }
                if sDayNum > sStartDayNum {
                    if sSec > bestMidCross { bestMidCross = sSec }
                    if midCrossDate == nil, sSec >= 3600 { midCrossDate = sDayDate }
                }
                // NYE check: ONLY runs on Dec 31 or Jan 1 (skips 99.5% of samples in 1 int check!)
                if nyeDate == nil, (dayCache.month == 12 && dayCache.day == 31) || (dayCache.month == 1 && dayCache.day == 1) {
                    let ty = dayCache.month == 12 ? dayCache.year + 1 : dayCache.year
                    let jan1T = dayCache.month == 12 ? dayCache.endT : dayCache.startT
                    if sT < jan1T && eT > jan1T {
                        (nyeDate, nyeSec) = (Date(timeIntervalSinceReferenceDate: jan1T), sSec)
                    } else {
                        if min(eT, jan1T) > max(sT, jan1T - 600) {
                            if nyeYear != ty { (nyeYear, nyePre, nyePost) = (ty, false, false) }
                            nyePre = true
                        }
                        if min(eT, jan1T + 600) > max(sT, jan1T), nyeYear == ty { nyePost = true }
                        if nyeYear == ty, nyePre, nyePost { (nyeDate, nyeSec) = (Date(timeIntervalSinceReferenceDate: jan1T), sSec) }
                    }
                }

                // Pure float window overlaps (ZERO Calendar calls!)
                let nOv = spanOverlap(sT, eT, dayCache.nightS, dayCache.nightE)
                if nOv > 0 {
                    let u: Double
                    if sDayNum == curNightDay { curNightSec += nOv; u = curNightSec }
                    else if sDayNum > curNightDay { curNightDay = sDayNum; curNightSec = (nightOverflow[sDayNum] ?? 0) + nOv; u = curNightSec }
                    else { u = (nightOverflow[sDayNum] ?? 0) + nOv; nightOverflow[sDayNum] = u }
                    if u > maxNight { maxNight = u }
                    if firstNightDate == nil, u >= 1800 { firstNightDate = sDayDate }
                }
                let dOv = spanOverlap(sT, eT, dayCache.dawnS, dayCache.dawnE)
                if dOv > 0 {
                    let u: Double
                    if sDayNum == curDawnDay { curDawnSec += dOv; u = curDawnSec }
                    else if sDayNum > curDawnDay { curDawnDay = sDayNum; curDawnSec = (dawnOverflow[sDayNum] ?? 0) + dOv; u = curDawnSec }
                    else { u = (dawnOverflow[sDayNum] ?? 0) + dOv; dawnOverflow[sDayNum] = u }
                    if u > maxDawn { maxDawn = u }
                    if firstDawnDate == nil, u >= 1200 { firstDawnDate = sDayDate }
                }
                if sample.decibels < 70 {
                    let qm = spanOverlap(sT, eT, dayCache.startT, dayCache.qmEarlyE) + spanOverlap(sT, eT, dayCache.qmLateS, dayCache.endT)
                    if qm > 0 {
                        quietMidSec += qm
                        if quietMidDate == nil, quietMidSec >= 36000 { quietMidDate = sDayDate }
                    }
                }
                amCommute += spanOverlap(sT, eT, dayCache.amS, dayCache.amE)
                pmCommute += spanOverlap(sT, eT, dayCache.pmS, dayCache.pmE)
                if commuteDate == nil, amCommute >= 72000, pmCommute >= 72000 { commuteDate = sDayDate }
            } else {
                // Rare cross-midnight sample (<0.5% of samples): exact multi-day walk using DayCache
                var endCache = dayCache
                endCache.load(for: effEndT)
                let eDayNum = endCache.dayNum
                let eDayDate = endCache.date
                if eT > latestEndT { latestEndT = eT; latestDayNum = eDayNum }
                if soundRingsDate == nil, (eDayNum - earliestDayNum) + 1 >= soundAgeGoal { soundRingsDate = eDayDate }

                if litMask != 0x00FF_FFFF {
                    if dur >= 86400 {
                        litMask = 0x00FF_FFFF
                        if all24Date == nil { all24Date = sDayDate }
                    } else {
                        var cur = sample.start
                        while cur < sample.end {
                            let h = calendar.component(.hour, from: cur)
                            if (0..<24).contains(h) { litMask |= (1 << h) }
                            if litMask == 0x00FF_FFFF, all24Date == nil { all24Date = calendar.startOfDay(for: cur); break }
                            guard let nx = calendar.dateInterval(of: .hour, for: cur)?.end, nx > cur else { break }
                            cur = nx
                        }
                    }
                }

                if dIdx >= 0 {
                    if !seenDevArr[dIdx] {
                        seenDevArr[dIdx] = true; seenDevCount += 1
                        if seenDevCount == 5 { fifthDevDate = sDayDate }
                        if let brand = devBrand[dIdx] {
                            let isNew = brandModels[brand] == nil
                            var models = brandModels[brand, default: []]
                            if models.insert(devModelKey[dIdx]).inserted {
                                brandModels[brand] = models
                                if isNew, brandModels.count == 3, crossBrandDate == nil { crossBrandDate = sDayDate }
                                for tier in [3, 5, 8] where brandDates[tier] == nil && models.count >= tier { brandDates[tier] = (sDayDate, brand) }
                            }
                        }
                    }
                    let prev = lastDevDay[dIdx]
                    if prev != Int.min {
                        let gap = sDayNum - prev
                        if gap > maxReunion { maxReunion = gap }
                        if oldFriendDate == nil, gap >= 180 { oldFriendDate = sDayDate }
                        if eDayNum > prev { lastDevDay[dIdx] = eDayNum }
                    } else {
                        lastDevDay[dIdx] = eDayNum
                    }
                    let dSec = perDevSec[dIdx] + dur
                    perDevSec[dIdx] = dSec
                    if dev100Date == nil, dSec >= 100 * 3600 { (dev100Date, dev100ID) = (calendar.startOfDay(for: sample.end), devIDs[dIdx]) }
                    if dev500Date == nil, dSec >= 500 * 3600 { (dev500Date, dev500ID) = (calendar.startOfDay(for: sample.end), devIDs[dIdx]) }
                    if dualFormDate == nil {
                        let ff = devFF[dIdx]
                        if ff == .inEar { runInEar += dur } else if ff == .overEar { runOverEar += dur }
                        if runInEar >= 5 * 3600, runOverEar >= 5 * 3600 { dualFormDate = eDayDate }
                    }
                } else {
                    unknownSec += dur
                    if dev100Date == nil, unknownSec >= 100 * 3600 { (dev100Date, dev100ID) = (calendar.startOfDay(for: sample.end), "unknown") }
                    if dev500Date == nil, unknownSec >= 500 * 3600 { (dev500Date, dev500ID) = (calendar.startOfDay(for: sample.end), "unknown") }
                }

                if sT - sEndT <= 1200 {
                    let effS = sT > sEndT ? sT : sEndT
                    if eT > effS { sSec += eT - effS }
                    if eT > sEndT { sEndT = eT }
                } else {
                    (sEndT, sSec, sStartDayNum, sStartDate, nyeYear, nyePre, nyePost) = (eT, dur, sDayNum, sDayDate, 0, false, false)
                }
                if marathonDate == nil, sSec >= 3 * 3600 { marathonDate = sStartDate }
                if eDayNum > sStartDayNum {
                    if sSec > bestMidCross { bestMidCross = sSec }
                    if midCrossDate == nil, sSec >= 3600 { midCrossDate = eDayDate }
                }
                if nyeDate == nil, endCache.year > dayCache.year || (dayCache.month == 12 && dayCache.day == 31) || (endCache.month == 1 && endCache.day == 1) {
                    let ty = endCache.month == 12 ? endCache.year + 1 : endCache.year
                    if let jan1 = calendar.date(from: DateComponents(year: ty, month: 1, day: 1)) {
                        let jan1T = jan1.timeIntervalSinceReferenceDate
                        if sT < jan1T && eT > jan1T { (nyeDate, nyeSec) = (jan1, sSec) }
                    }
                }

                var walk = dayCache
                while true {
                    let dn = walk.dayNum, dd = walk.date
                    if dIdx >= 0 {
                        var set = devMaskByDay[dn, default: []]
                        if dn == curDayIdx && curDayDevs != 0 {
                            var m = curDayDevs; while m != 0 { set.insert(m.trailingZeroBitCount); m &= m &- 1 }; curDayDevs = 0
                        }
                        if set.insert(dIdx).inserted {
                            devMaskByDay[dn] = set
                            if set.count > maxDevDay { maxDevDay = set.count }
                            if dailySwitchDate == nil, set.count >= 3 { dailySwitchDate = dd }
                        }
                    }
                    let nOv = spanOverlap(sT, eT, walk.nightS, walk.nightE)
                    if nOv > 0 {
                        let base = dn == curNightDay ? curNightSec : (nightOverflow[dn] ?? 0)
                        let u = base + nOv
                        if dn == curNightDay { curNightSec = u } else { nightOverflow[dn] = u }
                        if u > maxNight { maxNight = u }
                        if firstNightDate == nil, u >= 1800 { firstNightDate = dd }
                    }
                    let dOv = spanOverlap(sT, eT, walk.dawnS, walk.dawnE)
                    if dOv > 0 {
                        let base = dn == curDawnDay ? curDawnSec : (dawnOverflow[dn] ?? 0)
                        let u = base + dOv
                        if dn == curDawnDay { curDawnSec = u } else { dawnOverflow[dn] = u }
                        if u > maxDawn { maxDawn = u }
                        if firstDawnDate == nil, u >= 1200 { firstDawnDate = dd }
                    }
                    if sample.decibels < 70 {
                        let qm = spanOverlap(sT, eT, walk.startT, walk.qmEarlyE) + spanOverlap(sT, eT, walk.qmLateS, walk.endT)
                        if qm > 0 {
                            quietMidSec += qm
                            if quietMidDate == nil, quietMidSec >= 36000 { quietMidDate = dd }
                        }
                    }
                    amCommute += spanOverlap(sT, eT, walk.amS, walk.amE)
                    pmCommute += spanOverlap(sT, eT, walk.pmS, walk.pmE)
                    if commuteDate == nil, amCommute >= 72000, pmCommute >= 72000 { commuteDate = dd }
                    if walk.dayNum >= eDayNum { break }
                    walk.load(for: walk.endT)
                }
            }
        }

        // 3. Snapshot dimensions & device summary rollups
        let litHours = (0..<24).map { (litMask & (1 << $0)) != 0 }
        let litCount = litMask.nonzeroBitCount
        let soundAgeDays = earliestStartT.isFinite && latestEndT.isFinite ? max(1, (latestDayNum - earliestDayNum) + 1) : 0

        var inEarSec = 0.0, overEarSec = 0.0, openEarSec = 0.0
        var bestSpanDays = 0, bestSpanDate: Date?, bestSpanName: String?
        for (id, sum) in report.deviceSummaries {
            switch ffByID[id] ?? .unknown {
            case .inEar: inEarSec += sum.seconds
            case .overEar: overEarSec += sum.seconds
            case .openEar: openEarSec += sum.seconds
            case .unknown: break
            }
            if let f = sum.firstDate, let l = sum.lastDate {
                let s = calendar.startOfDay(for: f), e = calendar.startOfDay(for: l)
                let span = max(1, (calendar.dateComponents([.day], from: s, to: e).day ?? 0) + 1)
                if span > bestSpanDays {
                    (bestSpanDays, bestSpanName) = (span, nameByID[id] ?? id)
                    if span >= 365 { bestSpanDate = calendar.date(byAdding: .day, value: 364, to: s) ?? e }
                }
            }
        }

        let topDev = report.deviceSummaries.max { $0.value.seconds != $1.value.seconds ? $0.value.seconds < $1.value.seconds : $0.key > $1.key }
        let bestDevSec = topDev?.value.seconds ?? 0
        let dev100Name = (dev100ID ?? topDev?.key).flatMap { nameByID[$0] } ?? topDev?.key
        let dev500Name = (dev500ID ?? topDev?.key).flatMap { nameByID[$0] } ?? topDev?.key

        // 4. Assemble all 42 milestones cleanly
        var result: [ListeningMilestone] = []
        result.reserveCapacity(42)

        func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
        func appendItem(
            _ id: String, _ cat: MilestoneCategory, _ shape: MilestoneShape, _ metal: MilestoneMetal, _ glyph: MilestoneGlyph,
            _ num: String, _ unit: String, key: String, unlocked: Bool, progress: Double, date: Date?,
            cur: String, rem: String? = nil, engraving: String
        ) {
            result.append(ListeningMilestone(
                id: id, category: cat, shape: shape, metal: metal, glyph: glyph,
                badgeNum: num, badgeUnit: unit, titleKey: "milestones.\(key).title", descKey: "milestones.\(key).desc",
                unlocked: unlocked, progress: clamp01(progress), achievedDate: unlocked ? date : nil,
                currentMetric: cur, remainingMetric: unlocked ? nil : rem, engraving: engraving
            ))
        }
        func addDur(
            _ id: String, _ cat: MilestoneCategory, _ shape: MilestoneShape, _ metal: MilestoneMetal, _ glyph: MilestoneGlyph,
            _ num: String, _ unit: String, key: String, value: Double, goal: Double, date: Date?, engraving: String
        ) {
            appendItem(id, cat, shape, metal, glyph, num, unit, key: key, unlocked: value >= goal, progress: value / goal,
                       date: date, cur: duration(value), rem: duration(max(60, goal - value)), engraving: engraving)
        }
        func addCount(
            _ id: String, _ cat: MilestoneCategory, _ shape: MilestoneShape, _ metal: MilestoneMetal, _ glyph: MilestoneGlyph,
            _ num: String, _ unit: String, key: String, value: Int, goal: Int, date: Date?,
            fmt: (Int) -> String = L10n.days, curOverride: String? = nil, engraving: String
        ) {
            appendItem(id, cat, shape, metal, glyph, num, unit, key: key, unlocked: value >= goal, progress: Double(value) / Double(goal),
                       date: date, cur: curOverride ?? fmt(value), rem: fmt(max(1, goal - value)), engraving: engraving)
        }

        // Duration (7)
        for s in hourSpecs {
            addDur(s.id, .duration, s.shape, s.metal, s.glyph, s.num, "HRS", key: s.id,
                   value: report.seconds, goal: s.hours * 3600, date: hourAchieved[s.id], engraving: "\(s.num) HRS")
        }
        addCount("activeDays100", .duration, .disc, .copper, .footprint, "100D", "FOOTPRINT", key: "active_days100",
                 value: totalActiveDays, goal: 100, date: active100Date, engraving: "100 ACTIVE DAYS")
        addCount("activeDays365", .duration, .octagon, .gold, .footprint, "365D", "YEAR", key: "active_days365",
                 value: totalActiveDays, goal: 365, date: active365Date, engraving: "365 ACTIVE DAYS")
        addDur("peakWeek40h", .duration, .hexagon, .sapphire, .wave, "40H", "WEEK", key: "peak_week40h",
               value: bestWeekSec, goal: 40 * 3600, date: peakWeekDate, engraving: "40 HRS / WEEK")

        // Streaks (5)
        let bestStreak = report.insights.longestStreak
        for s in streakSpecs {
            addCount(s.id, .streak, .octagon, s.metal, .flame, s.num, "DAYS", key: s.id,
                     value: bestStreak, goal: s.days, date: streakAchieved[s.id], engraving: "\(s.days) DAYS")
        }
        let pmUnlocked = perfectMonthDate != nil
        appendItem("perfectMonth", .streak, .scallop, .gold, .calendar, "FULL", "MONTH", key: "perfect_month",
                   unlocked: pmUnlocked, progress: pmUnlocked ? 1 : bestMonthRatio, date: perfectMonthDate,
                   cur: L10n.days(pmUnlocked ? perfectMonthDays : bestMonthActive),
                   rem: L10n.days(max(1, bestMonthTotal - bestMonthActive)), engraving: "PERFECT MONTH")
        let ehUnlocked = earHolidayDate != nil, obsRest = max(bestRestReturn, bestPendingRest)
        appendItem("earHoliday", .streak, .disc, .emerald, .pause, "72H", "REST", key: "ear_holiday",
                   unlocked: ehUnlocked, progress: ehUnlocked ? 1 : (bestPendingRest >= 3 ? 0.9 : Double(obsRest) / 3.0),
                   date: earHolidayDate, cur: L10n.days(ehUnlocked ? max(3, bestRestReturn) : min(obsRest, 3)),
                   rem: L10n.days(max(1, 3 - obsRest)), engraving: "72H EAR REST")

        // Hearing Health (8)
        addCount("gentleWeek", .hearing, .shield, .emerald, .earSafe, "7D", "SAFE", key: "gentle_week",
                 value: safeRun.best, goal: 7, date: safeRun.achieved, engraving: "<80 dB · 7 DAYS")
        addCount("gentleMonth", .hearing, .hexagon, .emerald, .shieldCheck, "30D", "CALM", key: "gentle_month",
                 value: safeCalmDays, goal: 30, date: gentleMonthDate, engraving: "<75 dB · 30 DAYS")
        let velvetTotal = report.byVolume[VolumeBand.quiet.rawValue] + report.byVolume[VolumeBand.moderate.rawValue]
        addDur("velvetEar", .hearing, .scallop, .titanium, .feather, "50H", "SOFT", key: "velvet_ear",
               value: velvetTotal, goal: 50 * 3600, date: velvetEarDate, engraving: "<70 dB · 50 HRS")
        addCount("zeroLoudWeek", .hearing, .diamond, .emerald, .shieldCheck, "0%", "LOUD", key: "zero_loud_week",
                 value: zeroLoudRun.best, goal: 7, date: zeroLoudRun.achieved, engraving: "ZERO LOUD · 7D")
        addDur("whisper20h", .hearing, .scallop, .titanium, .feather, "<60", "dB", key: "whisper20h",
               value: report.byVolume[VolumeBand.quiet.rawValue], goal: 20 * 3600, date: whisper20hDate, engraving: "<60 dB · 20 HRS")
        addDur("quietMidnight", .hearing, .scallop, .amethyst, .moon, "<70", "NIGHT", key: "quiet_midnight",
               value: quietMidSec, goal: 10 * 3600, date: quietMidDate, engraving: "NIGHT <70 dB · 10H")
        addCount("steadyEar", .hearing, .octagon, .emerald, .balance, "±3dB", "14D", key: "steady_ear",
                 value: bestSteady, goal: 14, date: steadyDate, engraving: "STEADY ±3 dB · 14D")
        let whoUnlocked = whoMonthDate != nil
        appendItem("whoGreenMonth", .hearing, .shield, .gold, .shieldCheck, "30D", "WHO", key: "who_green_month",
                   unlocked: whoUnlocked, progress: whoUnlocked ? 1 : Double(bestWhoDays) / 30.0, date: whoMonthDate,
                   cur: L10n.days(whoUnlocked ? 30 : bestWhoDays), rem: L10n.days(max(1, 30 - bestWhoDays)), engraving: "WHO SAFE · 30 DAYS")

        // Gear (11)
        let devFmt: (Int) -> String = { L10n.fmt("milestones.metric.devices_fmt", $0) }
        addDur("gear100h", .gear, .shield, .sapphire, .headphones, "100", "HRS", key: "gear100h",
               value: bestDevSec, goal: 100 * 3600, date: dev100Date, engraving: (dev100Name ?? "100 HRS").uppercased())
        addDur("gear500h", .gear, .shield, .gold, .headphones, "500H", "PAIR", key: "gear500h",
               value: bestDevSec, goal: 500 * 3600, date: dev500Date,
               engraving: (dev500Name?.isEmpty == false ? dev500Name! : "500 HRS PAIR").uppercased())
        addCount("gear365d", .gear, .shield, .gold, .headphones, "365", "DAYS", key: "gear365d",
                 value: bestSpanDays, goal: 365, date: bestSpanDate, engraving: (bestSpanName ?? "365 DAYS").uppercased())
        addCount("gear5", .gear, .diamond, .titanium, .headphones, "×5", "GEAR", key: "gear5",
                 value: seenDevCount, goal: 5, date: fifthDevDate, fmt: devFmt, engraving: "\(seenDevCount) GEAR")
        let dfGoal = 5.0 * 3600
        let dfQual = (inEarSec >= dfGoal ? 1 : 0) + (overEarSec >= dfGoal ? 1 : 0)
        appendItem("dualForm", .gear, .octagon, .sapphire, .dualForm, "IN+OV", "FORM", key: "dual_form",
                   unlocked: dfQual == 2, progress: (clamp01(inEarSec / dfGoal) + clamp01(overEarSec / dfGoal)) / 2,
                   date: dualFormDate, cur: L10n.fmt("milestones.metric.forms_fmt", dfQual), engraving: "IN-EAR + OVER-EAR")
        addCount("dailySwitcher", .gear, .diamond, .copper, .switchGear, "×3", "DAY", key: "daily_switcher",
                 value: maxDevDay, goal: 3, date: dailySwitchDate, fmt: devFmt, engraving: "3 GEAR / DAY")
        addCount("crossBrand3", .gear, .hexagon, .titanium, .headphones, "3+", "BRANDS", key: "cross_brand3",
                 value: brandModels.count, goal: 3, date: crossBrandDate,
                 fmt: { L10n.fmt("milestones.metric.brands_fmt", $0) }, engraving: "3+ BRANDS")
        addCount("oldFriend", .gear, .disc, .copper, .reunion, "180D", "RETURN", key: "old_friend",
                 value: maxReunion, goal: 180, date: oldFriendDate, engraving: "180D REUNION")

        let topBrand = brandModels.max { $0.value.count != $1.value.count ? $0.value.count < $1.value.count : $0.key > $1.key }
        let topBCount = topBrand?.value.count ?? 0
        for t in [
            ("brandTrio", 3, MilestoneShape.hexagon, MilestoneMetal.sapphire, MilestoneGlyph.headphones, "brand_trio"),
            ("brandLoyalist", 5, .hexagon, .gold, .crown, "brand_five"),
            ("brandMaster", 8, .diamond, .amethyst, .crown, "brand_eight"),
        ] {
            let brand = brandDates[t.1]?.1 ?? topBrand?.key
            let clean = brand?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
            let unit = (!clean.isEmpty && clean.count <= 7 && clean.allSatisfy(\.isASCII)) ? clean : "BRAND"
            let metric = (brand?.isEmpty == false && topBCount > 0) ? "\(brand!) · \(devFmt(topBCount))" : devFmt(topBCount)
            addCount(t.0, .gear, t.2, t.3, t.4, "×\(t.1)", unit, key: t.5,
                     value: topBCount, goal: t.1, date: brandDates[t.1]?.0, fmt: devFmt, curOverride: metric,
                     engraving: brand.map { "\($0.uppercased()) ×\(max(t.1, topBCount))" } ?? "BRAND ×\(t.1)")
        }

        // Habits (7)
        addDur("nightOwl", .habit, .scallop, .amethyst, .moon, "02", "AM", key: "night_owl",
               value: maxNight, goal: 30 * 60, date: firstNightDate, engraving: "02:00–05:00")
        addDur("earlyBird", .habit, .disc, .gold, .sun, "06", "AM", key: "early_bird",
               value: maxDawn, goal: 20 * 60, date: firstDawnDate, engraving: "05:00–07:00")
        addDur("marathon3h", .habit, .disc, .copper, .clock, "3H+", "RUN", key: "marathon3h",
               value: report.longest, goal: 3 * 3600, date: marathonDate ?? report.longestSessionDate,
               engraving: duration(max(report.longest, 3 * 3600)).uppercased())
        addDur("weekendWave", .habit, .octagon, .sapphire, .bolt, "6H", "WKND", key: "weekend_wave",
               value: bestWeekendSec, goal: 6 * 3600, date: weekendDate, engraving: "WEEKEND · 6 HRS")
        appendItem("all24Hours", .habit, .disc, .sapphire, .dial24, "24/24", "CLOCK", key: "all24_hours",
                   unlocked: litCount == 24, progress: Double(litCount) / 24.0, date: all24Date,
                   cur: L10n.fmt("milestones.metric.hours_lit_fmt", litCount), engraving: "24/24 HOURS LIT")
        let cmGoal = 20.0 * 3600
        appendItem("commutePulse", .habit, .octagon, .copper, .commute, "AM+PM", "PULSE", key: "commute_pulse",
                   unlocked: amCommute >= cmGoal && pmCommute >= cmGoal,
                   progress: (clamp01(amCommute / cmGoal) + clamp01(pmCommute / cmGoal)) / 2, date: commuteDate,
                   cur: duration(amCommute + pmCommute),
                   rem: duration(max(60, max(0, cmGoal - amCommute) + max(0, cmGoal - pmCommute))),
                   engraving: "AM+PM COMMUTE 20H")
        addDur("day8h", .habit, .hexagon, .amethyst, .bolt, "8H+", "DAY", key: "day8h",
               value: bestDaySec, goal: 8 * 3600, date: day8hDate, engraving: "8H+ SINGLE DAY")

        // Moments (4)
        appendItem("newYearEcho", .moments, .scallop, .gold, .sparkle, "00:00", "NYE", key: "new_year_echo",
                   unlocked: nyeDate != nil, progress: nyeDate != nil ? 1 : 0, date: nyeDate,
                   cur: nyeDate != nil ? duration(nyeSec) : "00:00", engraving: "NEW YEAR ECHO")
        addDur("midnightCross", .moments, .hexagon, .amethyst, .moon, "00:00", "CROSS", key: "midnight_cross",
               value: bestMidCross, goal: 3600, date: midCrossDate, engraving: "MIDNIGHT CROSSING")
        let qSeasons = seasonSec.reduce(0) { $0 + ($1 >= seasonGoal ? 1 : 0) }
        appendItem("fourSeasons", .moments, .disc, .emerald, .seasons, "4", "SEASONS", key: "four_seasons",
                   unlocked: qSeasons == 4, progress: seasonSec.reduce(0.0) { $0 + clamp01($1 / seasonGoal) } / 4,
                   date: fourSeasonsDate, cur: L10n.fmt("milestones.metric.seasons_fmt", qSeasons), engraving: "4 SEASONS · 30H")
        let latestDayDate = latestEndT.isFinite ? calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: latestEndT)) : nil
        appendItem("soundRings", .moments, .disc, .gold, .rings, "3Y", "RINGS", key: "sound_rings",
                   unlocked: soundAgeDays >= soundAgeGoal, progress: Double(soundAgeDays) / Double(soundAgeGoal),
                   date: soundRingsDate ?? latestDayDate,
                   cur: L10n.fmt("milestones.metric.years_fmt", Double(soundAgeDays) / 365.0),
                   rem: L10n.fmt("milestones.metric.years_fmt", max(0.1, Double(soundAgeGoal - soundAgeDays) / 365.0)),
                   engraving: "3 YEAR SOUND RINGS")

        return ListeningMilestonesSnapshot(
            items: result, litHours: litHours, soundAgeDays: soundAgeDays,
            totalActiveDays: totalActiveDays, distinctBrandCount: brandModels.count,
            inEarSeconds: inEarSec, overEarSeconds: overEarSec, openEarSeconds: openEarSec
        )
    }

    private static func canonicalTail(for hp: Headphones) -> String {
        hp.id.split(separator: "|").last.map(String.init) ?? hp.id
    }

    private static func resolvedVisualKind(for hp: Headphones) -> HeadphoneVisualKind {
        guard hp.id != "unknown" else { return .unknown }
        if hp.visualKind != .unknown { return hp.visualKind }
        if let spec = HeadphoneCatalog.spec(forCanonicalKey: canonicalTail(for: hp)) { return spec.visualKind }
        return HeadphoneCatalog.resolve(name: hp.name, manufacturer: hp.manufacturer, model: hp.modelCode, hardwareVersion: hp.hardwareVersion)?.visualKind ?? .unknown
    }

    private static func resolvedBrandName(for hp: Headphones) -> String? {
        guard hp.id != "unknown" else { return nil }
        func normalize(_ raw: String?) -> String? {
            guard let m = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !m.isEmpty else { return nil }
            let lo = m.lowercased()
            return lo.hasPrefix("apple") ? "Apple" : lo.hasPrefix("beats") ? "Beats" : m
        }
        if let spec = HeadphoneCatalog.spec(forCanonicalKey: canonicalTail(for: hp)) {
            return normalize(HeadphoneCatalog.canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue)
        }
        if let m = normalize(hp.manufacturer) { return m }
        let lo = hp.name.lowercased()
        if lo.contains("airpods") || lo.contains("earpods") { return "Apple" }
        return normalize(HeadphoneCatalog.resolve(name: hp.name, manufacturer: hp.manufacturer, model: hp.modelCode, hardwareVersion: hp.hardwareVersion)?.manufacturer)
    }

    private static func distinctModelKey(for hp: Headphones) -> String {
        if let spec = HeadphoneCatalog.spec(forCanonicalKey: canonicalTail(for: hp)) { return spec.canonicalKey }
        if let code = hp.modelCode?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !code.isEmpty { return "code:\(code)" }
        let name = hp.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return name.isEmpty ? hp.id : "name:\(name)"
    }
}
