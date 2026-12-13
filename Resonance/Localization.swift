import Foundation
import os

enum L10n {
    private struct Formatters: Sendable {
        let monthShort, dateYMD, dateYMAbbrD, dateYMDWeekday, dateYM, dateYMAbbr: Date.FormatStyle
        let dateMAbbrD, dateYear, timeHM, dateMDWeekday, dateMD: Date.FormatStyle
        let intervalYMAbbrD, intervalYMAbbr, intervalMAbbrD, intervalMD: Date.IntervalFormatStyle
        let weekdaySymbols, shortWeekdaySymbols, veryShortWeekdaySymbols, shortMonthLabels: [String]

        init(locale: Locale) {
            let base = Date.FormatStyle().locale(locale)
            let range = Date.IntervalFormatStyle().locale(locale)
            monthShort = base.month(.abbreviated)
            dateYMD = base.year().month().day()
            dateYMAbbrD = base.year().month(.abbreviated).day()
            dateYMDWeekday = base.year().month().day().weekday(.abbreviated)
            dateYM = base.year().month()
            dateYMAbbr = base.year().month(.abbreviated)
            dateMAbbrD = base.month(.abbreviated).day()
            dateYear = base.year()
            timeHM = base.hour().minute()
            dateMDWeekday = base.month().day().weekday()
            dateMD = base.month().day()
            intervalYMAbbrD = range.year().month(.abbreviated).day()
            intervalYMAbbr = range.year().month(.abbreviated)
            intervalMAbbrD = range.month(.abbreviated).day()
            intervalMD = range.month().day()

            var cal = Calendar.autoupdatingCurrent
            cal.locale = locale
            weekdaySymbols = cal.weekdaySymbols
            shortWeekdaySymbols = cal.shortWeekdaySymbols
            veryShortWeekdaySymbols = cal.veryShortWeekdaySymbols
            let monthFmt = monthShort
            shortMonthLabels = (1...12).map { (m: Int) in
                cal.date(from: DateComponents(year: 2024, month: m, day: 1))?.formatted(monthFmt) ?? "\(m)"
            }
        }
    }

    private struct ResolvedState {
        let locale: Locale
        let prefix: String
        let formatters: Formatters
        let hourAxisLabels: [String]
    }

    private struct CacheStorage {
        var state: ResolvedState?
        var observerInstalled = false
    }

    private static let lock = OSAllocatedUnfairLock(initialState: CacheStorage())

    static func invalidateCache() {
        lock.withLock { $0.state = nil }
        ReportLocalizationCache.invalidate()
    }

    private static func resolvedState() -> ResolvedState {
        let (hit, install) = lock.withLock { s -> (ResolvedState?, Bool) in
            let first = !s.observerInstalled
            if first { s.observerInstalled = true }
            return (s.state, first)
        }
        if install {
            NotificationCenter.default.addObserver(forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: nil) { _ in
                invalidateCache()
            }
        }
        if let hit { return hit }

        let locale = Locale.autoupdatingCurrent
        let prefix = (Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first ?? "zh-Hans").lowercased()
        let hourFmt = tr("axis.hour_fmt")
        let hourLabels = (0...24).map { String(format: hourFmt, locale: locale, String(format: "%02d", $0)) }
        let fresh = ResolvedState(locale: locale, prefix: prefix, formatters: Formatters(locale: locale), hourAxisLabels: hourLabels)
        lock.withLock { $0.state = fresh }
        return fresh
    }

    static var effectiveLanguagePrefix: String { resolvedState().prefix }
    static var activeLocale: Locale { resolvedState().locale }
    static func tr(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }
    static func fmt(_ key: String, _ args: CVarArg...) -> String { String(format: tr(key), locale: resolvedState().locale, arguments: args) }

