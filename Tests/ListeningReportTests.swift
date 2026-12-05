import Foundation

@main struct ReportTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let midnight = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!
        func sample(_ start: Double, _ end: Double, _ dB: Double, _ device: String = "a") -> ListeningSample {
            .init(start: midnight.addingTimeInterval(start), end: midnight.addingTimeInterval(end),
                  decibels: dB, device: device, name: device)
        }
        func report(_ rows: [ListeningSample], _ group: String = "all") -> ListeningReport {
            .make(rows, range: .week, device: group, today: midnight, calendar: calendar)
        }
        // The same 23:40–00:25 playback can arrive in one row or many overlapping rows.
        let continuous = report([sample(-1200, 1500, 82)])
        let minuteSamples = (-20..<25).map { minute in
            sample(Double(minute * 60), Double((minute + 1) * 60), 82)
        }
        let fragmented = report((minuteSamples + [minuteSamples[12], sample(-15, 25, 82)]).reversed())
        for reading in [continuous, fragmented] {
            precondition(reading.seconds == 2700 && reading.longest == 2700 && reading.sessions == 1)
            precondition(reading.insights.activeDays == 2 && reading.insights.activeDayAverage == 1350)
            precondition(reading.days.suffix(2).map(\.seconds) == [1200, 1500])
            precondition(reading.hoursByWeekday[3 * 24 + 23] == 1200 && reading.hoursByWeekday[4 * 24] == 1500)
            precondition(abs((reading.decibels ?? 0) - 82) < 0.000001 && reading.loudShare == 1)
            precondition(reading.byVolume == [0, 0, 0, 2700, 0])
        }
        precondition(continuous.hoursByWeekday == fragmented.hoursByWeekday)
        precondition(continuous.days.map(\.byVolume) == fragmented.days.map(\.byVolume))
        let overlap = report([sample(-30, 30, 70), sample(0, 60, 90, "b"), sample(240, 300, 80)])
        precondition(overlap.seconds == 150 && overlap.sessions == 1 && overlap.longest == 150)
        precondition(overlap.days.suffix(2).map(\.seconds) == [30, 120])
        // Disjoint max-dB sweep: [-30,0)@70 (30s), [0,60)@90 (60s), [240,300)@80 (60s)
        let overlapEnergy70: Double = 30.0 * pow(10.0, 7.0)
        let overlapEnergy90: Double = 60.0 * pow(10.0, 9.0)
        let overlapEnergy80: Double = 60.0 * pow(10.0, 8.0)
        let expectedOverlapDB: Double = 10.0 * log10((overlapEnergy70 + overlapEnergy90 + overlapEnergy80) / 150.0)
        precondition(abs((overlap.decibels ?? 0) - expectedOverlapDB) < 0.0001)
        precondition(abs(overlap.loudShare - 0.8) < 0.00001)
        precondition(overlap.byVolume == [0, 0, 30, 60, 60])
        precondition(overlap.hoursByWeekday[3 * 24 + 23] == 30) // Thursday
        precondition(overlap.hoursByWeekday[4 * 24] == 120) // Friday
        precondition(overlap.hoursByWeekday.reduce(0, +) == overlap.seconds)
        precondition(overlap.byVolume.reduce(0, +) == overlap.seconds)
        let midnightBuckets = overlap.days.suffix(2)
        precondition(abs((midnightBuckets.first?.decibels ?? 0) - 70) < 0.001)
        precondition(abs((midnightBuckets.last?.loudShare ?? 0) - 1.0) < 0.00001)
        let bandRows = [sample(-40, -20, 59.9), sample(-22, -10, 60), sample(-10, 10, 70),
                        sample(0, 20, 80, "b"), sample(20, 25, 89.99), sample(25, 30, 90)]
        let bandDays = report(bandRows)
        // Disjoint max-dB sweep: [-40,-22)@59.9 (18s), [-22,-10)@60 (12s), [-10,0)@70 (10s), [0,25)@80..89.99 (25s), [25,30)@90 (5s)
        precondition(bandDays.days.suffix(2).map(\.byVolume) == [[18, 12, 10, 0, 0], [0, 0, 0, 25, 5]])
        precondition(bandDays.days.dropLast(2).allSatisfy { $0.byVolume == [0, 0, 0, 0, 0] })
        precondition(bandDays.days.allSatisfy { $0.seconds == $0.byVolume.reduce(0, +) })
        for band in VolumeBand.allCases {
            precondition(bandDays.days.reduce(0) { $0 + $1.byVolume[band.rawValue] } == bandDays.byVolume[band.rawValue])
        }
        precondition(report(bandRows, "b").days.last?.byVolume == [0, 0, 0, 20, 0])
        let oneDate = ListeningReport.make(bandRows, range: .custom, device: "all", today: midnight,
                                           calendar: calendar, custom: midnight...midnight)
        precondition(oneDate.days.count == 1 && oneDate.days[0].byVolume == [0, 0, 0, 25, 5])
        precondition(oneDate.days[0].loudShare == 1.0)
        let splitHour = report([sample(3590, 3610, 60), sample(9000, 9060, 79.9)])
        precondition(splitHour.hoursByWeekday[4 * 24] == 10)
        precondition(splitHour.hoursByWeekday[4 * 24 + 1] == 10)
        precondition(splitHour.byVolume == [0, 20, 60, 0, 0])
        var eastern = Calendar(identifier: .gregorian)
        eastern.timeZone = TimeZone(identifier: "America/New_York")!
        let fallback = eastern.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        let repeatedHour = ListeningReport.make([
            .init(start: fallback.addingTimeInterval(3600), end: fallback.addingTimeInterval(10800),
                  decibels: 55, device: "a", name: "a")
        ], range: .week, device: "all", today: fallback, calendar: eastern)
        precondition(repeatedHour.hoursByWeekday[6 * 24 + 1] == 7200)
        precondition(repeatedHour.days.last?.seconds == 7200)
        let separate = report([sample(0, 40, 70), sample(221, 260, 90)])
        precondition(separate.seconds == 79 && separate.sessions == 2)
        let shortExcluded = report([sample(0, 61, 80), sample(243, 288, 80)])
        precondition(shortExcluded.sessions == 1 && shortExcluded.seconds == 106)
        // F03 regression: averageSessionSeconds must divide counted session seconds by counted sessions (61 / 1 == 61, never > longest!)
        precondition(shortExcluded.longest == 61)
        precondition(abs(shortExcluded.averageSessionSeconds - 61.0) < 0.0001)
        precondition(shortExcluded.averageSessionSeconds <= shortExcluded.longest)

        // F04 regression: contained loud overlap must yield identical dB & loudShare regardless of how the quiet record is fragmented
        let containedWhole = report([sample(0, 120, 60), sample(30, 90, 90)])
        let containedSplit = report([sample(0, 30, 60), sample(30, 120, 60), sample(30, 90, 90)])
        precondition(containedWhole.seconds == 120 && containedSplit.seconds == 120)
        precondition(abs((containedWhole.decibels ?? 0) - (containedSplit.decibels ?? 0)) < 0.000001)
        precondition(abs(containedWhole.loudShare - 0.5) < 0.00001 && abs(containedSplit.loudShare - 0.5) < 0.00001)
        precondition(containedWhole.byVolume == [0, 60, 0, 0, 60] && containedWhole.byVolume == containedSplit.byVolume)
        let oneDevice = report([sample(0, 50, 65), sample(0, 120, 75, "b")], "a")
        precondition(oneDevice.seconds == 50 && oneDevice.sessions == 1)
        let rangeStart = -6 * 86400.0
        let boundary = report([sample(rangeStart - 10, rangeStart + 30, 70), sample(86400, 86490, 70)])
        precondition(boundary.seconds == 30 && boundary.days.first?.seconds == 30)
        precondition(report([]).days.count == 7 && report([]).decibels == nil)
        let patterns = [sample(-86400 * 3, -86400 * 3 + 90, 72),
                        sample(-86400 * 2, -86400 * 2 + 120, 75),
                        sample(0, 30, 60), sample(12, 90, 60),
                        sample(12, 120, 86, "b"), sample(100, 90, 55, "c"),
                        sample(100, 120, .nan, "c"), sample(86400, 86500, 50, "c")]
        let summary = report(patterns)
        precondition(summary.insights.activeDays == 3)
        precondition(summary.insights.longestStreak == 2)
        precondition(summary.insights.activeDayAverage == 110)
        precondition(summary.insights.peak?.seconds == 120)
        precondition(abs((summary.insights.rollingAverage.last ?? 0) - 330 / 7.0) < 0.001)
        let deviceTotals = ListeningReport.deviceSeconds(patterns, range: .week, today: midnight, calendar: calendar)
        precondition(deviceTotals == ["a": 300, "b": 108])
        for (device, seconds) in deviceTotals { precondition(report(patterns, device).seconds == seconds) }
        precondition(summary.seconds == 330 && deviceTotals.values.reduce(0, +) == 408)
        let longWindow = ListeningReport.make(patterns, range: .month, device: "all", today: midnight, calendar: calendar)
        precondition(longWindow.days.count == 30)
        precondition(longWindow.insights.rollingAverage.prefix(22).allSatisfy { $0 == 0 })
        precondition(abs((longWindow.insights.rollingAverage.last ?? 0) - 330 / 7.0) < 0.001)
        let unsorted = report(patterns.reversed())
        precondition(unsorted.byVolume == summary.byVolume && unsorted.seconds == summary.seconds)
        let oldest = calendar.date(from: DateComponents(year: 2023, month: 12, day: 31, hour: 23, minute: 58))!
        let split = ListeningSample(start: oldest, end: oldest.addingTimeInterval(240),
                                   decibels: 80, device: "a", name: "A")
        let historyRows = [split, sample(60, 180, 70, "b")]
        let history = ListeningReport.make(historyRows, range: .all, device: "all", today: midnight, calendar: calendar)
        precondition(history.days.count > 1000 && history.days.first?.date == calendar.startOfDay(for: oldest))
        precondition(history.seconds == 360 && history.days.first?.seconds == 120)
        precondition(history.periods(.year, calendar: calendar).map(\.seconds) == [120, 120, 0, 120])
        precondition(history.periods(.month, calendar: calendar).reduce(0) { $0 + $1.seconds } == history.seconds)
        let dayIn2024 = calendar.date(byAdding: .day, value: 1, to: oldest)!
        let dateFilter = dayIn2024...dayIn2024
        let clipped = ListeningReport.make(historyRows, range: .custom, device: "all", today: midnight,
                                          calendar: calendar, custom: dateFilter)
        precondition(clipped.days.count == 1 && clipped.seconds == 120 && clipped.loudShare == 1)
        precondition(ListeningReport.deviceSeconds(historyRows, range: .custom, today: midnight,
                                                   calendar: calendar, custom: dateFilter) == ["a": 120])
        precondition(ListeningReport.deviceSeconds(historyRows, range: .all, today: midnight,
                                                   calendar: calendar) == ["a": 240, "b": 120])
        let aggregated = ListeningReport.make([sample(0, 60, 60), sample(90, 150, 80)], range: .month,
                                               device: "all", today: midnight, calendar: calendar)
        precondition(abs((aggregated.periods(.month, calendar: calendar).last?.decibels ?? 0) - 77.0329) < 0.001)

        // Equal start/end ties always give the higher level the overlapping seconds.
        let tied = [sample(10, 20, 80, "b"), sample(0, 60, 60), sample(0, 60, 90, "b")]
        let snapshot = ListeningReport.analyze(tied, range: .week, device: "a", today: midnight, calendar: calendar)
        precondition(snapshot.report.byVolume == [0, 60, 0, 0, 0])
        precondition(snapshot.devices == ["a": 60, "b": 60])
        precondition(report(tied.reversed()).byVolume == [0, 0, 0, 0, 60])
        let subsecond = report([sample(3599.75, 3600.5, 80)])
        precondition(subsecond.hoursByWeekday[4 * 24] == 0.25 && subsecond.hoursByWeekday[4 * 24 + 1] == 0.5)
        precondition(!ListeningReport.isValid(sample(-Double.infinity, 20, 80)))
        precondition(!ListeningReport.isValid(sample(10, 20, .nan)))

        var weeksCalendar = calendar
        weeksCalendar.firstWeekday = 2
        weeksCalendar.minimumDaysInFirstWeek = 4
        for component: Calendar.Component in [.weekOfYear, .month, .year] {
            let cached = history.periods(component)
            let regrouped = history.periods(component, calendar: component == .weekOfYear ? weeksCalendar : calendar)
            precondition(cached.map(\.date) == regrouped.map(\.date))
            precondition(cached.map(\.seconds) == regrouped.map(\.seconds))
            precondition(cached.map(\.energy) == regrouped.map(\.energy))
            precondition(cached.reduce(0) { $0 + $1.activeDays } == history.insights.activeDays)
        }
        precondition(weeksCalendar.component(.weekday, from: history.periods(.weekOfYear)[0].date) == 2)

        // Real local days of 23, 23½ and 24½ hours. A skipped hour and a repeated half-hour
        // remain distinguishable in the weekday/hour grid and never shift energy to another date.
        for (zone, month, day, hours, hour1, hour2) in [
            ("America/New_York", 3, 8, 23.0, 3600.0, 0.0),
            ("Australia/Lord_Howe", 10, 4, 23.5, 3600.0, 1800.0),
            ("Australia/Lord_Howe", 4, 5, 24.5, 5400.0, 3600.0)
        ] {
            var local = Calendar(identifier: .gregorian)
            local.timeZone = TimeZone(identifier: zone)!
            let start = local.date(from: DateComponents(year: 2026, month: month, day: day))!
            let end = local.date(byAdding: .day, value: 1, to: start)!
            let row = ListeningSample(start: start, end: end, decibels: 80, device: "a", name: "A")
            let dst = ListeningReport.analyze([row], range: .custom, device: "all",
                                               today: end, calendar: local, custom: start...start)
            precondition(dst.report.days.count == 1 && dst.report.seconds == hours * 3600)
            precondition(dst.report.hoursByWeekday[6 * 24 + 1] == hour1)
            precondition(dst.report.hoursByWeekday[6 * 24 + 2] == hour2)
            precondition(dst.devices["a"] == dst.report.seconds)
            precondition(dst.report.deviceSummaries["a"]?.seconds == dst.report.seconds)
            precondition(dst.report.deviceSummaries["a"]?.activeDays == 1)
            precondition(dst.report.deviceSummaries["a"]?.loudShare == 1)
            precondition(dst.report.hoursByWeekday.reduce(0, +) == dst.report.seconds)
            precondition(dst.report.days[0].byVolume == [0, 0, 0, hours * 3600, 0])
        }

        // Per-device acoustic summaries match single-device reports across overlaps and midnight splits.
        let multiDeviceRows = [
            sample(-1800, 600, 70, "a"),
            sample(-300, 900, 82, "a"),
            sample(0, 1200, 86, "b"),
            sample(600, 1800, 60, "b"),
            sample(-86400 * 2 + 300, -86400 * 2 + 900, 64, "a")
        ]
        let combined = ListeningReport.analyze(multiDeviceRows, range: .week, device: "all", today: midnight, calendar: calendar)
        for dev in ["a", "b"] {
            let single = ListeningReport.make(multiDeviceRows, range: .week, device: dev, today: midnight, calendar: calendar)
            let stats = combined.report.deviceSummaries[dev]!
            precondition(stats.seconds == single.seconds)
            precondition(stats.activeDays == single.insights.activeDays)
            precondition(abs(stats.loudShare - single.loudShare) < 0.00001)
            precondition(abs((stats.decibels ?? 0) - (single.decibels ?? 0)) < 0.00001)
            // Per-device 24-hour profile must match single-device hourly totals.
            var singleHours = Array(repeating: 0.0, count: 24)
            for (idx, sec) in single.hoursByWeekday.enumerated() { singleHours[idx % 24] += sec }
            for hour in 0..<24 {
                precondition(abs(stats.hours[hour] - singleHours[hour]) < 0.00001)
            }
            precondition(abs(stats.hours.reduce(0, +) - stats.seconds) < 0.00001)
        }

        // Per-hour & per-weekday-block energy-weighted equivalent dB(A), current streak, and longest session date.
        let energyTestRows = [
            sample(-86400 + 3600 * 8, -86400 + 3600 * 9, 70, "a"), // yesterday 08:00 (1h @ 70 dB)
            sample(3600 * 8, 3600 * 9, 80, "a"),                   // today 08:00 (1h @ 80 dB)
            sample(3600 * 21, 3600 * 22 + 1800, 62, "a")           // today 21:00–22:30 (1.5h @ 62 dB, longest)
        ]
        let energyReport = ListeningReport.make(energyTestRows, range: .week, device: "all", today: midnight, calendar: calendar)
        let energy08Low: Double = pow(10.0, 7.0)
        let energy08High: Double = pow(10.0, 8.0)
        let expected08: Double = 10.0 * log10((energy08Low + energy08High) / 2.0)
        precondition(abs((energyReport.hourDecibels(8) ?? 0) - expected08) < 0.0001)
        precondition(abs((energyReport.hourDecibels(21) ?? 0) - 62.0) < 0.0001)
        precondition(energyReport.hourDecibels(3) == nil)
        precondition(energyReport.insights.currentStreak == 2)
        precondition(energyReport.longest == 5400)
        precondition(energyReport.longestSessionDate == midnight.addingTimeInterval(3600 * 21))
        precondition(abs(energyReport.averageSessionSeconds - (12600.0 / 3.0)) < 0.0001)
        let persona = AcousticPersona(report: energyReport)
        precondition(!persona.title.isEmpty && !persona.levelTag.isEmpty)
        precondition(!persona.motto.isEmpty && !persona.code.isEmpty)
        precondition(persona.tags.count >= 3 && persona.axes.count == 6)
        precondition(persona.axes.allSatisfy { $0.value >= 0.0 && $0.value <= 1.0 })
        let narrative = persona.narrative { "\(Int($0 / 60)) 分钟" }
        precondition(narrative.contains("08:00") || narrative.contains("21:00"))

        // Current streak grants grace when today has 0 records so far but yesterday was active.
        let graceRows = [
            sample(-86400 * 2 + 3600 * 9, -86400 * 2 + 3600 * 10, 68, "a"),
            sample(-86400 + 3600 * 9, -86400 + 3600 * 10, 68, "a")
        ]
        let graceReport = ListeningReport.make(graceRows, range: .week, device: "all", today: midnight, calendar: calendar)
        precondition(graceReport.insights.currentStreak == 2)

        // HeadphoneCatalog disambiguates identical-name AirPods Pro generations while keeping left/right buds unified.
        let pro1L = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2084", hardwareVersion: "iProd8,1")!
        let pro1R = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2083", hardwareVersion: "iProd8,1")!
        let pro2USBC = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A3048", hardwareVersion: "Device1,8228", firmwareVersion: "7B21")!
        let pro2USBCOtherBud = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A3047", hardwareVersion: "Device1,8228", firmwareVersion: "7B22")!
        let pro3 = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A3063", hardwareVersion: nil)!
        let maxUSBC = HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "A3184", hardwareVersion: "Device1,8223")!
        let iphoneRecorder = HeadphoneCatalog.resolve(name: "iPhone", manufacturer: "Apple Inc.", model: "iPhone18,2", hardwareVersion: nil)
        precondition(iphoneRecorder == nil)
        precondition(pro1L.id == pro1R.id, "Left and right earbuds of the same generation must unify")
        precondition(pro2USBC.id == pro2USBCOtherBud.id, "Firmware bumps & L/R buds must not split the same pair")
        precondition(pro1L.id != pro2USBC.id && pro2USBC.id != pro3.id, "Different AirPods Pro generations with identical names must separate")
        precondition(pro1L.visualKind == .airPodsPro && pro2USBC.visualKind == .airPodsProCase && maxUSBC.visualKind == .airPodsMax)
        precondition(pro1L.name == "AirPods Pro" && pro2USBC.name == "AirPods Pro 2" && pro3.name == "AirPods Pro 3")
        precondition(maxUSBC.name == "AirPods Max (USB-C)")

        // Bluetooth Product ID hex & decimal recognition (e.g. 0x2014, 0x200f, 0x004C,0x2014, Device1,8212)
        let pidPro2 = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "0x2014", hardwareVersion: nil)!
        let pidPro2Upper = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "0X004C,0X2014", hardwareVersion: nil)!
        let pidPro2Dec = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: nil, hardwareVersion: "Device1,8212")!
        let pidPro2Code = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2698", hardwareVersion: nil)!
        let pidPro2A2931 = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2931", hardwareVersion: nil)!
        precondition(pidPro2.name == "AirPods Pro 2" && pidPro2.modelCode == "A2698" && pidPro2.bluetoothPID == "0x2014")
        precondition(pidPro2.modelLabel == "第 2 代 · Lightning" && pidPro2.visualKind == .airPodsPro)
        precondition(pidPro2.id == pidPro2Upper.id && pidPro2.id == pidPro2Dec.id && pidPro2.id == pidPro2Code.id && pidPro2.id == pidPro2A2931.id,
                     "0x2014, Device1,8212, A2698, and A2931 must unify to the same canonical AirPods Pro 2 Lightning device")

        // F07 & F17 regressions: recorder detection prioritizes headphone specs, rejects Mac14,2, and preserves embedded (iProd8,1)
        let nicknamedPro2 = HeadphoneCatalog.resolve(name: "My iPhone AirPods", manufacturer: "Apple Inc.", model: "A3048", hardwareVersion: nil)!
        precondition(nicknamedPro2.id == pro2USBC.id, "Recognized headphone model must not be rejected due to 'iPhone' in nickname")
        let macRecorder = HeadphoneCatalog.resolve(name: "Mac", manufacturer: "Apple Inc.", model: "Mac14,2", hardwareVersion: nil)
        precondition(macRecorder == nil, "Mac14,2 recorder must be filtered out")
        let embeddedInternal = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: nil, hardwareVersion: "(iProd8,1)")!
        precondition(embeddedInternal.id == pro1L.id, "Wrapped internal ID (iProd8,1) must match iProd8,1")

        let pidAirPods2 = HeadphoneCatalog.resolve(name: "AirPods", manufacturer: "Apple Inc.", model: "0x200f", hardwareVersion: nil)!
        precondition(pidAirPods2.name == "AirPods 2" && pidAirPods2.modelCode == "A2032" && pidAirPods2.bluetoothPID == "0x200F")
        precondition(pidAirPods2.modelLabel == "第 2 代" && pidAirPods2.visualKind == .airPodsClassic)

        let rawCodeName = HeadphoneCatalog.resolve(name: "0x2014", manufacturer: "Apple Inc.", model: "0x2014", hardwareVersion: nil)!
        precondition(rawCodeName.name == "AirPods Pro 2" && rawCodeName.modelCode == "A2698" && rawCodeName.bluetoothPID == "0x2014")

        // Official Apple product name overrides arbitrary Bluetooth nickname while unifying same physical model
        let customNamedPro2 = HeadphoneCatalog.resolve(name: "法文的耳机", manufacturer: "Apple Inc.", model: "0x2014", hardwareVersion: nil)!
        precondition(customNamedPro2.name == "AirPods Pro 2" && customNamedPro2.id == pidPro2.id)

        let pidAirPods4ANC = HeadphoneCatalog.resolve(name: "AirPods 4", manufacturer: "Apple Inc.", model: "0x201b", hardwareVersion: nil)!
        let pidAirPods4Std = HeadphoneCatalog.resolve(name: "AirPods 4", manufacturer: "Apple Inc.", model: "0x2019", hardwareVersion: nil)!
        let pidPro2USBC = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "0x2024", hardwareVersion: nil)!
        let pidMaxUSBC = HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "0x201f", hardwareVersion: nil)!
        let pidMaxLightning = HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "0x200a", hardwareVersion: nil)!
        precondition(pidAirPods4ANC.modelCode == "A3056" && pidAirPods4Std.modelCode == "A3053" && pidAirPods4ANC.id != pidAirPods4Std.id)
        precondition(pidPro2USBC.id == pro2USBC.id && pidPro2USBC.id != pidPro2.id)
        precondition(pidMaxUSBC.id == maxUSBC.id && pidMaxUSBC.id != pidMaxLightning.id)

        // Year numbers in a custom headphone name must NOT falsely match a hex PID
        let yearNamed = HeadphoneCatalog.resolve(name: "2014年的有线耳机", manufacturer: "Sony", model: nil, hardwareVersion: nil)!
        precondition(yearNamed.bluetoothPID == nil && yearNamed.visualKind == .studioOverEar)

        // Exhaustive AirPods full-catalog coverage (2016–2026: AirPods 1–5, Pro 1–3, Max Lightning/USB-C/Max 2)
        precondition(HeadphoneCatalog.allAirPods.count == 14)
        for spec in HeadphoneCatalog.allAirPods {
            for pid in spec.bluetoothPIDs {
                let hex = String(format: "0x%04x", pid)
                let resolvedHex = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: "Apple Inc.", model: hex, hardwareVersion: nil)!
                let resolvedDec = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: nil, model: nil, hardwareVersion: "Device1,\(pid)")!
                precondition(resolvedHex.modelCode == spec.canonicalCode, "PID \(hex) should map to \(spec.canonicalKey)")
                precondition(resolvedHex.id == resolvedDec.id, "nil vs Apple Inc. manufacturer & hex vs Device1 decimal must unify for \(spec.canonicalKey)")
            }
            for code in spec.modelCodes {
                let resolvedCode = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: "Apple Inc.", model: code, hardwareVersion: nil)!
                precondition(resolvedCode.visualKind == spec.visualKind)
            }
        }

        // Specificity precedence: explicit PID beats shared internal identifier (AirPodsPro1,2 & AirPodsMax1,1)
        let pro2USBCWithSharedID = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "0x2024", hardwareVersion: "AirPodsPro1,2")!
        let maxUSBCWithSharedID = HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "0x201f", hardwareVersion: "AirPodsMax1,1")!
        let max2 = HeadphoneCatalog.resolve(name: "AirPods Max 2", manufacturer: "Apple Inc.", model: "0x202d", hardwareVersion: "AirPodsMax1,2")!
        let airPods5Std = HeadphoneCatalog.resolve(name: "AirPods 5", manufacturer: "Apple Inc.", model: "0x2036", hardwareVersion: nil)!
        let airPods5Wireless = HeadphoneCatalog.resolve(name: "AirPods 5", manufacturer: "Apple Inc.", model: "0x2030", hardwareVersion: nil)!
        let pro3AltPID = HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "0x2028", hardwareVersion: nil)!
        let beatsSolo4 = HeadphoneCatalog.resolve(name: "Beats Solo 4", manufacturer: "Beats", model: "0x2025", hardwareVersion: nil)!
        let powerbeatsPro2 = HeadphoneCatalog.resolve(name: "Powerbeats Pro 2", manufacturer: "Beats", model: "0x201d", hardwareVersion: nil)!
        let beatsBudsPlus = HeadphoneCatalog.resolve(name: "Beats Studio Buds+", manufacturer: "Beats", model: "0x2016", hardwareVersion: nil)!
        precondition(pro2USBCWithSharedID.modelCode == "A3048" && pro2USBCWithSharedID.id == pro2USBC.id)
        precondition(maxUSBCWithSharedID.modelCode == "A3184" && maxUSBCWithSharedID.id == maxUSBC.id)
        precondition(max2.modelCode == "A3454" && max2.id != maxUSBC.id)
        precondition(airPods5Std.modelCode == "A3531" && airPods5Wireless.modelCode == "A3439" && airPods5Std.id != airPods5Wireless.id)
        precondition(pro3AltPID.id == pro3.id)
        precondition(beatsSolo4.modelCode == "A3140" && powerbeatsPro2.modelCode == "A3157" && beatsBudsPlus.modelCode == "A2871")

        // Every AirPods generation must resolve to its own unique productAssetName (no accidental fallback collisions!)
        let genAssetSamples = [
            HeadphoneCatalog.resolve(name: "AirPods", manufacturer: "Apple Inc.", model: "A1523", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods 2", manufacturer: "Apple Inc.", model: "A2032", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods 3", manufacturer: "Apple Inc.", model: "A2564", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods 4", manufacturer: "Apple Inc.", model: "A3053", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods 5", manufacturer: "Apple Inc.", model: "A3531", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods Pro", manufacturer: "Apple Inc.", model: "A2084", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods Pro 2", manufacturer: "Apple Inc.", model: "A3048", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods Pro 3", manufacturer: "Apple Inc.", model: "A3063", hardwareVersion: nil)!,
            HeadphoneCatalog.resolve(name: "AirPods Max", manufacturer: "Apple Inc.", model: "A3184", hardwareVersion: nil)!,
        ]
        let uniqueAssets = Set(genAssetSamples.map(\.productAssetName))
        precondition(uniqueAssets.count == genAssetSamples.count,
                     "Each AirPods generation must map to a unique asset, got: \(genAssetSamples.map { "\($0.name)=\($0.productAssetName)" })")

        // Regression: wired EarPods & Powerbeats3 canonicalKeys map to their dedicated hardware assets
        let wiredEarPods = HeadphoneCatalog.resolve(name: "EarPods", manufacturer: "Apple Inc.", model: "A1748", hardwareVersion: nil)!
        let pb3 = HeadphoneCatalog.resolve(name: "Powerbeats3 Wireless", manufacturer: "Beats", model: "0x2003", hardwareVersion: nil)!
        precondition(wiredEarPods.productAssetName == "HardwareEarPods", "earpods-wired must map to HardwareEarPods, got \(wiredEarPods.productAssetName)")
        precondition(pb3.productAssetName == "HardwareBeatsInEar", "powerbeats-3 must map to HardwareBeatsInEar, got \(pb3.productAssetName)")

        // Apple & Beats name-only Bluetooth recognition (when HKDevice omits model code / PID / manufacturer)
        let appleBeatsNameCases: [(name: String, expectedName: String, expectedAsset: String, expectedMaker: String)] = [
            ("AirPods (第 1 代)", "AirPods", "HardwareAirPods1", "Apple Inc."),
            ("AirPods (第 2 代)", "AirPods 2", "HardwareAirPodsClassic", "Apple Inc."),
            ("AirPods (第 3 代)", "AirPods 3", "HardwareAirPods3", "Apple Inc."),
            ("AirPods 4", "AirPods 4", "HardwareAirPodsOpen", "Apple Inc."),
            ("AirPods 4 (主动降噪)", "AirPods 4 (ANC)", "HardwareAirPodsOpen", "Apple Inc."),
            ("AirPods 4 with Active Noise Cancellation", "AirPods 4 (ANC)", "HardwareAirPodsOpen", "Apple Inc."),
            ("AirPods 5", "AirPods 5", "HardwareAirPods5", "Apple Inc."),
            ("AirPods Pro (第 1 代)", "AirPods Pro", "HardwareAirPodsPro", "Apple Inc."),
            ("AirPods Pro (第 2 代)", "AirPods Pro 2", "HardwareAirPodsPro2", "Apple Inc."),
            ("AirPods Pro (USB-C)", "AirPods Pro 2", "HardwareAirPodsPro2", "Apple Inc."),
            ("AirPods Pro 3", "AirPods Pro 3", "HardwareAirPodsPro3", "Apple Inc."),
            ("AirPods Max (USB-C)", "AirPods Max (USB-C)", "HardwareAirPodsMax", "Apple Inc."),
            ("AirPods Max 2", "AirPods Max 2", "HardwareAirPodsMax", "Apple Inc."),
            ("EarPods (USB-C)", "EarPods (USB-C)", "HardwareEarPods", "Apple Inc."),
            ("EarPods (Lightning)", "EarPods", "HardwareEarPods", "Apple Inc."),
            ("Beats Fit Pro", "Beats Fit Pro", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Buds +", "Beats Studio Buds +", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Buds+", "Beats Studio Buds +", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Buds", "Beats Studio Buds", "HardwareBeatsInEar", "Beats"),
            ("Beats Solo Buds", "Beats Solo Buds", "HardwareBeatsInEar", "Beats"),
            ("Beats Flex", "Beats Flex", "HardwareBeatsInEar", "Beats"),
            ("Powerbeats Pro 2", "Powerbeats Pro 2", "HardwareBeatsInEar", "Beats"),
            ("Powerbeats Fit", "Powerbeats Fit", "HardwareBeatsInEar", "Beats"),
            ("Beats Studio Pro", "Beats Studio Pro", "HardwareHeadphonesStudio", "Beats"),
            ("Beats Solo 4", "Beats Solo 4", "HardwareHeadphonesStudio", "Beats"),
            ("Beats Studio3 Wireless", "Beats Studio3 Wireless", "HardwareHeadphonesStudio", "Beats"),
        ]
        for tc in appleBeatsNameCases {
            let hp = HeadphoneCatalog.resolve(name: tc.name, manufacturer: nil, model: nil, hardwareVersion: nil)!
            precondition(hp.name == tc.expectedName, "Apple/Beats name-only: expected \(tc.expectedName) for \(tc.name), got \(hp.name)")
            precondition(hp.productAssetName == tc.expectedAsset, "Apple/Beats name-only: expected asset \(tc.expectedAsset) for \(tc.name), got \(hp.productAssetName)")
            precondition(hp.manufacturer == tc.expectedMaker, "Apple/Beats name-only: expected maker \(tc.expectedMaker) for \(tc.name), got \(hp.manufacturer ?? "nil")")
        }

        // Mainstream mainland China smartphone brand headphones: model code + EN/ZH Bluetooth name resolution & asset mapping
        let chinaBrandCases: [(name: String, maker: String?, model: String?, expectedName: String, expectedAsset: String, expectedMaker: String)] = [
            ("HUAWEI FreeBuds Pro 4", nil, "T0022", "HUAWEI FreeBuds Pro 4", "HardwareHuaweiFreeBudsPro4", "HUAWEI"),
            ("华为 FreeBuds Pro 5", nil, nil, "HUAWEI FreeBuds Pro 5", "HardwareHuaweiFreeBudsPro4", "HUAWEI"),
            ("HUAWEI FreeBuds Pro 3", nil, "T0018", "HUAWEI FreeBuds Pro 3", "HardwareHuaweiFreeBudsPro", "HUAWEI"),
            ("HUAWEI FreeBuds 6", nil, "T0020", "HUAWEI FreeBuds 6", "HardwareHuaweiFreeBudsOpen", "HUAWEI"),
            ("HUAWEI FreeBuds 4", nil, "T0004", "HUAWEI FreeBuds 4", "HardwareHuaweiFreeBuds4", "HUAWEI"),
            ("HUAWEI FreeBuds 5i", nil, nil, "HUAWEI FreeBuds 5i", "HardwareHuaweiFreeBudsI", "HUAWEI"),
            ("HUAWEI FreeBuds 7i", nil, nil, "HUAWEI FreeBuds 7i", "HardwareHuaweiFreeBudsI", "HUAWEI"),
            ("HUAWEI FreeClip", nil, nil, "HUAWEI FreeClip", "HardwareHuaweiFreeClip", "HUAWEI"),
            ("HUAWEI FreeClip 2", nil, "T0027", "HUAWEI FreeClip 2", "HardwareHuaweiFreeClip", "HUAWEI"),
            ("HUAWEI FreeArc", nil, nil, "HUAWEI FreeArc", "HardwareHuaweiFreeArc", "HUAWEI"),
            ("HUAWEI FreeLace Pro 2", nil, "M0006", "HUAWEI FreeLace Pro 2", "HardwareHuaweiFreeLace", "HUAWEI"),
            ("HUAWEI FreeBuds Neo", nil, nil, "HUAWEI FreeBuds Neo", "HardwareHuaweiFreeBudsI", "HUAWEI"),
            ("HUAWEI FreeBuds Studio", nil, nil, "HUAWEI FreeBuds Studio", "HardwareHuaweiFreeBudsStudio", "HUAWEI"),
            ("Xiaomi Buds 5 Pro", nil, "M2437E1", "Xiaomi Buds 5 Pro", "HardwareXiaomiBudsPro", "Xiaomi"),
            ("Xiaomi Buds 6", nil, nil, "Xiaomi Buds 6", "HardwareXiaomiBuds", "Xiaomi"),
            ("小米开放式耳机", nil, nil, "Xiaomi OpenWear Stereo", "HardwareXiaomiOpenWear", "Xiaomi"),
            ("Xiaomi OpenWear Stereo Pro", nil, "M2503E1", "Xiaomi OpenWear Stereo Pro", "HardwareXiaomiOpenWear", "Xiaomi"),
            ("REDMI Buds 6 Pro", nil, "M2430E1", "Redmi Buds 6 Pro", "HardwareRedmiBuds", "Redmi"),
            ("Redmi Buds 6 活力版", nil, nil, "Redmi Buds 6 活力版", "HardwareRedmiBudsOpen", "Redmi"),
            ("Redmi Buds 8S", nil, nil, "Redmi Buds 8S", "HardwareRedmiBudsOpen", "Redmi"),
            ("Redmi Buds 8 Pro", nil, nil, "Redmi Buds 8 Pro", "HardwareRedmiBuds", "Redmi"),
            ("Redmi 耳罩式耳机 Neo", nil, nil, "Redmi 耳罩式耳机 Neo", "HardwareRedmiOverEar", "Redmi"),
            ("OPPO Enco X4", nil, nil, "OPPO Enco X4", "HardwareOppoEnco", "OPPO"),
            ("OPPO Enco X3", nil, "ETED1", "OPPO Enco X3", "HardwareOppoEnco", "OPPO"),
            ("OPPO Enco X3i", nil, "E509A", "OPPO Enco X3i", "HardwareOppoEnco", "OPPO"),
            ("OPPO Enco Air5s", nil, nil, "OPPO Enco Air5s", "HardwareOppoEncoOpen", "OPPO"),
            ("OPPO Enco Clip 2", nil, nil, "OPPO Enco Clip 2", "HardwareOppoEncoClip", "OPPO"),
            ("OnePlus Buds 4", nil, nil, "OnePlus Buds 4", "HardwareOnePlusBuds", "OnePlus"),
            ("OnePlus Buds Pro 3", nil, "E512A", "OnePlus Buds Pro 3", "HardwareOnePlusBuds", "OnePlus"),
            ("vivo TWS 4 Hi-Fi", nil, nil, "vivo TWS 4 Hi-Fi", "HardwareVivoTWS", "vivo"),
            ("vivo TWS 5 Pro", nil, nil, "vivo TWS 5 Pro", "HardwareVivoTWS", "vivo"),
            ("vivo TWS Air3 Pro", nil, nil, "vivo TWS Air3 Pro", "HardwareVivoTWSAir", "vivo"),
            ("vivo Buds Clip", nil, nil, "vivo Buds Clip", "HardwareGenericEarClip", "vivo"),
            ("iQOO TWS 2", nil, nil, "iQOO TWS 2", "HardwareIQOOTWS", "iQOO"),
            ("iQOO TWS Air3", nil, nil, "iQOO TWS Air3", "HardwareVivoTWSAir", "iQOO"),
            ("HONOR Earbuds 4", nil, nil, "HONOR Earbuds 4", "HardwareHonorEarbuds", "HONOR"),
            ("HONOR Earbuds 3 Pro", nil, nil, "HONOR Earbuds 3 Pro", "HardwareHonorEarbuds", "HONOR"),
            ("HONOR Earbuds X9", nil, nil, "HONOR Earbuds X9", "HardwareHonorOpenFit", "HONOR"),
            ("HONOR Earbuds Open", nil, nil, "HONOR Earbuds Open", "HardwareHonorOpen", "HONOR"),
            ("HONOR FlyClip", nil, nil, "HONOR FlyClip", "HardwareGenericEarClip", "HONOR"),
            ("realme Buds Air 8 Pro", nil, nil, "realme Buds Air 8 Pro", "HardwareRealmeBuds", "realme"),
            ("realme Buds Air 6 Pro", nil, "RMA2401", "realme Buds Air 6 Pro", "HardwareRealmeBuds", "realme"),
            ("MEIZU LIVE AI", nil, nil, "MEIZU LIVE AI", "HardwareMeizuBuds", "MEIZU"),
            ("lifeme Blus 4", nil, nil, "MEIZU Blus 4", "HardwareMeizuBuds", "MEIZU"),
            ("PANDAER Air Pro 3", nil, nil, "PANDAER Air Pro 3", "HardwareMeizuBuds", "MEIZU"),
        ]
        var seenChinaAssets = Set<String>()
        for tc in chinaBrandCases {
            let hp = HeadphoneCatalog.resolve(name: tc.name, manufacturer: tc.maker, model: tc.model, hardwareVersion: nil)!
            precondition(hp.name == tc.expectedName, "Expected \(tc.expectedName) for \(tc.name), got \(hp.name)")
            precondition(hp.productAssetName == tc.expectedAsset, "Expected \(tc.expectedAsset) for \(tc.name), got \(hp.productAssetName)")
            precondition(hp.manufacturer == tc.expectedMaker, "Expected maker \(tc.expectedMaker) for \(tc.name), got \(hp.manufacturer ?? "nil")")
            seenChinaAssets.insert(hp.productAssetName)
        }
        precondition(seenChinaAssets.filter { !$0.hasPrefix("HardwareGeneric") }.count == 27, "All 27 dedicated China phone brand hardware assets must be covered, got \(seenChinaAssets.filter { !$0.hasPrefix("HardwareGeneric") }.count)")

        let freeClip2 = HeadphoneCatalog.resolve(name: "HUAWEI FreeClip 2", manufacturer: "HUAWEI", model: nil, hardwareVersion: nil)!
        for name in ["HUAWEI FreeClip2", "LE_FreeClip2 (4A2F)", "华为FreeClip2"] {
            let variant = HeadphoneCatalog.resolve(name: name, manufacturer: "HUAWEI", model: nil, hardwareVersion: nil)!
            precondition(variant.id == freeClip2.id && variant.productAssetName == "HardwareHuaweiFreeClip",
                         "\(name) should display as FreeClip 2, got \(variant.name) with \(variant.productAssetName)")
        }

        let mainlandArtworkCases: [(name: String, maker: String?, model: String, asset: String)] = [
            ("OpenDots 2", "Shokz", "Shokz OpenDots 2", "HardwareGenericEarClip"),
            ("LE_EDIFIER X3 Air (4A2F)", "Edifier", "Edifier X3 Air", "HardwareEdifierBuds"),
            ("REDMI Buds SE", nil, "Redmi Buds SE", "HardwareRedmiBuds"),
            ("vivo TWS A4", "vivo", "vivo TWS A4", "HardwareVivoTWSAir"),
            ("REDMI Clip Neo", "Xiaomi", "Redmi Clip Neo", "HardwareGenericEarClip"),
            ("vivo Buds Clip", "vivo", "vivo Buds Clip", "HardwareGenericEarClip"),
            ("Acme 耳夹式耳机", "Acme", "Acme 耳夹式耳机", "HardwareGenericEarClip"),
            ("Sony LinkBuds Clip", "Sony", "Sony LinkBuds Clip", "HardwareGenericEarClip"),
        ]
        for tc in mainlandArtworkCases {
            let hp = HeadphoneCatalog.resolve(name: tc.name, manufacturer: tc.maker, model: nil, hardwareVersion: nil)!
            precondition(hp.name == tc.model && hp.productAssetName == tc.asset,
                         "\(tc.name) should display as \(tc.model) with \(tc.asset), got \(hp.name) with \(hp.productAssetName)")
        }

        let priorArtworkIDs = [
            ("headphone|huawei freeclip2|huawei|", "HUAWEI FreeClip 2"),
            ("headphone|opendots 2|shokz|", "Shokz OpenDots 2"),
            ("headphone|edifier x3 air|edifier|", "Edifier X3 Air"),
            ("headphone|redmi buds se|redmi|", "Redmi Buds SE"),
            ("headphone|vivo tws a4|vivo|xe w35", "vivo TWS A4"),
        ]
        for (storedID, name) in priorArtworkIDs {
            let current = HeadphoneCatalog.resolve(name: name, manufacturer: nil, model: nil, hardwareVersion: nil)!
            precondition(HeadphoneCatalog.updatedArtworkDeviceID(for: storedID) == current.id,
                         "Existing settings for \(name) should follow its recognized model")
            precondition(HeadphoneCatalog.updatedArtworkDeviceID(for: current.id) == nil)
        }

        // Boundary check: FreeBuds 5i must NOT collide with FreeBuds 5, Enco X3i must NOT collide with Enco X3,
        // model code lookup alone (e.g. T0022 / M2437E1) resolves to canonical product, and unlisted future models fall back to brand art.
        let fb5 = HeadphoneCatalog.resolve(name: "HUAWEI FreeBuds 5", manufacturer: nil, model: nil, hardwareVersion: nil)!
        let fb5i = HeadphoneCatalog.resolve(name: "HUAWEI FreeBuds 5i", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(fb5.id != fb5i.id && fb5.productAssetName == "HardwareHuaweiFreeBudsOpen" && fb5i.productAssetName == "HardwareHuaweiFreeBudsI")
        let codeOnlyHuawei = HeadphoneCatalog.resolve(name: "T0022", manufacturer: nil, model: "T0022", hardwareVersion: nil)!
        precondition(codeOnlyHuawei.name == "HUAWEI FreeBuds Pro 4" && codeOnlyHuawei.productAssetName == "HardwareHuaweiFreeBudsPro4")
        let futureHuawei = HeadphoneCatalog.resolve(name: "HUAWEI FreeBuds Pro 6", manufacturer: "HUAWEI", model: nil, hardwareVersion: nil)!
        let futureVivo = HeadphoneCatalog.resolve(name: "vivo TWS 6 Pro", manufacturer: "vivo", model: nil, hardwareVersion: nil)!
        let futureRedmi = HeadphoneCatalog.resolve(name: "Redmi Buds 9", manufacturer: "Xiaomi", model: nil, hardwareVersion: nil)!
        let futureHonorOpen = HeadphoneCatalog.resolve(name: "荣耀开放式耳机 2", manufacturer: "HONOR", model: nil, hardwareVersion: nil)!
        precondition(futureHuawei.productAssetName == "HardwareHuaweiFreeBudsPro")
        precondition(futureVivo.productAssetName == "HardwareVivoTWS")
        precondition(futureRedmi.productAssetName == "HardwareRedmiBuds")
        precondition(futureHonorOpen.productAssetName == "HardwareHonorOpen")

        // Every China-brand catalog spec must have a non-empty dedicated Hardware* asset name
        for spec in HeadphoneCatalog.allChinaPhoneBrandHeadphones {
            let hp = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: nil, model: spec.canonicalCode, hardwareVersion: nil)!
            precondition(hp.productAssetName == spec.assetName && (spec.assetName?.hasPrefix("Hardware") == true),
                         "Spec \(spec.canonicalKey) resolved to unexpected asset \(hp.productAssetName)")
        }

        // Brand-safe neutral generic fallback guarantee: unlisted/unknown brands NEVER show AirPods or Beats artwork!
        let unknownBrandInEar = HeadphoneCatalog.resolve(name: "BrandA Super Buds Pro", manufacturer: "BrandA", model: nil, hardwareVersion: nil)!
        let unknownBrandOpen = HeadphoneCatalog.resolve(name: "BrandA 开放式挂耳耳机", manufacturer: "BrandA", model: nil, hardwareVersion: nil)!
        let unknownBrandOver = HeadphoneCatalog.resolve(name: "BrandA Studio Monitor", manufacturer: "BrandA", model: nil, hardwareVersion: nil)!
        let unknownGeneric = HeadphoneCatalog.resolve(name: "未知耳机", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(unknownBrandInEar.productAssetName == "HardwareGenericInEar", "Unlisted in-ear must use HardwareGenericInEar, got \(unknownBrandInEar.productAssetName)")
        precondition(unknownBrandOpen.productAssetName == "HardwareGenericOpenEar", "Unlisted open-ear must use HardwareGenericOpenEar, got \(unknownBrandOpen.productAssetName)")
        precondition(unknownBrandOver.productAssetName == "HardwareGenericOverEar", "Unlisted over-ear must use HardwareGenericOverEar, got \(unknownBrandOver.productAssetName)")
        precondition(unknownGeneric.productAssetName == "HardwareGenericOverEar", "Unknown headphone must use HardwareGenericOverEar, got \(unknownGeneric.productAssetName)")

        // Mainstream global audio brands (12 brands, 22 official hardware assets, including LE_ iOS Bluetooth prefixes)
        let globalBrandCases: [(name: String, expectedName: String, expectedAsset: String, expectedMaker: String)] = [
            ("LE_WH-1000XM5", "Sony WH-1000XM5", "HardwareSonyWH", "Sony"),
            ("WH-1000XM6", "Sony WH-1000XM6", "HardwareSonyWH", "Sony"),
            ("WF-1000XM5", "Sony WF-1000XM5", "HardwareSonyWF", "Sony"),
            ("LE_WF-1000XM6", "Sony WF-1000XM6", "HardwareSonyWF", "Sony"),
            ("Bose QuietComfort Ultra Headphones", "Bose QuietComfort Ultra Headphones", "HardwareBoseQC", "Bose"),
            ("Bose QuietComfort Ultra Earbuds", "Bose QuietComfort Ultra Earbuds", "HardwareBoseEarbuds", "Bose"),
            ("Bose Ultra Open Earbuds", "Bose Ultra Open Earbuds", "HardwareBoseOpen", "Bose"),
            ("Galaxy Buds3 Pro", "Samsung Galaxy Buds3 Pro", "HardwareSamsungBuds", "Samsung"),
            ("Galaxy Buds4 Pro", "Samsung Galaxy Buds4 Pro", "HardwareSamsungBuds", "Samsung"),
            ("MOMENTUM 4", "Sennheiser MOMENTUM 4 Wireless", "HardwareSennheiserOverEar", "Sennheiser"),
            ("MOMENTUM True Wireless 4", "Sennheiser MOMENTUM True Wireless 4", "HardwareSennheiserMTW", "Sennheiser"),
            ("OpenRun Pro 2 by Shokz", "Shokz OpenRun Pro 2", "HardwareShokzOpenRun", "Shokz"),
            ("OpenFit 2 by Shokz", "Shokz OpenFit 2", "HardwareShokzOpenFit", "Shokz"),
            ("Major V", "Marshall Major V", "HardwareMarshallOverEar", "Marshall"),
            ("Motif II A.N.C.", "Marshall Motif II A.N.C.", "HardwareMarshallBuds", "Marshall"),
            ("JBL Tour One M3", "JBL Tour One M3", "HardwareJBLOverEar", "JBL"),
            ("JBL Tour Pro 3", "JBL Tour Pro 3", "HardwareJBLBuds", "JBL"),
            ("Nothing Ear (a)", "Nothing Ear (a)", "HardwareNothingEar", "Nothing"),
            ("Nothing Ear (3)", "Nothing Ear (3)", "HardwareNothingEar", "Nothing"),
            ("JBL Live 770NC", "JBL Live 770NC", "HardwareJBLOverEar", "JBL"),
            ("Soundcore Space One", "Soundcore Space One", "HardwareSoundcoreOverEar", "Soundcore"),
            ("Soundcore Liberty 4 Pro", "Soundcore Liberty 4 Pro", "HardwareSoundcoreBuds", "Soundcore"),
            ("EDIFIER WH950NB", "Edifier WH950NB", "HardwareEdifierOverEar", "Edifier"),
            ("EDIFIER NeoBuds Pro 2", "Edifier NeoBuds Pro 2", "HardwareEdifierBuds", "Edifier"),
            ("Bowers & Wilkins Px8", "Bowers & Wilkins Px8", "HardwareBWOverEar", "Bowers & Wilkins"),
            ("Bowers & Wilkins Pi8", "Bowers & Wilkins Pi8", "HardwareBWBuds", "Bowers & Wilkins"),
            ("Beoplay HX", "Bang & Olufsen Beoplay HX", "HardwareBOOverEar", "Bang & Olufsen"),
            ("Beoplay EX", "Bang & Olufsen Beoplay EX", "HardwareBOBuds", "Bang & Olufsen"),
        ]
        var seenGlobalAssets = Set<String>()
        for tc in globalBrandCases {
            let hp = HeadphoneCatalog.resolve(name: tc.name, manufacturer: nil, model: nil, hardwareVersion: nil)!
            precondition(hp.name == tc.expectedName, "Global brand: expected \(tc.expectedName) for \(tc.name), got \(hp.name)")
            precondition(hp.productAssetName == tc.expectedAsset, "Global brand: expected asset \(tc.expectedAsset) for \(tc.name), got \(hp.productAssetName)")
            precondition(hp.manufacturer == tc.expectedMaker, "Global brand: expected maker \(tc.expectedMaker) for \(tc.name), got \(hp.manufacturer ?? "nil")")
            seenGlobalAssets.insert(hp.productAssetName)
        }
        precondition(seenGlobalAssets.count == 23, "All 23 global audio brand assets must be covered, got \(seenGlobalAssets.count)")

        // Every global-brand catalog spec resolves to its own dedicated Hardware* asset
        for spec in HeadphoneCatalog.allGlobalAudioHeadphones {
            let hp = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: nil, model: spec.canonicalCode, hardwareVersion: nil)!
            precondition(hp.productAssetName == spec.assetName && (spec.assetName?.hasPrefix("Hardware") == true),
                         "Global spec \(spec.canonicalKey) resolved to unexpected asset \(hp.productAssetName)")
        }
        for spec in HeadphoneCatalog.allChinaAudioHeadphones {
            let hp = HeadphoneCatalog.resolve(name: spec.productName, manufacturer: nil, model: spec.canonicalCode, hardwareVersion: nil)!
            precondition(hp.productAssetName == spec.assetName && (spec.assetName?.hasPrefix("Hardware") == true),
                         "China audio spec \(spec.canonicalKey) resolved to unexpected asset \(hp.productAssetName)")
        }

        // Layer 1 & 3: Messy Bluetooth transport affixes, owner possessives, space-collapsed, Roman/Arabic equivalence & duplicate unification
        let messyHuawei = HeadphoneCatalog.resolve(name: "张三的 HUAWEI FreeBudsPro4 (4A2F)", manufacturer: nil, model: nil, hardwareVersion: nil)!
        let cleanHuawei = HeadphoneCatalog.resolve(name: "HUAWEI FreeBuds Pro 4", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(messyHuawei.id == cleanHuawei.id && messyHuawei.name == "HUAWEI FreeBuds Pro 4")

        let messySony = HeadphoneCatalog.resolve(name: "LE_WH1000XM5_BLE", manufacturer: nil, model: nil, hardwareVersion: nil)!
        let cleanSony = HeadphoneCatalog.resolve(name: "WH-1000XM5", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(messySony.id == cleanSony.id && messySony.productAssetName == "HardwareSonyWH")

        let romanAirPods = HeadphoneCatalog.resolve(name: "Fawen’s AirPods Pro II", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(romanAirPods.name == "AirPods Pro 2" && romanAirPods.productAssetName == "HardwareAirPodsPro2")

        let arabicMarshall = HeadphoneCatalog.resolve(name: "Marshall Major 5", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(arabicMarshall.name == "Marshall Major V" && arabicMarshall.productAssetName == "HardwareMarshallOverEar")

        let sonosBLE = HeadphoneCatalog.resolve(name: "LE_Sonos Ace (9B1C)", manufacturer: nil, model: nil, hardwareVersion: nil)!
        let sonosClean = HeadphoneCatalog.resolve(name: "Sonos Ace", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(sonosBLE.id == sonosClean.id && sonosBLE.name == "Sonos Ace" && sonosBLE.manufacturer == "Sonos" && sonosBLE.productAssetName == "HardwareGenericOverEar")

        // Layer 2: Bluetooth SIG Company VID recognition even when user nicknamed a third-party headphone
        let nicknamedSonyVID = HeadphoneCatalog.resolve(name: "我的通勤耳机", manufacturer: nil, model: "0x012D,0x0DF0", hardwareVersion: nil)!
        precondition(nicknamedSonyVID.manufacturer == "Sony" && nicknamedSonyVID.productAssetName == "HardwareSonyWH")
        let nicknamedBoseVID = HeadphoneCatalog.resolve(name: "小黑", manufacturer: nil, model: "0x009E,0x4020", hardwareVersion: nil)!
        precondition(nicknamedBoseVID.manufacturer == "Bose" && nicknamedBoseVID.productAssetName == "HardwareBoseQC")

        // Layer 4 & 5: Universal 95+ World Brand Knowledge Graph & multi-lingual acoustic form-factor classifier
        let worldBrandCases: [(name: String, expectedMaker: String, expectedAsset: String)] = [
            ("ATH-M50xBT2", "Audio-Technica", "HardwareGenericOverEar"),
            ("铁三角 ATH-TWX9", "Audio-Technica", "HardwareGenericInEar"),
            ("Technics EAH-AZ100", "Technics", "HardwareGenericInEar"),
            ("Pixel Buds Pro 2", "Google", "HardwareGenericInEar"),
            ("Focal Bathys", "Focal", "HardwareGenericOverEar"),
            ("Dyson OnTrac", "Dyson", "HardwareGenericOverEar"),
            ("水月雨 太空漫游", "Moondrop", "HardwareMoondropBuds"),
            ("Moondrop Golden Ages", "Moondrop", "HardwareMoondropBuds"),
            ("水月雨 羽翼", "Moondrop", "HardwareMoondropOverEar"),
            ("Cleer ARC 3", "Cleer", "HardwareCleerOpen"),
            ("南卡 Runner Pro 5", "NANK", "HardwareNankBone"),
            ("南卡 OE Pro 2", "NANK", "HardwareNankOpen"),
            ("Razer Barracuda Pro", "Razer", "HardwareGenericOverEar"),
            ("Razer Hammerhead Pro", "Razer", "HardwareGenericInEar"),
            ("Jabra Elite 10", "Jabra", "HardwareGenericInEar"),
            ("1MORE SonoFlow", "1MORE", "Hardware1MoreOverEar"),
            ("1MORE EVO", "1MORE", "Hardware1MoreBuds"),
            ("QCY MeloBuds Pro", "QCY", "HardwareQCYBuds"),
            ("QCY H3 Pro", "QCY", "HardwareQCYOverEar"),
            ("倍思 Bowie M2s Pro", "Baseus", "HardwareBaseusBuds"),
            ("倍思 Bowie H1 Pro", "Baseus", "HardwareBaseusOverEar"),
            ("FIIL CC Pro2", "FIIL", "HardwareFIILBuds"),
            ("弱水时砂 琉璃 X", "Rose Technics", "HardwareRoseTechnicsBuds"),
            ("Roseselsa EarFree i5", "Rose Technics", "HardwareRoseTechnicsBuds"),
            ("飞傲 FW5", "FiiO", "HardwareFiiOBuds"),
            ("FiiO FT1", "FiiO", "HardwareFiiOOverEar"),
            ("绿联 HiTune T6", "UGREEN", "HardwareUGREENBuds"),
            ("绿联 HiTune Max5c", "UGREEN", "HardwareUGREENOverEar"),
            ("泥炭 Air5 Pro", "SoundPEATS", "HardwareSoundPEATSBuds"),
            ("塞那 S6S", "SANAG", "HardwareSanagClip"),
            ("HiFiMAN Ananda BT", "HiFiMAN", "HardwareHiFiMANOverEar"),
            ("漫步者花再 Evo Pro", "Edifier", "HardwareEdifierBuds"),
            ("竹林鸟 惊鸿", "竹林鸟", "HardwareGenericOverEar"),
            ("Audeze Maxwell", "Audeze", "HardwareGenericOverEar"),
            ("Devialet Gemini II", "Devialet", "HardwareGenericInEar"),
            ("Denon PerL Pro", "Denon", "HardwareGenericInEar"),
            ("Oladance OWS Pro", "Oladance", "HardwareOladanceOpen"),
        ]
        for tc in worldBrandCases {
            let hp = HeadphoneCatalog.resolve(name: tc.name, manufacturer: nil, model: nil, hardwareVersion: nil)!
            precondition(hp.manufacturer == tc.expectedMaker, "World brand: expected maker \(tc.expectedMaker) for \(tc.name), got \(hp.manufacturer ?? "nil")")
            precondition(hp.productAssetName == tc.expectedAsset, "World brand: expected asset \(tc.expectedAsset) for \(tc.name), got \(hp.productAssetName)")
        }

        // Layer 6: Local on-device IdentityOverride (catalog spec calibration & custom form-factor calibration)
        let renamedBud = HeadphoneCatalog.resolve(name: "小黑", manufacturer: nil, model: nil, hardwareVersion: nil)!
        precondition(renamedBud.productAssetName == "HardwareGenericOverEar")
        let calibratedSpec = HeadphoneCatalog.applying(.init(canonicalSpecKey: "sony-wf-1000xm5"), to: renamedBud)
        precondition(calibratedSpec.id == renamedBud.id && calibratedSpec.name == "Sony WF-1000XM5" && calibratedSpec.manufacturer == "Sony" && calibratedSpec.productAssetName == "HardwareSonyWF")
        let calibratedCustom = HeadphoneCatalog.applying(.init(customName: "定制开放耳机", customManufacturer: "StudioLab", customVisualKind: .genericOpenEar, customAssetName: "HardwareGenericOpenEar"), to: renamedBud)
        precondition(calibratedCustom.id == renamedBud.id && calibratedCustom.name == "定制开放耳机" && calibratedCustom.manufacturer == "StudioLab" && calibratedCustom.productAssetName == "HardwareGenericOpenEar")

        // Regression: single-device .all report starts on that device's own earliest sample rather than an older unrelated headphone
        let singleDeviceHistory = ListeningReport.make(historyRows, range: .all, device: "b", today: midnight, calendar: calendar)
        precondition(singleDeviceHistory.days.count == 1 && singleDeviceHistory.seconds == 120,
                     "Single-device .all history should start on device b's first day, got \(singleDeviceHistory.days.count) days")
        let fullAnalyzeForDeviceB = ListeningReport.analyze(historyRows, range: .all, device: "b", today: midnight, calendar: calendar)
        precondition(fullAnalyzeForDeviceB.devices["a"] == 240 && fullAnalyzeForDeviceB.devices["b"] == 120,
                     "analyze(..., includeAllDeviceSummaries: true) must preserve full multi-device history")

        // Regression: ListeningPeriod.decibels guards against zero energy (-inf)
        var emptyEnergyPeriod = ListeningPeriod(date: midnight)
        emptyEnergyPeriod.seconds = 60
        precondition(emptyEnergyPeriod.decibels == nil)

        // DeviceAcousticSummary tracks per-device 5-band breakdown, sessions & longestSession matching single-device report.
        for dev in ["a", "b"] {
            let single = ListeningReport.make(multiDeviceRows, range: .week, device: dev, today: midnight, calendar: calendar)
            let stats = combined.report.deviceSummaries[dev]!
            precondition(stats.byVolume == single.byVolume)
            precondition(stats.sessions == single.sessions, "Device \(dev) sessions \(stats.sessions) != \(single.sessions)")
            precondition(abs(stats.longestSession - single.longest) < 0.001)
            precondition(stats.firstDate != nil && stats.lastDate != nil)
        }

        // Per-device session merge (<= 180s) & significant session (>= 60s) rule holds per device independently
        let perDeviceSessionRows = [
            sample(0, 70, 70, "a"),
            sample(200, 260, 70, "a"),      // 130s gap -> merges into session 1 of "a" (130s)
            sample(600, 640, 70, "a"),      // short 40s session -> excluded because a >=60s session exists
            sample(100, 140, 68, "b"),      // only short sessions for "b" -> both counted (2 sessions)
            sample(500, 530, 68, "b")
        ]
        let perDevCheck = ListeningReport.analyze(perDeviceSessionRows, range: .week, device: "all", today: midnight, calendar: calendar)
        let statA = perDevCheck.report.deviceSummaries["a"]!
        let statB = perDevCheck.report.deviceSummaries["b"]!
        precondition(statA.sessions == 1 && abs(statA.longestSession - 130) < 0.001 && abs(statA.averageSessionSeconds - 130) < 0.001)
        precondition(statB.sessions == 2 && abs(statB.longestSession - 40) < 0.001 && abs(statB.averageSessionSeconds - 35) < 0.001)

        // Complete 25-hour fall-back DST day (America/New_York 2026-11-01) conservation check
        let fullFallback = ListeningReport.analyze([
            .init(start: fallback, end: fallback.addingTimeInterval(25 * 3600), decibels: 75, device: "a", name: "a")
        ], range: .custom, device: "all", today: fallback, calendar: eastern, custom: fallback...fallback)
        precondition(fullFallback.report.days.count == 1 && fullFallback.report.seconds == 25 * 3600)
        precondition(fullFallback.report.hoursByWeekday[6 * 24 + 1] == 7200)
        precondition(fullFallback.report.hoursByWeekday.reduce(0, +) == fullFallback.report.seconds)

        // F08 check: exclusive midnight endpoint [23:00, 00:00) spans 1 local active day
        let midnightEndSummary = ListeningReport.analyze([sample(-3600, 0, 72, "a")], range: .week, device: "all", today: midnight, calendar: calendar).report.deviceSummaries["a"]!
        precondition(midnightEndSummary.activeDays == 1 && midnightEndSummary.lastDate == midnight)

        // Per-day breakdown: multi-device deduplication, 180s session merge (gap excluded), 60s threshold with short-session fallback, cross-midnight clipping & 25h DST day
        let dayRows = [
            // Cross-midnight sample ending 30m into target day on device "a"
            sample(-1800, 1800, 70, "a"),
            // Morning commute on "a": two segments separated by 120s gap (<=180s) -> merges into 1 session (1080s play time, gap excluded)
            sample(8 * 3600, 8 * 3600 + 600, 72, "a"),
            sample(8 * 3600 + 720, 8 * 3600 + 1200, 74, "a"),
            // Overlapping duplicate on "a" inside same window -> deduplicated
            sample(8 * 3600 + 300, 8 * 3600 + 600, 80, "a"),
            // Stray 35s check on "a" far away -> total seconds includes 35s, but session list keeps only >=60s sessions for "a"
            sample(12 * 3600, 12 * 3600 + 35, 65, "a"),
            // Short-only usage on "b" (40s) overlapping "a" -> fallback preserves its 1 short session; cross-device total deduplicates overlap
            sample(8 * 3600 + 100, 8 * 3600 + 140, 68, "b"),
            // Evening sample on "b" crossing midnight into next day (23:40 -> 00:20 next day) -> clipped to 20m (1200s) on target day, so "b" has a >=60s session
            sample(23 * 3600 + 2400, 24 * 3600 + 1200, 66, "b"),
            // Device "c" ONLY has a 45s session -> fallback retains its 1 short session
            sample(15 * 3600, 15 * 3600 + 45, 64, "c")
        ]
        let dayDetail = ListeningDayBreakdown.make(for: midnight, samples: dayRows, calendar: calendar)!
        precondition(dayDetail.devices.count == 3)
        // Device "a": 1800 + 600 + 480 + 35 = 2915s, 2 significant sessions (00:00-00:30 and 08:00-08:20)
        let devA = dayDetail.devices.first(where: { $0.deviceID == "a" })!
        precondition(abs(devA.seconds - 2915) < 0.001 && devA.sessionCount == 2)
        // Device "b": 40 + 1200 = 1240s, 1 significant session (23:40-24:00)
        let devB = dayDetail.devices.first(where: { $0.deviceID == "b" })!
        precondition(abs(devB.seconds - 1240) < 0.001 && devB.sessionCount == 1)
        // Device "c": 45s, 1 fallback short session
        let devC = dayDetail.devices.first(where: { $0.deviceID == "c" })!
        precondition(abs(devC.seconds - 45) < 0.001 && devC.sessionCount == 1)
        // Cross-device deduplicated total excludes the 40s where "b" overlapped "a": 2915 + 1200 + 45 = 4160s
        precondition(abs(dayDetail.totalSeconds - 4160) < 0.001)
        // Device share sum includes each device's own deduplicated total: 2915 + 1240 + 45 = 4200s
        precondition(abs(dayDetail.deviceSumSeconds - 4200) < 0.001)
        // Chronological session ordering & exact play duration on merged session (1080s, not 1200s)
        precondition(dayDetail.sessions.count == 4)
        precondition(dayDetail.sessions[0].deviceID == "a" && abs(dayDetail.sessions[0].seconds - 1800) < 0.001)
        precondition(dayDetail.sessions[1].deviceID == "a" && abs(dayDetail.sessions[1].seconds - 1080) < 0.001)
        precondition(dayDetail.sessions[2].deviceID == "c" && abs(dayDetail.sessions[2].seconds - 45) < 0.001)
        precondition(dayDetail.sessions[3].deviceID == "b" && abs(dayDetail.sessions[3].seconds - 1200) < 0.001 && dayDetail.sessions[3].end == dayDetail.dayInterval.end)

        // Codable round-trip for per-day breakdown launch cache persistence (including hourlyDecibels)
        precondition(dayDetail.hourlyDecibels.count == 24)
        precondition(dayDetail.hourlyDecibels[8] != nil && dayDetail.hourlyDecibels[10] == nil)
        let encodedBreakdown = try! JSONEncoder().encode(dayDetail)
        let decodedBreakdown = try! JSONDecoder().decode(ListeningDayBreakdown.self, from: encodedBreakdown)
        precondition(decodedBreakdown == dayDetail)

        // DST 25-hour fall-back day breakdown
        let dstDayDetail = ListeningDayBreakdown.make(
            for: fallback,
            samples: [.init(start: fallback, end: fallback.addingTimeInterval(25 * 3600), decibels: 75, device: "a", name: "a")],
            calendar: eastern
        )!
        precondition(abs(dstDayDetail.dayInterval.duration - 25 * 3600) < 0.001)
        precondition(abs(dstDayDetail.totalSeconds - 25 * 3600) < 0.001)
        precondition(abs(dstDayDetail.hourlySeconds[1] - 7200) < 0.001)

        // WidgetSnapshot builder & midnight rollover invariants
        let widgetReport = ListeningReport.make(energyTestRows, range: .all, device: "all", today: midnight, calendar: calendar)
        let widgetHP = [Headphones(id: "a", name: "AirPods Pro 2", visualKind: .airPodsProCase)]
        let widgetSnap = ResonanceWidgetSnapshot.make(
            report: widgetReport,
            samples: energyTestRows,
            headphones: widgetHP,
            today: midnight,
            calendar: calendar,
            themeColorRaw: "emerald"
        )
        precondition(widgetSnap.themeColorRaw == "emerald")
        precondition(abs(widgetSnap.effectiveTodaySeconds(at: midnight, calendar: calendar) - 9000) < 0.001)
        precondition(widgetSnap.effectiveTodaySessions(at: midnight, calendar: calendar) == 2)
        precondition(widgetSnap.effectiveTodayTopDeviceName(at: midnight, calendar: calendar) == "AirPods Pro 2")
        precondition(widgetSnap.topDevices.count == 1 && abs(widgetSnap.topDevices[0].share - 1.0) < 0.001)
        let earClip = HeadphoneCatalog.resolve(name: "vivo Buds Clip", manufacturer: nil, model: nil, hardwareVersion: nil)!
        let earClipSamples = [ListeningSample(start: midnight, end: midnight.addingTimeInterval(60), decibels: 70,
                                              device: earClip.id, name: earClip.name)]
        let earClipReport = ListeningReport.make(earClipSamples, range: .all, device: "all", today: midnight, calendar: calendar)
        let earClipSnapshot = ResonanceWidgetSnapshot.make(report: earClipReport, samples: earClipSamples, headphones: [earClip],
                                                           today: midnight, calendar: calendar, themeColorRaw: "emerald")
        precondition(earClipSnapshot.topDevices.first?.assetName == "HardwareGenericEarClip",
                     "The hardware widget should use the same ear clip artwork as the app")
        let widgetWeek = widgetSnap.week(at: midnight, calendar: calendar)
        precondition(widgetWeek.bars.count == 7 && abs(widgetWeek.totalSeconds - 12600) < 0.001)
        precondition(abs(widgetWeek.dailyAverage - 1800) < 0.001, "Weekly daily average includes all seven bars")
        let parallelSessions = ["a", "b"].map { device in
            ListeningSample(start: midnight, end: midnight.addingTimeInterval(600), decibels: 65, device: device, name: device)
        }
        let parallelReport = ListeningReport.make(parallelSessions, range: .all, device: "all", today: midnight, calendar: calendar)
        let parallelWidget = ResonanceWidgetSnapshot.make(report: parallelReport, samples: parallelSessions, headphones: [], today: midnight, calendar: calendar)
        precondition(parallelReport.sessions == 1 && parallelWidget.effectiveTodaySessions(at: midnight, calendar: calendar) == 1,
                     "Today and its widget use the same cross-device session count")
        // Next calendar day rollover resets Today pulse cleanly to 0 without erasing history
        let nextDay = calendar.date(byAdding: .day, value: 1, to: midnight)!
        precondition(!widgetSnap.isSameDay(as: nextDay, calendar: calendar))
        precondition(widgetSnap.effectiveTodaySeconds(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayDecibels(at: nextDay, calendar: calendar) == nil)
        precondition(widgetSnap.effectiveTodaySessions(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayTopDeviceName(at: nextDay, calendar: calendar) == nil)
        precondition(widgetSnap.allTimeSeconds == 12600)
        let nextWeek = widgetSnap.week(at: nextDay, calendar: calendar)
        precondition(nextWeek.bars.last?.date == nextDay && nextWeek.bars.last?.seconds == 0)
        precondition(nextWeek.bars.dropLast().last?.seconds == 9000 && nextWeek.bars.last?.rollingAverage == 1800)
        let eighthDay = calendar.date(byAdding: .day, value: 7, to: midnight)!
        precondition(widgetSnap.week(at: eighthDay, calendar: calendar).totalSeconds == 0)
        precondition(widgetSnap.effectiveCurrentStreak(at: nextDay, calendar: calendar) == 2)
        precondition(widgetSnap.effectiveCurrentStreak(at: eighthDay, calendar: calendar) == 0)
        var legacyWidgetJSON = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(widgetSnap)) as! [String: Any]
        legacyWidgetJSON["last7DailyAverage"] = 6300
        let legacyWidget = try! JSONDecoder().decode(ResonanceWidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: legacyWidgetJSON))
        precondition(legacyWidget.week(at: midnight, calendar: calendar).dailyAverage == 1800)

        // WHO weekly safe listening dose formula invariants (80 dB x 40h = 1.0, 83 dB x 20h = 1.0, 86 dB x 10h = 1.0)
        precondition(abs(ListeningReport.soundDoseFraction(seconds: 40 * 3600, decibels: 80) - 1.0) < 0.0001)
        precondition(abs(ListeningReport.soundDoseFraction(seconds: 20 * 3600, decibels: 83) - 1.0) < 0.0001)
        precondition(abs(ListeningReport.soundDoseFraction(seconds: 10 * 3600, decibels: 86) - 1.0) < 0.0001)

        // Session duration buckets, circadian start/end medians, ear-care streak, rest streak, period delta & 16-persona triggers
        var richSamples: [ListeningSample] = []
        for offset in 0..<14 {
            let d = calendar.date(byAdding: .day, value: -offset, to: midnight)!
            // Leave day offset 4 and 5 silent to verify longestRestStreak == 2
            if offset == 4 || offset == 5 { continue }
            let startHour = offset == 0 ? 1 : 9 // day 0 has a late-night 01:00 clip
            let s1 = calendar.date(bySettingHour: startHour, minute: 30, second: 0, of: d)!
            let dur: Double = offset < 7 ? 4200 : 1800 // 70m in recent 7d vs 30m in prior 7d
            let db: Double = offset == 6 ? 86.0 : 58.0 // day 6 has high volume; recent 0..3 & 7..13 are safe
            richSamples.append(.init(start: s1, end: s1.addingTimeInterval(dur), decibels: db, device: "devA", name: "AirPods Pro 2"))
        }
        let richWeek = ListeningReport.make(richSamples, range: .week, device: "all", today: midnight, calendar: calendar)
        precondition(richWeek.lateNightDays == 1)
        precondition(richWeek.loudDaysCount == 1)
        precondition(richWeek.currentSafeStreak == 4) // days 0,1,2,3 (day 4,5 silent -> stops at day 4)
        precondition(richWeek.longestRestStreak == 2)
        let sparseQuiet = richSamples.filter { $0.decibels < 80 && $0.start < midnight }
        let endOfRestDay = calendar.date(byAdding: .day, value: -4, to: midnight)!
        let startOfRestWindow = calendar.date(byAdding: .day, value: -7, to: midnight)!
        let historicalStreaks = ListeningReport.make(sparseQuiet, range: .custom, device: "all", today: midnight,
                                                     calendar: calendar, custom: startOfRestWindow...endOfRestDay)
        precondition(historicalStreaks.currentSafeStreak == 0 && historicalStreaks.longestRestStreak == 3,
                     "A completed empty end date breaks safe streaks and counts toward rest")
        let alternatingQuiet = richSamples.filter {
            $0.decibels < 80 && [1, 3, 7].contains(calendar.dateComponents([.day], from: calendar.startOfDay(for: $0.start), to: midnight).day!)
        }
        let alternatingReport = ListeningReport.make(alternatingQuiet, range: .all, device: "all", today: midnight, calendar: calendar)
        precondition(alternatingReport.quietSafeStreak == 1, "Listening on separate days is not a consecutive quiet streak")
        precondition(richWeek.longSessionCount60m == 5)
        precondition(richWeek.sessionBucketCounts[SessionDurationBucket.deep.rawValue] == 5)
        precondition(richWeek.medianStartMinute != nil && richWeek.medianEndMinute != nil)
        precondition(richWeek.loudestDay != nil && abs((richWeek.loudestDay?.decibels ?? 0) - 86.0) < 0.01)
        precondition(richWeek.quietestDay != nil && abs((richWeek.quietestDay?.decibels ?? 0) - 58.0) < 0.01)
        precondition(richWeek.weeklySoundDose > 0.1)
        // Period delta compares recent 7d (5*70m = 21000s) vs prior 7d (7*30m = 12600s)
        precondition(richWeek.periodDelta != nil)
        if let delta = richWeek.periodDelta {
            precondition(abs(delta.currentSeconds - 21000) < 1)
            precondition(abs(delta.previousSeconds - 12600) < 1)
            precondition((delta.durationChangeRatio ?? 0) > 0.6)
        }

        // Verify 6-axis persona & new specialized archetypes (velvetGuardian, stageIgniter, gearCurator)
        var quietSamples: [ListeningSample] = []
        var loudSamples: [ListeningSample] = []
        var multiGearSamples: [ListeningSample] = []
        for offset in 0..<12 {
            let d = calendar.date(byAdding: .day, value: -offset, to: midnight)!
            let s = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: d)!
            quietSamples.append(.init(start: s, end: s.addingTimeInterval(1800), decibels: 57, device: "a", name: "A"))
            loudSamples.append(.init(start: s, end: s.addingTimeInterval(1800), decibels: 83, device: "a", name: "A"))
            let dev = ["d1", "d2", "d3"][offset % 3]
            multiGearSamples.append(.init(start: s, end: s.addingTimeInterval(1800), decibels: 68, device: dev, name: dev))
        }
        let quietPersona = AcousticPersona(report: ListeningReport.make(quietSamples, range: .all, device: "all", today: midnight, calendar: calendar))
        precondition(quietPersona.archetype == .velvetGuardian && quietPersona.axes.count == 6)
        let loudPersona = AcousticPersona(report: ListeningReport.make(loudSamples, range: .all, device: "all", today: midnight, calendar: calendar))
        precondition(loudPersona.archetype == .stageIgniter && loudPersona.axes.count == 6)
        let gearPersona = AcousticPersona(report: ListeningReport.make(multiGearSamples, range: .all, device: "all", today: midnight, calendar: calendar))
        precondition(gearPersona.archetype == .gearCurator && gearPersona.axes.count == 6)

        // Ceiling-minute duration rounding boundaries (59m01s..60m00s -> 60 min / 1 hr; exact multiples unaffected by float epsilon)
        precondition(L10n.ceilingMinutes(for: 60.0) == 1)
        precondition(L10n.ceilingMinutes(for: 60.00005) == 1)
        precondition(L10n.ceilingMinutes(for: 61.0) == 2)
        precondition(L10n.ceilingMinutes(for: 3540.0) == 59)
        precondition(L10n.ceilingMinutes(for: 3541.0) == 60)
        precondition(L10n.ceilingMinutes(for: 3599.0) == 60)
        precondition(L10n.ceilingMinutes(for: 3600.0) == 60)
        precondition(L10n.ceilingMinutes(for: 3600.00005) == 60)
        precondition(L10n.ceilingMinutes(for: 3601.0) == 61)

        // TodayPaceComparison: weekday vs weekend baseline, fractional hour interpolation, fallback & DST 23h transition
        var paceSamples: [ListeningSample] = []
        let mondayFormatter = DateFormatter()
        mondayFormatter.calendar = calendar
        mondayFormatter.timeZone = calendar.timeZone
        mondayFormatter.dateFormat = "yyyy-MM-dd HH:mm"
        // Anchor on Monday 2025-03-17 (UTC)
        let targetMondayStart = calendar.startOfDay(for: mondayFormatter.date(from: "2025-03-17 00:00")!)
        for offset in 1...10 {
            let day = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let wd = (calendar.component(.weekday, from: day) + 5) % 7
            if wd >= 5 {
                // Prior weekend days: listen 11:00-12:00 (3600s)
                let s = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: day)!
                paceSamples.append(.init(start: s, end: s.addingTimeInterval(3600), decibels: 64, device: "d1", name: "D1"))
            } else {
                // Prior weekdays: listen 09:00-10:00 (3600s) and 15:00-16:00 (3600s)
                let s1 = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)!
                let s2 = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: day)!
                paceSamples.append(.init(start: s1, end: s1.addingTimeInterval(3600), decibels: 66, device: "d1", name: "D1"))
                paceSamples.append(.init(start: s2, end: s2.addingTimeInterval(3600), decibels: 66, device: "d1", name: "D1"))
            }
        }
        // On target Monday 09:30 with 30m listened -> matches weekday half-hour baseline (1800s vs 1800s -> .steady)
        let monday9am = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: targetMondayStart)!
        let monday930 = calendar.date(bySettingHour: 9, minute: 30, second: 0, of: targetMondayStart)!
        let steadyPaceSamples = paceSamples + [
            .init(start: monday9am, end: monday930, decibels: 65, device: "d1", name: "D1")
        ]
        let steadyPace = TodayPaceComparison.make(now: monday930, samples: steadyPaceSamples, calendar: calendar)
        precondition(steadyPace.baselineKind == .weekday && steadyPace.baselineDaysCount >= 5)
        precondition(abs(steadyPace.todayElapsedSeconds - 1800) < 0.01)
        precondition(abs(steadyPace.baselineAtNowSeconds - 1800) < 0.01)
        precondition(abs(steadyPace.baselineFullDaySeconds - 7200) < 0.01)
        precondition(steadyPace.state == .steady)
        precondition(abs(steadyPace.point(atHourPosition: 9.5).baselineCumulativeSeconds - 1800) < 0.01)
        precondition(steadyPace.todaySeconds(atHourPosition: 10.5) == nil)

        // Two complete weekends and one Sunday-only weekend count as three weekends.
        var sundayFirstCalendar = calendar
        sundayFirstCalendar.firstWeekday = 1
        let weekendNow = mondayFormatter.date(from: "2025-03-22 12:00")!
        let loneSunday = mondayFormatter.date(from: "2025-03-02 11:00")!
        let weekendPace = TodayPaceComparison.make(
            now: weekendNow,
            samples: paceSamples + [.init(start: loneSunday, end: loneSunday.addingTimeInterval(3600), decibels: 64, device: "d1", name: "D1")],
            calendar: sundayFirstCalendar
        )
        precondition(weekendPace.baselineKind == .weekend && weekendPace.baselineDaysCount == 5)
        precondition(weekendPace.baselineWeekendsCount == 3, "Saturday and Sunday must share a weekend even when the calendar week starts Sunday")
        precondition(abs(weekendPace.baselineAtNowSeconds - 3600) < 0.01)

        // With 75m listened by 09:30 -> .busier; with 0m listened by 10:00 -> .quieter
        let busierSamples = paceSamples + [
            .init(start: monday9am.addingTimeInterval(-2700), end: monday930, decibels: 65, device: "d1", name: "D1")
        ]
        let busierPace = TodayPaceComparison.make(now: monday930, samples: busierSamples, calendar: calendar)
        precondition(busierPace.state == .busier && busierPace.deltaFromRangeSeconds > 2000)
        let monday10am = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: targetMondayStart)!
        let quieterPace = TodayPaceComparison.make(now: monday10am, samples: paceSamples, calendar: calendar)
        precondition(quieterPace.state == .quieter && quieterPace.todayElapsedSeconds == 0 && abs(quieterPace.baselineAtNowSeconds - 3600) < 0.01)
        // One historical day cannot establish a typical range.
        let onePriorSample = [ListeningSample(start: monday9am.addingTimeInterval(-86400), end: monday930.addingTimeInterval(-86400), decibels: 65, device: "d1", name: "D1")]
        let fallbackPace = TodayPaceComparison.make(now: monday930, samples: onePriorSample, calendar: calendar)
        precondition(fallbackPace.baselineKind == .none && fallbackPace.baselineDaysCount == 0)
        let emptyPace = TodayPaceComparison.make(now: monday930, samples: [], calendar: calendar)
        precondition(emptyPace.baselineKind == .none && emptyPace.state == .noBaseline)
        // Spring-forward 23h DST pace stability (America/New_York 2025-03-09)
        var nyCal = Calendar(identifier: .gregorian)
        nyCal.timeZone = TimeZone(identifier: "America/New_York")!
        let nyFmt = DateFormatter()
        nyFmt.calendar = nyCal
        nyFmt.timeZone = nyCal.timeZone
        nyFmt.dateFormat = "yyyy-MM-dd HH:mm"
        let dstDayStart = nyCal.startOfDay(for: nyFmt.date(from: "2025-03-09 00:00")!)
        let dst0130 = nyFmt.date(from: "2025-03-09 01:30")!
        let dst0400 = nyFmt.date(from: "2025-03-09 04:00")!
        let dstPrev = nyFmt.date(from: "2025-03-02 01:00")!
        let dstSamples = [
            ListeningSample(start: dstPrev, end: dstPrev.addingTimeInterval(3600), decibels: 66, device: "d1", name: "D1"),
            ListeningSample(start: dst0130, end: dst0400, decibels: 66, device: "d1", name: "D1"), // 90m real wall time across skipped 02:00 hour
        ]
        let dstPace = TodayPaceComparison.make(now: dst0400, samples: dstSamples, calendar: nyCal)
        precondition(abs(dstPace.todayElapsedSeconds - 5400) < 0.01 && dstPace.nowHourPosition == 4.0)
        let dstOnlyReport = ListeningReport.make([dstSamples[1]], range: .all, device: "all", today: dstDayStart, calendar: nyCal)
        precondition(dstOnlyReport.medianStartMinute == 90 && dstOnlyReport.medianEndMinute == 239,
                     "Circadian endpoints use the displayed local clock across a skipped hour")
        let springInterval = nyCal.dateInterval(of: .day, for: dstDayStart)!
        let springGuides = ListeningDayBreakdown.timelineGuideFractions(in: springInterval, calendar: nyCal)
        precondition(abs(springGuides[1] - 11.0 / 23) < 0.000001, "The spring timeline places the noon guide at local noon")
        let autumnStart = nyFmt.date(from: "2025-11-02 00:00")!
        let autumnInterval = nyCal.dateInterval(of: .day, for: autumnStart)!
        let autumnGuides = ListeningDayBreakdown.timelineGuideFractions(in: autumnInterval, calendar: nyCal)
        precondition(abs(autumnGuides[1] - 13.0 / 25) < 0.000001, "The fall timeline places the noon guide at local noon")
        let acrossBothHours = ListeningSample(
            start: autumnStart, end: autumnStart.addingTimeInterval(3 * 3600), decibels: 65, device: "d1", name: "D1"
        )
        for offset in [1.5, 2.5, 3.0] {
            let time = autumnStart.addingTimeInterval(offset * 3600)
            let repeatedHourPace = TodayPaceComparison.make(now: time, samples: [acrossBothHours], calendar: nyCal)
            precondition(abs(repeatedHourPace.todayElapsedSeconds - offset * 3600) < 0.001,
                         "Today accumulates both occurrences of the repeated hour in order")
            if offset < 3 {
                precondition(repeatedHourPace.clockMinute(atHourPosition: repeatedHourPace.nowHourPosition, calendar: nyCal) == 90,
                             "Both occurrences display 01:30 on the local clock")
            }
        }

        let beforeFallback = autumnStart.addingTimeInterval(115 * 60)
        let afterFallback = autumnStart.addingTimeInterval(125 * 60)
        let repeatedClockSamples = [beforeFallback, afterFallback].map {
            ListeningSample(start: $0, end: $0.addingTimeInterval(120), decibels: 65, device: "d1", name: "D1")
        }
        let repeatedClockReport = ListeningReport.make(repeatedClockSamples, range: .all, device: "all", today: autumnStart, calendar: nyCal)
        precondition(repeatedClockReport.medianStartMinute == 115 && repeatedClockReport.medianEndMinute == 66,
                     "Circadian boundaries record chronological first and last playback by local time")

        // TodayPaceComparison recent-window P25-P75 range band:
        // Distant low-usage history (120-160 days ago) must NOT pull down a recent consistent habit;
        // varied recent weekdays produce monotonic P25 <= P50 <= P75 bands with range-aware state & deltaFromRangeSeconds.
        var recentHabitSamples: [ListeningSample] = []
        for offset in 120...160 {
            let day = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let s = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)!
            recentHabitSamples.append(.init(start: s, end: s.addingTimeInterval(600), decibels: 64, device: "d1", name: "D1"))
        }
        // Recent 5 weekdays with varied durations by 12:00: 1h, 2h, 3h, 4h, 5h -> P25=2h, P50=3h, P75=4h
        let recentWeekdayDurations: [Double] = [3600, 7200, 10800, 14400, 18000]
        var wdInserted = 0
        for offset in 1...14 {
            let day = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let wd = (calendar.component(.weekday, from: day) + 5) % 7
            if wd < 5 && wdInserted < recentWeekdayDurations.count {
                let dur = recentWeekdayDurations[wdInserted]
                wdInserted += 1
                let s = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day)!
                recentHabitSamples.append(.init(start: s, end: s.addingTimeInterval(dur), decibels: 66, device: "d1", name: "D1"))
            }
        }
        // Include an incidental 20s connect on a recent weekday (should be ignored because >=2 meaningful days exist)
        for offset in 15...25 {
            let day = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let wd = (calendar.component(.weekday, from: day) + 5) % 7
            if wd < 5 {
                let s = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)!
                recentHabitSamples.append(.init(start: s, end: s.addingTimeInterval(20), decibels: 60, device: "d1", name: "D1"))
                break
            }
        }
        let mondayNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: targetMondayStart)!
        let monday7am = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: targetMondayStart)!
        // Listening 3.5h by noon (inside P25=2h .. P75=4h) -> .steady with deltaFromRangeSeconds == 0 (old 10m history ignored!)
        let inRangeToday = recentHabitSamples + [
            .init(start: monday7am, end: monday7am.addingTimeInterval(12600), decibels: 66, device: "d1", name: "D1")
        ]
        let inRangePace = TodayPaceComparison.make(now: mondayNoon, samples: inRangeToday, calendar: calendar)
        precondition(inRangePace.baselineKind == .weekday && inRangePace.baselineDaysCount == 5)
        precondition(abs(inRangePace.baselineLowAtNowSeconds - 7200) < 1.0)
        precondition(abs(inRangePace.baselineAtNowSeconds - 10800) < 1.0)
        precondition(abs(inRangePace.baselineHighAtNowSeconds - 14400) < 1.0)
        precondition(inRangePace.state == .steady && abs(inRangePace.deltaFromRangeSeconds) < 0.01)
        for (h, pt) in inRangePace.points.enumerated() {
            precondition(pt.baselineLowCumulativeSeconds <= pt.baselineCumulativeSeconds + 0.001)
            precondition(pt.baselineCumulativeSeconds <= pt.baselineHighCumulativeSeconds + 0.001)
            if h > 0 {
                let prev = inRangePace.points[h - 1]
                precondition(pt.baselineLowCumulativeSeconds >= prev.baselineLowCumulativeSeconds - 0.001)
                precondition(pt.baselineCumulativeSeconds >= prev.baselineCumulativeSeconds - 0.001)
                precondition(pt.baselineHighCumulativeSeconds >= prev.baselineHighCumulativeSeconds - 0.001)
            }
        }
        // Listening 4.5h by noon (30m above P75=4h) -> .busier with deltaFromRangeSeconds == +1800
        let aboveRangeToday = recentHabitSamples + [
            .init(start: monday7am, end: monday7am.addingTimeInterval(16200), decibels: 66, device: "d1", name: "D1")
        ]
        let abovePace = TodayPaceComparison.make(now: mondayNoon, samples: aboveRangeToday, calendar: calendar)
        precondition(abovePace.state == .busier && abs(abovePace.deltaFromRangeSeconds - 1800) < 1.0)
        // Listening 1h by noon (1h below P25=2h) -> .quieter with deltaFromRangeSeconds == -3600
        let belowRangeToday = recentHabitSamples + [
            .init(start: monday7am, end: monday7am.addingTimeInterval(3600), decibels: 66, device: "d1", name: "D1")
        ]
        let belowPace = TodayPaceComparison.make(now: mondayNoon, samples: belowRangeToday, calendar: calendar)
        precondition(belowPace.state == .quieter && abs(belowPace.deltaFromRangeSeconds + 3600) < 1.0)

        let lateWeekdays = [3, 4, 5, 6].map { offset -> ListeningSample in
            let date = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let start = calendar.date(bySettingHour: 9, minute: 45, second: 0, of: date)!
            return .init(start: start, end: start.addingTimeInterval(900), decibels: 65, device: "d1", name: "D1")
        }
        let monday940 = calendar.date(bySettingHour: 9, minute: 40, second: 0, of: targetMondayStart)!
        let beforeHistoricalStart = TodayPaceComparison.make(now: monday940, samples: lateWeekdays, calendar: calendar)
        precondition(beforeHistoricalStart.baselineHighAtNowSeconds == 0 && beforeHistoricalStart.state == .steady,
                     "09:40 carries none of a session starting at 09:45")

        let advancedPace = beforeHistoricalStart.advancing(to: monday10am, calendar: calendar)
        precondition(advancedPace.baselineHighAtNowSeconds == 900 && advancedPace.state == .quieter,
                     "The same snapshot advances to 10:00 as the clock moves")

        let sparseMixed = [1, 2, 3, 4, 8, 9, 60, 61, 62].map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: targetMondayStart)!
            let start = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: date)!
            return ListeningSample(start: start, end: start.addingTimeInterval(offset > 56 ? 600 : 3600),
                                   decibels: 65, device: "d1", name: "D1")
        }
        let mixedPace = TodayPaceComparison.make(now: mondayNoon, samples: sparseMixed, calendar: calendar)
        precondition(mixedPace.baselineKind == .allActive && mixedPace.baselineDaysCount == 6)
        precondition(mixedPace.baselineLowAtNowSeconds == 3600 && mixedPace.baselineHighAtNowSeconds == 3600,
                     "Sparse workdays fall back to recent mixed days")

        let narrowHistory = zip(lateWeekdays, [3600.0, 3600, 3720, 3720]).map { sample, duration in
            ListeningSample(start: sample.start, end: sample.start.addingTimeInterval(duration),
                            decibels: 65, device: "d1", name: "D1")
        }
        let narrowToday = ListeningSample(start: monday9am, end: monday9am.addingTimeInterval(4080),
                                          decibels: 65, device: "d1", name: "D1")
        let narrowPace = TodayPaceComparison.make(now: mondayNoon, samples: narrowHistory + [narrowToday], calendar: calendar)
        precondition(narrowPace.baselineHighAtNowSeconds == 3720)
        precondition(narrowPace.deltaFromRangeSeconds == 360 && narrowPace.state == .busier,
                     "The state and displayed range share one boundary")

        // VolumeExposureSummary & +3 dB exchange headroom + per-device soundDose/hourDecibels/sessionBucketCounts & pre-v11 JSON compatibility
        precondition(abs(VolumeExposureSummary.remainingWeeklyHours(atDecibels: 80, consumedDose: 0) - 40.0) < 0.001)
        precondition(abs(VolumeExposureSummary.remainingWeeklyHours(atDecibels: 83, consumedDose: 0) - 20.0) < 0.001)
        precondition(abs(VolumeExposureSummary.remainingWeeklyHours(atDecibels: 71, consumedDose: 0.5) - 160) < 0.001,
                     "Remaining reference time must use the original dose denominator")
        precondition(abs(VolumeExposureSummary.remainingWeeklyHours(atDecibels: 113, consumedDose: 0) * 3600 - 70.3125) < 0.001)
        let closeLevels: [ListeningSample] = [
            .init(start: midnight, end: midnight.addingTimeInterval(600), decibels: 60.0, device: "soft", name: "Soft"),
            .init(start: midnight, end: midnight.addingTimeInterval(1200), decibels: 60.04, device: "mid", name: "Mid"),
            .init(start: midnight, end: midnight.addingTimeInterval(1800), decibels: 60.08, device: "loud", name: "Loud"),
        ]
        let closeReport = ListeningReport.make(closeLevels, range: .all, device: "all", today: midnight, calendar: calendar)
        precondition(VolumeExposureSummary(report: closeReport).devicesByGentleness.map(\.deviceID) == ["soft", "mid", "loud"],
                     "Small pairwise differences cannot create a cycle in gentleness ordering")
        precondition(abs(VolumeExposureSummary.remainingWeeklyHours(atDecibels: 86, consumedDose: 0.5) - 5.0) < 0.001)
        let hygieneSamples = [
            ListeningSample(start: monday9am, end: monday9am.addingTimeInterval(3600), decibels: 83, device: "loudDev", name: "Loud"),
            ListeningSample(start: monday9am.addingTimeInterval(7200), end: monday9am.addingTimeInterval(11400), decibels: 62, device: "gentleDev", name: "Gentle"),
        ]
        let hygieneRep = ListeningReport.make(hygieneSamples, range: .all, device: "all", today: targetMondayStart, calendar: calendar)
        let exposureSummary = VolumeExposureSummary(report: hygieneRep)
        precondition(exposureSummary.devicesByGentleness.count == 2)
        precondition(exposureSummary.devicesByGentleness[0].deviceID == "gentleDev")
        precondition(abs(exposureSummary.bandShares.reduce(0, +) - 1.0) < 0.0001)
        if let gentleSummary = hygieneRep.deviceSummaries["gentleDev"] {
            precondition(gentleSummary.soundDose > 0)
            precondition(abs((gentleSummary.hourDecibels(11) ?? 0) - 62.0) < 0.01)
            precondition(gentleSummary.sessionBucketCounts[SessionDurationBucket.deep.rawValue] == 1)
        } else {
            preconditionFailure("Expected gentleDev summary")
        }
        let legacySummaryJSON = #"{"seconds":1200,"energy":1200000,"loudSeconds":0,"activeDays":1,"sessions":1,"countedSessionSeconds":1200,"longestSession":1200}"#.data(using: .utf8)!
        let decodedLegacySummary = try! JSONDecoder().decode(DeviceAcousticSummary.self, from: legacySummaryJSON)
        precondition(decodedLegacySummary.seconds == 1200 && decodedLegacySummary.energyByHour.count == 24 && decodedLegacySummary.sessionBucketCounts.count == SessionDurationBucket.allCases.count)
        let legacyReportJSON = #"{"seconds":600,"sessions":1}"#.data(using: .utf8)!
        let decodedLegacyReport = try! JSONDecoder().decode(ListeningReport.self, from: legacyReportJSON)
        precondition(decodedLegacyReport.seconds == 600 && decodedLegacyReport.sessions == 1)

        // Headphones.compactToolbarName(among:) strips unique connector suffix, preserves disambiguation on collision
        let toolbarMaxUSBC = Headphones(id: "toolbar-max-usbc", name: "AirPods Max (USB-C)", modelLabel: "USB-C")
        let toolbarMaxLightning = Headphones(id: "toolbar-max-lightning", name: "AirPods Max (Lightning)", modelLabel: "Lightning")
        let toolbarXM5 = Headphones(id: "toolbar-sony-xm5", name: "WH-1000XM5")
        let toolbarZH = Headphones(id: "toolbar-zh-cjk", name: "随身耳机（USB-C）")
        precondition(toolbarMaxUSBC.compactToolbarName(among: [toolbarMaxUSBC, toolbarXM5]) == "AirPods Max")
        precondition(toolbarZH.compactToolbarName(among: [toolbarZH, toolbarXM5]) == "随身耳机")
        precondition(toolbarXM5.compactToolbarName(among: [toolbarMaxUSBC, toolbarXM5]) == "WH-1000XM5")
        let maxPair = [toolbarMaxUSBC, toolbarMaxLightning]
        precondition(toolbarMaxUSBC.compactToolbarName(among: maxPair) != toolbarMaxLightning.compactToolbarName(among: maxPair))

        // Compact localization helpers handle boundary and non-finite inputs cleanly without hardcoded English "h m" fallbacks
        for boundarySec in [-1.0, 0.0, 0.4, 30.0, 60.0, 3541.0, 3600.0, 3720.0, .nan, .infinity] {
            let centerText = L10n.compactCenterDuration(boundarySec)
            let loupeText = L10n.compactLoupeDuration(boundarySec)
            precondition(!centerText.isEmpty && !centerText.contains(" h "))
            precondition(!loupeText.isEmpty && !loupeText.contains(" h "))
        }
        for boundaryHrs in [-1.0, 0.0, 0.5, 1.24, 105.6, .nan, .infinity] {
            precondition(!L10n.compactDecimalHours(boundaryHrs).isEmpty)
        }

        // Empty-input invariant: ListeningReport.make([]) still spans the calendar window in `days`,
        // so callers MUST inspect `hasListeningData` / `seconds > 0`, never `days.isEmpty`.
        let emptyAllReport = ListeningReport.make([], range: .all, device: "all", today: midnight, calendar: calendar)
        precondition(!emptyAllReport.hasListeningData && emptyAllReport.seconds == 0 && !emptyAllReport.days.isEmpty)
        let emptyWeekReport = ListeningReport.make([], range: .week, device: "all", today: midnight, calendar: calendar)
        precondition(!emptyWeekReport.hasListeningData && emptyWeekReport.days.count == 7)

        print("PASS: overlap, fragmentation-invariant max-dB, sessions & counted average, energy, bands, fractional seconds, DST 23/23.5/24.5/25h transitions, per-device union & sessions, per-day breakdown, WHO dose, session buckets, circadian bounds, period delta, TodayPaceComparison weekday/weekend/DST/fallback, VolumeExposureSummary & +3dB headroom, DeviceAcousticSummary v11 compatibility, 16-persona 6-axis engine, ceiling-minute duration formatting, widget snapshot & day rollover, 24h profiles, hourly dB, streaks, HeadphoneCatalog disambiguation, full history, inclusive dates and cached aggregates")
    }
}
