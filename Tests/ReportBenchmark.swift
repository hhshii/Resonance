import Foundation

/// Run with Scripts/benchmark.sh. Synthetic rows only. Each case checks its result outside the timer.
@main enum ReportBenchmark {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 13))!
        let now = day.addingTimeInterval(21 * 3600)
        let days = 1095, minutes = 120
        var rows = [ListeningSample]()
        for offset in (0..<days).reversed() {
            let start = day.addingTimeInterval(Double(8 * 3600 - offset * 86400))
            for minute in 0..<minutes {
                let t = start.addingTimeInterval(Double(minute * 60))
                let id = minute < 60 ? "a" : "b"
                rows.append(.init(start: t, end: t.addingTimeInterval(60),
                                  decibels: Double(55 + (offset + minute) % 40), device: id, name: id))
            }
        }
        // A long chain of partially overlapping samples. Not representative of ordinary playback.
        let chain = (0..<8000).map { i -> ListeningSample in
            let t = day.addingTimeInterval(Double(i))
            return .init(start: t, end: t.addingTimeInterval(2), decibels: i.isMultiple(of: 2) ? 60 : 90, device: "a", name: "a")
        }
        func timed<T>(_ name: String, _ work: () -> T) -> T {
            let cpu = clock()
            let start = DispatchTime.now().uptimeNanoseconds
            let result = work()
            let elapsed = DispatchTime.now().uptimeNanoseconds - start
            let cpuMS = Double(clock() - cpu) * 1000 / Double(CLOCKS_PER_SEC)
            print(name, Double(elapsed) / 1e6, "ms wall", cpuMS, "ms CPU")
            return result
        }
        print("samples", rows.count)
        let index = timed("index") { ListeningSampleIndex(rows) }
        let report = timed("history") { ListeningReport.analyze(index, range: .all, device: "all", today: day, calendar: calendar).report }
        precondition(report.days.count == days && report.seconds == Double(days * minutes * 60))
        precondition(report.deviceSummaries["a"]?.seconds == report.seconds / 2)
        let today = timed("today") {
            ListeningReport.analyze(index, range: .custom, device: "all", today: day, calendar: calendar, custom: day...day).report
        }
        let breakdown = timed("breakdown") {
            ListeningDayBreakdown.make(for: day, index: index, calendar: calendar)
        }
        precondition(today.seconds == 7200 && today.sessions == 1 && breakdown?.totalSeconds == 7200)
        let week = timed("week") { ListeningReport.analyze(index, range: .week, device: "all", today: day, calendar: calendar).report }
        precondition(week.seconds == 50400 && week.periodDelta?.previousSeconds == 50400)
        let detail = timed("device-day") {
            ListeningDayBreakdown.make(for: day, index: index, deviceID: "b", calendar: calendar)
        }
        precondition(detail?.totalSeconds == 3600 && detail?.devices.first?.deviceID == "b")
        let pace = timed("pace") { TodayPaceComparison.make(now: now, index: index, calendar: calendar) }
        precondition(pace.baselineFullDaySeconds == 7200 && pace.todayElapsedSeconds == 7200)
        let wrapped = timed("annual") { AnnualWrappedReport.build(samples: rows, headphones: [], now: now, calendar: calendar) }
        precondition(wrapped?.totalSeconds == 347 * 7200 && wrapped?.earliestMorningDate != nil)
        let overlap = timed("overlap") { ListeningReport.make(chain, range: .week, device: "all", today: day, calendar: calendar) }
        precondition(overlap.seconds == 8001 && overlap.byVolume == [0, 1, 0, 0, 8000])
        print("checked", report.sessions, week.sessions, detail!.sessions.count, pace.baselineDaysCount,
              wrapped!.activeDays, overlap.decibels!)
    }
}
