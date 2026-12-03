import Foundation
import os

enum L10n {
    private struct Formatters: Sendable {
        let monthShort: Date.FormatStyle
        let dateYMD: Date.FormatStyle
        let dateYMAbbrD: Date.FormatStyle
        let dateYMDWeekday: Date.FormatStyle
        let dateYM: Date.FormatStyle
        let dateYMAbbr: Date.FormatStyle
        let dateMAbbrD: Date.FormatStyle
        let dateYear: Date.FormatStyle
        let timeHM: Date.FormatStyle
        let dateMDWeekday: Date.FormatStyle
        let dateMD: Date.FormatStyle
        let intervalYMAbbrD: Date.IntervalFormatStyle
        let intervalYMAbbr: Date.IntervalFormatStyle
        let intervalMAbbrD: Date.IntervalFormatStyle
        let intervalMD: Date.IntervalFormatStyle
        let weekdaySymbols: [String]
        let shortWeekdaySymbols: [String]
        let shortMonthLabels: [String]

        init(locale: Locale) {
            let monthShortFmt = Date.FormatStyle().month(.abbreviated).locale(locale)
            monthShort = monthShortFmt
            dateYMD = Date.FormatStyle().year().month().day().locale(locale)
            dateYMAbbrD = Date.FormatStyle().year().month(.abbreviated).day().locale(locale)
            dateYMDWeekday = Date.FormatStyle().year().month().day().weekday(.abbreviated).locale(locale)
            dateYM = Date.FormatStyle().year().month().locale(locale)
            dateYMAbbr = Date.FormatStyle().year().month(.abbreviated).locale(locale)
            dateMAbbrD = Date.FormatStyle().month(.abbreviated).day().locale(locale)
            dateYear = Date.FormatStyle().year().locale(locale)
            timeHM = Date.FormatStyle().hour().minute().locale(locale)
            dateMDWeekday = Date.FormatStyle().month().day().weekday().locale(locale)
            dateMD = Date.FormatStyle().month().day().locale(locale)
            intervalYMAbbrD = Date.IntervalFormatStyle().year().month(.abbreviated).day().locale(locale)
            intervalYMAbbr = Date.IntervalFormatStyle().year().month(.abbreviated).locale(locale)
            intervalMAbbrD = Date.IntervalFormatStyle().month(.abbreviated).day().locale(locale)
            intervalMD = Date.IntervalFormatStyle().month().day().locale(locale)

            var cal = Calendar.autoupdatingCurrent
            cal.locale = locale
            weekdaySymbols = cal.weekdaySymbols
            shortWeekdaySymbols = cal.shortWeekdaySymbols
            shortMonthLabels = (1...12).map { m in
                if let d = cal.date(from: DateComponents(year: 2024, month: m, day: 1)) {
                    return d.formatted(monthShortFmt)
                }
                return "\(m)"
            }
        }
    }

    private struct ResolvedState {
        let code: String?
        let bundle: Bundle
        let locale: Locale
        let prefix: String
        let formatters: Formatters
        let hourAxisLabels: [String]
    }

    private struct CacheStorage {
        var state: ResolvedState?
        var observerInstalled = false
    }

    private static let lock = OSAllocatedUnfairLock<CacheStorage>(initialState: CacheStorage())

    static func invalidateCache() {
        lock.withLock { $0.state = nil }
        ReportLocalizationCache.invalidate()
    }

