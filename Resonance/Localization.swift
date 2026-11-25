import Foundation

enum AppLanguagePreference: String, CaseIterable, Identifiable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en = "en"
    case zhHant = "zh-Hant"
    case ja = "ja"
    case ko = "ko"
    case es = "es"
    case fr = "fr"
    case de = "de"
    case ptBR = "pt-BR"
    case ru = "ru"

    var id: String { rawValue }

    /// Native autonym so users of any language can immediately identify their own language.
    var nativeTitle: String {
        switch self {
        case .system: L10n.tr("settings.language.system")
        case .zhHans: "简体中文"
        case .en: "English"
        case .zhHant: "繁體中文"
        case .ja: "日本語"
        case .ko: "한국어"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .ptBR: "Português"
        case .ru: "Русский"
        }
    }

    var locale: Locale {
        self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
    }
}

enum L10n {
    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var cachedRaw: String?
        var cachedBundle: Bundle = .main
        var cachedLocale: Locale = .current
        var cachedPrefix: String = "zh-hans"
    }
    private static let cache = Cache()

    private static func resolvedState() -> (code: String?, bundle: Bundle, locale: Locale, prefix: String) {
        let raw = UserDefaults.standard.string(forKey: "appLanguage") ?? AppLanguagePreference.system.rawValue
        cache.lock.lock()
        defer { cache.lock.unlock() }
        if cache.cachedRaw == raw {
            let code = raw == AppLanguagePreference.system.rawValue ? nil : raw
            return (code, cache.cachedBundle, cache.cachedLocale, cache.cachedPrefix)
        }
        let code = raw == AppLanguagePreference.system.rawValue ? nil : raw
        let locale: Locale = code.map { Locale(identifier: $0) } ?? .autoupdatingCurrent
        let prefix = (code ?? Locale.preferredLanguages.first ?? "zh-Hans").lowercased()
        let bundle: Bundle = {
            guard let code else { return .main }
            if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: path) {
                return b
            }
            let lower = code.lowercased()
            if let path = Bundle.main.path(forResource: lower, ofType: "lproj"), let b = Bundle(path: path) {
                return b
            }
            let p = String(lower.prefix(2))
            if let path = Bundle.main.path(forResource: p, ofType: "lproj"), let b = Bundle(path: path) {
                return b
            }
            return .main
        }()
        cache.cachedRaw = raw
        cache.cachedBundle = bundle
        cache.cachedLocale = locale
        cache.cachedPrefix = prefix
        return (code, bundle, locale, prefix)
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
        activeBundle.localizedString(forKey: key, value: nil, table: nil)
    }

    static func fmt(_ key: String, _ args: CVarArg...) -> String {
        String(format: tr(key), locale: activeLocale, arguments: args)
    }

    static var isEnglishLike: Bool {
        let code = effectiveLanguagePrefix
        return !code.hasPrefix("zh") && !code.hasPrefix("ja") && !code.hasPrefix("ko")
    }

    static func duration(_ seconds: Double) -> String {
        if seconds <= 0 { return tr("duration.zero") }
        if seconds < 1 { return tr("duration.sub_second") }
        if seconds < 60 { return fmt("duration.seconds_fmt", Int(seconds)) }
        let minutes = Int(seconds / 60)
        guard minutes >= 60 else { return fmt("duration.minutes_fmt", minutes) }
        let hours = (minutes / 60).formatted()
        let rem = minutes % 60
        return rem == 0
            ? fmt("duration.hours_fmt", hours)
            : fmt("duration.hours_minutes_fmt", hours, rem)
    }

    static func compactCenterDuration(_ seconds: Double) -> String {
        if seconds < 60 { return fmt("duration.seconds_fmt", Int(seconds)) }
        let minutes = Int(seconds / 60)
        if minutes < 60 { return fmt("duration.minutes_fmt", minutes) }
        let h = minutes / 60
        let m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : fmt("duration.hours_fmt", h.formatted())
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
        var cal = calendar
        cal.locale = activeLocale
        let symbols = cal.weekdaySymbols
        guard symbols.count == 7 else { return "" }
        return symbols[(mondayIndex + 1) % 7]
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
        var cal = calendar
        cal.locale = activeLocale
        let symbols = cal.shortWeekdaySymbols
        guard symbols.count == 7 else { return "" }
        return symbols[(mondayIndex + 1) % 7]
    }

    /// Very compact single-column weekday label for calendars/heatmaps (Monday-first 0...6)
    static func weekdayNarrow(_ mondayIndex: Int, calendar: Calendar = .current) -> String {
        let lang = effectiveLanguagePrefix
        if lang.hasPrefix("zh") {
            return ["一", "二", "三", "四", "五", "六", "日"][mondayIndex % 7]
        }
        if lang.hasPrefix("ja") {
            return ["月", "火", "水", "木", "金", "土", "日"][mondayIndex % 7]
        }
        if lang.hasPrefix("ko") {
            return ["월", "화", "수", "목", "금", "토", "일"][mondayIndex % 7]
        }
        var cal = calendar
        cal.locale = activeLocale
        let symbols = cal.shortWeekdaySymbols
        guard symbols.count == 7 else { return "" }
        return symbols[(mondayIndex + 1) % 7]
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
        return fmt("axis.hour_fmt", String(format: "%02d", display))
    }

    static func monthShort(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().month(.abbreviated).locale(activeLocale))
    }

    static func monthNumber(_ month: Int, year: Int, calendar: Calendar = .current) -> String {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
            return "\(month)"
        }
        return date.formatted(Date.FormatStyle().month(.abbreviated).locale(activeLocale))
    }

    static func dateYMD(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().month().day().locale(activeLocale))
    }

    static func dateYMAbbrD(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().month(.abbreviated).day().locale(activeLocale))
    }

    static func dateYMDWeekday(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().month().day().weekday(.abbreviated).locale(activeLocale))
    }

    static func dateYM(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().month().locale(activeLocale))
    }

    static func dateYMAbbr(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().month(.abbreviated).locale(activeLocale))
    }

    static func dateMAbbrD(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().month(.abbreviated).day().locale(activeLocale))
    }

    static func dateYear(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().year().locale(activeLocale))
    }

    static func timeHM(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().hour().minute().locale(activeLocale))
    }

    static func intervalYMAbbrD(_ start: Date, _ end: Date) -> String {
        (start..<end).formatted(Date.IntervalFormatStyle().year().month(.abbreviated).day().locale(activeLocale))
    }

    static func intervalYMAbbr(_ start: Date, _ end: Date) -> String {
        (start..<end).formatted(Date.IntervalFormatStyle().year().month(.abbreviated).locale(activeLocale))
    }

    static func intervalMAbbrD(_ start: Date, _ end: Date) -> String {
        (start..<end).formatted(Date.IntervalFormatStyle().month(.abbreviated).day().locale(activeLocale))
    }

    static func intervalMD(_ start: Date, _ end: Date) -> String {
        (start..<end).formatted(Date.IntervalFormatStyle().month().day().locale(activeLocale))
    }
}
