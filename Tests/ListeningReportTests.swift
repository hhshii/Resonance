import Foundation

@main struct ReportTests {
    static func main() {
        func mkCal(_ id: String) -> Calendar {
            var c = Calendar(identifier: .gregorian)
            c.timeZone = TimeZone(identifier: id)!
            return c
        }
        let calendar = mkCal("Asia/Shanghai")
        let midnight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!
        func sample(_ s: Double, _ e: Double, _ dB: Double, _ dev: String = "a") -> ListeningSample {
            .init(start: midnight.addingTimeInterval(s), end: midnight.addingTimeInterval(e), decibels: dB, device: dev, name: dev)
        }
        func row(_ s: Date, _ dur: Double, _ dB: Double, _ dev: String = "d1", _ name: String? = nil) -> ListeningSample {
            .init(start: s, end: s.addingTimeInterval(dur), decibels: dB, device: dev, name: name ?? dev.uppercased())
        }
        func day(_ offset: Int, from base: Date = midnight, h: Int = 0, m: Int = 0, cal: Calendar = calendar) -> Date {
            let d = cal.date(byAdding: .day, value: offset, to: base)!
            return (h == 0 && m == 0) ? d : cal.date(bySettingHour: h, minute: m, second: 0, of: d)!
        }
        func parse(_ text: String, cal: Calendar = calendar) -> Date {
            let f = DateFormatter()
            f.calendar = cal
            f.timeZone = cal.timeZone
            f.dateFormat = "yyyy-MM-dd HH:mm"
            return f.date(from: text)!
        }
        func report(_ rows: [ListeningSample], _ dev: String = "all", range: ListeningRange = .week,
                    today: Date = midnight, cal: Calendar = calendar, custom: ClosedRange<Date>? = nil) -> ListeningReport {
            .make(rows, range: range, device: dev, today: today, calendar: cal, custom: custom)
        }
        func pace(_ now: Date, _ rows: [ListeningSample], cal: Calendar = calendar) -> TodayPaceComparison {
            .make(now: now, samples: rows, calendar: cal)
        }
        func resolve(_ name: String, maker: String? = nil, model: String? = nil, hw: String? = nil, fw: String? = nil) -> Headphones? {
            HeadphoneCatalog.resolve(name: name, manufacturer: maker, model: model, hardwareVersion: hw, firmwareVersion: fw)
        }
        func apple(_ name: String, model: String? = nil, hw: String? = nil, fw: String? = nil) -> Headphones {
            resolve(name, maker: "Apple Inc.", model: model, hw: hw, fw: fw)!
        }
        func close(_ a: Double?, _ b: Double, _ tol: Double = 0.001) -> Bool { abs((a ?? 0) - b) < tol }

        // Fragmentation-invariant 23:40–00:25 playback & disjoint max-dB sweep across midnight.
        let continuous = report([sample(-1200, 1500, 82)])
        let minuteSamples = (-20..<25).map { sample(Double($0 * 60), Double(($0 + 1) * 60), 82) }
        let fragmented = report((minuteSamples + [minuteSamples[12], sample(-15, 25, 82)]).reversed())
        for r in [continuous, fragmented] {
            precondition(r.seconds == 2700 && r.longest == 2700 && r.sessions == 1)
            precondition(r.insights.activeDays == 2 && r.insights.activeDayAverage == 1350 && r.days.suffix(2).map(\.seconds) == [1200, 1500])
            precondition(r.hoursByWeekday[3 * 24 + 23] == 1200 && r.hoursByWeekday[4 * 24] == 1500)
            precondition(close(r.decibels, 82, 1e-6) && r.loudShare == 1 && r.byVolume == [0, 0, 0, 2700, 0])
        }
        precondition(continuous.hoursByWeekday == fragmented.hoursByWeekday && continuous.days.map(\.byVolume) == fragmented.days.map(\.byVolume))

        let overlap = report([sample(-30, 30, 70), sample(0, 60, 90, "b"), sample(240, 300, 80)])
        let expectedOverlapDB = 10.0 * log10((30.0 * pow(10.0, 7.0) + 60.0 * pow(10.0, 9.0) + 60.0 * pow(10.0, 8.0)) / 150.0)
        precondition(overlap.seconds == 150 && overlap.sessions == 1 && overlap.longest == 150 && overlap.days.suffix(2).map(\.seconds) == [30, 120])
        precondition(close(overlap.decibels, expectedOverlapDB, 1e-4) && close(overlap.loudShare, 0.8, 1e-5) && overlap.byVolume == [0, 0, 30, 60, 60])
        precondition(overlap.hoursByWeekday[3 * 24 + 23] == 30 && overlap.hoursByWeekday[4 * 24] == 120)
        precondition(overlap.hoursByWeekday.reduce(0, +) == overlap.seconds && overlap.byVolume.reduce(0, +) == overlap.seconds)
        let midnightBuckets = overlap.days.suffix(2)
        precondition(close(midnightBuckets.first?.decibels, 70) && close(midnightBuckets.last?.loudShare, 1.0, 1e-5))

        // Volume bands, custom single-day, hour boundary, DST repeated hour, F03/F04 regressions & boundaries.
        let bandRows = [sample(-40, -20, 59.9), sample(-22, -10, 60), sample(-10, 10, 70),
                        sample(0, 20, 80, "b"), sample(20, 25, 89.99), sample(25, 30, 90)]
        let bandDays = report(bandRows)
        precondition(bandDays.days.suffix(2).map(\.byVolume) == [[18, 12, 10, 0, 0], [0, 0, 0, 25, 5]])
        precondition(bandDays.days.dropLast(2).allSatisfy { $0.byVolume == [0, 0, 0, 0, 0] } && bandDays.days.allSatisfy { $0.seconds == $0.byVolume.reduce(0, +) })
        for band in VolumeBand.allCases { precondition(bandDays.days.reduce(0) { $0 + $1.byVolume[band.rawValue] } == bandDays.byVolume[band.rawValue]) }
        precondition(report(bandRows, "b").days.last?.byVolume == [0, 0, 0, 20, 0])
        let oneDate = report(bandRows, range: .custom, custom: midnight...midnight)
        precondition(oneDate.days.count == 1 && oneDate.days[0].byVolume == [0, 0, 0, 25, 5] && oneDate.days[0].loudShare == 1.0)
        let splitHour = report([sample(3590, 3610, 60), sample(9000, 9060, 79.9)])
        precondition(splitHour.hoursByWeekday[4 * 24] == 10 && splitHour.hoursByWeekday[4 * 24 + 1] == 10 && splitHour.byVolume == [0, 20, 60, 0, 0])
        let eastern = mkCal("America/New_York")
        let fallback = eastern.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let repeatedHour = report([row(fallback.addingTimeInterval(3600), 7200, 55, "a", "a")], today: fallback, cal: eastern)
        precondition(repeatedHour.hoursByWeekday[6 * 24 + 1] == 7200 && repeatedHour.days.last?.seconds == 7200)

        let separate = report([sample(0, 40, 70), sample(221, 260, 90)])
        precondition(separate.seconds == 79 && separate.sessions == 2)
        let shortExcluded = report([sample(0, 61, 80), sample(243, 288, 80)])
        precondition(shortExcluded.sessions == 1 && shortExcluded.seconds == 106 && shortExcluded.longest == 61)
        precondition(close(shortExcluded.averageSessionSeconds, 61.0, 1e-4) && shortExcluded.averageSessionSeconds <= shortExcluded.longest)
        let containedWhole = report([sample(0, 120, 60), sample(30, 90, 90)])
        let containedSplit = report([sample(0, 30, 60), sample(30, 120, 60), sample(30, 90, 90)])
        precondition(containedWhole.seconds == 120 && containedSplit.seconds == 120 && close(containedWhole.decibels, containedSplit.decibels ?? 0, 1e-6))
        precondition(close(containedWhole.loudShare, 0.5, 1e-5) && close(containedSplit.loudShare, 0.5, 1e-5))
        precondition(containedWhole.byVolume == [0, 60, 0, 0, 60] && containedWhole.byVolume == containedSplit.byVolume)
        let oneDevice = report([sample(0, 50, 65), sample(0, 120, 75, "b")], "a")
        precondition(oneDevice.seconds == 50 && oneDevice.sessions == 1)
        let rangeStart = -6 * 86400.0
        let boundary = report([sample(rangeStart - 10, rangeStart + 30, 70), sample(86400, 86490, 70)])
        precondition(boundary.seconds == 30 && boundary.days.first?.seconds == 30 && report([]).days.count == 7 && report([]).decibels == nil)

        // Patterns, multi-year history, period caching, ties, subsecond & validation.
        let patterns = [sample(-86400 * 3, -86400 * 3 + 90, 72), sample(-86400 * 2, -86400 * 2 + 120, 75),
                        sample(0, 30, 60), sample(12, 90, 60), sample(12, 120, 86, "b"),
                        sample(100, 90, 55, "c"), sample(100, 120, .nan, "c"), sample(86400, 86500, 50, "c")]
        let summary = report(patterns)
        precondition(summary.insights.activeDays == 3 && summary.insights.longestStreak == 2 && summary.insights.activeDayAverage == 110)
        precondition(summary.insights.peak?.seconds == 120 && close(summary.insights.rollingAverage.last, 330 / 7.0))
        let deviceTotals = ListeningReport.deviceSeconds(patterns, range: .week, today: midnight, calendar: calendar)
        precondition(deviceTotals == ["a": 300, "b": 108] && summary.seconds == 330 && deviceTotals.values.reduce(0, +) == 408)
        for (dev, sec) in deviceTotals { precondition(report(patterns, dev).seconds == sec) }
        let longWindow = report(patterns, range: .month)
        precondition(longWindow.days.count == 30 && longWindow.insights.rollingAverage.prefix(22).allSatisfy { $0 == 0 } && close(longWindow.insights.rollingAverage.last, 330 / 7.0))
        let unsorted = report(patterns.reversed())
        precondition(unsorted.byVolume == summary.byVolume && unsorted.seconds == summary.seconds)

        let oldest = calendar.date(from: DateComponents(year: 2023, month: 12, day: 31, hour: 23, minute: 58))!
        let historyRows = [row(oldest, 240, 80, "a", "A"), sample(60, 180, 70, "b")]
        let history = report(historyRows, range: .all)
        precondition(history.days.count > 1000 && history.days.first?.date == calendar.startOfDay(for: oldest) && history.seconds == 360 && history.days.first?.seconds == 120)
        precondition(history.periods(.year, calendar: calendar).map(\.seconds) == [120, 120, 0, 120])
        precondition(history.periods(.month, calendar: calendar).reduce(0) { $0 + $1.seconds } == history.seconds)
        let dayIn2024 = day(1, from: oldest), dateFilter = dayIn2024...dayIn2024
        let clipped = report(historyRows, range: .custom, custom: dateFilter)
        precondition(clipped.days.count == 1 && clipped.seconds == 120 && clipped.loudShare == 1)
        precondition(ListeningReport.deviceSeconds(historyRows, range: .custom, today: midnight, calendar: calendar, custom: dateFilter) == ["a": 120])
        precondition(ListeningReport.deviceSeconds(historyRows, range: .all, today: midnight, calendar: calendar) == ["a": 240, "b": 120])
        precondition(close(report([sample(0, 60, 60), sample(90, 150, 80)], range: .month).periods(.month, calendar: calendar).last?.decibels, 77.0329))

        let tied = [sample(10, 20, 80, "b"), sample(0, 60, 60), sample(0, 60, 90, "b")]
        let snapshot = ListeningReport.analyze(tied, range: .week, device: "a", today: midnight, calendar: calendar)
        precondition(snapshot.report.byVolume == [0, 60, 0, 0, 0] && snapshot.devices == ["a": 60, "b": 60] && report(tied.reversed()).byVolume == [0, 0, 0, 0, 60])
        let subsecond = report([sample(3599.75, 3600.5, 80)])
        precondition(subsecond.hoursByWeekday[4 * 24] == 0.25 && subsecond.hoursByWeekday[4 * 24 + 1] == 0.5)
        precondition(!ListeningReport.isValid(sample(-Double.infinity, 20, 80)) && !ListeningReport.isValid(sample(10, 20, .nan)))

        var weeksCalendar = calendar
        weeksCalendar.firstWeekday = 2
        weeksCalendar.minimumDaysInFirstWeek = 4
        for comp: Calendar.Component in [.weekOfYear, .month, .year] {
            let cached = history.periods(comp), regrouped = history.periods(comp, calendar: comp == .weekOfYear ? weeksCalendar : calendar)
            precondition(cached.map(\.date) == regrouped.map(\.date) && cached.map(\.seconds) == regrouped.map(\.seconds) && cached.map(\.energy) == regrouped.map(\.energy))
            precondition(cached.reduce(0) { $0 + $1.activeDays } == history.insights.activeDays)
        }
        precondition(weeksCalendar.component(.weekday, from: history.periods(.weekOfYear)[0].date) == 2)

        // Late-ending intervals must survive the index even when many later rows end before midnight.
        do {
            var rows = [sample(-30 * 86400, 60, 65, "long")]
            for i in 0..<640 {
                let t = Double(i - 510) * 2400
                rows.append(sample(t, t + 90, Double(50 + i % 41), i.isMultiple(of: 3) ? "a" : "b"))
            }
            for input in [rows, Array(rows.reversed())] {
                let index = ListeningSampleIndex(input)
                for date in [day(-15), day(-7), midnight, day(2), day(10)] {
                    for device in [nil, "a", "long", "absent"] as [String?] {
                        let expected = ListeningDayBreakdown.make(for: date, samples: input.filter { device == nil || $0.device == device }, calendar: calendar)
                        precondition(ListeningDayBreakdown.make(for: date, index: index, deviceID: device, calendar: calendar) == expected)
                    }
                }
                let weekly = ListeningReport.analyze(index, range: .week, device: "all", today: midnight, calendar: calendar)
                precondition(weekly.report.days == report(rows).days && weekly.report.periodDelta == report(rows).periodDelta)
                precondition(weekly.devices == ListeningReport.deviceSeconds(index, range: .week, today: midnight, calendar: calendar, custom: nil))
                let now = midnight.addingTimeInterval(7200)
                precondition(TodayPaceComparison.make(now: now, index: index, calendar: calendar) == pace(now, rows))
            }
        }

        // Chronological, gap-free inputs exercise the no-copy path including the last partial block.
        do {
            let rows = (-300..<3).map { sample(Double($0 * 60), Double(($0 + 1) * 60), 65) }
            let index = ListeningSampleIndex(rows)
            for offset in -2...2 {
                let date = day(offset)
                let detail = ListeningDayBreakdown.make(for: date, index: index, calendar: calendar)
                precondition(detail == ListeningDayBreakdown.make(for: date, samples: rows, calendar: calendar))
                let interval = calendar.dateInterval(of: .day, for: date)!
                precondition(index.containsListening(in: interval) == (offset == -1 || offset == 0))
            }
            let invalid = ListeningSampleIndex(rows + [sample(200, 300, .nan)])
            precondition(!invalid.containsListening(in: DateInterval(start: midnight.addingTimeInterval(180), duration: 120)))
        }

        // Compare the sweep with an independent per-second maximum for nested and tied intervals.
        do {
            var rows = [sample(0, 3600, 53)]
            var levels = Array(repeating: 53.0, count: 3600)
            for i in 0..<512 {
                let start = i * 71 % 3500, end = min(3600, start + 1 + i * 193 % 420)
                let level = Double(50 + (i * 23) % 48)
                rows.append(sample(Double(start), Double(end), level, i.isMultiple(of: 2) ? "a" : "b"))
                for second in start..<end { levels[second] = max(levels[second], level) }
            }
            let measured = report(rows.reversed())
            var bands = VolumeBand.zeroDurations
            for level in levels { bands[VolumeBand(level).rawValue] += 1 }
            let expected = 10 * log10(levels.reduce(0) { $0 + pow(10, $1 / 10) } / 3600)
            precondition(measured.seconds == 3600 && measured.byVolume == bands && close(measured.decibels, expected, 1e-8))
            precondition(pace(day(0, h: 2), rows).todayElapsedSeconds == 3600)
        }

        // Real local DST days (23, 23.5, 24.5h) & per-device summaries matching single-device reports.
        for (zone, month, d, hours, h1, h2) in [
            ("America/New_York", 3, 8, 23.0, 3600.0, 0.0),
            ("Australia/Lord_Howe", 10, 4, 23.5, 3600.0, 1800.0),
            ("Australia/Lord_Howe", 4, 5, 24.5, 5400.0, 3600.0),
        ] {
            let local = mkCal(zone), start = local.date(from: DateComponents(year: 2026, month: month, day: d))!, end = day(1, from: start, cal: local)
            let dst = ListeningReport.analyze([.init(start: start, end: end, decibels: 80, device: "a", name: "A")],
                                              range: .custom, device: "all", today: end, calendar: local, custom: start...start)
            precondition(dst.report.days.count == 1 && dst.report.seconds == hours * 3600 && dst.report.days[0].byVolume == [0, 0, 0, hours * 3600, 0])
            precondition(dst.report.hoursByWeekday[6 * 24 + 1] == h1 && dst.report.hoursByWeekday[6 * 24 + 2] == h2 && dst.report.hoursByWeekday.reduce(0, +) == dst.report.seconds)
            precondition(dst.devices["a"] == dst.report.seconds && dst.report.deviceSummaries["a"]?.seconds == dst.report.seconds && dst.report.deviceSummaries["a"]?.activeDays == 1 && dst.report.deviceSummaries["a"]?.loudShare == 1)
        }

        let multiDeviceRows = [sample(-1800, 600, 70, "a"), sample(-300, 900, 82, "a"), sample(0, 1200, 86, "b"),
                               sample(600, 1800, 60, "b"), sample(-86400 * 2 + 300, -86400 * 2 + 900, 64, "a")]
        let combined = ListeningReport.analyze(multiDeviceRows, range: .week, device: "all", today: midnight, calendar: calendar)
        for dev in ["a", "b"] {
            let single = report(multiDeviceRows, dev), stats = combined.report.deviceSummaries[dev]!
            precondition(stats.seconds == single.seconds && stats.activeDays == single.insights.activeDays && stats.byVolume == single.byVolume)
            precondition(close(stats.loudShare, single.loudShare, 1e-5) && close(stats.decibels, single.decibels ?? 0, 1e-5))
            precondition(stats.sessions == single.sessions && close(stats.longestSession, single.longest) && stats.firstDate != nil && stats.lastDate != nil)
            var singleHours = Array(repeating: 0.0, count: 24)
            for (idx, sec) in single.hoursByWeekday.enumerated() { singleHours[idx % 24] += sec }
            for h in 0..<24 { precondition(close(stats.hours[h], singleHours[h], 1e-5)) }
            precondition(close(stats.hours.reduce(0, +), stats.seconds, 1e-5))
        }

        // Per-hour dB(A), streaks, longest session date, AcousticPersona & grace streak.
        let energyTestRows = [sample(-86400 + 3600 * 8, -86400 + 3600 * 9, 70, "a"),
                              sample(3600 * 8, 3600 * 9, 80, "a"), sample(3600 * 21, 3600 * 22 + 1800, 62, "a")]
        let energyReport = report(energyTestRows)
        let expected08 = 10.0 * log10((pow(10.0, 7.0) + pow(10.0, 8.0)) / 2.0)
        precondition(close(energyReport.hourDecibels(8), expected08, 1e-4) && close(energyReport.hourDecibels(21), 62.0, 1e-4) && energyReport.hourDecibels(3) == nil)
        precondition(energyReport.insights.currentStreak == 2 && energyReport.longest == 5400 && energyReport.longestSessionDate == midnight.addingTimeInterval(3600 * 21))
        precondition(close(energyReport.averageSessionSeconds, 12600.0 / 3.0, 1e-4))
        let persona = AcousticPersona(report: energyReport)
        precondition(!persona.title.isEmpty && !persona.levelTag.isEmpty && !persona.motto.isEmpty && !persona.code.isEmpty)
        precondition(persona.tags.count >= 3 && persona.axes.count == 6 && persona.axes.allSatisfy { (0.0...1.0).contains($0.value) })
        let narrative = persona.narrative { "\(Int($0 / 60)) 分钟" }
        precondition(narrative.contains("08:00") || narrative.contains("21:00"))
        precondition(report([sample(-86400 * 2 + 3600 * 9, -86400 * 2 + 3600 * 10, 68, "a"),
                             sample(-86400 + 3600 * 9, -86400 + 3600 * 10, 68, "a")]).insights.currentStreak == 2)

        // HeadphoneCatalog: AirPods generations, PID unification, recorder filtering & F07/F17 regressions.
        let pro1L = apple("AirPods Pro", model: "A2084", hw: "iProd8,1"), pro1R = apple("AirPods Pro", model: "A2083", hw: "iProd8,1")
        let pro2USBC = apple("AirPods Pro", model: "A3048", hw: "Device1,8228", fw: "7B21")
        let pro2Other = apple("AirPods Pro", model: "A3047", hw: "Device1,8228", fw: "7B22")
        let pro3 = apple("AirPods Pro", model: "A3063"), maxUSBC = apple("AirPods Max", model: "A3184", hw: "Device1,8223")
        precondition(resolve("iPhone", maker: "Apple Inc.", model: "iPhone18,2") == nil && resolve("Mac", maker: "Apple Inc.", model: "Mac14,2") == nil)
        precondition(pro1L.id == pro1R.id && pro2USBC.id == pro2Other.id && pro1L.id != pro2USBC.id && pro2USBC.id != pro3.id)
        precondition(pro1L.visualKind == .airPodsPro && pro2USBC.visualKind == .airPodsProCase && maxUSBC.visualKind == .airPodsMax)
        precondition(pro1L.name == "AirPods Pro" && pro2USBC.name == "AirPods Pro 2" && pro3.name == "AirPods Pro 3" && maxUSBC.name == "AirPods Max (USB-C)")

        let pidPro2 = apple("AirPods Pro", model: "0x2014")
        precondition(pidPro2.name == "AirPods Pro 2" && pidPro2.modelCode == "A2698" && pidPro2.bluetoothPID == "0x2014" && pidPro2.modelLabel == "第 2 代 · Lightning" && pidPro2.visualKind == .airPodsPro)
        for alias in [apple("AirPods Pro", model: "0X004C,0X2014"), apple("AirPods Pro", hw: "Device1,8212"),
                      apple("AirPods Pro", model: "A2698"), apple("AirPods Pro", model: "A2931"), apple("法文的耳机", model: "0x2014")] {
            precondition(alias.id == pidPro2.id && alias.name == "AirPods Pro 2")
        }
        precondition(apple("My iPhone AirPods", model: "A3048").id == pro2USBC.id && apple("AirPods Pro", hw: "(iProd8,1)").id == pro1L.id)
        let pidAirPods2 = apple("AirPods", model: "0x200f"), rawCodeName = apple("0x2014", model: "0x2014")
        precondition(pidAirPods2.name == "AirPods 2" && pidAirPods2.modelCode == "A2032" && pidAirPods2.bluetoothPID == "0x200F" && pidAirPods2.modelLabel == "第 2 代" && pidAirPods2.visualKind == .airPodsClassic)
        precondition(rawCodeName.name == "AirPods Pro 2" && rawCodeName.modelCode == "A2698" && rawCodeName.bluetoothPID == "0x2014")

        let pidAirPods4ANC = apple("AirPods 4", model: "0x201b"), pidAirPods4Std = apple("AirPods 4", model: "0x2019")
        let pidPro2USBC = apple("AirPods Pro", model: "0x2024"), pidMaxUSBC = apple("AirPods Max", model: "0x201f"), pidMaxLightning = apple("AirPods Max", model: "0x200a")
        precondition(pidAirPods4ANC.modelCode == "A3056" && pidAirPods4Std.modelCode == "A3053" && pidAirPods4ANC.id != pidAirPods4Std.id)
        precondition(pidPro2USBC.id == pro2USBC.id && pidPro2USBC.id != pidPro2.id && pidMaxUSBC.id == maxUSBC.id && pidMaxUSBC.id != pidMaxLightning.id)
        let yearNamed = resolve("2014年的有线耳机", maker: "Sony")!
        precondition(yearNamed.bluetoothPID == nil && yearNamed.visualKind == .studioOverEar)

        precondition(HeadphoneCatalog.allAirPods.count == 14)
        for spec in HeadphoneCatalog.allAirPods {
            for pid in spec.bluetoothPIDs {
                let rHex = apple(spec.productName, model: String(format: "0x%04x", pid)), rDec = resolve(spec.productName, hw: "Device1,\(pid)")!
                precondition(rHex.modelCode == spec.canonicalCode && rHex.id == rDec.id)
            }
            for code in spec.modelCodes { precondition(apple(spec.productName, model: code).visualKind == spec.visualKind) }
        }

        // Specificity precedence, Beats PIDs & unique per-generation assets.
        let pro2USBCShared = apple("AirPods Pro", model: "0x2024", hw: "AirPodsPro1,2")
        let maxUSBCShared = apple("AirPods Max", model: "0x201f", hw: "AirPodsMax1,1")
        let max2 = apple("AirPods Max 2", model: "0x202d", hw: "AirPodsMax1,2")
        let airPods5Std = apple("AirPods 5", model: "0x2036"), airPods5WL = apple("AirPods 5", model: "0x2030")
        precondition(pro2USBCShared.modelCode == "A3048" && pro2USBCShared.id == pro2USBC.id && maxUSBCShared.modelCode == "A3184" && maxUSBCShared.id == maxUSBC.id)
        precondition(max2.modelCode == "A3454" && max2.id != maxUSBC.id && airPods5Std.modelCode == "A3531" && airPods5WL.modelCode == "A3439" && airPods5Std.id != airPods5WL.id)
        precondition(apple("AirPods Pro", model: "0x2028").id == pro3.id)
        for (n, pid, code) in [("Beats Solo 4", "0x2025", "A3140"), ("Powerbeats Pro 2", "0x201d", "A3157"), ("Beats Studio Buds+", "0x2016", "A2871")] {
            precondition(resolve(n, maker: "Beats", model: pid)!.modelCode == code)
        }
        let genAssets = [("AirPods", "A1523"), ("AirPods 2", "A2032"), ("AirPods 3", "A2564"), ("AirPods 4", "A3053"), ("AirPods 5", "A3531"),
                         ("AirPods Pro", "A2084"), ("AirPods Pro 2", "A3048"), ("AirPods Pro 3", "A3063"), ("AirPods Max", "A3184")].map { apple($0.0, model: $0.1) }
        precondition(Set(genAssets.map(\.productAssetName)).count == genAssets.count)
        precondition(apple("EarPods", model: "A1748").productAssetName == "HardwareEarPods" && resolve("Powerbeats3 Wireless", maker: "Beats", model: "0x2003")!.productAssetName == "HardwareBeatsPowerbeats")

        // Apple & Beats name-only Bluetooth recognition (26 cases).
        for (input, expName, expAsset, expMaker) in [
            ("AirPods (第 1 代)", "AirPods", "HardwareAirPods1", "Apple Inc."), ("AirPods (第 2 代)", "AirPods 2", "HardwareAirPodsClassic", "Apple Inc."),
            ("AirPods (第 3 代)", "AirPods 3", "HardwareAirPods3", "Apple Inc."), ("AirPods 4", "AirPods 4", "HardwareAirPodsOpen", "Apple Inc."),
            ("AirPods 4 (主动降噪)", "AirPods 4 (ANC)", "HardwareAirPodsOpen", "Apple Inc."), ("AirPods 4 with Active Noise Cancellation", "AirPods 4 (ANC)", "HardwareAirPodsOpen", "Apple Inc."),
            ("AirPods 5", "AirPods 5", "HardwareAirPods5", "Apple Inc."), ("AirPods Pro (第 1 代)", "AirPods Pro", "HardwareAirPodsPro", "Apple Inc."),
            ("AirPods Pro (第 2 代)", "AirPods Pro 2", "HardwareAirPodsPro2", "Apple Inc."), ("AirPods Pro (USB-C)", "AirPods Pro 2", "HardwareAirPodsPro2", "Apple Inc."),
            ("AirPods Pro 3", "AirPods Pro 3", "HardwareAirPodsPro3", "Apple Inc."), ("AirPods Max (USB-C)", "AirPods Max (USB-C)", "HardwareAirPodsMax", "Apple Inc."),
            ("AirPods Max 2", "AirPods Max 2", "HardwareAirPodsMax", "Apple Inc."), ("EarPods (USB-C)", "EarPods (USB-C)", "HardwareEarPods", "Apple Inc."),
            ("EarPods (Lightning)", "EarPods", "HardwareEarPods", "Apple Inc."), ("Beats Fit Pro", "Beats Fit Pro", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Buds +", "Beats Studio Buds +", "HardwareBeatsInEar", "Beats"), ("Beats Studio Buds+", "Beats Studio Buds +", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Buds", "Beats Studio Buds", "HardwareBeatsInEar", "Beats"), ("Beats Solo Buds", "Beats Solo Buds", "HardwareBeatsInEar", "Beats"),
            ("Beats Flex", "Beats Flex", "HardwareBeatsInEar", "Beats"), ("Powerbeats Pro 2", "Powerbeats Pro 2", "HardwareBeatsPowerbeats", "Beats"),
            ("Powerbeats Fit", "Powerbeats Fit", "HardwareBeatsInEar", "Beats"), ("Beats Studio Pro", "Beats Studio Pro", "HardwareBeatsOverEar", "Beats"),
            ("Beats Solo 4", "Beats Solo 4", "HardwareBeatsOverEar", "Beats"), ("Beats Studio3 Wireless", "Beats Studio3 Wireless", "HardwareBeatsOverEar", "Beats"),
        ] {
            let hp = resolve(input)!
            precondition(hp.name == expName && hp.productAssetName == expAsset && hp.manufacturer == expMaker, "Apple/Beats mismatch for \(input)")
        }

        // Mainstream mainland China smartphone brand headphones (45 cases, 27 dedicated non-generic assets).
        var seenChinaAssets = Set<String>()
        for (input, model, expName, expAsset, expMaker) in [
            ("HUAWEI FreeBuds Pro 4", "T0022" as String?, "HUAWEI FreeBuds Pro 4", "HardwareHuaweiFreeBudsPro4", "HUAWEI"), ("华为 FreeBuds Pro 5", nil, "HUAWEI FreeBuds Pro 5", "HardwareHuaweiFreeBudsPro4", "HUAWEI"),
            ("HUAWEI FreeBuds Pro 3", "T0018", "HUAWEI FreeBuds Pro 3", "HardwareHuaweiFreeBudsPro", "HUAWEI"), ("HUAWEI FreeBuds 6", "T0020", "HUAWEI FreeBuds 6", "HardwareHuaweiFreeBudsOpen", "HUAWEI"),
            ("HUAWEI FreeBuds 4", "T0004", "HUAWEI FreeBuds 4", "HardwareHuaweiFreeBuds4", "HUAWEI"), ("HUAWEI FreeBuds 5i", nil, "HUAWEI FreeBuds 5i", "HardwareHuaweiFreeBudsI", "HUAWEI"),
            ("HUAWEI FreeBuds 7i", nil, "HUAWEI FreeBuds 7i", "HardwareHuaweiFreeBudsI", "HUAWEI"), ("HUAWEI FreeClip", nil, "HUAWEI FreeClip", "HardwareHuaweiFreeClip", "HUAWEI"),
            ("HUAWEI FreeClip 2", "T0027", "HUAWEI FreeClip 2", "HardwareHuaweiFreeClip", "HUAWEI"), ("HUAWEI FreeArc", nil, "HUAWEI FreeArc", "HardwareHuaweiFreeArc", "HUAWEI"),
            ("HUAWEI FreeLace Pro 2", "M0006", "HUAWEI FreeLace Pro 2", "HardwareHuaweiFreeLace", "HUAWEI"), ("HUAWEI FreeBuds Neo", nil, "HUAWEI FreeBuds Neo", "HardwareHuaweiFreeBudsI", "HUAWEI"),
            ("HUAWEI FreeBuds Studio", nil, "HUAWEI FreeBuds Studio", "HardwareHuaweiFreeBudsStudio", "HUAWEI"), ("Xiaomi Buds 5 Pro", "M2437E1", "Xiaomi Buds 5 Pro", "HardwareXiaomiBudsPro", "Xiaomi"),
            ("Xiaomi Buds 6", nil, "Xiaomi Buds 6", "HardwareXiaomiBuds", "Xiaomi"), ("小米开放式耳机", nil, "Xiaomi OpenWear Stereo", "HardwareXiaomiOpenWear", "Xiaomi"),
            ("Xiaomi OpenWear Stereo Pro", "M2503E1", "Xiaomi OpenWear Stereo Pro", "HardwareXiaomiOpenWear", "Xiaomi"), ("REDMI Buds 6 Pro", "M2430E1", "Redmi Buds 6 Pro", "HardwareRedmiBuds", "Redmi"),
            ("Redmi Buds 6 活力版", nil, "Redmi Buds 6 活力版", "HardwareRedmiBudsOpen", "Redmi"), ("Redmi Buds 8S", nil, "Redmi Buds 8S", "HardwareRedmiBudsOpen", "Redmi"),
            ("Redmi Buds 8 Pro", nil, "Redmi Buds 8 Pro", "HardwareRedmiBuds", "Redmi"), ("Redmi 耳罩式耳机 Neo", nil, "Redmi 耳罩式耳机 Neo", "HardwareRedmiOverEar", "Redmi"),
            ("OPPO Enco X4", nil, "OPPO Enco X4", "HardwareOppoEnco", "OPPO"), ("OPPO Enco X3", "ETED1", "OPPO Enco X3", "HardwareOppoEnco", "OPPO"),
            ("OPPO Enco X3i", "E509A", "OPPO Enco X3i", "HardwareOppoEnco", "OPPO"), ("OPPO Enco Air5s", nil, "OPPO Enco Air5s", "HardwareOppoEncoOpen", "OPPO"),
            ("OPPO Enco Clip 2", nil, "OPPO Enco Clip 2", "HardwareOppoEncoClip", "OPPO"), ("OnePlus Buds 4", nil, "OnePlus Buds 4", "HardwareOnePlusBuds", "OnePlus"),
            ("OnePlus Buds Pro 3", "E512A", "OnePlus Buds Pro 3", "HardwareOnePlusBuds", "OnePlus"), ("vivo TWS 4 Hi-Fi", nil, "vivo TWS 4 Hi-Fi", "HardwareVivoTWS", "vivo"),
            ("vivo TWS 5 Pro", nil, "vivo TWS 5 Pro", "HardwareVivoTWS", "vivo"), ("vivo TWS Air3 Pro", nil, "vivo TWS Air3 Pro", "HardwareVivoTWSAir", "vivo"),
            ("vivo Buds Clip", nil, "vivo Buds Clip", "HardwareGenericEarClip", "vivo"), ("iQOO TWS 2", nil, "iQOO TWS 2", "HardwareIQOOTWS", "iQOO"),
            ("iQOO TWS Air3", nil, "iQOO TWS Air3", "HardwareVivoTWSAir", "iQOO"), ("HONOR Earbuds 4", nil, "HONOR Earbuds 4", "HardwareHonorEarbuds", "HONOR"),
            ("HONOR Earbuds 3 Pro", nil, "HONOR Earbuds 3 Pro", "HardwareHonorEarbuds", "HONOR"), ("HONOR Earbuds X9", nil, "HONOR Earbuds X9", "HardwareHonorOpenFit", "HONOR"),
            ("HONOR Earbuds Open", nil, "HONOR Earbuds Open", "HardwareHonorOpen", "HONOR"), ("HONOR FlyClip", nil, "HONOR FlyClip", "HardwareGenericEarClip", "HONOR"),
            ("realme Buds Air 8 Pro", nil, "realme Buds Air 8 Pro", "HardwareRealmeBuds", "realme"), ("realme Buds Air 6 Pro", "RMA2401", "realme Buds Air 6 Pro", "HardwareRealmeBuds", "realme"),
            ("MEIZU LIVE AI", nil, "MEIZU LIVE AI", "HardwareMeizuBuds", "MEIZU"), ("lifeme Blus 4", nil, "MEIZU Blus 4", "HardwareMeizuBuds", "MEIZU"),
            ("PANDAER Air Pro 3", nil, "PANDAER Air Pro 3", "HardwareMeizuBuds", "MEIZU"),
        ] {
            let hp = resolve(input, model: model)!
            precondition(hp.name == expName && hp.productAssetName == expAsset && hp.manufacturer == expMaker, "China brand mismatch for \(input)")
            seenChinaAssets.insert(hp.productAssetName)
        }
        precondition(seenChinaAssets.filter { !$0.hasPrefix("HardwareGeneric") }.count == 27)

        let freeClip2 = resolve("HUAWEI FreeClip 2", maker: "HUAWEI")!
        for n in ["HUAWEI FreeClip2", "LE_FreeClip2 (4A2F)", "华为FreeClip2"] {
            let v = resolve(n, maker: "HUAWEI")!
            precondition(v.id == freeClip2.id && v.productAssetName == "HardwareHuaweiFreeClip")
        }
        for (n, maker, expName, expAsset) in [
            ("OpenDots 2", "Shokz" as String?, "Shokz OpenDots 2", "HardwareGenericEarClip"), ("LE_EDIFIER X3 Air (4A2F)", "Edifier", "Edifier X3 Air", "HardwareEdifierBuds"),
            ("REDMI Buds SE", nil, "Redmi Buds SE", "HardwareRedmiBuds"), ("vivo TWS A4", "vivo", "vivo TWS A4", "HardwareVivoTWSAir"),
            ("REDMI Clip Neo", "Xiaomi", "Redmi Clip Neo", "HardwareGenericEarClip"), ("vivo Buds Clip", "vivo", "vivo Buds Clip", "HardwareGenericEarClip"),
            ("Acme 耳夹式耳机", "Acme", "Acme 耳夹式耳机", "HardwareGenericEarClip"), ("Sony LinkBuds Clip", "Sony", "Sony LinkBuds Clip", "HardwareGenericEarClip"),
        ] {
            let hp = resolve(n, maker: maker)!
            precondition(hp.name == expName && hp.productAssetName == expAsset)
        }
        for (storedID, name) in [
            ("headphone|huawei freeclip2|huawei|", "HUAWEI FreeClip 2"), ("headphone|opendots 2|shokz|", "Shokz OpenDots 2"),
            ("headphone|edifier x3 air|edifier|", "Edifier X3 Air"), ("headphone|redmi buds se|redmi|", "Redmi Buds SE"), ("headphone|vivo tws a4|vivo|xe w35", "vivo TWS A4"),
        ] {
            let current = resolve(name)!
            precondition(HeadphoneCatalog.updatedArtworkDeviceID(for: storedID) == current.id && HeadphoneCatalog.updatedArtworkDeviceID(for: current.id) == nil)
        }

        // Boundary checks, future brand fallbacks & brand-safe neutral generic fallback.
        let fb5 = resolve("HUAWEI FreeBuds 5")!, fb5i = resolve("HUAWEI FreeBuds 5i")!, codeOnlyHuawei = resolve("T0022", model: "T0022")!
        precondition(fb5.id != fb5i.id && fb5.productAssetName == "HardwareHuaweiFreeBudsOpen" && fb5i.productAssetName == "HardwareHuaweiFreeBudsI")
        precondition(codeOnlyHuawei.name == "HUAWEI FreeBuds Pro 4" && codeOnlyHuawei.productAssetName == "HardwareHuaweiFreeBudsPro4")
        for (n, maker, asset) in [
            ("HUAWEI FreeBuds Pro 6", "HUAWEI" as String?, "HardwareHuaweiFreeBudsPro"), ("vivo TWS 6 Pro", "vivo", "HardwareVivoTWS"),
            ("Redmi Buds 9", "Xiaomi", "HardwareRedmiBuds"), ("荣耀开放式耳机 2", "HONOR", "HardwareHonorOpen"),
            ("BrandA Super Buds Pro", "BrandA", "HardwareGenericInEar"), ("BrandA 开放式挂耳耳机", "BrandA", "HardwareGenericOpenEar"),
            ("BrandA Studio Monitor", "BrandA", "HardwareGenericOverEar"), ("未知耳机", nil, "HardwareGenericOverEar"),
        ] { precondition(resolve(n, maker: maker)!.productAssetName == asset) }

        // Mainstream global audio brands (28 cases, 23 unique official assets) & full catalog spec asset check.
        var seenGlobalAssets = Set<String>()
        for (input, expName, expAsset, expMaker) in [
            ("LE_WH-1000XM5", "Sony WH-1000XM5", "HardwareSonyWH", "Sony"), ("WH-1000XM6", "Sony WH-1000XM6", "HardwareSonyWH", "Sony"),
            ("WF-1000XM5", "Sony WF-1000XM5", "HardwareSonyWF", "Sony"), ("LE_WF-1000XM6", "Sony WF-1000XM6", "HardwareSonyWF", "Sony"),
            ("Bose QuietComfort Ultra Headphones", "Bose QuietComfort Ultra Headphones", "HardwareBoseQC", "Bose"), ("Bose QuietComfort Ultra Earbuds", "Bose QuietComfort Ultra Earbuds", "HardwareBoseEarbuds", "Bose"),
            ("Bose Ultra Open Earbuds", "Bose Ultra Open Earbuds", "HardwareBoseOpen", "Bose"), ("Galaxy Buds3 Pro", "Samsung Galaxy Buds3 Pro", "HardwareSamsungBudsStem", "Samsung"),
            ("Galaxy Buds4 Pro", "Samsung Galaxy Buds4 Pro", "HardwareSamsungBudsStem", "Samsung"), ("MOMENTUM 4", "Sennheiser MOMENTUM 4 Wireless", "HardwareSennheiserOverEar", "Sennheiser"),
            ("MOMENTUM True Wireless 4", "Sennheiser MOMENTUM True Wireless 4", "HardwareSennheiserMTW", "Sennheiser"), ("OpenRun Pro 2 by Shokz", "Shokz OpenRun Pro 2", "HardwareShokzOpenRun", "Shokz"),
            ("OpenFit 2 by Shokz", "Shokz OpenFit 2", "HardwareShokzOpenFit", "Shokz"), ("Major V", "Marshall Major V", "HardwareMarshallOverEar", "Marshall"),
            ("Motif II A.N.C.", "Marshall Motif II A.N.C.", "HardwareMarshallBuds", "Marshall"), ("JBL Tour One M3", "JBL Tour One M3", "HardwareJBLOverEar", "JBL"),
            ("JBL Tour Pro 3", "JBL Tour Pro 3", "HardwareJBLBuds", "JBL"), ("Nothing Ear (a)", "Nothing Ear (a)", "HardwareNothingEar", "Nothing"),
            ("Nothing Ear (3)", "Nothing Ear (3)", "HardwareNothingEar", "Nothing"), ("JBL Live 770NC", "JBL Live 770NC", "HardwareJBLOverEar", "JBL"),
            ("Soundcore Space One", "Soundcore Space One", "HardwareSoundcoreOverEar", "Soundcore"), ("Soundcore Liberty 4 Pro", "Soundcore Liberty 4 Pro", "HardwareSoundcoreBuds", "Soundcore"),
            ("EDIFIER WH950NB", "Edifier WH950NB", "HardwareEdifierOverEar", "Edifier"), ("EDIFIER NeoBuds Pro 2", "Edifier NeoBuds Pro 2", "HardwareEdifierBuds", "Edifier"),
            ("Bowers & Wilkins Px8", "Bowers & Wilkins Px8", "HardwareBWOverEar", "Bowers & Wilkins"), ("Bowers & Wilkins Pi8", "Bowers & Wilkins Pi8", "HardwareBWBuds", "Bowers & Wilkins"),
            ("Beoplay HX", "Bang & Olufsen Beoplay HX", "HardwareBOOverEar", "Bang & Olufsen"), ("Beoplay EX", "Bang & Olufsen Beoplay EX", "HardwareBOBuds", "Bang & Olufsen"),
        ] {
            let hp = resolve(input)!
            precondition(hp.name == expName && hp.productAssetName == expAsset && hp.manufacturer == expMaker, "Global brand mismatch for \(input)")
            seenGlobalAssets.insert(hp.productAssetName)
        }
        precondition(seenGlobalAssets.count == 23)
        for spec in HeadphoneCatalog.allChinaPhoneBrandHeadphones + HeadphoneCatalog.allGlobalAudioHeadphones + HeadphoneCatalog.allChinaAudioHeadphones {
            let hp = resolve(spec.productName, model: spec.canonicalCode)!
            precondition(hp.productAssetName == spec.assetName && (spec.assetName?.hasPrefix("Hardware") == true), "Spec \(spec.canonicalKey) asset mismatch")
        }

        // Layers 1–6: messy BT affixes, Roman/Arabic, SIG VID, 95+ World Brand Knowledge Graph & IdentityOverride.
        let messyHuawei = resolve("张三的 HUAWEI FreeBudsPro4 (4A2F)")!, messySony = resolve("LE_WH1000XM5_BLE")!
        precondition(messyHuawei.id == resolve("HUAWEI FreeBuds Pro 4")!.id && messyHuawei.name == "HUAWEI FreeBuds Pro 4")
        precondition(messySony.id == resolve("WH-1000XM5")!.id && messySony.productAssetName == "HardwareSonyWH")
        let romanAirPods = resolve("Fawen’s AirPods Pro II")!, arabicMarshall = resolve("Marshall Major 5")!, sonosBLE = resolve("LE_Sonos Ace (9B1C)")!
        precondition(romanAirPods.name == "AirPods Pro 2" && romanAirPods.productAssetName == "HardwareAirPodsPro2")
        precondition(arabicMarshall.name == "Marshall Major V" && arabicMarshall.productAssetName == "HardwareMarshallOverEar")
        precondition(sonosBLE.id == resolve("Sonos Ace")!.id && sonosBLE.name == "Sonos Ace" && sonosBLE.manufacturer == "Sonos" && sonosBLE.productAssetName == "HardwareSonosAce")
        let sonyVID = resolve("我的通勤耳机", model: "0x012D,0x0DF0")!, boseVID = resolve("小黑", model: "0x009E,0x4020")!
        precondition(sonyVID.manufacturer == "Sony" && sonyVID.productAssetName == "HardwareSonyWH" && boseVID.manufacturer == "Bose" && boseVID.productAssetName == "HardwareBoseQC")

        for (input, expMaker, expAsset) in [
            ("ATH-M50xBT2", "Audio-Technica", "HardwareAudioTechnicaOverEar"), ("铁三角 ATH-TWX9", "Audio-Technica", "HardwareAudioTechnicaBuds"), ("Technics EAH-AZ100", "Technics", "HardwareTechnicsBuds"),
            ("Pixel Buds Pro 2", "Google", "HardwareGooglePixelBuds"), ("Focal Bathys", "Focal", "HardwareFocalOverEar"), ("Dyson OnTrac", "Dyson", "HardwareDysonOverEar"),
            ("水月雨 太空漫游", "Moondrop", "HardwareMoondropBuds"), ("Moondrop Golden Ages", "Moondrop", "HardwareMoondropBuds"), ("水月雨 羽翼", "Moondrop", "HardwareMoondropOverEar"),
            ("Cleer ARC 3", "Cleer", "HardwareCleerOpen"), ("南卡 Runner Pro 5", "NANK", "HardwareNankBone"), ("南卡 OE Pro 2", "NANK", "HardwareNankOpen"),
            ("Razer Barracuda Pro", "Razer", "HardwareGenericOverEar"), ("Razer Hammerhead Pro", "Razer", "HardwareGenericInEar"), ("Jabra Elite 10", "Jabra", "HardwareJabraBuds"),
            ("1MORE SonoFlow", "1MORE", "Hardware1MoreOverEar"), ("1MORE EVO", "1MORE", "Hardware1MoreBuds"), ("QCY MeloBuds Pro", "QCY", "HardwareQCYBuds"),
            ("QCY H3 Pro", "QCY", "HardwareQCYOverEar"), ("倍思 Bowie M2s Pro", "Baseus", "HardwareBaseusBuds"), ("倍思 Bowie H1 Pro", "Baseus", "HardwareBaseusOverEar"),
            ("FIIL CC Pro2", "FIIL", "HardwareFIILBuds"), ("弱水时砂 琉璃 X", "Rose Technics", "HardwareRoseTechnicsBuds"), ("Roseselsa EarFree i5", "Rose Technics", "HardwareRoseTechnicsBuds"),
            ("飞傲 FW5", "FiiO", "HardwareFiiOBuds"), ("FiiO FT1", "FiiO", "HardwareFiiOOverEar"), ("绿联 HiTune T6", "UGREEN", "HardwareUGREENBuds"),
            ("绿联 HiTune Max5c", "UGREEN", "HardwareUGREENOverEar"), ("泥炭 Air5 Pro", "SoundPEATS", "HardwareSoundPEATSBuds"), ("塞那 S6S", "SANAG", "HardwareSanagClip"),
            ("HiFiMAN Ananda BT", "HiFiMAN", "HardwareHiFiMANOverEar"), ("漫步者花再 Evo Pro", "Edifier", "HardwareEdifierBuds"), ("竹林鸟 惊鸿", "竹林鸟", "HardwareGenericOverEar"),
            ("Audeze Maxwell", "Audeze", "HardwareGenericOverEar"), ("Devialet Gemini II", "Devialet", "HardwareGenericInEar"), ("Denon PerL Pro", "Denon", "HardwareGenericInEar"),
            ("Oladance OWS Pro", "Oladance", "HardwareOladanceOpen"),
        ] {
            let hp = resolve(input)!
            precondition(hp.manufacturer == expMaker && hp.productAssetName == expAsset, "World brand mismatch for \(input)")
        }

        let renamedBud = resolve("小黑")!
        precondition(renamedBud.productAssetName == "HardwareGenericOverEar")
        let calSpec = HeadphoneCatalog.applying(.init(canonicalSpecKey: "sony-wf-1000xm5"), to: renamedBud)
        precondition(calSpec.id == renamedBud.id && calSpec.name == "Sony WF-1000XM5" && calSpec.manufacturer == "Sony" && calSpec.productAssetName == "HardwareSonyWF")
        let calCustom = HeadphoneCatalog.applying(.init(customName: "定制开放耳机", customManufacturer: "StudioLab", customVisualKind: .genericOpenEar, customAssetName: "HardwareGenericOpenEar"), to: renamedBud)
        precondition(calCustom.id == renamedBud.id && calCustom.name == "定制开放耳机" && calCustom.manufacturer == "StudioLab" && calCustom.productAssetName == "HardwareGenericOpenEar")

        // Single-device .all history, empty-energy guard, per-device sessions, 25h DST fallback & F08 midnight endpoint.
        let singleDevHist = report(historyRows, "b", range: .all)
        precondition(singleDevHist.days.count == 1 && singleDevHist.seconds == 120)
        let fullAnalyzeB = ListeningReport.analyze(historyRows, range: .all, device: "b", today: midnight, calendar: calendar)
        precondition(fullAnalyzeB.devices["a"] == 240 && fullAnalyzeB.devices["b"] == 120)
        precondition(fullAnalyzeB.report.insights.activeDayRatio == singleDevHist.insights.activeDayRatio)
        precondition(fullAnalyzeB.allDeviceSummaries["a"]?.seconds == 240)
        var emptyEnergyPeriod = ListeningPeriod(date: midnight)
        emptyEnergyPeriod.seconds = 60
        precondition(emptyEnergyPeriod.decibels == nil)
        let perDevCheck = ListeningReport.analyze([sample(0, 70, 70, "a"), sample(200, 260, 70, "a"), sample(600, 640, 70, "a"),
                                                   sample(100, 140, 68, "b"), sample(500, 530, 68, "b")],
                                                  range: .week, device: "all", today: midnight, calendar: calendar)
        let statA = perDevCheck.report.deviceSummaries["a"]!, statB = perDevCheck.report.deviceSummaries["b"]!
        precondition(statA.sessions == 1 && close(statA.longestSession, 130) && close(statA.averageSessionSeconds, 130))
        precondition(statB.sessions == 2 && close(statB.longestSession, 40) && close(statB.averageSessionSeconds, 35))
        let fullFallback = ListeningReport.analyze([row(fallback, 25 * 3600, 75, "a", "a")],
                                                   range: .custom, device: "all", today: fallback, calendar: eastern, custom: fallback...fallback)
        precondition(fullFallback.report.days.count == 1 && fullFallback.report.seconds == 25 * 3600 && fullFallback.report.hoursByWeekday[6 * 24 + 1] == 7200 && fullFallback.report.hoursByWeekday.reduce(0, +) == fullFallback.report.seconds)
        let midnightEnd = ListeningReport.analyze([sample(-3600, 0, 72, "a")], range: .week, device: "all", today: midnight, calendar: calendar).report.deviceSummaries["a"]!
        precondition(midnightEnd.activeDays == 1 && midnightEnd.lastDate == midnight)

        // Per-day breakdown: deduplication, session merge, short fallback, cross-midnight, Codable & 25h DST.
        let dayRows = [sample(-1800, 1800, 70, "a"), sample(8 * 3600, 8 * 3600 + 600, 72, "a"), sample(8 * 3600 + 720, 8 * 3600 + 1200, 74, "a"),
                       sample(8 * 3600 + 300, 8 * 3600 + 600, 80, "a"), sample(12 * 3600, 12 * 3600 + 35, 65, "a"),
                       sample(8 * 3600 + 100, 8 * 3600 + 140, 68, "b"), sample(23 * 3600 + 2400, 24 * 3600 + 1200, 66, "b"),
                       sample(15 * 3600, 15 * 3600 + 45, 64, "c")]
        let dayDetail = ListeningDayBreakdown.make(for: midnight, samples: dayRows, calendar: calendar)!
        precondition(dayDetail.devices.count == 3 && close(dayDetail.totalSeconds, 4160) && close(dayDetail.deviceSumSeconds, 4200))
        for (id, sec, cnt) in [("a", 2915.0, 2), ("b", 1240.0, 1), ("c", 45.0, 1)] {
            let d = dayDetail.devices.first { $0.deviceID == id }!
            precondition(close(d.seconds, sec) && d.sessionCount == cnt)
        }
        precondition(dayDetail.sessions.count == 4 && dayDetail.sessions[3].end == dayDetail.dayInterval.end)
        for (idx, (id, sec)) in [("a", 1800.0), ("a", 1080.0), ("c", 45.0), ("b", 1200.0)].enumerated() {
            precondition(dayDetail.sessions[idx].deviceID == id && close(dayDetail.sessions[idx].seconds, sec))
        }
        precondition(dayDetail.hourlyDecibels.count == 24 && dayDetail.hourlyDecibels[8] != nil && dayDetail.hourlyDecibels[10] == nil)
        precondition((try! JSONDecoder().decode(ListeningDayBreakdown.self, from: try! JSONEncoder().encode(dayDetail))) == dayDetail)
        let dstDayDetail = ListeningDayBreakdown.make(for: fallback, samples: [row(fallback, 25 * 3600, 75, "a", "a")], calendar: eastern)!
        precondition(close(dstDayDetail.dayInterval.duration, 25 * 3600) && close(dstDayDetail.totalSeconds, 25 * 3600) && close(dstDayDetail.hourlySeconds[1], 7200))

        // WidgetSnapshot builder, ear-clip asset, parallel sessions & midnight rollover invariants.
        let widgetHP = [Headphones(id: "a", name: "AirPods Pro 2", visualKind: .airPodsProCase)]
        let widgetSnap = ResonanceWidgetSnapshot.make(report: report(energyTestRows, range: .all), samples: energyTestRows,
                                                      headphones: widgetHP, today: midnight, calendar: calendar, themeColorRaw: "emerald")
        precondition(widgetSnap.themeColorRaw == "emerald" && close(widgetSnap.effectiveTodaySeconds(at: midnight, calendar: calendar), 9000))
        precondition(widgetSnap.effectiveTodaySessions(at: midnight, calendar: calendar) == 2 && widgetSnap.effectiveTodayTopDeviceName(at: midnight, calendar: calendar) == "AirPods Pro 2")
        precondition(widgetSnap.topDevices.count == 1 && close(widgetSnap.topDevices[0].share, 1.0))
        let earClip = resolve("vivo Buds Clip")!, earClipSamples = [row(midnight, 60, 70, earClip.id, earClip.name)]
        let earClipSnap = ResonanceWidgetSnapshot.make(report: report(earClipSamples, range: .all), samples: earClipSamples,
                                                       headphones: [earClip], today: midnight, calendar: calendar, themeColorRaw: "emerald")
        precondition(earClipSnap.topDevices.first?.assetName == "HardwareGenericEarClip")
        let widgetWeek = widgetSnap.week(at: midnight, calendar: calendar)
        precondition(widgetWeek.bars.count == 7 && close(widgetWeek.totalSeconds, 12600) && close(widgetWeek.dailyAverage, 1800))
        let parallelSessions = ["a", "b"].map { row(midnight, 600, 65, $0, $0) }, parallelReport = report(parallelSessions, range: .all)
        let parallelWidget = ResonanceWidgetSnapshot.make(report: parallelReport, samples: parallelSessions, headphones: [], today: midnight, calendar: calendar)
        precondition(parallelReport.sessions == 1 && parallelWidget.effectiveTodaySessions(at: midnight, calendar: calendar) == 1)
        let nextDay = day(1), eighthDay = day(7)
        precondition(!widgetSnap.isSameDay(as: nextDay, calendar: calendar) && widgetSnap.effectiveTodaySeconds(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayDecibels(at: nextDay, calendar: calendar) == nil && widgetSnap.effectiveTodaySessions(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayTopDeviceName(at: nextDay, calendar: calendar) == nil && widgetSnap.allTimeSeconds == 12600)
        let nextWeek = widgetSnap.week(at: nextDay, calendar: calendar)
        precondition(nextWeek.bars.last?.date == nextDay && nextWeek.bars.last?.seconds == 0 && nextWeek.bars.dropLast().last?.seconds == 9000 && nextWeek.bars.last?.rollingAverage == 1800)
        precondition(widgetSnap.week(at: eighthDay, calendar: calendar).totalSeconds == 0 && widgetSnap.effectiveCurrentStreak(at: nextDay, calendar: calendar) == 2 && widgetSnap.effectiveCurrentStreak(at: eighthDay, calendar: calendar) == 0)
        var legacyWidgetJSON = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(widgetSnap)) as! [String: Any]
        legacyWidgetJSON["last7DailyAverage"] = 6300
        let legacyWidget = try! JSONDecoder().decode(ResonanceWidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: legacyWidgetJSON))
        precondition(legacyWidget.week(at: midnight, calendar: calendar).dailyAverage == 1800)
        let sparseDays = [-201, -200, -199, -2].map { row(day($0), $0 == -2 ? 1800 : 7200, 68, "a") }
        let sparseMap = ResonanceWidgetSnapshot.make(report: report(sparseDays, range: .all), samples: sparseDays,
                                                     headphones: widgetHP, today: midnight, calendar: calendar)
        for weeks in [9, 20] {
            for offset in 0..<7 {
                let heatmap = sparseMap.heatmap(weeks: weeks, at: day(offset), calendar: calendar)
                precondition(heatmap.activeDays == 1 && heatmap.activeDayAverage == 1800 && heatmap.longestStreak == 1)
                precondition(heatmap.entries.count == weeks * 7 && heatmap.entries.last?.date == day(offset))
                precondition(heatmap.columns * 7 >= heatmap.leadingPad + heatmap.entries.count)
            }
        }
        precondition(sparseMap.heatmap(weeks: 9, at: day(61), calendar: calendar).activeDays == 0)
        precondition(widgetSnap.heatmap(weeks: 20, at: nextDay, calendar: calendar).currentStreak == 2)
        for (zone, date) in [("America/Santiago", "2026-09-06 12:00"), ("America/Havana", "2026-03-08 12:00"), ("Asia/Beirut", "2026-03-29 12:00")] {
            let local = mkCal(zone), dayOfJump = local.dateInterval(of: .day, for: parse(date, cal: local))!
            let saved = WidgetDayEntry(date: dayOfJump.start, seconds: 600, level: 1)
            let heatmap = WidgetHeatmap(days: [saved], weeks: 9, at: dayOfJump.end, calendar: local)
            precondition(heatmap.entries == [saved, WidgetDayEntry(date: dayOfJump.end, seconds: 0, level: 0)])
            let nextMidnight = local.dateInterval(of: .day, for: dayOfJump.end)!.end
            let later = WidgetHeatmap(days: [saved], weeks: 9, at: nextMidnight, calendar: local)
            precondition(later.entries.count == 3 && later.currentStreak == 0 && later.totalSeconds == 600)
        }

        // Rich session/circadian/streak/delta invariants, 3 specialized archetypes & ceilingMinutes.
        let richSamples = (0..<14).compactMap { o -> ListeningSample? in
            (o == 4 || o == 5) ? nil : row(day(-o, h: o == 0 ? 1 : 9, m: 30), o < 7 ? 4200 : 1800, o == 6 ? 86.0 : 58.0, "devA", "AirPods Pro 2")
        }
        let richWeek = report(richSamples)
        let altQuiet = richSamples.filter { $0.decibels < 80 && [1, 3, 7].contains(calendar.dateComponents([.day], from: calendar.startOfDay(for: $0.start), to: midnight).day!) }
        precondition(report(altQuiet, range: .all).quietSafeStreak == 1 && richWeek.quietSafeStreak == 4 && richWeek.sessionBucketCounts[SessionDurationBucket.deep.rawValue] == 5)
        precondition(richWeek.medianStartMinute != nil && richWeek.medianEndMinute != nil)
        precondition(close(richWeek.loudestDay?.decibels, 86.0, 0.01) && close(richWeek.quietestDay?.decibels, 58.0, 0.01))
        let delta = richWeek.periodDelta!
        precondition(close(delta.currentSeconds, 21000, 1) && close(delta.previousSeconds, 12600, 1) && (delta.durationChangeRatio ?? 0) > 0.6)
        for (rows, expected): ([ListeningSample], AcousticPersona.Archetype) in [
            ((0..<12).map { row(day(-$0, h: 14), 1800, 57, "a", "A") }, .velvetGuardian),
            ((0..<12).map { row(day(-$0, h: 14), 1800, 83, "a", "A") }, .stageIgniter),
            ((0..<12).map { row(day(-$0, h: 14), 1800, 68, ["d1", "d2", "d3"][$0 % 3], ["d1", "d2", "d3"][$0 % 3]) }, .gearCurator),
        ] {
            let p = AcousticPersona(report: report(rows, range: .all))
            precondition(p.archetype == expected && p.axes.count == 6)
        }
        for (sec, exp) in [(60.0, 1), (60.00005, 1), (61.0, 2), (3540.0, 59), (3541.0, 60), (3599.0, 60), (3600.0, 60), (3600.00005, 60), (3601.0, 61)] {
            precondition(L10n.ceilingMinutes(for: sec) == exp)
        }

        // TodayPaceComparison: weekday/weekend, interpolation, fallback, NY DST transitions & P25-P75 band.
        let targetMonday = calendar.startOfDay(for: parse("2025-03-17 00:00"))
        var paceSamples: [ListeningSample] = []
        for offset in 1...10 {
            let wd = (calendar.component(.weekday, from: day(-offset, from: targetMonday)) + 5) % 7
            paceSamples += wd >= 5 ? [row(day(-offset, from: targetMonday, h: 11), 3600, 64)]
                : [row(day(-offset, from: targetMonday, h: 9), 3600, 66), row(day(-offset, from: targetMonday, h: 15), 3600, 66)]
        }
        let monday7am = day(0, from: targetMonday, h: 7), monday9am = day(0, from: targetMonday, h: 9)
        let monday930 = day(0, from: targetMonday, h: 9, m: 30), monday10am = day(0, from: targetMonday, h: 10), mondayNoon = day(0, from: targetMonday, h: 12)
        let steadyPace = pace(monday930, paceSamples + [row(monday9am, 1800, 65)])
        precondition(steadyPace.baselineKind == .weekday && steadyPace.baselineDaysCount >= 5 && steadyPace.state == .steady)
        precondition(close(steadyPace.todayElapsedSeconds, 1800, 0.01) && close(steadyPace.baselineAtNowSeconds, 1800, 0.01) && close(steadyPace.baselineFullDaySeconds, 7200, 0.01))
        precondition(close(steadyPace.point(atHourPosition: 9.5).baselineCumulativeSeconds, 1800, 0.01) && steadyPace.todaySeconds(atHourPosition: 10.5) == nil)
        var sundayFirstCal = calendar
        sundayFirstCal.firstWeekday = 1
        let weekendPace = pace(parse("2025-03-22 12:00"), paceSamples + [row(parse("2025-03-02 11:00"), 3600, 64)], cal: sundayFirstCal)
        precondition(weekendPace.baselineKind == .weekend && weekendPace.baselineDaysCount == 5 && weekendPace.baselineWeekendsCount == 3 && close(weekendPace.baselineAtNowSeconds, 3600, 0.01))
        let busierPace = pace(monday930, paceSamples + [row(monday9am.addingTimeInterval(-2700), 4500, 65)])
        precondition(busierPace.state == .busier && busierPace.deltaFromRangeSeconds > 2000)
        let quieterPace = pace(monday10am, paceSamples)
        precondition(quieterPace.state == .quieter && quieterPace.todayElapsedSeconds == 0 && close(quieterPace.baselineAtNowSeconds, 3600, 0.01))
        let fallbackPace = pace(monday930, [row(monday9am.addingTimeInterval(-86400), 1800, 65)]), emptyPace = pace(monday930, [])
        precondition(fallbackPace.baselineKind == .none && fallbackPace.baselineDaysCount == 0 && emptyPace.baselineKind == .none && emptyPace.state == .noBaseline)

        let nyCal = mkCal("America/New_York"), dstDayStart = nyCal.startOfDay(for: parse("2025-03-09 00:00", cal: nyCal))
        let dst0130 = parse("2025-03-09 01:30", cal: nyCal), dst0400 = parse("2025-03-09 04:00", cal: nyCal)
        let dstSamples = [row(parse("2025-03-02 01:00", cal: nyCal), 3600, 66), ListeningSample(start: dst0130, end: dst0400, decibels: 66, device: "d1", name: "D1")]
        let dstPace = pace(dst0400, dstSamples, cal: nyCal)
        precondition(close(dstPace.todayElapsedSeconds, 5400, 0.01) && dstPace.nowHourPosition == 4.0)
        let dstOnlyReport = report([dstSamples[1]], range: .all, today: dstDayStart, cal: nyCal)
        precondition(dstOnlyReport.medianStartMinute == 90 && dstOnlyReport.medianEndMinute == 239)
        precondition(close(ListeningDayBreakdown.timelineGuideFractions(in: nyCal.dateInterval(of: .day, for: dstDayStart)!, calendar: nyCal)[1], 11.0 / 23, 1e-6))
        let autumnStart = parse("2025-11-02 00:00", cal: nyCal)
        precondition(close(ListeningDayBreakdown.timelineGuideFractions(in: nyCal.dateInterval(of: .day, for: autumnStart)!, calendar: nyCal)[1], 13.0 / 25, 1e-6))
        let acrossBothHours = row(autumnStart, 3 * 3600, 65)
        for offset in [1.5, 2.5, 3.0] {
            let p = pace(autumnStart.addingTimeInterval(offset * 3600), [acrossBothHours], cal: nyCal)
            precondition(close(p.todayElapsedSeconds, offset * 3600) && (offset >= 3 || p.clockMinute(atHourPosition: p.nowHourPosition, calendar: nyCal) == 90))
        }
        let repeatedClockReport = report([115.0, 125.0].map { row(autumnStart.addingTimeInterval($0 * 60), 120, 65) }, range: .all, today: autumnStart, cal: nyCal)
        precondition(repeatedClockReport.medianStartMinute == 115 && repeatedClockReport.medianEndMinute == 66)

        // Missing local hours must not advance the pace cursor into tomorrow.
        for (zone, date) in [("Australia/Lord_Howe", "2026-10-04"), ("Antarctica/Troll", "2026-03-29")] {
            let local = mkCal(zone)
            let morning = parse(date + " 08:00", cal: local)
            let p = pace(parse(date + " 10:00", cal: local), [row(morning, 3600, 65)], cal: local)
            precondition(p.todaySeconds(atHourPosition: 2) == 0 && p.todaySeconds(atHourPosition: 8) == 0)
            precondition(p.todaySeconds(atHourPosition: 8.5) == 1800 && p.todayElapsedSeconds == 3600)
        }

        // The Chatham Islands move the clock between 02:45 and 03:45.
        let chatham = mkCal("Pacific/Chatham")
        for (date, h2, h3, elapsed) in [("2026-04-05", 4500.0, 6300.0, 13800.0), ("2026-09-27", 2700.0, 900.0, 10200.0)] {
            let start = parse(date + " 00:00", cal: chatham)
            let span = row(start, 6 * 3600, 65)
            let detail = ListeningDayBreakdown.make(for: start, samples: [span], calendar: chatham)!
            precondition(detail.hourlySeconds[2] == h2 && detail.hourlySeconds[3] == h3)
            precondition(report([span], today: start, cal: chatham).deviceSummaries["d1"]?.hours == detail.hourlySeconds)
            let p = pace(start.addingTimeInterval(elapsed), [span], cal: chatham)
            precondition(close(p.todayElapsedSeconds, elapsed))
            precondition(p.clockMinute(atHourPosition: p.nowHourPosition, calendar: chatham) == (h2 > 3600 ? 170 : 230))
        }

        var recentHabit = (120...160).map { row(day(-$0, from: targetMonday, h: 9), 600, 64) }
        let recentDurs: [Double] = [3600, 7200, 10800, 14400, 18000]
        var wdInserted = 0
        for offset in 1...14 where (calendar.component(.weekday, from: day(-offset, from: targetMonday)) + 5) % 7 < 5 && wdInserted < recentDurs.count {
            recentHabit.append(row(day(-offset, from: targetMonday, h: 7), recentDurs[wdInserted], 66))
            wdInserted += 1
        }
        if let inc = (15...25).first(where: { (calendar.component(.weekday, from: day(-$0, from: targetMonday)) + 5) % 7 < 5 }) {
            recentHabit.append(row(day(-inc, from: targetMonday, h: 8), 20, 60))
        }
        let inRangePace = pace(mondayNoon, recentHabit + [row(monday7am, 12600, 66)])
        precondition(inRangePace.baselineKind == .weekday && inRangePace.baselineDaysCount == 5 && inRangePace.state == .steady && close(inRangePace.deltaFromRangeSeconds, 0, 0.01))
        precondition(close(inRangePace.baselineLowAtNowSeconds, 7200, 1) && close(inRangePace.baselineAtNowSeconds, 10800, 1) && close(inRangePace.baselineHighAtNowSeconds, 14400, 1))
        for (h, pt) in inRangePace.points.enumerated() {
            precondition(pt.baselineLowCumulativeSeconds <= pt.baselineCumulativeSeconds + 0.001 && pt.baselineCumulativeSeconds <= pt.baselineHighCumulativeSeconds + 0.001)
            if h > 0 {
                let prev = inRangePace.points[h - 1]
                precondition(pt.baselineLowCumulativeSeconds >= prev.baselineLowCumulativeSeconds - 0.001 && pt.baselineCumulativeSeconds >= prev.baselineCumulativeSeconds - 0.001 && pt.baselineHighCumulativeSeconds >= prev.baselineHighCumulativeSeconds - 0.001)
            }
        }
        let abovePace = pace(mondayNoon, recentHabit + [row(monday7am, 16200, 66)]), belowPace = pace(mondayNoon, recentHabit + [row(monday7am, 3600, 66)])
        precondition(abovePace.state == .busier && close(abovePace.deltaFromRangeSeconds, 1800, 1) && belowPace.state == .quieter && close(belowPace.deltaFromRangeSeconds, -3600, 1))

        let lateWeekdays = [3, 4, 5, 6].map { row(day(-$0, from: targetMonday, h: 9, m: 45), 900, 65) }
        let beforeStart = pace(day(0, from: targetMonday, h: 9, m: 40), lateWeekdays)
        precondition(beforeStart.baselineHighAtNowSeconds == 0 && beforeStart.state == .steady)
        let advancedPace = beforeStart.advancing(to: monday10am, calendar: calendar)
        precondition(advancedPace.baselineHighAtNowSeconds == 900 && advancedPace.state == .quieter)
        let mixedPace = pace(mondayNoon, [1, 2, 3, 4, 8, 9, 60, 61, 62].map { row(day(-$0, from: targetMonday, h: 8), $0 > 56 ? 600 : 3600, 65) })
        precondition(mixedPace.baselineKind == .allActive && mixedPace.baselineDaysCount == 6 && mixedPace.baselineLowAtNowSeconds == 3600 && mixedPace.baselineHighAtNowSeconds == 3600)
        let narrowPace = pace(mondayNoon, zip(lateWeekdays, [3600.0, 3600, 3720, 3720]).map { row($0.0.start, $0.1, 65) } + [row(monday9am, 4080, 65)])
        precondition(narrowPace.baselineHighAtNowSeconds == 3720 && narrowPace.deltaFromRangeSeconds == 360 && narrowPace.state == .busier)

        // Per-device acoustic summary, legacy JSON decoding, toolbar names & compact boundaries.
        let hygieneRep = report([row(monday9am, 3600, 83, "loudDev", "Loud"), row(monday9am.addingTimeInterval(7200), 4200, 62, "gentleDev", "Gentle")], range: .all, today: targetMonday)
        guard let gentleSummary = hygieneRep.deviceSummaries["gentleDev"] else { preconditionFailure("Expected gentleDev summary") }
        precondition(close(gentleSummary.hourDecibels(11), 62.0, 0.01) && gentleSummary.sessionBucketCounts[SessionDurationBucket.deep.rawValue] == 1)
        let legacySummary = try! JSONDecoder().decode(DeviceAcousticSummary.self, from: #"{"seconds":1200,"energy":1200000,"loudSeconds":0,"activeDays":1,"sessions":1,"countedSessionSeconds":1200,"longestSession":1200}"#.data(using: .utf8)!)
        precondition(legacySummary.seconds == 1200 && legacySummary.energyByHour.count == 24 && legacySummary.sessionBucketCounts.count == SessionDurationBucket.allCases.count)
        let legacyReport = try! JSONDecoder().decode(ListeningReport.self, from: #"{"seconds":600,"sessions":1}"#.data(using: .utf8)!)
        precondition(legacyReport.seconds == 600 && legacyReport.sessions == 1)

        let tMaxUSBC = Headphones(id: "toolbar-max-usbc", name: "AirPods Max (USB-C)", modelLabel: "USB-C")
        let tMaxLightning = Headphones(id: "toolbar-max-lightning", name: "AirPods Max (Lightning)", modelLabel: "Lightning")
        let tXM5 = Headphones(id: "toolbar-sony-xm5", name: "WH-1000XM5"), tZH = Headphones(id: "toolbar-zh-cjk", name: "随身耳机（USB-C）")
        precondition(tMaxUSBC.compactToolbarName(among: [tMaxUSBC, tXM5]) == "AirPods Max" && tZH.compactToolbarName(among: [tZH, tXM5]) == "随身耳机")
        precondition(tXM5.compactToolbarName(among: [tMaxUSBC, tXM5]) == "WH-1000XM5" && tMaxUSBC.compactToolbarName(among: [tMaxUSBC, tMaxLightning]) != tMaxLightning.compactToolbarName(among: [tMaxUSBC, tMaxLightning]))
        for s in [-1.0, 0.0, 0.4, 30.0, 60.0, 3541.0, 3600.0, 3720.0, .nan, .infinity] {
            let c = L10n.compactCenterDuration(s), l = L10n.compactLoupeDuration(s)
            precondition(!c.isEmpty && !c.contains(" h ") && !l.isEmpty && !l.contains(" h "))
        }
        for h in [-1.0, 0.0, 0.5, 1.24, 105.6, .nan, .infinity] { precondition(!L10n.compactDecimalHours(h).isEmpty) }
        let emptyAll = report([], range: .all), emptyWeek = report([], range: .week)
        precondition(!emptyAll.hasListeningData && emptyAll.seconds == 0 && !emptyAll.days.isEmpty && !emptyWeek.hasListeningData && emptyWeek.days.count == 7)

        // Concurrent requests must not resurrect a cleared launch snapshot.
        do {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: dir) }
            let cache = LocalLaunchCache(directory: dir)
            let snapshot = CachedLaunchSnapshot(
                schemaVersion: CachedLaunchSnapshot.currentSchemaVersion, rangeRawValue: ListeningRange.all.rawValue,
                dayTimestamp: midnight.timeIntervalSince1970, timeZoneIdentifier: calendar.timeZone.identifier,
                calendarIdentifier: String(describing: calendar.identifier), excludedDeviceIDs: [],
                report: report([sample(0, 300, 70)], range: .all), headphones: [], deviceTotals: ["a": 300],
                todayDetail: nil, savedAt: midnight
            )
            cache.replace(with: snapshot)
            precondition(cache.load()?.report.seconds == 300)
            cache.replace(with: snapshot)
            cache.replace(with: nil)
            precondition(cache.load() == nil && LocalLaunchCache(directory: dir).load() == nil)
            cache.replace(with: snapshot)
            precondition(cache.load()?.isCompatible(range: .all, day: midnight, calendar: calendar, excludedDeviceIDs: ["a"]) == false)
        }

        // Briefing planner: rolling follow-ups, 1st-of-month target window, and background refresh pre-warming.
        let may1Morning = parse("2025-05-01 09:00")
        let aprilSamples = [row(parse("2025-04-18 14:00"), 3600, 65, "devA", "AirPods Pro 2")]
        let may1MonthMetrics = ListeningBriefingComposer.metrics(
            index: ListeningSampleIndex(aprilSamples),
            headphones: [Headphones(id: "devA", name: "AirPods Pro 2")],
            period: BriefingNotificationRoute.monthly.interval(for: parse("2025-05-01 09:30"), calendar: calendar)!,
            now: may1Morning,
            calendar: calendar
        )
        precondition(close(may1MonthMetrics.seconds, 3600, 0.01) && may1MonthMetrics.topDeviceName == "AirPods Pro 2")
        var briefingPrefs = BriefingPreferences()
        briefingPrefs.masterEnabled = true
        briefingPrefs.dailyEnabled = true
        briefingPrefs.weeklyEnabled = true
        briefingPrefs.monthlyEnabled = true
        briefingPrefs.quietWhenNoRecord = false
        let planned = ListeningBriefingPlanner.planRequests(
            preferences: briefingPrefs,
            index: ListeningSampleIndex(aprilSamples),
            headphones: [Headphones(id: "devA", name: "AirPods Pro 2")],
            now: may1Morning,
            calendar: calendar
        )
        let plannedIDs = Set(planned.map(\.identifier))
        precondition(plannedIDs.contains(ListeningBriefingPlanner.RequestID.monthly) && plannedIDs.contains(ListeningBriefingPlanner.RequestID.monthlyNext))
        precondition(plannedIDs.contains(ListeningBriefingPlanner.RequestID.weekly) && plannedIDs.contains(ListeningBriefingPlanner.RequestID.weeklyNext))
        precondition(plannedIDs.contains(ListeningBriefingPlanner.RequestID.dailyRecurring))
        let warmBeforeBriefing = ListeningBriefingPlanner.nextRefreshDate(preferences: briefingPrefs, now: parse("2025-05-01 08:45"), calendar: calendar)
        precondition(abs(warmBeforeBriefing.timeIntervalSince(parse("2025-05-01 09:15"))) < 5)

        let nov1 = parse("2026-11-01 09:30")
        let monthTap = BriefingDestination(route: .monthly, fireDate: nov1)
        precondition(monthTap.screen(now: day(35, from: nov1), calendar: calendar) == .dates(parse("2026-10-01 00:00")...parse("2026-10-31 00:00")))
        let weekTap = BriefingDestination(route: .weekly, fireDate: nov1)
        precondition(weekTap.screen(now: nov1, calendar: calendar) == .week)
        precondition(weekTap.screen(now: day(1, from: nov1), calendar: calendar) == .dates(parse("2026-10-26 00:00")...parse("2026-11-01 00:00")))
        let dailyTap = BriefingDestination(route: .daily, fireDate: day(0, from: nov1, h: 21))
        precondition(dailyTap.screen(now: day(0, from: nov1, h: 22), calendar: calendar) == .today)
        let sentDay = calendar.startOfDay(for: nov1)
        precondition(dailyTap.screen(now: day(1, from: nov1, h: 8), calendar: calendar) == .dates(sentDay...sentDay))
        var quiet = briefingPrefs
        quiet.quietWhenNoRecord = true
        func requests(_ at: Date, _ rows: [ListeningSample], prefs: BriefingPreferences) -> [PlannedBriefingRequest] {
            ListeningBriefingPlanner.planRequests(preferences: prefs, index: ListeningSampleIndex(rows), headphones: [], now: at, calendar: calendar)
        }
        for (route, time) in [(BriefingNotificationRoute.daily, "2025-05-01 21:30"),
                              (.weekly, "2025-05-05 09:00"), (.monthly, "2025-05-01 09:30")] {
            let fire = parse(time)
            let recent = [row(fire.addingTimeInterval(-3600), 600, 65)] + aprilSamples
            let soon = requests(fire.addingTimeInterval(-20), recent, prefs: quiet)
            precondition(soon.contains { $0.route == route && $0.fireDate == fire }, "Dropped imminent \(route) briefing")
            precondition(!requests(fire, recent, prefs: quiet).contains { $0.fireDate <= fire })
        }
        precondition(requests(may1Morning, [], prefs: quiet).isEmpty)
        precondition(requests(may1Morning, [row(parse("2025-01-01 08:00"), 600, 66)], prefs: quiet).isEmpty)
        let quietPlans = requests(may1Morning, [row(parse("2025-05-01 08:00"), 600, 66)], prefs: quiet)
        precondition(quietPlans.first { $0.route == .weekly }?.body == L10n.tr("notifications.weekly.generic_body"))
        precondition(!quietPlans.contains { $0.identifier == ListeningBriefingPlanner.RequestID.weeklyNext })
        // May 1 playback qualifies for the June 1 reminder, not for the April recap.
        precondition(quietPlans.filter { $0.route == .monthly }.map(\.fireDate) == [parse("2025-06-01 09:30")])
        let withoutHistory = requests(may1Morning, [], prefs: briefingPrefs)
        precondition(!withoutHistory.isEmpty && withoutHistory.allSatisfy {
            $0.body == L10n.tr("notifications.body.no_record") || $0.body == L10n.tr("notifications." + $0.route.rawValue + ".generic_body")
        })
        let future = requests(parse("2025-05-05 09:01"), [row(parse("2025-05-05 08:00"), 600, 66)], prefs: briefingPrefs)
        for item in future where item.route != .daily {
            let generic = item.route == .weekly ? "notifications.weekly.generic_body" : "notifications.monthly.generic_body"
            precondition(item.body == L10n.tr(generic), "A future period must not contain today's metrics")
        }

        // Notification live preview: real data vs sample fallback, quiet-mode flag, and detail toggles.
        let previewHeadphones = [Headphones(id: "devA", name: "AirPods Pro 2")]
        let liveMonthlySource = ListeningBriefingComposer.previewSource(
            for: .monthly, index: ListeningSampleIndex(aprilSamples), headphones: previewHeadphones,
            now: may1Morning, calendar: calendar
        )
        precondition(!liveMonthlySource.usesSampleData && close(liveMonthlySource.metrics.seconds, 3600, 0.01))
        let liveMonthlyPreview = ListeningBriefingComposer.makePreview(
            route: .monthly, preferences: quiet, source: liveMonthlySource
        )
        precondition(!liveMonthlyPreview.usesSampleData && !liveMonthlyPreview.wouldBeSilent)
        precondition(liveMonthlyPreview.body == ListeningBriefingComposer.formatBody(leadFormatKey: BriefingNotificationRoute.monthly.leadFormatKey, metrics: liveMonthlySource.metrics, preferences: quiet))

        let sampleDailySource = ListeningBriefingComposer.previewSource(
            for: .daily, index: ListeningSampleIndex(aprilSamples), headphones: previewHeadphones,
            now: may1Morning, calendar: calendar
        )
        precondition(sampleDailySource.usesSampleData && sampleDailySource.metrics.topDeviceName == "AirPods Pro 2")
        let silentSample = ListeningBriefingComposer.makePreview(route: .daily, preferences: quiet, source: sampleDailySource)
        let activeSample = ListeningBriefingComposer.makePreview(route: .daily, preferences: briefingPrefs, source: sampleDailySource)
        precondition(silentSample.usesSampleData && silentSample.wouldBeSilent && !activeSample.wouldBeSilent)
        var minimalPrefs = briefingPrefs
        minimalPrefs.includeDecibels = false
        minimalPrefs.includeTopHeadphone = false
        minimalPrefs.includeLoudShare = false
        let minimalSample = ListeningBriefingComposer.makePreview(route: .daily, preferences: minimalPrefs, source: sampleDailySource)
        precondition(minimalSample.body != activeSample.body && minimalSample.body.count < activeSample.body.count)

        // Milestones engine: duration, streak, hearing health, gear/brand, late-night, early-bird, weekend & marathon.
        let milestoneStart = parse("2025-01-01 10:00")
        let milestoneHeadphones = [
            Headphones(id: "hp1", name: "AirPods Pro 2", manufacturer: "Apple Inc."),
            Headphones(id: "hp2", name: "AirPods Max", manufacturer: "Apple"),
            Headphones(id: "hp3", name: "AirPods 4", manufacturer: "Apple"),
            Headphones(id: "hp4", name: "WH-1000XM5", manufacturer: "Sony"),
            Headphones(id: "hp5", name: "QC Ultra", manufacturer: "Bose"),
        ]
        var milestoneRows: [ListeningSample] = []
        // 8 consecutive safe (<70 dB) days, 1.5h each on hp1 => 12h total (unlocks hours10, streak7, gentleWeek, zeroLoudWeek)
        for d in 0..<8 {
            milestoneRows.append(row(day(d, from: milestoneStart, h: 10), 5400, 66, "hp1", "AirPods Pro 2"))
        }
        // Weekend wave: 2025-01-04 (Sat) + 2025-01-05 (Sun) => add 3.5h on Sat (total Sat+Sun = 6.5h)
        milestoneRows.append(row(day(3, from: milestoneStart, h: 14), 12600, 68, "hp2", "AirPods Max"))
        // 3rd Apple headphone + 25-min 05:30 early bird + 35-min 02:30 night owl
        milestoneRows.append(row(day(10, from: milestoneStart, h: 2) + 1800, 2100, 62, "hp3", "AirPods 4"))
        milestoneRows.append(row(day(10, from: milestoneStart, h: 5) + 1800, 1500, 64, "hp3", "AirPods 4"))
        milestoneRows.append(row(day(11, from: milestoneStart, h: 12), 600, 65, "hp4", "WH-1000XM5"))
        milestoneRows.append(row(day(12, from: milestoneStart, h: 12), 600, 65, "hp5", "QC Ultra"))
        // 365-day span on hp1
        milestoneRows.append(row(day(365, from: milestoneStart, h: 10), 600, 66, "hp1", "AirPods Pro 2"))
        let ms = ListeningMilestonesSnapshot.evaluate(
            index: ListeningSampleIndex(milestoneRows),
            headphones: milestoneHeadphones,
            now: day(366, from: milestoneStart, h: 12),
            calendar: calendar
        )
        let byMilestoneID = Dictionary(uniqueKeysWithValues: ms.items.map { ($0.id, $0) })
        precondition(ms.totalCount == 42 && Set(ms.items.map(\.id)).count == 42)
        precondition(Set(ms.items.map(\.category)) == Set(MilestoneCategory.allCases))
        precondition(ms.totalActiveDays == 12)
        precondition(ms.distinctBrandCount == 3)
        precondition(ms.soundAgeDays == 366)
        precondition(ms.litHours.count == 24 && ms.litHoursCount > 0)
        precondition(ms.inEarSeconds > 0 && ms.overEarSeconds > 0 && ms.openEarSeconds == 0)
        precondition(byMilestoneID["hours10"]?.unlocked == true && byMilestoneID["hours100"]?.unlocked == false)
        precondition(byMilestoneID["streak7"]?.unlocked == true && byMilestoneID["streak30"]?.unlocked == false)
        precondition(byMilestoneID["gentleWeek"]?.unlocked == true && byMilestoneID["zeroLoudWeek"]?.unlocked == true)
        precondition(byMilestoneID["gentleMonth"]?.unlocked == false && byMilestoneID["velvetEar"]?.unlocked == false)
        precondition(byMilestoneID["gear365d"]?.unlocked == true && byMilestoneID["gear5"]?.unlocked == true)
        precondition(byMilestoneID["crossBrand3"]?.unlocked == true && byMilestoneID["oldFriend"]?.unlocked == true)
        precondition(byMilestoneID["earHoliday"]?.unlocked == true)
        precondition(byMilestoneID["brandTrio"]?.unlocked == true && byMilestoneID["brandTrio"]?.badgeUnit == "APPLE")
        precondition(byMilestoneID["brandLoyalist"]?.unlocked == false && close(byMilestoneID["brandLoyalist"]?.progress ?? 0, 0.6, 0.01))
        precondition(byMilestoneID["brandMaster"]?.unlocked == false && close(byMilestoneID["brandMaster"]?.progress ?? 0, 0.375, 0.01))
        precondition(byMilestoneID["nightOwl"]?.unlocked == true && byMilestoneID["earlyBird"]?.unlocked == true)
        precondition(byMilestoneID["marathon3h"]?.unlocked == true && byMilestoneID["weekendWave"]?.unlocked == true)

        // Expanded 42 milestones & acoustic dimension stats: empty, 24h dial, dualForm, dailySwitcher,
        // whisper20h, quietMidnight, steadyEar, whoGreenMonth, earHoliday guard, perfectMonth, peakWeek40h,
        // day8h, commutePulse, newYearEcho, midnightCross, fourSeasons, soundRings, oldFriend.
        do {
            let emptySnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex([]), headphones: [], now: milestoneStart, calendar: calendar)
            precondition(emptySnap.totalCount == 42 && emptySnap.unlockedCount == 0 && emptySnap.litHours.count == 24)
            precondition(emptySnap.litHoursCount == 0 && emptySnap.soundAgeDays == 0 && emptySnap.totalActiveDays == 0)
            precondition(emptySnap.distinctBrandCount == 0 && emptySnap.inEarSeconds == 0 && emptySnap.overEarSeconds == 0 && emptySnap.openEarSeconds == 0)

            let extHeadphones = [
                Headphones(id: "inEar1", name: "AirPods Pro 2", manufacturer: "Apple Inc.", visualKind: .airPodsProCase),
                Headphones(id: "overEar1", name: "WH-1000XM5", manufacturer: "Sony", visualKind: .studioOverEar),
                Headphones(id: "openEar1", name: "FreeClip", manufacturer: "HUAWEI", visualKind: .genericEarClip),
            ]

            // 1. All 24 clock hours lit + dualForm + dailySwitcher + crossBrand3 + openEarSeconds + day8h
            let dialBase = parse("2025-02-01 00:00")
            var dialRows: [ListeningSample] = []
            for h in 0..<24 {
                let dev = h < 12 ? "inEar1" : (h < 22 ? "overEar1" : "openEar1")
                dialRows.append(row(dialBase.addingTimeInterval(Double(h) * 3600 + 300), 1800, 56, dev))
            }
            let dialSnap = ListeningMilestonesSnapshot.evaluate(
                index: ListeningSampleIndex(dialRows), headphones: extHeadphones,
                now: parse("2025-02-02 12:00"), calendar: calendar
            )
            let dialByID = Dictionary(uniqueKeysWithValues: dialSnap.items.map { ($0.id, $0) })
            precondition(dialSnap.litHoursCount == 24 && dialSnap.litHours.allSatisfy { $0 })
            precondition(dialSnap.totalActiveDays == 1 && dialSnap.soundAgeDays == 1 && dialSnap.distinctBrandCount == 3)
            precondition(close(dialSnap.inEarSeconds, 6 * 3600, 1.0) && close(dialSnap.overEarSeconds, 5 * 3600, 1.0) && close(dialSnap.openEarSeconds, 1 * 3600, 1.0))
            precondition(dialByID["all24Hours"]?.unlocked == true && dialByID["dualForm"]?.unlocked == true)
            precondition(dialByID["dailySwitcher"]?.unlocked == true && dialByID["crossBrand3"]?.unlocked == true)
            precondition(dialByID["day8h"]?.unlocked == true && dialByID["earHoliday"]?.unlocked == false)

            // 2. Ear holiday boundary: 6 prior active days + 4 zero days + return must NOT unlock;
            //    7 prior active days + 2 zero days + return must NOT unlock;
            //    7 prior active days + 3 zero days + return MUST unlock.
            let ehStart = parse("2025-03-01 10:00")
            let tooFewPrior = (0..<6).map { row(day($0, from: ehStart, h: 10), 1800, 65, "inEar1") }
                + [row(day(10, from: ehStart, h: 10), 1800, 65, "inEar1")]
            let tooFewSnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(tooFewPrior), headphones: extHeadphones, now: day(11, from: ehStart), calendar: calendar)
            precondition(tooFewSnap.items.first { $0.id == "earHoliday" }?.unlocked == false)