    private static func resolvedState() -> ResolvedState {
        let (hit, shouldInstallObserver) = lock.withLock { storage -> (ResolvedState?, Bool) in
            let install = !storage.observerInstalled
            if install { storage.observerInstalled = true }
            return (storage.state, install)
        }
        if shouldInstallObserver {
            NotificationCenter.default.addObserver(
                forName: NSLocale.currentLocaleDidChangeNotification,
                object: nil,
                queue: nil
            ) { _ in
                invalidateCache()
            }
        }
        if let hit {
            return hit
        }

        let code = Bundle.main.preferredLocalizations.first
        let locale = Locale.autoupdatingCurrent
        let prefix = (code ?? Locale.preferredLanguages.first ?? "zh-Hans").lowercased()
        let hourFmt = Bundle.main.localizedString(forKey: "axis.hour_fmt", value: nil, table: nil)
        let hourLabels: [String] = (0...24).map { hr in
            String(format: hourFmt, locale: locale, String(format: "%02d", hr))
        }
        let fresh = ResolvedState(
            code: code,
            bundle: .main,
            locale: locale,
            prefix: prefix,
            formatters: Formatters(locale: locale),
            hourAxisLabels: hourLabels
        )
        lock.withLock { $0.state = fresh }
        return fresh
    }

    static var activeLanguageCode: String? {
        resolvedState().code
    }

    static var effectiveLanguagePrefix: String {
        resolvedState().prefix
    }

    static var activeLocale: Locale {
        resolvedState().locale
    }

    static var activeBundle: Bundle {
        resolvedState().bundle
    }

    static func tr(_ key: String) -> String {
        resolvedState().bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    static func fmt(_ key: String, _ args: CVarArg...) -> String {
        let state = resolvedState()
        let format = state.bundle.localizedString(forKey: key, value: nil, table: nil)
        return String(format: format, locale: state.locale, arguments: args)
    }

    static var isEnglishLike: Bool {
        let code = effectiveLanguagePrefix
        return !code.hasPrefix("zh") && !code.hasPrefix("ja") && !code.hasPrefix("ko")
    }

    /// Converts a duration in seconds (>= 60) into display minutes using ceiling rounding,
    /// with a tiny floating-point epsilon so exact multiples like 3600.00001s stay 60 min (1 hr).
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
        let hours = (minutes / 60).formatted()
        let rem = minutes % 60
        return rem == 0
            ? fmt("duration.hours_fmt", hours)
            : fmt("duration.hours_minutes_fmt", hours, rem)
    }