    static func ceilingMinutes(for seconds: Double) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return max(1, Int(ceil(max(0, seconds - 1e-4) / 60.0)))
    }

    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return tr("duration.zero") }
        if seconds < 1 { return tr("duration.sub_second") }
        if seconds < 60 { return fmt("duration.seconds_fmt", Int(seconds)) }
        let minutes = ceilingMinutes(for: seconds)
        guard minutes >= 60 else { return fmt("duration.minutes_fmt", minutes) }
        let hours = (minutes / 60).formatted(), rem = minutes % 60
        return rem == 0 ? fmt("duration.hours_fmt", hours) : fmt("duration.hours_minutes_fmt", hours, rem)
    }

    static func compactCenterDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return tr("duration.compact_zero") }
        if seconds < 1 { return tr("duration.compact_sub_minute") }
        if seconds < 60 { return fmt("duration.seconds_fmt", Int(seconds)) }
        let minutes = ceilingMinutes(for: seconds)
        if minutes < 60 { return fmt("duration.compact_m_fmt", minutes) }
        let h = (minutes / 60).formatted(), m = minutes % 60
        return m > 0 ? fmt("duration.compact_hm_fmt", h, m) : fmt("duration.hours_fmt", h)
    }

    static func compactDecimalHours(_ hours: Double) -> String {
        guard hours.isFinite, hours >= 0 else { return fmt("duration.decimal_hours_fmt", "0") }
        let num = hours >= 100 ? Int(hours.rounded()).formatted() : hours.formatted(.number.precision(.fractionLength(0...1)))
        return fmt("duration.decimal_hours_fmt", num)
    }

    static func compactLoupeDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return tr("duration.compact_zero") }
        if seconds < 60 { return tr("duration.compact_sub_minute") }
        if seconds >= 3600 { return compactDecimalHours(seconds / 3600.0) }
        return fmt("duration.compact_m_fmt", max(1, Int((seconds / 60.0).rounded())))
    }

    static func days(_ count: Int) -> String {
        let key = "unit.days_plural_fmt"
        let template = tr(key)
        if template != key {
            return String.localizedStringWithFormat(template, count)
        }
        return count == 1 ? tr("unit.one_day") : fmt("unit.days_fmt", count.formatted())
    }
    static func sessions(_ count: Int) -> String {
        let key = "unit.sessions_plural_fmt"
        let template = tr(key)
        if template != key {
            return String.localizedStringWithFormat(template, count)
        }
        return count == 1 ? tr("unit.one_session") : fmt("unit.sessions_fmt", count.formatted())
    }

    static func sharePercent(_ value: Double, maxFractionDigits: Int = 1) -> String {
        guard value > 0 else { return "0%" }
        if value < 0.01 { return "<1%" }
        return maxFractionDigits <= 0
            ? value.formatted(.percent.precision(.fractionLength(0)))
            : value.formatted(.percent.precision(.fractionLength(0...maxFractionDigits)))
    }

    private static func weekdayName(_ mondayIndex: Int, symbols: [String]) -> String {
        guard symbols.count == 7 else { return "" }
        return symbols[(((mondayIndex % 7) + 7) % 7 + 1) % 7]
    }

    static func weekdayFull(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        weekdayName(mondayIndex, symbols: resolvedState().formatters.weekdaySymbols)
    }

    static func weekdayShort(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        weekdayName(mondayIndex, symbols: resolvedState().formatters.shortWeekdaySymbols)
    }

    static func weekdayNarrow(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        let state = resolvedState()
        let normalized = ((mondayIndex % 7) + 7) % 7
        if state.prefix.hasPrefix("zh") { return ["一", "二", "三", "四", "五", "六", "日"][normalized] }
        if state.prefix.hasPrefix("ja") { return ["月", "火", "水", "木", "金", "土", "日"][normalized] }
        if state.prefix.hasPrefix("ko") { return ["월", "화", "수", "목", "금", "토", "일"][normalized] }
        return weekdayName(mondayIndex, symbols: state.formatters.veryShortWeekdaySymbols)
    }

    static func daypart(_ index: Int) -> String {
        switch index {
        case 0: tr("daypart.night")
        case 1: tr("daypart.morning")
        case 2: tr("daypart.afternoon")
        default: tr("daypart.evening")
        }
    }

    static func hourAxis(_ hour: Int) -> String {
        let display = hour == 23 ? 24 : hour
        let labels = resolvedState().hourAxisLabels
        return labels.indices.contains(display) ? labels[display] : fmt("axis.hour_fmt", String(format: "%02d", display))
    }

    static func monthNumber(_ month: Int, year: Int, calendar: Calendar = .current) -> String {
        let formatters = resolvedState().formatters
        if (1...formatters.shortMonthLabels.count).contains(month) { return formatters.shortMonthLabels[month - 1] }
        return calendar.date(from: DateComponents(year: year, month: month, day: 1))?.formatted(formatters.monthShort) ?? "\(month)"
    }

    private static func formatInterval(_ start: Date, _ end: Date, _ style: KeyPath<Formatters, Date.IntervalFormatStyle>) -> String {
        (min(start, end)..<max(start, end)).formatted(resolvedState().formatters[keyPath: style])
    }

    static func monthShort(_ date: Date) -> String { date.formatted(resolvedState().formatters.monthShort) }
    static func dateYMD(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYMD) }
    static func dateYMAbbrD(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYMAbbrD) }
    static func dateYMDWeekday(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYMDWeekday) }
    static func dateYM(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYM) }
    static func dateYMAbbr(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYMAbbr) }
    static func dateMAbbrD(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateMAbbrD) }
    static func dateMDWeekday(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateMDWeekday) }
    static func dateMD(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateMD) }
    static func monthPickerYear(_ date: Date, calendar: Calendar, locale: Locale = activeLocale) -> String {
        guard calendar.identifier == .japanese, let year = calendar.dateInterval(of: .year, for: date) else {
            return String(calendar.component(.year, from: date))
        }
        // A Japanese calendar year can span two eras, e.g. Heisei 31 and Reiwa 1.
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).era(.abbreviated).year()
        let start = year.start.formatted(style)
        let end = year.end.addingTimeInterval(-1).formatted(style)
        return start == end ? start : "\(start) / \(end)"
    }

    static func dateYear(_ date: Date) -> String { date.formatted(resolvedState().formatters.dateYear) }
    static func timeHM(_ date: Date) -> String { date.formatted(resolvedState().formatters.timeHM) }
    static func intervalYMAbbrD(_ start: Date, _ end: Date) -> String { formatInterval(start, end, \.intervalYMAbbrD) }
    static func intervalYMAbbr(_ start: Date, _ end: Date) -> String { formatInterval(start, end, \.intervalYMAbbr) }
    static func intervalMAbbrD(_ start: Date, _ end: Date) -> String { formatInterval(start, end, \.intervalMAbbrD) }
    static func intervalMD(_ start: Date, _ end: Date) -> String { formatInterval(start, end, \.intervalMD) }
}