            let shortGap = (0..<7).map { row(day($0, from: ehStart, h: 10), 1800, 65, "inEar1") }
                + [row(day(9, from: ehStart, h: 10), 1800, 65, "inEar1")]
            let shortGapSnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(shortGap), headphones: extHeadphones, now: day(10, from: ehStart), calendar: calendar)
            precondition(shortGapSnap.items.first { $0.id == "earHoliday" }?.unlocked == false)

            let exactHoliday = (0..<7).map { row(day($0, from: ehStart, h: 10), 1800, 65, "inEar1") }
                + [row(day(10, from: ehStart, h: 10), 1800, 65, "inEar1")]
            let exactHolidaySnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(exactHoliday), headphones: extHeadphones, now: day(11, from: ehStart), calendar: calendar)
            precondition(exactHolidaySnap.items.first { $0.id == "earHoliday" }?.unlocked == true)

            // 3. New Year Echo (both direct crossing & 2-sample continuous session) + Midnight Crossing
            let nyeDirect = [row(parse("2025-12-31 23:20"), 4200, 64, "inEar1")] // 70m across 00:00 NYE
            let nyeDirectSnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(nyeDirect), headphones: extHeadphones, now: parse("2026-01-01 12:00"), calendar: calendar)
            precondition(nyeDirectSnap.items.first { $0.id == "newYearEcho" }?.unlocked == true)
            precondition(nyeDirectSnap.items.first { $0.id == "midnightCross" }?.unlocked == true)

            let nyeTwoSample = [
                row(parse("2025-12-31 23:52"), 360, 64, "inEar1"), // 23:52–23:58
                row(parse("2026-01-01 00:02"), 360, 64, "inEar1"), // 00:02–00:08 (gap 4m <= 20m, total 12m < 1h)
            ]
            let nyeTwoSnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(nyeTwoSample), headphones: extHeadphones, now: parse("2026-01-01 12:00"), calendar: calendar)
            precondition(nyeTwoSnap.items.first { $0.id == "newYearEcho" }?.unlocked == true)
            precondition(nyeTwoSnap.items.first { $0.id == "midnightCross" }?.unlocked == false)

            let nonMidnightEnd = [row(parse("2025-05-10 22:30"), 5400, 64, "inEar1")] // 22:30–00:00 exact
            let nonMidnightSnap = ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(nonMidnightEnd), headphones: extHeadphones, now: parse("2025-05-11 12:00"), calendar: calendar)
            precondition(nonMidnightSnap.items.first { $0.id == "midnightCross" }?.unlocked == false)

            // 4. Whisper 20h, Quiet Midnight 10h, Perfect Month (Feb 2025 = 28 days), Steady Ear (14d ±3dB),
            //    WHO Green Month (30d <= 100% dose), Peak Week 40h, Commute Pulse (20h AM + 20h PM)
            let febStart = parse("2025-02-01 08:00")
            var richRows: [ListeningSample] = []
            for d in 0..<30 {
                let db = 55.0 + Double(d % 5) // 55..59 dB (<60 dB, range 4 dB <= 6 dB)
                // AM commute 07:30–09:00 (1.5h * 15d = 22.5h), PM commute 17:30–19:00 (1.5h * 15d = 22.5h)
                if d < 15 {
                    richRows.append(row(day(d, from: febStart, h: 7, m: 30), 5400, db, "inEar1"))
                    richRows.append(row(day(d, from: febStart, h: 17, m: 30), 5400, db, "inEar1"))
                } else {
                    richRows.append(row(day(d, from: febStart, h: 10), 3600, db, "inEar1"))
                }
                // Quiet midnight 23:00–00:00 (1h * 12d = 12h < 70 dB)
                if d < 12 {
                    richRows.append(row(day(d, from: febStart, h: 23), 3600, 58, "inEar1"))
                }
                // Peak week: days 2..8 (Mon Feb 3..Sun Feb 9) add extra 3h/day -> 7 * (3+1+3) = 49h >= 40h
                if (2...8).contains(d) {
                    richRows.append(row(day(d, from: febStart, h: 13), 10800, 57, "inEar1"))
                }
            }
            let richSnap = ListeningMilestonesSnapshot.evaluate(
                index: ListeningSampleIndex(richRows), headphones: extHeadphones,
                now: day(30, from: febStart, h: 12), calendar: calendar
            )
            let richByID = Dictionary(uniqueKeysWithValues: richSnap.items.map { ($0.id, $0) })
            precondition(richByID["whisper20h"]?.unlocked == true)
            precondition(richByID["quietMidnight"]?.unlocked == true)
            precondition(richByID["perfectMonth"]?.unlocked == true)
            precondition(richByID["steadyEar"]?.unlocked == true)
            precondition(richByID["whoGreenMonth"]?.unlocked == true)
            precondition(richByID["peakWeek40h"]?.unlocked == true)
            precondition(richByID["commutePulse"]?.unlocked == true)

            // 5. Four Seasons (30h each) + Sound Rings (3Y) + Old Friend (180d gap vs 179d gap)
            let gap179 = [row(parse("2025-01-01 10:00"), 600, 65, "inEar1"), row(day(179, from: parse("2025-01-01 10:00"), h: 10), 600, 65, "inEar1")]
            precondition(ListeningMilestonesSnapshot.evaluate(index: ListeningSampleIndex(gap179), headphones: extHeadphones, now: parse("2025-07-05 12:00"), calendar: calendar).items.first { $0.id == "oldFriend" }?.unlocked == false)

            let longSpanRows: [ListeningSample] = [
                row(parse("2022-01-01 10:00"), 1800, 65, "inEar1"),
                // Spring (Apr), Summer (Jul), Autumn (Oct), Winter (Jan): 30h each (5 days * 6h)
                row(parse("2025-01-05 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-01-06 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-01-07 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-01-08 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-01-09 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-04-05 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-04-06 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-04-07 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-04-08 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-04-09 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-07-05 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-07-06 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-07-07 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-07-08 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-07-09 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-10-05 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-10-06 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-10-07 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-10-08 10:00"), 6 * 3600, 65, "inEar1"),
                row(parse("2025-10-09 10:00"), 6 * 3600, 65, "inEar1"),
            ]
            let longSnap = ListeningMilestonesSnapshot.evaluate(
                index: ListeningSampleIndex(longSpanRows), headphones: extHeadphones,
                now: parse("2025-10-15 12:00"), calendar: calendar
            )
            let longByID = Dictionary(uniqueKeysWithValues: longSnap.items.map { ($0.id, $0) })
            precondition(longSnap.soundAgeDays >= 365 * 3)
            precondition(longByID["fourSeasons"]?.unlocked == true && longByID["soundRings"]?.unlocked == true && longByID["oldFriend"]?.unlocked == true)
            // Sparse long span with mostly empty months must NOT unlock whoGreenMonth
            precondition(longByID["whoGreenMonth"]?.unlocked == false)
        }

        let scopedRows = (0..<12).flatMap { offset in
            ["a", "b", "c"].map { row(day(-offset, h: 9), 1800, 68, $0) }
        }
        let selected = ListeningReport.analyze(scopedRows, range: .all, device: "a", today: midnight, calendar: calendar)
        precondition(selected.devices.count == 3)
        precondition(AcousticPersona(report: selected.report) == AcousticPersona(report: report(scopedRows.filter { $0.device == "a" }, range: .all)))
        precondition(AcousticPersona(report: report(scopedRows, range: .all)).archetype == .gearCurator)
        for (zone, date) in [("America/Santiago", "2026-09-06 12:00"), ("America/Havana", "2026-03-08 12:00"), ("Asia/Beirut", "2026-03-29 12:00")] {
            let local = mkCal(zone), now = parse(date, cal: local)
            let firstDay = local.startOfDay(for: day(-6, from: now, cal: local))
            let firstRecord = [row(firstDay, 1800, 65)]
            let week = report(firstRecord, today: now, cal: local)
            precondition(week.days.first?.date == firstDay && week.seconds == 1800 && week.hoursByWeekday[0] == 1800)
            precondition(ListeningReport.deviceSeconds(firstRecord, range: .week, today: now, calendar: local)["d1"] == 1800)
        }
        for (first, style) in [("2026-12-05 11:00", AnnualWrappedReport.RhythmStyle.weekendMore), ("2026-12-07 11:00", .weekdayMore)] {
            let pair = [row(parse(first), 600, 65), row(day(1, from: parse(first)), 600, 65)]
            let annual = AnnualWrappedReport.build(samples: pair, headphones: [], now: parse("2026-12-10 12:00"), calendar: calendar)
            precondition(annual?.rhythmStyle == style)
        }
        let fe = resolve("Samsung Galaxy Buds3 FE", maker: "Samsung")
        precondition(fe?.id == resolve("Galaxy Buds3 FE", model: "SM-R420")?.id && fe?.id != resolve("Samsung Galaxy Buds3")?.id)
        precondition(resolve("Samsung Galaxy Buds3 Pro")?.id == resolve("Galaxy Buds3 Pro", model: "SM-R630")?.id)

        // Overseas headphone catalog resolution & dedicated HEIC artwork bindings.
        for (name, maker, expectedAsset) in [
            ("Pixel Buds Pro 2", "Google", "HardwareGooglePixelBuds"),
            ("Sonos Ace", "Sonos", "HardwareSonosAce"),
            ("Jabra Elite 10", "Jabra", "HardwareJabraBuds"),
            ("Technics EAH-AZ100", "Technics", "HardwareTechnicsBuds"),
            ("Powerbeats Pro 2", "Beats", "HardwareBeatsPowerbeats"),
            ("Beats Studio Pro", "Beats", "HardwareBeatsOverEar"),
            ("Galaxy Buds3 Pro", "Samsung", "HardwareSamsungBudsStem"),
            ("LinkBuds Open", "Sony", "HardwareSonyLinkBudsOpen"),
            ("Nothing Ear (open)", "Nothing", "HardwareNothingOpen"),
            ("Focal Bathys", "Focal", "HardwareFocalOverEar"),
            ("Dyson OnTrac", "Dyson", "HardwareDysonOverEar"),
            ("ATH-M50xBT2", "Audio-Technica", "HardwareAudioTechnicaOverEar"),
            ("Aventho 300", "Beyerdynamic", "HardwareBeyerdynamicOverEar"),
            ("AONIC 50 Gen 2", "Shure", "HardwareShureOverEar"),
            ("Crusher ANC 2", "Skullcandy", "HardwareSkullcandyOverEar"),
        ] {
            let resolved = HeadphoneCatalog.resolve(name: name, manufacturer: maker, model: nil, hardwareVersion: nil)
            precondition(resolved?.productAssetName == expectedAsset, "Expected \(expectedAsset) for \(name), got \(String(describing: resolved?.productAssetName))")
        }

        // 2026 Annual Wrapped aggregation, seasonal banner visibility, circadian extremes, volume texture & chapter pruning.
        precondition(AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2026-12-10 10:00"), calendar: calendar))
        precondition(AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2027-01-15 10:00"), calendar: calendar))
        precondition(!AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2026-11-30 23:59"), calendar: calendar))
        precondition(!AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2027-02-01 00:00"), calendar: calendar))

        let wrappedHeadphones = [
            Headphones(id: "max", name: "AirPods Max"),
            Headphones(id: "pro", name: "AirPods Pro 2"),
        ]
        let wrappedSamples: [ListeningSample] = [
            // Prior year sample must be excluded from 2026 Wrapped
            ListeningSample(start: parse("2025-12-31 20:00"), end: parse("2025-12-31 21:00"), decibels: 70, device: "max", name: "AirPods Max"),
            // 2026 Jan morning & evening
            ListeningSample(start: parse("2026-01-10 06:15"), end: parse("2026-01-10 07:15"), decibels: 58, device: "pro", name: "AirPods Pro 2"),
            // 2026 Oct 3-day streak + peak day + late night 03:18
            ListeningSample(start: parse("2026-10-10 21:00"), end: parse("2026-10-10 23:00"), decibels: 66, device: "max", name: "AirPods Max"),
            ListeningSample(start: parse("2026-10-11 02:45"), end: parse("2026-10-11 03:19"), decibels: 62, device: "max", name: "AirPods Max"),
            ListeningSample(start: parse("2026-10-11 19:00"), end: parse("2026-10-11 22:00"), decibels: 82, device: "max", name: "AirPods Max"),
            ListeningSample(start: parse("2026-10-12 20:00"), end: parse("2026-10-12 21:00"), decibels: 68, device: "pro", name: "AirPods Pro 2"),
        ]
        let wrapped = AnnualWrappedReport.build(
            samples: wrappedSamples,
            headphones: wrappedHeadphones,
            now: parse("2026-12-10 12:00"),
            calendar: calendar
        )
        precondition(wrapped != nil, "Expected non-nil 2026 AnnualWrappedReport")
        if let wrapped {
            precondition(wrapped.year == 2026)
            precondition(wrapped.activeDays == 4)
            precondition(wrapped.longestStreak == 3)
            precondition(wrapped.peakMonthIndex == 9) // October (0-based)
            precondition(wrapped.topDevices.first?.id == "max")
            precondition(wrapped.latestNightDate != nil)
            precondition(wrapped.earliestMorningDate != nil)
            precondition(wrapped.gentleShare > 0 && wrapped.balancedShare > 0 && wrapped.vividShare > 0)
            precondition(wrapped.chapters.count == 10, "Expected all 10 chapters when all dimensions have data, got \(wrapped.chapters)")
        }

        // Circadian extremes use local minutes and keep the first input when minutes tie.
        do {
            let five = parse("2026-08-02 05:00")
            let firstDawn = five.addingTimeInterval(43.5)
            let lastNight = five.addingTimeInterval(-0.001)
            let edges = AnnualWrappedReport.build(samples: [
                row(firstDawn, 60, 68), row(five, 60, 68),
                row(lastNight, 1, 68), row(five.addingTimeInterval(-60), 60, 68)
            ], headphones: [], now: midnight, calendar: calendar)
            precondition(edges?.earliestMorningDate == firstDawn && edges?.latestNightDate == lastNight)

            let nine = parse("2026-01-01 09:00")
            let justBeforeNine = nine.addingTimeInterval(-0.001)
            let boundary = AnnualWrappedReport.build(samples: [
                row(nine, 60, 68), row(justBeforeNine, 60, 68),
                row(parse("2026-01-01 00:00"), 0.5, 68)
            ], headphones: [], now: midnight, calendar: calendar)
            precondition(boundary?.earliestMorningDate == justBeforeNine && boundary?.latestNightDate == nil)

            let firstHour = fallback.addingTimeInterval(100 * 60) // 01:40 EDT
            let secondHour = fallback.addingTimeInterval(130 * 60) // 01:10 EST
            let springDawn = parse("2026-03-08 05:00", cal: eastern)
            let transitions = AnnualWrappedReport.build(samples: [
                row(secondHour, 60, 68), row(firstHour, 60, 68), row(springDawn, 60, 68)
            ], headphones: [], now: midnight, calendar: eastern)
            precondition(transitions?.latestNightDate == firstHour.addingTimeInterval(59))
            precondition(transitions?.earliestMorningDate == springDawn)
        }

        // Empty 2026 data (empty array or only prior-year samples) returns nil cleanly.
        precondition(AnnualWrappedReport.build(samples: [], headphones: wrappedHeadphones, now: parse("2026-12-10 12:00"), calendar: calendar) == nil)
        precondition(AnnualWrappedReport.build(samples: [wrappedSamples[0]], headphones: wrappedHeadphones, now: parse("2026-12-10 12:00"), calendar: calendar) == nil)

        // Sparse single-day 2026 sample builds safely and prunes multi-month / multi-weekday / streak chapters.
        let sparseSample = [ListeningSample(start: parse("2026-06-15 14:00"), end: parse("2026-06-15 14:35"), decibels: 64, device: "pro", name: "AirPods Pro 2")]
        let sparseWrapped = AnnualWrappedReport.build(samples: sparseSample, headphones: wrappedHeadphones, now: parse("2026-12-10 12:00"), calendar: calendar)
        precondition(sparseWrapped != nil)
        if let sparseWrapped {
            precondition(sparseWrapped.hasData && sparseWrapped.activeDays == 1 && sparseWrapped.longestStreak == 1)
            precondition(!sparseWrapped.chapters.contains(.monthly))
            precondition(!sparseWrapped.chapters.contains(.weeklyRhythm))
            precondition(!sparseWrapped.chapters.contains(.streak))
            precondition(sparseWrapped.chapters.contains(.total) && sparseWrapped.chapters.contains(.circadian) && sparseWrapped.chapters.contains(.persona))
        }

        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = calendar.timeZone
        let transitionYear = L10n.monthPickerYear(parse("2019-07-01 12:00"), calendar: japanese, locale: Locale(identifier: "ja_JP"))
        precondition(transitionYear.contains("平成") && transitionYear.contains("令和"))
        precondition(L10n.monthPickerYear(midnight, calendar: calendar) == "2026")

        // Non-Gregorian calendars (Thai Buddhist, Arabic Hijri) must still resolve Gregorian 2026 cleanly.
        for (identifier, yearDate) in [(Calendar.Identifier.chinese, "2025-07-01 12:00"), (.hebrew, "2024-01-01 12:00")] {
            var leapCalendar = Calendar(identifier: identifier)
            leapCalendar.timeZone = calendar.timeZone
            let months = leapCalendar.monthStarts(inYearContaining: parse(yearDate))
            precondition(months.count == 13 && Set(months).count == 13)
            if identifier == .chinese {
                precondition(months.filter { leapCalendar.component(.month, from: $0) == 6 }.count == 2)
            } else {
                precondition(months.contains { leapCalendar.component(.month, from: $0) == 13 })
            }
        }
        for identifier in [Calendar.Identifier.buddhist, .islamicUmmAlQura] {
            var nonGreg = Calendar(identifier: identifier)
            nonGreg.timeZone = calendar.timeZone
            precondition(AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2026-12-10 12:00"), calendar: nonGreg))
            precondition(!AnnualWrappedConfig.isSeasonalBannerVisible(now: parse("2026-11-30 23:59"), calendar: nonGreg))
            let nonGregWrapped = AnnualWrappedReport.build(
                samples: wrappedSamples, headphones: wrappedHeadphones,
                now: parse("2026-12-10 12:00"), calendar: nonGreg
            )
            precondition(nonGregWrapped != nil && nonGregWrapped?.activeDays == 4 && nonGregWrapped?.peakMonthIndex == 9,
                         "Expected valid 2026 Wrapped for \(identifier)")
        }

        print("PASS: overlap, fragmentation-invariant max-dB, sessions & counted average, energy, bands, fractional seconds, DST 23/23.5/24.5/25h transitions, per-device union & sessions, per-day breakdown, session buckets, circadian bounds, period delta, TodayPaceComparison weekday/weekend/DST/fallback, DeviceAcousticSummary v11 compatibility, 16-persona 6-axis engine, ceiling-minute duration formatting, widget snapshot & day rollover, background briefing planner & refresh pre-warming, 24h profiles, hourly dB, streaks, HeadphoneCatalog disambiguation, 2026 Annual Wrapped aggregation, full history, inclusive dates and cached aggregates")
    }
}