    static func compactCenterDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return tr("duration.compact_zero") }
        if seconds < 1 { return tr("duration.compact_sub_minute") }
        if seconds < 60 { return fmt("duration.seconds_fmt", Int(seconds)) }
        let minutes = ceilingMinutes(for: seconds)
        if minutes < 60 { return fmt("duration.compact_m_fmt", minutes) }
        let h = minutes / 60
        let m = minutes % 60
        return m > 0
            ? fmt("duration.compact_hm_fmt", h.formatted(), m)
            : fmt("duration.hours_fmt", h.formatted())
    }

    static func compactDecimalHours(_ hours: Double) -> String {
        guard hours.isFinite, hours >= 0 else {
            return fmt("duration.decimal_hours_fmt", "0")
        }
        let num = hours >= 100
            ? Int(hours.rounded()).formatted()
            : hours.formatted(.number.precision(.fractionLength(0...1)))
        return fmt("duration.decimal_hours_fmt", num)
    }

    static func compactLoupeDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return tr("duration.compact_zero") }
        if seconds < 60 { return tr("duration.compact_sub_minute") }
        if seconds >= 3600 {
            return compactDecimalHours(seconds / 3600.0)
        }
        return fmt("duration.compact_m_fmt", max(1, Int((seconds / 60.0).rounded())))
    }

    static func days(_ count: Int) -> String {
        count == 1 ? tr("unit.one_day") : fmt("unit.days_fmt", count.formatted())
    }

    static func sessions(_ count: Int) -> String {
        count == 1 ? tr("unit.one_session") : fmt("unit.sessions_fmt", count.formatted())
    }

    /// Formats a ratio in 0...1 cleanly without ever displaying "0%" for positive values under 1%.
    static func sharePercent(_ value: Double, maxFractionDigits: Int = 1) -> String {
        guard value > 0 else { return "0%" }
        if value < 0.01 { return "<1%" }
        if maxFractionDigits <= 0 {
            return value.formatted(.percent.precision(.fractionLength(0)))
        }
        return value.formatted(.percent.precision(.fractionLength(0...maxFractionDigits)))
    }

    /// Monday-first full weekday name (0 = Mon ... 6 = Sun)
    static func weekdayFull(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        let symbols = resolvedState().formatters.weekdaySymbols
        guard symbols.count == 7 else { return "" }
        let normalized = ((mondayIndex % 7) + 7) % 7
        return symbols[(normalized + 1) % 7]
    }

    static func humanTimeEquivalent(_ seconds: Double, peakRange: String) -> String {
        let totalHours = Int(seconds / 3600)
        if totalHours >= 48 {
            let fullDays = totalHours / 24
            let remHours = totalHours % 24
            return remHours > 0
                ? fmt("hero.equiv_days_hours", fullDays, remHours)
                : fmt("hero.equiv_full_days", fullDays)
        }
        return fmt("hero.total_peak_fmt", peakRange)
    }

    /// Monday-first short weekday index (0 = Mon ... 6 = Sun)
    static func weekdayShort(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        let symbols = resolvedState().formatters.shortWeekdaySymbols
        guard symbols.count == 7 else { return "" }
        let normalized = ((mondayIndex % 7) + 7) % 7
        return symbols[(normalized + 1) % 7]
    }

    /// Very compact single-column weekday label for calendars/heatmaps (Monday-first 0...6)
    static func weekdayNarrow(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        let state = resolvedState()
        let lang = state.prefix
        let normalized = ((mondayIndex % 7) + 7) % 7
        if lang.hasPrefix("zh") {
            return ["一", "二", "三", "四", "五", "六", "日"][normalized]
        }
        if lang.hasPrefix("ja") {
            return ["月", "火", "水", "木", "金", "土", "日"][normalized]
        }
        if lang.hasPrefix("ko") {
            return ["월", "화", "수", "목", "금", "토", "일"][normalized]
        }
        let symbols = state.formatters.shortWeekdaySymbols
        guard symbols.count == 7 else { return "" }
        return symbols[(normalized + 1) % 7]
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
        if display >= 0 && display < labels.count {
            return labels[display]
        }
        return fmt("axis.hour_fmt", String(format: "%02d", display))
    }

    static func monthShort(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.monthShort)
    }

    static func monthNumber(_ month: Int, year: Int, calendar: Calendar = .current) -> String {
        let labels = resolvedState().formatters.shortMonthLabels
        if month >= 1 && month <= labels.count {
            return labels[month - 1]
        }
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
            return "\(month)"
        }
        return date.formatted(resolvedState().formatters.monthShort)
    }

    static func dateYMD(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYMD)
    }

    static func dateYMAbbrD(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYMAbbrD)
    }

    static func dateYMDWeekday(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYMDWeekday)
    }

    static func dateYM(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYM)
    }

    static func dateYMAbbr(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYMAbbr)
    }

    static func dateMAbbrD(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateMAbbrD)
    }

    static func dateMDWeekday(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateMDWeekday)
    }

    static func dateMD(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateMD)
    }

    static func dateYear(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.dateYear)
    }

    static func timeHM(_ date: Date) -> String {
        date.formatted(resolvedState().formatters.timeHM)
    }

    static func intervalYMAbbrD(_ start: Date, _ end: Date) -> String {
        let lo = min(start, end)
        let hi = max(start, end)
        return (lo..<hi).formatted(resolvedState().formatters.intervalYMAbbrD)
    }

    static func intervalYMAbbr(_ start: Date, _ end: Date) -> String {
        let lo = min(start, end)
        let hi = max(start, end)
        return (lo..<hi).formatted(resolvedState().formatters.intervalYMAbbr)
    }

    static func intervalMAbbrD(_ start: Date, _ end: Date) -> String {
        let lo = min(start, end)
        let hi = max(start, end)
        return (lo..<hi).formatted(resolvedState().formatters.intervalMAbbrD)
    }

    static func intervalMD(_ start: Date, _ end: Date) -> String {
        let lo = min(start, end)
        let hi = max(start, end)
        return (lo..<hi).formatted(resolvedState().formatters.intervalMD)
    }
}
