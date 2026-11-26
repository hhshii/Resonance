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
        precondition(persona.tags.count == 3 && persona.axes.count == 4)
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
        precondition(widgetSnap.last7Days.count == 7 && abs(widgetSnap.last7TotalSeconds - 12600) < 0.001)
        // Next calendar day rollover resets Today pulse cleanly to 0 without erasing history
        let nextDay = calendar.date(byAdding: .day, value: 1, to: midnight)!
        precondition(!widgetSnap.isSameDay(as: nextDay, calendar: calendar))
        precondition(widgetSnap.effectiveTodaySeconds(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayDecibels(at: nextDay, calendar: calendar) == nil)
        precondition(widgetSnap.effectiveTodaySessions(at: nextDay, calendar: calendar) == 0)
        precondition(widgetSnap.effectiveTodayTopDeviceName(at: nextDay, calendar: calendar) == nil)
        precondition(widgetSnap.allTimeSeconds == 12600)

        print("PASS: overlap, fragmentation-invariant max-dB, sessions & counted average, energy, bands, fractional seconds, DST 23/23.5/24.5/25h transitions, per-device union & sessions, per-day breakdown, widget snapshot & day rollover, 24h profiles, hourly dB, streaks, persona, HeadphoneCatalog multi-gen/Lightning/A2931/recorder/internalID disambiguation, full history, inclusive dates and cached weekly/monthly/yearly aggregates")
    }
}
