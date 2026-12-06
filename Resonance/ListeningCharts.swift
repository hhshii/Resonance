import SwiftUI
import ImageIO
import Observation
import UIKit
import os

// MARK: - Enriched Hardware Time Telemetry Model

struct DeviceListeningTotal: Identifiable, Sendable {
    let headphone: Headphones
    let seconds: Double
    let decibels: Double?
    let loudShare: Double
    let activeDays, sessions: Int
    let longestSession: Double
    let hours, byVolume: [Double]
    let firstDate, lastDate: Date?
    var soundDose: Double = 0
    var sessionBucketCounts: [Int] = SessionDurationBucket.zeroCounts
    var id: String { headphone.id }
    var activeDayAverage: Double { activeDays > 0 ? seconds / Double(activeDays) : 0 }
    var peakHour: Int? {
        guard let idx = hours.indices.max(by: { hours[$0] < hours[$1] }), hours[idx] > 0 else { return nil }
        return idx
    }
    var peakHourLabel: String { peakHour.map { String(format: "%02d:00–%02d:00", $0, $0 + 1) } ?? "—" }

    func inclusiveEndDate(calendar: Calendar) -> Date? {
        guard let first = firstDate, let last = lastDate else { return lastDate }
        let startDay = calendar.startOfDay(for: first), endDay = calendar.startOfDay(for: last)
        return (last > first && last == endDay && endDay > startDay) ? (calendar.date(byAdding: .day, value: -1, to: endDay) ?? startDay) : endDay
    }

    func companionshipDays(calendar: Calendar) -> Int? {
        guard let first = firstDate, let endDay = inclusiveEndDate(calendar: calendar) else { return nil }
        let s = calendar.startOfDay(for: first), e = calendar.startOfDay(for: endDay)
        return max(1, (calendar.dateComponents([.day], from: s, to: e).day ?? 0) + 1)
    }

    static func buildAll(
        from deviceSeconds: [String: Double],
        allHeadphones: [Headphones],
        summaryFor: (String) -> DeviceAcousticSummary? = { _ in nil }
    ) -> [DeviceListeningTotal] {
        allHeadphones.compactMap { hp in
            guard let seconds = deviceSeconds[hp.id], seconds > 0 else { return nil }
            let s = summaryFor(hp.id)
            return DeviceListeningTotal(
                headphone: hp, seconds: seconds, decibels: s?.decibels, loudShare: s?.loudShare ?? 0,
                activeDays: s?.activeDays ?? 0, sessions: s?.sessions ?? 0, longestSession: s?.longestSession ?? 0,
                hours: s?.hours ?? Array(repeating: 0.0, count: 24), byVolume: s?.byVolume ?? VolumeBand.zeroDurations,
                firstDate: s?.firstDate, lastDate: s?.lastDate, soundDose: s?.soundDose ?? 0,
                sessionBucketCounts: s?.sessionBucketCounts ?? SessionDurationBucket.zeroCounts
            )
        }.sorted { $0.seconds == $1.seconds ? $0.headphone.name < $1.headphone.name : $0.seconds > $1.seconds }
    }
}

// MARK: - Listening Awards & Data Fun Facts Engine

enum HighlightAccent: Sendable {
    case accent, teal, amber, volume
    var color: Color {
        switch self {
        case .accent: Palette.accent
        case .teal: Palette.teal
        case .amber: Palette.amber
        case .volume: Palette.volume
        }
    }
}

struct HeadphoneAward: Identifiable, Sendable {
    enum Kind: String, Sendable { case mostDuration, mostFrequent, longestSpan, longestSession }
    let id: String
    let kind: Kind
    let device: DeviceListeningTotal
    let badgeTitle, icon: String
    let accent: HighlightAccent
    let deviceName, metric, detail: String
}

struct ListeningFunFact: Identifiable, Sendable {
    let id, icon: String
    let accent: HighlightAccent
    let title, value, detail: String
}

struct ListeningHighlights: Sendable {
    static let empty = ListeningHighlights()
    let awards: [HeadphoneAward]
    let facts: [ListeningFunFact]
    let rhythmStyleTag: String?
    private init() {
        self.awards = []
        self.facts = []
        self.rhythmStyleTag = nil
    }

    init(report: ListeningReport, devices: [DeviceListeningTotal], allHeadphones: [Headphones], calendar: Calendar, duration: (Double) -> String) {
        let totalDevSeconds = devices.reduce(0) { $0 + $1.seconds }
        var builtAwards: [HeadphoneAward] = []
        func addAward(_ kind: HeadphoneAward.Kind, _ dev: DeviceListeningTotal, _ title: String, _ icon: String, _ accent: HighlightAccent = .accent, _ metric: String, _ detail: String) {
            builtAwards.append(HeadphoneAward(
                id: kind.rawValue, kind: kind, device: dev, badgeTitle: title, icon: icon, accent: accent,
                deviceName: dev.headphone.shortDisambiguatedName(among: allHeadphones), metric: metric, detail: detail
            ))
        }
        if devices.count >= 2 {
            if let top = devices.max(by: { $0.seconds < $1.seconds }) {
                addAward(.mostDuration, top, L10n.tr("highlights.award.most_duration"), "crown.fill", .accent, duration(top.seconds), L10n.fmt("hero.share_fmt", L10n.sharePercent(totalDevSeconds > 0 ? top.seconds / totalDevSeconds : 0)))
            }
            if let top = devices.max(by: { ($0.sessions, $0.activeDays, $0.seconds) < ($1.sessions, $1.activeDays, $1.seconds) }), top.sessions > 0 {
                addAward(.mostFrequent, top, L10n.tr("highlights.award.most_frequent"), "bolt.fill", .accent, L10n.sessions(top.sessions), L10n.fmt("highlights.active_days_fmt", top.activeDays))
            }
            if let top = devices.max(by: {
                let s0 = $0.companionshipDays(calendar: calendar) ?? 0, s1 = $1.companionshipDays(calendar: calendar) ?? 0
                return s0 != s1 ? s0 < s1 : ($0.firstDate ?? .distantFuture) > ($1.firstDate ?? .distantFuture)
            }), let spanDays = top.companionshipDays(calendar: calendar) {
                let since = top.firstDate.map { L10n.fmt("highlights.since_fmt", L10n.dateYMAbbr($0)) } ?? L10n.fmt("highlights.active_days_fmt", top.activeDays)
                addAward(.longestSpan, top, L10n.tr("highlights.award.longest_span"), "clock.badge.checkmark", .teal, L10n.days(spanDays), since)
            }
            if let top = devices.max(by: { ($0.longestSession, $0.activeDayAverage) < ($1.longestSession, $1.activeDayAverage) }), top.longestSession > 0 {
                addAward(.longestSession, top, L10n.tr("highlights.award.longest_session"), "waveform.badge.plus", .accent, duration(top.longestSession), L10n.fmt("highlights.daily_avg_fmt", duration(top.activeDayAverage)))
            }
        }
        self.awards = builtAwards
        var builtFacts: [ListeningFunFact] = []
        func addFact(_ id: String, _ icon: String, _ accent: HighlightAccent = .accent, _ title: String, _ value: String, _ detail: String) {
            builtFacts.append(ListeningFunFact(id: id, icon: icon, accent: accent, title: title, value: value, detail: detail))
        }
        let weekdayTotals = (0..<7).map { d in report.hoursByWeekday[(d * 24)..<(d * 24 + 24)].reduce(0, +) }
        let weekdaySum = weekdayTotals.reduce(0, +)
        let activeWeekdays = weekdayTotals.indices.filter { weekdayTotals[$0] > 0 }
        if weekdaySum > 0, let favIdx = activeWeekdays.max(by: { weekdayTotals[$0] < weekdayTotals[$1] }) {
            let favSec = weekdayTotals[favIdx]
            addFact("favoriteWeekday", "calendar.badge.clock", .accent, L10n.tr("highlights.fact.fav_weekday"), L10n.weekdayFull(favIdx, calendar: calendar), L10n.fmt("highlights.fact.weekday_detail_fmt", duration(favSec), L10n.sharePercent(favSec / weekdaySum, maxFractionDigits: 0)))
            if activeWeekdays.count >= 2, let minIdx = activeWeekdays.min(by: { weekdayTotals[$0] < weekdayTotals[$1] }), minIdx != favIdx {
                let minSec = weekdayTotals[minIdx]
                addFact("quietestWeekday", "leaf.fill", .teal, L10n.tr("highlights.fact.quietest_weekday"), L10n.weekdayFull(minIdx, calendar: calendar), L10n.fmt("highlights.fact.quietest_weekday_detail_fmt", duration(minSec), L10n.sharePercent(minSec / weekdaySum, maxFractionDigits: 0)))
            }
        }
        if report.seconds > 0 {
            var hourTotals = Array(repeating: 0.0, count: 24)
            for (slot, sec) in report.hoursByWeekday.enumerated() { hourTotals[slot % 24] += sec }
            if let h = hourTotals.indices.max(by: { hourTotals[$0] < hourTotals[$1] }), hourTotals[h] > 0 {
                addFact("goldenHour", "clock.fill", .accent, L10n.tr("highlights.fact.golden_hour"), String(format: "%02d:00–%02d:00", h, h + 1), L10n.fmt("highlights.fact.golden_hour_detail_fmt", duration(hourTotals[h]), L10n.sharePercent(hourTotals[h] / report.seconds)))
            }
        }
        if let peakDay = report.insights.peak, peakDay.seconds > 0 {
            addFact("peakSingleDay", "flame.fill", .amber, L10n.tr("highlights.fact.peak_day"), duration(peakDay.seconds), L10n.dateYMAbbrD(peakDay.date))
        }
        if report.longest > 0 {
            addFact("longestSessionRecord", "waveform.path", .accent, L10n.tr("highlights.fact.longest_session"), duration(report.longest), report.longestSessionDate.map(L10n.dateYMAbbrD) ?? L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds)))
        }
        if report.insights.longestStreak >= 2 {
            addFact("longestStreakRecord", "bolt.fill", .amber, L10n.tr("highlights.fact.longest_streak"), L10n.days(report.insights.longestStreak), L10n.tr("highlights.fact.longest_streak_detail"))
        }
        let weeks = report.periods(.weekOfYear)
        if weeks.count >= 2, let w = weeks.max(by: { $0.seconds < $1.seconds }), w.seconds > 0 {
            addFact("peakWeek", "chart.bar.fill", .accent, L10n.tr("highlights.fact.peak_week"), duration(w.seconds), L10n.fmt("highlights.fact.week_detail_fmt", L10n.dateYMAbbrD(w.date)))
        }
        let months = report.periods(.month)
        if months.count >= 2, let m = months.max(by: { $0.seconds < $1.seconds }), m.seconds > 0 {
            addFact("peakMonth", "sparkles", .accent, L10n.tr("highlights.fact.peak_month"), L10n.dateYM(m.date), duration(m.seconds))
        }
        if report.quietSafeStreak >= 3 {
            addFact("safeStreak", "ear.badge.checkmark", .teal, L10n.tr("highlights.fact.safe_streak"), L10n.days(report.quietSafeStreak), L10n.tr("highlights.fact.safe_streak_detail"))
        }
        if let hiDay = report.loudestDay, let hiDb = hiDay.decibels {
            addFact("loudestDay", "speaker.wave.3.fill", hiDb >= 80 ? .volume : .accent, L10n.tr("highlights.fact.loudest_day"), "\(hiDb.formatted(.number.precision(.fractionLength(1)))) dB", L10n.dateYMAbbrD(hiDay.date))
            if let loDay = report.quietestDay, let loDb = loDay.decibels, (hiDb - loDb) >= 6.0 {
                addFact("quietestDay", "speaker.wave.1.fill", .teal, L10n.tr("highlights.fact.quietest_day"), "\(loDb.formatted(.number.precision(.fractionLength(1)))) dB", L10n.dateYMAbbrD(loDay.date))
            }
        }
        let activeDays = report.days.filter { $0.seconds > 0 }
        let wdDays = activeDays.filter { (calendar.component(.weekday, from: $0.date) + 5) % 7 < 5 }
        let weDays = activeDays.filter { (calendar.component(.weekday, from: $0.date) + 5) % 7 >= 5 }
        let wdAvg = wdDays.isEmpty ? 0 : wdDays.reduce(0) { $0 + $1.seconds } / Double(wdDays.count)
        let weAvg = weDays.isEmpty ? 0 : weDays.reduce(0) { $0 + $1.seconds } / Double(weDays.count)
        self.rhythmStyleTag = (wdAvg > 0 && weAvg > 0)
            ? (weAvg >= wdAvg * 1.12 ? L10n.tr("highlights.fact.weekend_more") : (wdAvg >= weAvg * 1.12 ? L10n.tr("highlights.fact.weekday_more") : L10n.tr("highlights.fact.balanced")))
            : nil
        self.facts = builtFacts
    }
}

// MARK: - Apple Fluid Interfaces Physics & Spring Constants

enum ApplePhysics {
    static func rubberband(_ overshoot: CGFloat, dimension: CGFloat, constant: CGFloat = 0.55) -> CGFloat {
        dimension > 0 ? (overshoot * dimension * constant) / (dimension + constant * abs(overshoot)) : 0
    }
    static func project(velocity: CGFloat, decelerationRate: CGFloat = 0.998) -> CGFloat {
        (velocity / 1000.0) * decelerationRate / (1.0 - decelerationRate)
    }
}

enum Motion {
    static let fluid = Animation.spring(response: 0.36, dampingFraction: 0.96)
    static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.92)
    static let tactilePress = Animation.spring(duration: 0.12, bounce: 0.0)
    static let tactileRelease = Animation.spring(duration: 0.24, bounce: 0.12)
}

// MARK: - Studio Theme Color Engine & Palette

private typealias RGB = (CGFloat, CGFloat, CGFloat)
private typealias RGBA = (Double, Double, Double, Double)

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> UIColor {
    UIColor(red: r, green: g, blue: b, alpha: a)
}

private func dynamicColor(_ light: UIColor, _ dark: UIColor) -> Color {
    Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
}

private func spotColors(_ c0: RGBA, _ c1: RGBA) -> [Color] {
    [Color(red: c0.0, green: c0.1, blue: c0.2).opacity(c0.3), Color(red: c1.0, green: c1.1, blue: c1.2).opacity(c1.3), .clear]
}

enum AppThemeColor: String, CaseIterable, Identifiable, Sendable {
    case sapphire, emerald, sunset, amethyst, rose, aurora, amber, graphite
    var id: String { rawValue }

    static func resolved(rawValue: String) -> AppThemeColor {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceTheme"), args.indices.contains(idx + 1), let override = AppThemeColor(rawValue: args[idx + 1]) {
            return override
        }
        #endif
        return AppThemeColor(rawValue: rawValue) ?? .sapphire
    }
    var localizedTitle: String {
        switch self {
        case .sapphire: L10n.tr("theme.color.sapphire")
        case .emerald: L10n.tr("theme.color.emerald")
        case .sunset: L10n.tr("theme.color.sunset")
        case .amethyst: L10n.tr("theme.color.amethyst")
        case .rose: L10n.tr("theme.color.rose")
        case .aurora: L10n.tr("theme.color.aurora")
        case .amber: L10n.tr("theme.color.amber")
        case .graphite: L10n.tr("theme.color.graphite")
        }
    }

    private struct ThemeSpec {
        let accent, accentBright, accentDeep: Color
        let darkSpot, lightSpot: [Color]
        static func make(
            _ a: (RGB, RGB), _ b: (RGB, RGB), _ d: (RGB, RGB),
            dark: (RGBA, RGBA), light: (RGBA, RGBA)
        ) -> ThemeSpec {
            ThemeSpec(
                accent: dynamicColor(rgb(a.0.0, a.0.1, a.0.2), rgb(a.1.0, a.1.1, a.1.2)),
                accentBright: dynamicColor(rgb(b.0.0, b.0.1, b.0.2), rgb(b.1.0, b.1.1, b.1.2)),
                accentDeep: dynamicColor(rgb(d.0.0, d.0.1, d.0.2), rgb(d.1.0, d.1.1, d.1.2)),
                darkSpot: spotColors(dark.0, dark.1),
                lightSpot: spotColors(light.0, light.1)
            )
        }
    }
    private static let specs: [AppThemeColor: ThemeSpec] = [
        .sapphire: .make(((0.024, 0.420, 0.980), (0.259, 0.576, 1.000)), ((0.220, 0.620, 1.000), (0.460, 0.780, 1.000)), ((0.012, 0.275, 0.780), (0.120, 0.380, 0.880)),
                         dark: ((0.16, 0.42, 0.88, 0.44), (0.10, 0.20, 0.44, 0.18)), light: ((0.62, 0.79, 1.00, 0.46), (0.86, 0.92, 1.00, 0.22))),
        .emerald: .make(((0.051, 0.588, 0.408), (0.184, 0.820, 0.557)), ((0.176, 0.769, 0.553), (0.412, 0.922, 0.706)), ((0.024, 0.412, 0.282), (0.086, 0.580, 0.388)),
                        dark: ((0.12, 0.58, 0.40, 0.40), (0.07, 0.28, 0.20, 0.16)), light: ((0.58, 0.90, 0.76, 0.42), (0.86, 0.96, 0.92, 0.22))),
        .sunset: .make(((0.910, 0.341, 0.133), (1.000, 0.482, 0.259)), ((0.996, 0.545, 0.322), (1.000, 0.678, 0.459)), ((0.710, 0.212, 0.055), (0.820, 0.310, 0.125)),
                       dark: ((0.82, 0.34, 0.16, 0.38), (0.38, 0.16, 0.08, 0.16)), light: ((1.00, 0.76, 0.64, 0.42), (1.00, 0.92, 0.87, 0.22))),
        .amethyst: .make(((0.427, 0.267, 0.898), (0.620, 0.482, 1.000)), ((0.588, 0.431, 0.988), (0.761, 0.659, 1.000)), ((0.294, 0.161, 0.698), (0.443, 0.314, 0.855)),
                         dark: ((0.46, 0.30, 0.88, 0.42), (0.22, 0.14, 0.44, 0.18)), light: ((0.78, 0.71, 1.00, 0.44), (0.92, 0.89, 1.00, 0.22))),
        .rose: .make(((0.859, 0.216, 0.408), (1.000, 0.388, 0.573)), ((0.973, 0.408, 0.580), (1.000, 0.580, 0.722)), ((0.659, 0.118, 0.294), (0.808, 0.216, 0.416)),
                     dark: ((0.78, 0.24, 0.44, 0.40), (0.36, 0.12, 0.22, 0.16)), light: ((0.99, 0.72, 0.82, 0.42), (1.00, 0.90, 0.94, 0.22))),
        .aurora: .make(((0.031, 0.533, 0.659), (0.149, 0.769, 0.878)), ((0.149, 0.729, 0.855), (0.388, 0.882, 0.961)), ((0.016, 0.373, 0.478), (0.067, 0.545, 0.663)),
                       dark: ((0.12, 0.54, 0.68, 0.42), (0.07, 0.26, 0.36, 0.18)), light: ((0.60, 0.88, 0.96, 0.44), (0.86, 0.96, 0.99, 0.22))),
        .amber: .make(((0.769, 0.478, 0.000), (0.941, 0.682, 0.180)), ((0.945, 0.671, 0.157), (0.996, 0.816, 0.380)), ((0.580, 0.333, 0.000), (0.753, 0.494, 0.059)),
                      dark: ((0.74, 0.50, 0.12, 0.38), (0.34, 0.23, 0.06, 0.16)), light: ((0.98, 0.85, 0.58, 0.40), (0.99, 0.95, 0.84, 0.22))),
        .graphite: .make(((0.227, 0.259, 0.322), (0.451, 0.510, 0.600)), ((0.408, 0.459, 0.545), (0.635, 0.698, 0.788)), ((0.129, 0.153, 0.196), (0.298, 0.345, 0.424)),
                         dark: ((0.34, 0.40, 0.50, 0.38), (0.18, 0.21, 0.26, 0.16)), light: ((0.76, 0.80, 0.86, 0.42), (0.91, 0.93, 0.96, 0.22)))
    ]
    var accent: Color { Self.specs[self]!.accent }
    var accentBright: Color { Self.specs[self]!.accentBright }
    var accentDeep: Color { Self.specs[self]!.accentDeep }
    func stageSpotlight(scheme: ColorScheme) -> [Color] { scheme == .dark ? Self.specs[self]!.darkSpot : Self.specs[self]!.lightSpot }

    func heatmapColor(level: Int, scheme: ColorScheme) -> Color {
        if level <= 0 {
            return scheme == .dark ? Color(red: 0.086, green: 0.106, blue: 0.149) : Color(red: 0.933, green: 0.949, blue: 0.969)
        }
        let idx = min(level, 4) - 1
        if self == .sapphire {
            let ramp: [(Double, Double, Double)] = scheme == .dark
                ? [(0.075, 0.173, 0.314), (0.094, 0.306, 0.592), (0.145, 0.478, 0.965), (0.424, 0.714, 1.000)]
                : [(0.784, 0.878, 1.000), (0.486, 0.718, 1.000), (0.169, 0.502, 1.000), (0.000, 0.310, 0.843)]
            return Color(red: ramp[idx].0, green: ramp[idx].1, blue: ramp[idx].2)
        }
        let ramp = scheme == .dark
            ? [accentDeep.opacity(0.42), accentDeep.opacity(0.76), accent.opacity(0.92), accentBright]
            : [accentBright.opacity(0.26), accentBright.opacity(0.56), accent.opacity(0.86), accentDeep]
        return ramp[idx]
    }

    func onAccentInk(scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return .white }
        switch self {
        case .amber, .emerald, .aurora, .sunset, .rose: return Color(red: 0.05, green: 0.06, blue: 0.09)
        case .sapphire, .amethyst, .graphite: return .white
        }
    }
}

extension EnvironmentValues {
    @Entry var appThemeColor: AppThemeColor = .sapphire
}

private final class ObservedThemeStorage: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private let lock: OSAllocatedUnfairLock<AppThemeColor>
    init(initial: AppThemeColor) { self.lock = OSAllocatedUnfairLock(initialState: initial) }
    var theme: AppThemeColor {
        get {
            registrar.access(self, keyPath: \.theme)
            return lock.withLock { $0 }
        }
        set {
            guard lock.withLock({ $0 != newValue }) else { return }
            registrar.withMutation(of: self, keyPath: \.theme) { lock.withLock { $0 = newValue } }
        }
    }
}

enum Palette {
    private static let themeStorage = ObservedThemeStorage(
        initial: AppThemeColor.resolved(rawValue: UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue)
    )
    static var currentTheme: AppThemeColor { themeStorage.theme }
    static func setTheme(_ theme: AppThemeColor) { themeStorage.theme = theme }
    static let canvas = dynamicColor(rgb(0.949, 0.957, 0.973), rgb(0.024, 0.027, 0.039))
    static let surface = dynamicColor(rgb(1.0, 1.0, 1.0), rgb(0.075, 0.082, 0.106))
    static let surfaceElevated = dynamicColor(rgb(0.914, 0.929, 0.957), rgb(0.125, 0.137, 0.173))
    static let innerWell = dynamicColor(rgb(0.04, 0.09, 0.20, 0.055), rgb(0.85, 0.91, 1.0, 0.08))
    static let hairline = dynamicColor(rgb(0.04, 0.09, 0.20, 0.075), rgb(0.85, 0.92, 1.0, 0.11))
    static let muted = dynamicColor(rgb(0.345, 0.373, 0.435), rgb(0.580, 0.616, 0.690))
    static let subtleInk = Color(uiColor: UIColor { traits in
        traits.accessibilityContrast == .high ? UIColor.label.resolvedColor(with: traits)
            : (traits.userInterfaceStyle == .dark ? rgb(0.638, 0.677, 0.753) : rgb(0.365, 0.404, 0.466))
    })
    static var accentInk: Color {
        let light = UIColor(currentTheme.accentDeep), dark = UIColor(currentTheme.accentBright)
        return Color(uiColor: UIColor { traits in
            traits.accessibilityContrast == .high ? UIColor.label.resolvedColor(with: traits)
                : (traits.userInterfaceStyle == .dark ? dark : light).resolvedColor(with: traits)
        })
    }
    static var accent: Color { currentTheme.accent }
    static var accentBright: Color { currentTheme.accentBright }
    static var accentDeep: Color { currentTheme.accentDeep }
    static let amber = dynamicColor(rgb(0.949, 0.412, 0.165), rgb(1.0, 0.569, 0.278))
    static let teal = dynamicColor(rgb(0.047, 0.620, 0.580), rgb(0.220, 0.820, 0.760))
    static let volume = dynamicColor(rgb(0.86, 0.21, 0.20), rgb(1.0, 0.36, 0.34))

    static func isHighExposure(_ decibels: Double) -> Bool { decibels.isFinite && (decibels * 10.0).rounded() / 10.0 >= 80.0 }
    static func exposureColor(for decibels: Double) -> Color { isHighExposure(decibels) ? volume : teal }
    static func heatmapColor(level: Int, scheme: ColorScheme) -> Color { currentTheme.heatmapColor(level: level, scheme: scheme) }

    static func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 0: accent
        case 1: teal
        case 2: accentBright
        case 3: accentDeep
        default: subtleInk
        }
    }

    static func stageSpotlight(for kind: HeadphoneVisualKind?, scheme: ColorScheme) -> [Color] {
        let dark = scheme == .dark
        let pair: (RGBA, RGBA)? = switch kind {
        case .airPodsMax: dark ? ((0.34, 0.42, 0.56, 0.42), (0.20, 0.22, 0.28, 0.18)) : ((0.74, 0.82, 0.94, 0.48), (0.92, 0.94, 0.98, 0.24))
        case .airPodsPro, .airPodsProCase, .genericInEar: dark ? ((0.14, 0.44, 0.92, 0.46), (0.08, 0.24, 0.56, 0.18)) : ((0.58, 0.78, 1.00, 0.44), (0.84, 0.91, 1.00, 0.22))
        case .airPodsOpen, .airPodsClassic, .genericOpenEar, .genericEarClip: dark ? ((0.16, 0.54, 0.66, 0.42), (0.08, 0.28, 0.38, 0.16)) : ((0.64, 0.86, 0.92, 0.42), (0.88, 0.95, 0.98, 0.20))
        case .studioOverEar: dark ? ((0.56, 0.36, 0.22, 0.38), (0.24, 0.16, 0.12, 0.15)) : ((0.92, 0.80, 0.70, 0.42), (0.96, 0.92, 0.88, 0.20))
        case .unknown, nil: nil
        }
        return pair.map { spotColors($0.0, $0.1) } ?? currentTheme.stageSpotlight(scheme: scheme)
    }
}

// MARK: - Studio Atmosphere, Sculpted Bento Chrome & Floating Chart Loupe

struct StudioAtmosphereBackdrop: View {
    var spotlightKind: HeadphoneVisualKind? = nil
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let colors = spotlightKind == nil ? themeColor.stageSpotlight(scheme: scheme) : Palette.stageSpotlight(for: spotlightKind, scheme: scheme)
        ZStack(alignment: .top) {
            Palette.canvas
            RadialGradient(colors: colors, center: UnitPoint(x: 0.5, y: 0.14), startRadius: 12, endRadius: 380)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: spotlightKind)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: themeColor)
            RadialGradient(
                colors: [scheme == .dark ? themeColor.accent.opacity(0.14) : themeColor.accentBright.opacity(0.12), .clear],
                center: UnitPoint(x: 0.5, y: 1.0), startRadius: 10, endRadius: 310
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: themeColor)
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension View {
    func sculptedCardChrome(cornerRadius: CGFloat = 24, scheme: ColorScheme) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            shape.fill(Palette.surface)
                .shadow(color: .black.opacity(scheme == .dark ? 0.30 : 0.055), radius: scheme == .dark ? 14 : 16, x: 0, y: 6)
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark ? [.white.opacity(0.15), .white.opacity(0.04)] : [.white.opacity(0.95), .black.opacity(0.055)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        }
    }

    func studioFloatingLoupe() -> some View { modifier(StudioFloatingLoupeModifier()) }
}

struct SculptedBentoCard<Content: View>: View {
    var padding: CGFloat = 18
    var cornerRadius: CGFloat = 26
    var spacing: CGFloat = 12
    var fillsHeight: Bool = false
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme

    init(padding: CGFloat = 18, cornerRadius: CGFloat = 26, spacing: CGFloat = 12, fillsHeight: Bool = false, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.spacing = spacing
        self.fillsHeight = fillsHeight
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: fillsHeight ? .topLeading : .leading)
            .sculptedCardChrome(cornerRadius: cornerRadius, scheme: scheme)
    }
}

struct EditorialRule: View {
    var opacity: Double = 1.0
    var body: some View { Rectangle().fill(Palette.hairline.opacity(opacity)).frame(height: 0.5).accessibilityHidden(true) }
}

private struct StudioFloatingLoupeModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content
            .background { Capsule().fill(Palette.surfaceElevated).shadow(color: .black.opacity(scheme == .dark ? 0.42 : 0.14), radius: 10, y: 4) }
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(colors: scheme == .dark ? [.white.opacity(0.22), .white.opacity(0.06)] : [.white.opacity(0.96), .black.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.75
                )
            }
    }
}

struct StudioChartLoupe<Content: View>: View {
    let x, minX, maxX, y: CGFloat
    var horizontalPadding: CGFloat = 12
    var verticalPadding: CGFloat = 6
    @ViewBuilder let content: Content

    init(x: CGFloat, minX: CGFloat, maxX: CGFloat, y: CGFloat, horizontalPadding: CGFloat = 12, verticalPadding: CGFloat = 6, @ViewBuilder content: () -> Content) {
        self.x = x
        self.minX = minX
        self.maxX = maxX
        self.y = y
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
        self.content = content()
    }

    var body: some View {
        content.padding(.horizontal, horizontalPadding).padding(.vertical, verticalPadding)
            .studioFloatingLoupe()
            .position(x: min(max(minX, x), max(minX, maxX)), y: y)
            .allowsHitTesting(false)
    }
}

// MARK: - Shared Chart Drawing, Navigation & Trait Primitives

func drawDayPlotGridAndAxes(
    context: GraphicsContext, size: CGSize, plotRect: CGRect,
    yTopLabel: String, yMidLabel: String, scheme: ColorScheme, xLabels: [String]? = nil
) {
    let isDark = scheme == .dark
    let gridInk = isDark ? Color.white : Color(red: 0.07, green: 0.09, blue: 0.14)
    let axisColor = gridInk.opacity(isDark ? 0.46 : 0.45)
    let vGuides = Path { p in
        for hr in [0, 6, 12, 18, 24] {
            let gx = min(max(plotRect.minX + 0.5, plotRect.minX + CGFloat(hr) / 24.0 * plotRect.width), plotRect.maxX - 0.5)
            p.addLines([CGPoint(x: gx, y: plotRect.minY), CGPoint(x: gx, y: plotRect.maxY)])
        }
    }
    let hGuides = Path { p in
        for y in [plotRect.minY, plotRect.midY] {
            p.move(to: CGPoint(x: plotRect.minX, y: y))
            p.addLine(to: CGPoint(x: plotRect.maxX, y: y))
        }
    }
    context.stroke(vGuides, with: .color(gridInk.opacity(isDark ? 0.075 : 0.06)), lineWidth: 0.6)
    context.stroke(hGuides, with: .color(gridInk.opacity(isDark ? 0.11 : 0.085)), style: StrokeStyle(lineWidth: 0.6, dash: [3.0, 3.5]))
    context.stroke(Path { $0.addLines([CGPoint(x: plotRect.minX, y: plotRect.maxY), CGPoint(x: plotRect.maxX, y: plotRect.maxY)]) }, with: .color(gridInk.opacity(isDark ? 0.16 : 0.12)), lineWidth: 0.75)

    func drawAxisText(_ text: String, at pt: CGPoint, anchor: UnitPoint) {
        context.draw(context.resolve(Text(text).font(.system(size: 10, weight: .medium)).monospacedDigit().foregroundStyle(axisColor)), at: pt, anchor: anchor)
    }
    for (text, ty) in [(yTopLabel, plotRect.minY + 1), (yMidLabel, plotRect.midY), ("0", plotRect.maxY - 1)] {
        drawAxisText(text, at: CGPoint(x: size.width - 1, y: ty), anchor: .trailing)
    }
    let labels = xLabels ?? [0, 6, 12, 18, 23].map(L10n.hourAxis)
    for (idx, (frac, anchor)) in [(0.0, UnitPoint.leading), (0.25, .center), (0.50, .center), (0.75, .center), (1.0, .trailing)].enumerated() where labels.indices.contains(idx) {
        drawAxisText(labels[idx], at: CGPoint(x: plotRect.minX + plotRect.width * frac, y: plotRect.maxY + 13.5), anchor: anchor)
    }
}

struct CircleNavArrowButton: View {
    let systemName, label: String
    let enabled: Bool
    var accessibilityId: String? = nil
    var diameter: CGFloat = 32
    var font: Font = .caption.weight(.bold)
    let action: () -> Void

    var body: some View {
        let btn = Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Image(systemName: systemName).font(font)
                .frame(width: diameter, height: diameter).background(Palette.innerWell, in: Circle())
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Palette.subtleInk.opacity(0.35))
        .disabled(!enabled).accessibilityLabel(label)
        if let accessibilityId { btn.accessibilityIdentifier(accessibilityId) } else { btn }
    }
}

extension Path {
    static func smoothCurve(through points: [CGPoint]) -> Path {
        Path { p in
            guard let first = points.first else { return }
            p.move(to: first)
            for i in 1..<points.count {
                let prev = points[i - 1], curr = points[i], midX = (prev.x + curr.x) / 2
                p.addCurve(to: curr, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: curr.y))
            }
        }
    }
}

struct SmoothAreaWaveCanvas: View {
    let values: [Double]
    var strokeColors: [Color] = [Palette.accent]
    var fillTopOpacity: Double = 0.30
    var lineWidth: CGFloat = 2.1
    var padX: CGFloat = 0
    var padY: CGFloat = 6
    var averageBaseline: Double? = nil
    var scrubbedIndex: Int? = nil

    var body: some View {
        Canvas { ctx, size in
            guard values.count >= 2 else { return }
            let usableW = max(1, size.width - padX * 2), usableH = max(1, size.height - padY * 2)
            let stepX = usableW / CGFloat(values.count - 1)
            let pts = values.enumerated().map { CGPoint(x: padX + CGFloat($0.offset) * stepX, y: size.height - padY - CGFloat($0.element) * usableH) }
            if let avg = averageBaseline, avg > 0.03 {
                let avgY = size.height - padY - CGFloat(avg) * usableH
                ctx.stroke(Path { $0.addLines([CGPoint(x: padX, y: avgY), CGPoint(x: size.width - padX, y: avgY)]) }, with: .color(Palette.hairline), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3]))
            }
            let line = Path.smoothCurve(through: pts)
            var fill = line
            fill.addLines([CGPoint(x: pts.last!.x, y: size.height), CGPoint(x: pts[0].x, y: size.height)])
            fill.closeSubpath()
            let primary = strokeColors.last ?? Palette.accent
            ctx.fill(fill, with: .linearGradient(Gradient(colors: [primary.opacity(fillTopOpacity), .clear]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            if strokeColors.count > 1 {
                ctx.stroke(line, with: .linearGradient(Gradient(colors: strokeColors), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)), style: style)
            } else {
                ctx.stroke(line, with: .color(primary), style: style)
            }
            if let idx = scrubbedIndex, pts.indices.contains(idx) {
                let pt = pts[idx]
                ctx.stroke(Path { $0.addLines([CGPoint(x: pt.x, y: 2), CGPoint(x: pt.x, y: size.height - 2)]) }, with: .color(primary.opacity(0.45)), style: StrokeStyle(lineWidth: 1.0, dash: [2.5, 2.5]))
                let dot = Path(ellipseIn: CGRect(x: pt.x - 4.5, y: pt.y - 4.5, width: 9, height: 9))
                ctx.fill(dot, with: .color(primary))
                ctx.stroke(dot, with: .color(Palette.surfaceElevated), style: StrokeStyle(lineWidth: 1.5))
            }
        }
    }
}

struct BipolarTraitAxisRow: View {
    let axis: AcousticPersona.TraitAxis
    var compact: Bool = false
    var primaryInk: Color = .primary
    var secondaryInk: Color = Palette.muted
    var trackColor: Color = Palette.innerWell
    var accentColor: Color = Palette.accent
    var surfaceColor: Color = Palette.surface

    var body: some View {
        let clamped = min(max(axis.value, compact ? 0.08 : 0.06), compact ? 0.92 : 0.94)
        let rightDom = clamped >= 0.5
        let font: Font = compact ? .system(size: 9.5) : .caption2
        let scale: CGFloat = compact ? 0.75 : 0.82
        VStack(spacing: compact ? 3 : 5) {
            HStack(spacing: 4) {
                Text(axis.leftLabel).font(font.weight(rightDom ? .medium : .bold)).foregroundStyle(rightDom ? secondaryInk : primaryInk).lineLimit(1).minimumScaleFactor(scale)
                Spacer(minLength: 4)
                Text(axis.rightLabel).font(font.weight(rightDom ? .bold : .medium)).foregroundStyle(rightDom ? primaryInk : secondaryInk).lineLimit(1).minimumScaleFactor(scale)
            }
            Canvas { ctx, size in
                let w = size.width, midY = size.height / 2, knobX = w * clamped
                let trackH: CGFloat = compact ? 3.5 : 5.0, r = trackH / 2
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: midY - r, width: w, height: trackH), cornerRadius: r), with: .color(trackColor))
                let startX = min(w * 0.5, knobX), segW = max(compact ? 4 : 6, abs(knobX - w * 0.5))
                let segPath = Path(roundedRect: CGRect(x: startX, y: midY - r, width: segW, height: trackH), cornerRadius: r)
                if compact {
                    ctx.fill(segPath, with: .color(accentColor))
                    let cx = min(max(3.5, knobX), max(3.5, w - 3.5))
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 3.25, y: midY - 3.25, width: 6.5, height: 6.5)), with: .color(primaryInk))
                } else {
                    ctx.fill(segPath, with: .linearGradient(Gradient(colors: [accentColor.opacity(0.65), accentColor]), startPoint: CGPoint(x: startX, y: midY), endPoint: CGPoint(x: startX + segW, y: midY)))
                    let kr: CGFloat = 5.5, sw: CGFloat = 2.2, outerR = kr + sw / 2
                    let cx = min(max(outerR, knobX), max(outerR, w - outerR))
                    let knob = Path(ellipseIn: CGRect(x: cx - kr, y: midY - kr, width: kr * 2, height: kr * 2))
                    ctx.fill(knob, with: .color(surfaceColor))
                    ctx.stroke(knob, with: .color(accentColor), lineWidth: sw)
                }
            }
            .frame(height: compact ? 8 : 16).accessibilityHidden(true)
        }
    }
}

@MainActor
private func isHorizontalPan(_ pan: UIPanGestureRecognizer, ratio: CGFloat) -> Bool {
    let v = pan.velocity(in: pan.view), t = pan.translation(in: pan.view)
    return (abs(t.x) > 1 ? abs(t.x) : abs(v.x)) > (abs(t.y) > 1 ? abs(t.y) : abs(v.y)) * ratio
}

struct TapAndScrubGestureOverlay: UIViewRepresentable {
    enum ScrubMode {
        case horizontalPan(ratio: CGFloat = 1.25)
        case longPress(minimumDuration: TimeInterval = 0.16, allowableMovement: CGFloat = 12, cancelsTouches: Bool = true)
    }
    var mode: ScrubMode = .horizontalPan()
    let onTap: (CGPoint, CGSize) -> Void
    let onScrubChanged: (CGPoint, CGSize, Bool) -> Void
    let onScrubEnded: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        switch mode {
        case .horizontalPan:
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrub(_:)))
            pan.maximumNumberOfTouches = 1
            pan.delegate = context.coordinator
            view.addGestureRecognizer(tap)
            view.addGestureRecognizer(pan)
        case let .longPress(minDur, move, cancels):
            tap.cancelsTouchesInView = cancels
            let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrub(_:)))
            press.minimumPressDuration = minDur
            press.allowableMovement = move
            press.cancelsTouchesInView = cancels
            view.addGestureRecognizer(tap)
            view.addGestureRecognizer(press)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) { context.coordinator.parent = self }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: TapAndScrubGestureOverlay
        init(parent: TapAndScrubGestureOverlay) { self.parent = parent }
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard case let .horizontalPan(ratio) = parent.mode, let pan = gesture as? UIPanGestureRecognizer else { return true }
            return isHorizontalPan(pan, ratio: ratio)
        }
        @objc func handleTap(_ g: UITapGestureRecognizer) {
            guard g.state == .ended, let v = g.view else { return }
            parent.onTap(g.location(in: v), v.bounds.size)
        }
        @objc func handleScrub(_ g: UIGestureRecognizer) {
            guard let v = g.view else { return }
            switch g.state {
            case .began: parent.onScrubChanged(g.location(in: v), v.bounds.size, true)
            case .changed: parent.onScrubChanged(g.location(in: v), v.bounds.size, false)
            case .ended, .cancelled, .failed: parent.onScrubEnded()
            default: break
            }
        }
    }
}

struct QuickDatePresetStrip: View {
    let referenceDate: Date
    let calendar: Calendar
    var tint: Color = Palette.accentInk
    var minTapHeight: CGFloat? = 44
    let onSelect: (Date, Date) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                preset(L10n.tr("custom.last_14")) { onSelect(calendar.date(byAdding: .day, value: -13, to: referenceDate) ?? referenceDate, referenceDate) }
                preset(L10n.tr("custom.this_month")) { onSelect(calendar.dateInterval(of: .month, for: referenceDate)?.start ?? referenceDate, referenceDate) }
                preset(L10n.tr("custom.last_month")) {
                    if let cur = calendar.dateInterval(of: .month, for: referenceDate)?.start,
                       let pEnd = calendar.date(byAdding: .day, value: -1, to: cur),
                       let pStart = calendar.dateInterval(of: .month, for: pEnd)?.start {
                        onSelect(pStart, pEnd)
                    }
                }
                preset(L10n.tr("custom.ytd")) { onSelect(calendar.dateInterval(of: .year, for: referenceDate)?.start ?? referenceDate, referenceDate) }
            }
            .padding(.vertical, 2)
        }
    }

    private func preset(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(tint)
                .padding(.horizontal, 12).padding(.vertical, minTapHeight == nil ? 6 : 0)
                .frame(minHeight: minTapHeight).background(Palette.accent.opacity(0.11), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Downsampled & Shadow-Baked Hardware Render Cache

final class HardwareRenderCache: @unchecked Sendable {
    static let shared = HardwareRenderCache()
    private let cache = NSCache<NSString, UIImage>()
    private let prewarmLock = OSAllocatedUnfairLock<Set<String>>(initialState: [])
    private let inFlightLock = OSAllocatedUnfairLock<[String: Task<UIImage?, Never>]>(initialState: [:])
    private let scaleLock = OSAllocatedUnfairLock<CGFloat>(initialState: 3.0)
    private init() {
        cache.countLimit = 320
        cache.totalCostLimit = 64 * 1024 * 1024
    }

    func updateDisplayScale(_ scale: CGFloat) {
        guard scale > 0 else { return }
        scaleLock.withLock { $0 = min(3.0, max(2.0, scale)) }
    }

    private func entryMeta(assetName: String, size: CGFloat, isDark: Bool) -> (key: NSString, qSize: CGFloat, scaledPad: CGFloat, pad: CGFloat) {
        let q = size <= 56 ? 48 : (size <= 160 ? 160 : 210)
        let qSize = CGFloat(q), pad = ceil(max(10, qSize * 0.24))
        return ("\(assetName)-\(q)-\(isDark ? 1 : 0)" as NSString, qSize, pad * (size / qSize), pad)
    }

    func cached(assetName: String, size: CGFloat, isDark: Bool) -> (image: UIImage, pad: CGFloat)? {
        let m = entryMeta(assetName: assetName, size: size, isDark: isDark)
        return cache.object(forKey: m.key).map { ($0, m.scaledPad) }
    }
    private static func loadHardwareSourceImage(named assetName: String, maxPixelSize: Int) -> UIImage? {
        if let url = Bundle.main.url(forResource: assetName, withExtension: "heic", subdirectory: "HardwareAssets"),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
               kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
               kCGImageSourceThumbnailMaxPixelSize: maxPixelSize, kCGImageSourceShouldCacheImmediately: true
           ] as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(named: assetName)
    }

    func rendered(assetName: String, size: CGFloat, isDark: Bool) -> (image: UIImage, pad: CGFloat)? {
        let m = entryMeta(assetName: assetName, size: size, isDark: isDark)
        if let hit = cache.object(forKey: m.key) { return (hit, m.scaledPad) }
        let renderScale = scaleLock.withLock { $0 }
        guard let source = Self.loadHardwareSourceImage(named: assetName, maxPixelSize: Int(ceil(m.qSize * renderScale))) else { return nil }
        let totalSide = m.qSize + m.pad * 2
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = false
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: totalSide, height: totalSide), format: format).image { ctx in
            let aspect = source.size.width / max(source.size.height, 1)
            let drawW = aspect >= 1 ? m.qSize : m.qSize * aspect, drawH = aspect >= 1 ? m.qSize / aspect : m.qSize
            ctx.cgContext.saveGState()
            ctx.cgContext.setShadow(
                offset: CGSize(width: 0, height: max(2, m.qSize * (isDark ? 0.045 : 0.05))),
                blur: max(3, m.qSize * (isDark ? 0.085 : 0.075)) * 2.0,
                color: UIColor.black.withAlphaComponent(isDark ? 0.44 : 0.15).cgColor
            )
            source.draw(in: CGRect(x: (totalSide - drawW) / 2.0, y: (totalSide - drawH) / 2.0, width: drawW, height: drawH))
            ctx.cgContext.restoreGState()
        }
        let cost = Int(rendered.size.width * rendered.scale * rendered.size.height * rendered.scale * 4)
        cache.setObject(rendered, forKey: m.key, cost: cost)
        return (rendered, m.scaledPad)
    }

    func renderAsync(assetName: String, size: CGFloat, isDark: Bool) async -> (image: UIImage, pad: CGFloat)? {
        let m = entryMeta(assetName: assetName, size: size, isDark: isDark)
        if let hit = cache.object(forKey: m.key) { return (hit, m.scaledPad) }
        let keyStr = m.key as String, qSize = m.qSize
        let task: Task<UIImage?, Never> = inFlightLock.withLock { inflight in
            if let existing = inflight[keyStr] { return existing }
            let created = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
                guard let self else { return nil }
                defer { _ = self.inFlightLock.withLock { $0.removeValue(forKey: keyStr) } }
                return self.rendered(assetName: assetName, size: qSize, isDark: isDark)?.image
            }
            inflight[keyStr] = created
            return created
        }
        return (await task.value).map { ($0, m.scaledPad) }
    }

    func prewarm(headphones: [Headphones]) {
        let slice = Array(headphones.prefix(16))
        guard !slice.isEmpty else { return }
        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            let (isDark, scale) = await MainActor.run { () -> (Bool, CGFloat) in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                let traits = (scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first)?.traitCollection ?? .current
                return (traits.userInterfaceStyle == .dark, traits.displayScale)
            }
            self.updateDisplayScale(scale)
            var thumbAssets: [String] = [], seen: Set<String> = [], heroAssets: Set<String> = []
            for (idx, hp) in slice.enumerated() {
                let asset = hp.productAssetName
                if seen.insert(asset).inserted { thumbAssets.append(asset) }
                if idx < 6 { heroAssets.insert(asset) }
            }
            let thumbs = thumbAssets
            let pending = self.prewarmLock.withLock { warmed -> [String] in
                thumbs.filter { asset in
                    let warmKey = "\(asset)#\(isDark ? 1 : 0)"
                    if self.cached(assetName: asset, size: 48, isDark: isDark) == nil || warmed.insert(warmKey).inserted {
                        warmed.insert(warmKey)
                        return true
                    }
                    return false
                }
            }
            for asset in pending {
                _ = self.rendered(assetName: asset, size: 48, isDark: isDark)
                if heroAssets.contains(asset) {
                    _ = self.rendered(assetName: asset, size: 160, isDark: isDark)
                    _ = self.rendered(assetName: asset, size: 210, isDark: isDark)
                }
            }
        }
    }
}

// MARK: - Photorealistic Studio Hardware Render

private struct PulseDriverModifier: ViewModifier {
    let reduceMotion: Bool
    @Binding var pulse: Bool
    func body(content: Content) -> some View {
        content
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) { pulse = true }
            }
            .onDisappear {
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) { pulse = false }
            }
    }
}

private struct HardwareLoadingPlaceholder: View {
    let fallbackSymbol: String
    let size: CGFloat
    let isDark, reduceMotion: Bool
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [
                        (isDark ? Color.white : Palette.accent).opacity(pulse ? (isDark ? 0.13 : 0.14) : 0.06),
                        (isDark ? Palette.accent : Color.secondary).opacity(isDark ? 0.05 : 0.04), .clear
                    ],
                    center: .center, startRadius: size * 0.04, endRadius: size * 0.50
                ))
                .frame(width: size * 0.96, height: size * 0.96)
            Image(systemName: fallbackSymbol).resizable().scaledToFit().padding(size * 0.23)
                .foregroundStyle(.secondary.opacity(isDark ? (pulse ? 0.52 : 0.28) : (pulse ? 0.46 : 0.24)))
                .frame(width: size, height: size)
        }
        .modifier(PulseDriverModifier(reduceMotion: reduceMotion, pulse: $pulse))
    }
}

struct HardwareProductView: View {
    let kind: HeadphoneVisualKind
    var assetName: String? = nil
    var size: CGFloat = 140
    var synchronous: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var asyncResult: (key: String, image: UIImage, pad: CGFloat)?
    @State private var isSharpRevealed = false
    @State private var revealedKey: String?
    @State private var evictionRetry = 0
    private var resolvedAssetName: String { assetName ?? kind.assetName }
    private var renderKey: String { "\(resolvedAssetName)-\(Int(size.rounded()))-\(scheme == .dark ? 1 : 0)" }
    private var isWhiteShell: Bool {
        switch resolvedAssetName {
        case "HardwareBeatsInEar", "HardwareHeadphonesStudio", "HardwareGenericOverEar", "HardwareGenericInEar", "HardwareGenericEarClip", "HardwareHuaweiFreeBudsPro4", "HardwareHuaweiFreeBudsOpen",
             "HardwareHuaweiFreeClip", "HardwareHuaweiFreeArc", "HardwareHuaweiFreeLace", "HardwareHuaweiFreeBudsStudio", "HardwareRedmiBuds", "HardwareRedmiOverEar", "HardwareOnePlusBuds",
             "HardwareIQOOTWS", "HardwareHonorEarbuds", "HardwareRealmeBuds", "HardwareSonyWH", "HardwareBoseEarbuds", "HardwareBoseOpen", "HardwareSennheiserOverEar",
             "HardwareSennheiserMTW", "HardwareShokzOpenRun", "HardwareMarshallOverEar", "HardwareMarshallBuds", "HardwareJBLOverEar", "HardwareNothingEar", "HardwareSoundcoreOverEar",
             "HardwareSoundcoreBuds", "HardwareEdifierOverEar", "HardwareEdifierBuds", "HardwareBWOverEar", "HardwareBWBuds", "HardwareBOBuds", "HardwareQCYOverEar",
             "HardwareBaseusBuds", "HardwareBaseusOverEar", "Hardware1MoreBuds", "Hardware1MoreOverEar", "HardwareFIILBuds", "HardwareRoseTechnicsBuds", "HardwareNankBone",
             "HardwareFiiOBuds", "HardwareFiiOOverEar", "HardwareUGREENOverEar", "HardwareSoundPEATSBuds", "HardwareSanagClip", "HardwareCleerOpen", "HardwareOladanceOpen", "HardwareHiFiMANOverEar":
            return false
        case "HardwareGenericOpenEar", "HardwareHuaweiFreeBudsPro", "HardwareHuaweiFreeBuds4", "HardwareHuaweiFreeBudsI", "HardwareXiaomiBuds", "HardwareXiaomiBudsPro", "HardwareXiaomiOpenWear",
             "HardwareRedmiBudsOpen", "HardwareOppoEnco", "HardwareOppoEncoOpen", "HardwareOppoEncoClip", "HardwareVivoTWS", "HardwareVivoTWSAir", "HardwareHonorOpen",
             "HardwareHonorOpenFit", "HardwareMeizuBuds", "HardwareSonyWF", "HardwareBoseQC", "HardwareSamsungBuds", "HardwareShokzOpenFit", "HardwareJBLBuds",
             "HardwareBOOverEar", "HardwareQCYBuds", "HardwareMoondropBuds", "HardwareMoondropOverEar", "HardwareNankOpen", "HardwareUGREENBuds":
            return true
        default: break
        }
        switch kind {
        case .airPodsPro, .airPodsProCase, .airPodsOpen, .airPodsClassic: return true
        default: return false
        }
    }

    var body: some View {
        let isDark = scheme == .dark
        let cacheHit = HardwareRenderCache.shared.cached(assetName: resolvedAssetName, size: size, isDark: isDark)
        let stateHit: (image: UIImage, pad: CGFloat)? = (asyncResult?.key == renderKey) ? (asyncResult!.image, asyncResult!.pad) : nil
        let immediate = stateHit ?? cacheHit ?? (synchronous ? HardwareRenderCache.shared.rendered(assetName: resolvedAssetName, size: size, isDark: isDark) : nil)
        let isInstantReady = synchronous || (cacheHit != nil && stateHit == nil) || (revealedKey == renderKey && isSharpRevealed)
        let isMissingImage = immediate == nil
        ZStack {
            if !isDark && isWhiteShell && size >= 90 {
                Circle()
                    .fill(RadialGradient(
                        colors: [Color(red: 0.78, green: 0.84, blue: 0.93).opacity(0.24), Color(red: 0.85, green: 0.90, blue: 0.96).opacity(0.09), .clear],
                        center: .center, startRadius: size * 0.05, endRadius: size * 0.48
                    ))
                    .frame(width: size * 1.06, height: size * 1.06)
            }
            if isMissingImage || (!isInstantReady && !reduceMotion) {
                HardwareLoadingPlaceholder(fallbackSymbol: kind.fallbackSymbol, size: size, isDark: isDark, reduceMotion: reduceMotion)
                    .opacity(isMissingImage ? 1.0 : 0.0).animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: isMissingImage)
            }
            if let ready = immediate {
                Image(uiImage: ready.image).resizable().scaledToFit()
                    .frame(width: size + ready.pad * 2, height: size + ready.pad * 2)
                    .opacity(isInstantReady ? 1.0 : 0.0).scaleEffect(isInstantReady || reduceMotion ? 1.0 : 0.96)
            }
        }
        .frame(width: size, height: size).allowsHitTesting(false).accessibilityHidden(true)
        .onChange(of: isMissingImage) { _, missing in if missing && !synchronous { evictionRetry &+= 1 } }
        .task(id: "\(renderKey)#\(evictionRetry)") {
            guard !synchronous else { return }
            let key = renderKey
            if let hit = HardwareRenderCache.shared.cached(assetName: resolvedAssetName, size: size, isDark: isDark) {
                if asyncResult?.key != key { asyncResult = (key, hit.image, hit.pad) }
                revealedKey = key
                isSharpRevealed = true
                return
            }
            if revealedKey != key { isSharpRevealed = false }
            if let rendered = await HardwareRenderCache.shared.renderAsync(assetName: resolvedAssetName, size: size, isDark: isDark), !Task.isCancelled {
                asyncResult = (key, rendered.image, rendered.pad)
                if !reduceMotion {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                }
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.26, extraBounce: 0.0)) {
                    revealedKey = key
                    isSharpRevealed = true
                }
            }
        }
    }
}

// MARK: - Serene Spatial Acoustic Wave Sculpture

struct LivingAcousticCore: View {
    let hours: [Double]
    var deviceShares: [(color: Color, share: Double)] = []
    var badgeText: String? = nil
    var subBadgeText: String? = nil
    var size: CGFloat = 214
    var animated: Bool = false
    private let precomputedCurve: [Double]
    private static let sampleCount = 96
    private static let sampleEnvelopes: [Double] = (0...sampleCount).map { pow(sin(Double($0) / Double(sampleCount) * .pi), 1.35) }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appThemeColor) private var themeColor

    init(
        hours: [Double], deviceShares: [(color: Color, share: Double)] = [],
        badgeText: String? = nil, subBadgeText: String? = nil, size: CGFloat = 214, animated: Bool = false
    ) {
        self.hours = hours
        self.deviceShares = deviceShares
        self.badgeText = badgeText
        self.subBadgeText = subBadgeText
        self.size = size
        self.animated = animated
        let count = 24
        if hours.isEmpty {
            self.precomputedCurve = (0..<count).map { 0.18 + 0.72 * pow(sin(Double($0) / Double(count - 1) * .pi), 1.6) }
        } else {
            let maxVal = max(hours.max() ?? 1, 1)
            let raw = (0..<count).map { hours.indices.contains($0) ? hours[$0] / maxVal : 0 }
            self.precomputedCurve = (0..<count).map { 0.22 * raw[($0 + count - 1) % count] + 0.56 * raw[$0] + 0.22 * raw[($0 + 1) % count] }
        }
    }

    var body: some View {
        let _ = themeColor
        if animated && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: scenePhase != .active)) {
                waveSculpture(phase: $0.date.timeIntervalSinceReferenceDate)
            }
        } else {
            waveSculpture(phase: 0)
        }
    }

    private func waveSculpture(phase: Double) -> some View {
        let curve = precomputedCurve, accent = Palette.accent, accentBright = Palette.accentBright, teal = Palette.teal, isDark = scheme == .dark
        return ZStack {
            Ellipse()
                .fill(RadialGradient(colors: [accent.opacity(isDark ? 0.30 : 0.16), accentBright.opacity(isDark ? 0.12 : 0.06), .clear], center: .center, startRadius: 12, endRadius: size * 0.78))
                .frame(width: size * 1.55, height: size * 0.76)
                .scaleEffect(animated ? (1.0 + 0.08 * sin(phase * 1.15)) : 1.0)
            Canvas { ctx, canvasSize in
                let w = canvasSize.width, h = canvasSize.height, midY = h * 0.54, maxAmp = h * 0.36, samples = Self.sampleCount
                func sampleEnergy(_ s: Int, _ t: Double) -> Double {
                    let pos = t * Double(curve.count - 1), i0 = min(curve.count - 1, max(0, Int(floor(pos)))), i1 = min(curve.count - 1, i0 + 1)
                    let f = pos - Double(i0), smoothF = f * f * (3 - 2 * f)
                    return Self.sampleEnvelopes[s] * (0.14 + 0.86 * (curve[i0] * (1 - smoothF) + curve[i1] * smoothF)) * (animated ? (0.88 + 0.14 * sin(phase * 1.35 + t * 5.2)) : 1.0)
                }
                ctx.stroke(Path { $0.addLines([CGPoint(x: w * 0.06, y: midY), CGPoint(x: w * 0.94, y: midY)]) },
                           with: .linearGradient(Gradient(colors: [.clear, accent.opacity(isDark ? 0.28 : 0.18), .clear]), startPoint: CGPoint(x: w * 0.06, y: midY), endPoint: CGPoint(x: w * 0.94, y: midY)), lineWidth: 0.9)
                let layers: [(scale: Double, phase: Double, speed: Double, fillTop: Color, fillBottom: Color, stroke: Color, width: CGFloat)] = [
                    (0.72, 1.35, -1.15, accentBright.opacity(isDark ? 0.22 : 0.14), .clear, accentBright.opacity(isDark ? 0.36 : 0.26), 1.4),
                    (0.88, -0.75, 1.55, teal.opacity(isDark ? 0.24 : 0.15), .clear, teal.opacity(isDark ? 0.45 : 0.34), 1.6),
                    (1.00, 0.00, 1.95, accent.opacity(isDark ? 0.42 : 0.25), accent.opacity(0.02), accent, 2.6)
                ]
                for layer in layers {
                    var upperPts: [CGPoint] = [], lowerPts: [CGPoint] = []
                    upperPts.reserveCapacity(samples + 1)
                    lowerPts.reserveCapacity(samples + 1)
                    let travel = animated ? phase * layer.speed : 0.0
                    for s in 0...samples {
                        let t = Double(s) / Double(samples), x = w * (0.04 + 0.92 * t)
                        let amp = maxAmp * layer.scale * sampleEnergy(s, t) * (0.72 + 0.28 * sin(t * .pi * 5.0 + layer.phase + travel))
                        upperPts.append(CGPoint(x: x, y: midY - amp))
                        lowerPts.append(CGPoint(x: x, y: midY + amp * 0.54))
                    }
                    let upper = Path { $0.addLines(upperPts) }, lower = Path { $0.addLines(lowerPts) }
                    var ribbon = upper
                    ribbon.addLines(lowerPts.reversed())
                    ribbon.closeSubpath()
                    ctx.fill(ribbon, with: .linearGradient(Gradient(colors: [layer.fillTop, layer.fillBottom, layer.fillTop.opacity(0.35)]), startPoint: CGPoint(x: w / 2, y: midY - maxAmp), endPoint: CGPoint(x: w / 2, y: midY + maxAmp * 0.56)))
                    ctx.stroke(upper, with: .linearGradient(Gradient(colors: [layer.stroke.opacity(0.15), layer.stroke, accentBright.opacity(layer.scale == 1.0 ? 0.85 : 0.35), layer.stroke, layer.stroke.opacity(0.15)]), startPoint: CGPoint(x: w * 0.04, y: midY), endPoint: CGPoint(x: w * 0.96, y: midY)), style: StrokeStyle(lineWidth: layer.width, lineCap: .round, lineJoin: .round))
                    ctx.stroke(lower, with: .color(layer.stroke.opacity(0.28)), style: StrokeStyle(lineWidth: max(1.0, layer.width * 0.55), lineCap: .round, lineJoin: .round))
                }
                let barCount = 21, barSpacing = (w * 0.78) / CGFloat(barCount - 1)
                for i in 0..<barCount {
                    let t = Double(i) / Double(barCount - 1), e = sampleEnergy(min(samples, Int((t * Double(samples)).rounded())), t)
                    let barH = max(4.0, maxAmp * 0.92 * e * (animated ? (0.82 + 0.24 * sin(phase * 2.4 - Double(i) * 0.42)) : 1.0))
                    let x = w * 0.11 + CGFloat(i) * barSpacing
                    let color = e > 0.78 ? accentBright.opacity(isDark ? 0.94 : 0.88) : accent.opacity(isDark ? (0.35 + 0.55 * e) : (0.24 + 0.60 * e))
                    ctx.fill(Path(roundedRect: CGRect(x: x - 1.6, y: midY - barH * 0.68, width: 3.2, height: barH), cornerRadius: 1.6), with: .color(color))
                }
            }
            .frame(maxWidth: .infinity).frame(height: size * 0.86)
            if let badgeText, !badgeText.isEmpty {
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        if !deviceShares.isEmpty {
                            HStack(spacing: -2.5) {
                                ForEach(Array(deviceShares.prefix(4).enumerated()), id: \.offset) { _, seg in
                                    Circle().fill(seg.color).frame(width: 7, height: 7).overlay(Circle().strokeBorder(Palette.surface, lineWidth: 1))
                                }
                            }
                        } else {
                            Image(systemName: "waveform").font(.system(size: 10, weight: .bold)).foregroundStyle(accent)
                                .symbolEffect(.variableColor.iterative.reversing, options: .repeating, isActive: animated && !reduceMotion && scenePhase == .active)
                        }
                        Text(badgeText).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(.primary)
                        if let subBadgeText, !subBadgeText.isEmpty {
                            Text("· \(subBadgeText)").font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 5.5)
                    .background(Color.white.opacity(isDark ? 0.08 : 0.86), in: Capsule())
                    .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.6))
                }
                .frame(height: size).padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity).frame(height: size).accessibilityHidden(true)
    }
}

// MARK: - Ambient 24-Hour Radial Halo Ring & Progress Controls

struct AmbientAcousticHalo: View {
    let hours: [Double]
    var tint: Color = Palette.accent
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseR = min(size.width, size.height) * 0.39, maxVal = max(hours.max() ?? 1, 1)
            context.stroke(Path(ellipseIn: CGRect(x: center.x - baseR, y: center.y - baseR, width: baseR * 2, height: baseR * 2)), with: .color(scheme == .dark ? .white.opacity(0.08) : .black.opacity(0.06)), lineWidth: 0.75)
            let r0 = baseR + 4.0, maxLen = min(20.0, max(4.0, min(size.width, size.height) * 0.5 - r0 - 2.0))
            for i in 0..<48 {
                let hrFloat = Double(i) / 2.0, h0 = Int(hrFloat) % 24, h1 = (h0 + 1) % 24, frac = hrFloat - floor(hrFloat)
                let val = (hours.indices.contains(h0) ? hours[h0] : 0) * (1 - frac) + (hours.indices.contains(h1) ? hours[h1] : 0) * frac
                let ratio = val / maxVal, rad = (Double(i) / 48.0) * (.pi * 2.0) - .pi / 2.0, r1 = r0 + 3.5 + ratio * (maxLen - 3.5)
                let p = Path { $0.addLines([CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0), CGPoint(x: center.x + cos(rad) * r1, y: center.y + sin(rad) * r1)]) }
                context.stroke(p, with: .color(tint.opacity(ratio > 0.05 ? (0.16 + 0.56 * ratio) : 0.06)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct AcousticProgressBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 5
    var trackColor: Color = Palette.innerWell
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appThemeColor) private var themeColor

    var body: some View {
        let _ = themeColor
        let clamped = min(max(fraction, 0), 1)
        AnimatableProgressCanvas(fraction: clamped, color: color, trackColor: trackColor)
            .frame(height: height)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: clamped)
            .accessibilityHidden(true)
    }
}

private struct AnimatableProgressCanvas: View, Animatable {
    var fraction: Double
    let color, trackColor: Color
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let r = size.height / 2
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(trackColor))
            guard fraction > 0.001 else { return }
            let fillW = min(size.width, max(size.height, size.width * fraction))
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: fillW, height: size.height), cornerRadius: r),
                     with: .linearGradient(Gradient(colors: [color.opacity(0.75), color]), startPoint: CGPoint(x: 0, y: r), endPoint: CGPoint(x: fillW, y: r)))
        }
    }
}

struct TactileSegmentedBar<Option: Hashable & Identifiable>: View {
    let title: String
    let options: [Option]
    @Binding var selection: Option
    var usesGlass = false
    var compactHeight = false
    let accessibilityId: String
    let label: (Option) -> String
    let optionId: (Option) -> String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let animatedSelection = Binding<Option>(
            get: { selection },
            set: { newValue in
                guard newValue != selection else { return }
                TactileEngine.shared.faderDetent()
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.24, extraBounce: 0.0)) { selection = newValue }
            }
        )
        Picker(title, selection: animatedSelection) {
            ForEach(options) { Text(label($0)).tag($0).accessibilityIdentifier(optionId($0)) }
        }
        .pickerStyle(.segmented).controlSize(compactHeight ? .small : .regular)
        .frame(minHeight: usesGlass ? nil : 44).accessibilityIdentifier(accessibilityId)
    }
}

struct TactileCardPressStyle: ButtonStyle {
    let reduceMotion: Bool
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : (configuration.isPressed ? Motion.tactilePress : Motion.tactileRelease), value: configuration.isPressed)
    }
}

// MARK: - Luminous Multi-Scale Listening Trend Chart

enum TrendGranularity: String, CaseIterable, Identifiable {
    case day = "日", week = "周", month = "月", year = "年"
    var id: Self { self }
    var localizedLabel: String {
        switch self {
        case .day: L10n.tr("chart.unit.day")
        case .week: L10n.tr("chart.unit.week")
        case .month: L10n.tr("chart.unit.month")
        case .year: L10n.tr("chart.unit.year")
        }
    }
    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
    var pageSize: Int { self == .day ? 14 : (self == .year ? 8 : 12) }
    var buttonStep: Int { self == .day ? 7 : (self == .week ? 4 : 1) }

    func zoomedIn() -> TrendGranularity {
        switch self {
        case .year: .month
        case .month: .week
        case .week, .day: .day
        }
    }
    func zoomedOut() -> TrendGranularity {
        switch self {
        case .day: .week
        case .week: .month
        case .month, .year: .year
        }
    }
}

struct OperableTrendChart: View {
    let report: ListeningReport
    let duration: (Double) -> String
    var title: String = L10n.tr("chart.trend_title")
    var compact: Bool = false
    var fillsHeight: Bool = false
    var accessibilityPrefix: String = "trend"
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @State private var chosenUnit: TrendGranularity?
    @State private var showRollingAvg = false
    @State private var scrollIndex: CGFloat?
    @State private var programmaticTarget: CGFloat?
    @State private var programmaticTrigger = 0
    @State private var scrubbedIndex: Int?
    @State private var isDragging = false
    @State private var animatedYMax = 1.0
    @State private var morphPhase: CGFloat = 0
    @State private var morphCache = TrendMorphCache()
    @Namespace private var unitPillNS
    private var plotHeight: CGFloat {
        verticalSizeClass == .compact ? (compact ? 132 : 148) : ((horizontalSizeClass == .regular && verticalSizeClass == .regular) ? (compact ? 196 : 254) : (compact ? 182 : 220))
    }
    private var unit: TrendGranularity {
        chosenUnit ?? (report.days.count <= 14 ? .day : (report.days.count <= 90 ? .week : .month))
    }

    private func totalCount(for targetUnit: TrendGranularity, periods: [ListeningPeriod]) -> Int { targetUnit == .day ? report.days.count : periods.count }
    private func itemDate(at i: Int, periods: [ListeningPeriod]) -> Date { unit == .day ? report.days[i].date : periods[i].date }
    private func itemSeconds(at i: Int, periods: [ListeningPeriod]) -> Double { unit == .day ? report.days[i].seconds : periods[i].seconds }

    private func resolveScrollIndex(for targetUnit: TrendGranularity, periods: [ListeningPeriod], anchorDate: Date? = nil) -> CGFloat {
        let total = totalCount(for: targetUnit, periods: periods), visible = max(1, min(total, targetUnit.pageSize)), maxScroll = max(0, total - visible)
        guard maxScroll > 0 else { return 0 }
        if let anchorDate {
            let idx = (targetUnit == .day ? report.days.lastIndex(where: { $0.date <= anchorDate }) : periods.lastIndex(where: { $0.date <= anchorDate })) ?? max(0, total - 1)
            return CGFloat(max(0, min(maxScroll, idx - visible / 2)))
        }
        let lastActive = targetUnit == .day ? report.days.lastIndex(where: { $0.seconds > 0 }) : periods.lastIndex(where: { $0.seconds > 0 })
        return CGFloat(lastActive.map { max(0, min(maxScroll, $0 - visible + 1)) } ?? maxScroll)
    }

    private func switchUnit(to target: TrendGranularity, currentPeriods: [ListeningPeriod], currentScroll: CGFloat, defaultScroll: CGFloat, focusedIdx: Int?) {
        guard unit != target else { return }
        let anchorDate: Date? = (scrubbedIndex != nil || abs(currentScroll - defaultScroll) > 0.55)
            ? focusedIdx.flatMap { ($0 >= 0 && $0 < totalCount(for: unit, periods: currentPeriods)) ? itemDate(at: $0, periods: currentPeriods) : nil }
            : nil
        let targetPeriods = target == .day ? [] : report.periods(target.component)
        let nextScroll = resolveScrollIndex(for: target, periods: targetPeriods, anchorDate: anchorDate)
        withAnimation(reduceMotion ? nil : Motion.snappy) { chosenUnit = target }
        scrollIndex = nextScroll
        programmaticTarget = nil
        scrubbedIndex = nil
        isDragging = false
    }

    private func stepScroll(by delta: Int, current: CGFloat, maxScroll: Int) {
        guard maxScroll > 0 else { return }
        let base: CGFloat = (programmaticTarget.flatMap { prev in
            abs(prev - current) > 0.05 && ((delta < 0 && prev < current) || (delta > 0 && prev > current)) ? round(prev) : nil
        }) ?? round(current)
        let target = min(max(0, base + CGFloat(delta)), CGFloat(maxScroll))
        guard abs(target - current) > 0.01 else { return }
        scrubbedIndex = nil
        isDragging = false
        if reduceMotion { scrollIndex = target }
        programmaticTarget = target
        programmaticTrigger += 1
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let periods = unit == .day ? [] : report.periods(unit.component)
        let totalItems = totalCount(for: unit, periods: periods), visibleCount = max(1, min(totalItems, unit.pageSize)), maxScroll = max(0, totalItems - visibleCount)
        let defaultScroll = resolveScrollIndex(for: unit, periods: periods)
        let currentScroll = scrollIndex ?? defaultScroll
        let winStart = totalItems > 0 ? max(0, min(maxScroll, Int(round(currentScroll)))) : 0
        let winEnd = totalItems > 0 ? max(winStart, min(totalItems - 1, winStart + visibleCount - 1)) : -1
        let activeIdx = scrubbedIndex.flatMap { ($0 >= 0 && $0 < totalItems) ? $0 : nil }
        let focusedIdx = activeIdx ?? (totalItems > 0 && winEnd >= winStart ? (stride(from: winEnd, through: winStart, by: -1).first { itemSeconds(at: $0, periods: periods) > 0 } ?? winEnd) : nil)
        let windowStats: (avg: Double, targetYMax: Double) = {
            guard totalItems > 0, winEnd >= winStart else { return (0, 1.0) }
            let activeSecs = (winStart...winEnd).map { itemSeconds(at: $0, periods: periods) }.filter { $0 > 0 }
            let avg = activeSecs.isEmpty ? 0 : activeSecs.reduce(0, +) / Double(activeSecs.count)
            let lo = max(0, min(totalItems - 1, Int(floor(currentScroll)))), hi = max(lo, min(totalItems - 1, Int(ceil(currentScroll)) + visibleCount - 1))
            let maxBar = (lo...hi).map { itemSeconds(at: $0, periods: periods) / 3600.0 }.max() ?? 0
            let maxMA = (showRollingAvg && unit == .day)
                ? (lo...hi).compactMap { report.insights.rollingAverage.indices.contains($0) ? report.insights.rollingAverage[$0] / 3600.0 : nil }.max() ?? 0
                : 0
            let padded = max(maxBar, maxMA, 0.5) * 1.15
            return (avg, padded >= 10 ? ceil(padded / 2.0) * 2.0 : max(1.0, ceil(padded * 2.0) / 2.0))
        }()
        let canGoEarlier = maxScroll > 0 && currentScroll > 0.08, canGoLater = maxScroll > 0 && currentScroll < CGFloat(maxScroll) - 0.08
        let reportToken = "\(Int(report.days.first?.date.timeIntervalSince1970 ?? 0))-\(Int(report.days.last?.date.timeIntervalSince1970 ?? 0))-\(report.days.count)-\(Int(report.seconds.rounded()))"
        let resetToken = "\(unit.rawValue)-\(totalItems)-\(reportToken)"
        let selectUnit: (TrendGranularity) -> Void = { g in
            guard unit != g else { return }
            TactileEngine.shared.faderDetent()
            switchUnit(to: g, currentPeriods: periods, currentScroll: currentScroll, defaultScroll: defaultScroll, focusedIdx: focusedIdx)
        }
        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            AccessibleHStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline.weight(.semibold)).tracking(-0.2).accessibilityAddTraits(.isHeader)
                    let hasAvg = windowStats.avg > 0
                    Text(hasAvg ? L10n.fmt("chart.window_avg_fmt", L10n.compactLoupeDuration(windowStats.avg)) : " ")
                        .font(.caption).monospacedDigit().foregroundStyle(Palette.muted)
                        .contentTransition(.numericText()).animation(reduceMotion ? nil : Motion.snappy, value: windowStats.avg)
                        .opacity(hasAvg ? 1 : 0).accessibilityHidden(!hasAvg)
                }
                if typeSize.isAccessibilitySize {
                    Picker(title, selection: Binding(get: { unit }, set: selectUnit)) {
                        ForEach(TrendGranularity.allCases) { Text($0.localizedLabel).tag($0) }
                    }
                    .pickerStyle(.menu).tint(.primary).frame(minHeight: 44).accessibilityIdentifier("\(accessibilityPrefix)-granularity")
                } else {
                    Spacer(minLength: 4)
                    HStack(spacing: 2) {
                        ForEach(TrendGranularity.allCases) { g in
                            let on = unit == g
                            Button { selectUnit(g) } label: {
                                Text(g.localizedLabel).font(.caption.weight(on ? .semibold : .medium))
                                    .foregroundStyle(on ? Color.primary : Palette.muted).frame(minWidth: 44, minHeight: 44)
                                    .background {
                                        if on {
                                            Capsule().fill(scheme == .dark ? Color.white.opacity(0.16) : Palette.surface)
                                                .overlay { Capsule().strokeBorder(scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.05), lineWidth: 0.5) }
                                                .shadow(color: .black.opacity(scheme == .dark ? 0.28 : 0.09), radius: 3.5, x: 0, y: 1.5)
                                                .matchedGeometryEffect(id: "trend-unit-pill", in: unitPillNS)
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain).hoverEffect(.highlight)
                            .accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("\(accessibilityPrefix)-unit-\(g.rawValue)")
                        }
                    }
                    .padding(3)
                    .background { Capsule().fill(Palette.innerWell).overlay { Capsule().strokeBorder(scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.04), lineWidth: 0.5) } }
                }
            }
            if let focusedIdx, totalItems > 0 {
                let itemSec = itemSeconds(at: focusedIdx, periods: periods), itemDt = itemDate(at: focusedIdx, periods: periods)
                AccessibleHStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Group {
                            if itemSec > 0 {
                                MetricDurationText(seconds: itemSec, style: .display)
                            } else {
                                Text(L10n.tr("common.no_playback")).font(.system(size: 28, weight: .bold, design: .rounded)).tracking(-0.6)
                                    .foregroundStyle(Palette.muted).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.75)
                            }
                        }
                        .accessibilityIdentifier("\(accessibilityPrefix)-readout")
                        AccessibleHStack(spacing: 5, vSpacing: 3) {
                            Text(periodHeading(itemDt)).font(.caption.weight(.medium)).foregroundStyle(.primary).monospacedDigit()
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1).contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: itemDt).accessibilityIdentifier("\(accessibilityPrefix)-heading")
                            if winEnd >= winStart, activeIdx == nil {
                                let span = windowSpan(itemDate(at: winStart, periods: periods), itemDate(at: winEnd, periods: periods))
                                Text(typeSize.isAccessibilitySize ? span : "· \(span)").font(.caption).foregroundStyle(Palette.subtleInk)
                                    .monospacedDigit().lineLimit(typeSize.isAccessibilitySize ? nil : 1).accessibilityIdentifier("\(accessibilityPrefix)-span")
                            }
                        }
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.84)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    HStack(spacing: 2) {
                        CircleNavArrowButton(systemName: "chevron.left", label: L10n.tr("chart.earlier"), enabled: canGoEarlier, accessibilityId: "\(accessibilityPrefix)-page-earlier") {
                            stepScroll(by: -unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        }
                        CircleNavArrowButton(systemName: "chevron.right", label: L10n.tr("chart.later"), enabled: canGoLater, accessibilityId: "\(accessibilityPrefix)-page-later") {
                            stepScroll(by: unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        }
                    }
                }
            }
            if totalItems > 0 && !typeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    continuousHealthPlot(periods: periods, totalItems: totalItems, visibleCount: visibleCount, currentScroll: currentScroll, activeIdx: activeIdx, focusedIdx: focusedIdx, resetToken: resetToken)
                        .frame(height: plotHeight)
                        .studioAudioGraph(lazy: {
                            let range = winStart...max(winStart, winEnd)
                            let pts = range.compactMap { i -> StudioAudioGraphPoint? in (i >= 0 && i < totalItems) ? StudioAudioGraphPoint(label: periodHeading(itemDate(at: i, periods: periods)), value: itemSeconds(at: i, periods: periods) / 60.0) : nil }
                            let maPts: [StudioAudioGraphPoint] = (showRollingAvg && unit == .day)
                                ? range.compactMap { i in (i >= 0 && i < totalItems && report.insights.rollingAverage.indices.contains(i)) ? StudioAudioGraphPoint(label: periodHeading(itemDate(at: i, periods: periods)), value: report.insights.rollingAverage[i] / 60.0) : nil }
                                : []
                            return .duration(StudioDurationSeriesAudioGraph(
                                title: title, summary: windowStats.avg > 0 ? L10n.fmt("chart.window_avg_fmt", duration(windowStats.avg)) : nil,
                                xAxisTitle: unit.localizedLabel, seriesName: L10n.tr("lens.duration"), points: pts,
                                secondarySeriesName: maPts.isEmpty ? nil : L10n.tr("chart.ma7"), secondaryPoints: maPts, isContinuous: false
                            ))
                        })
                        .accessibilityIdentifier("\(accessibilityPrefix)-plot")
                        .accessibilityAdjustableAction { dir in
                            if let step: Int = dir == .decrement ? (canGoEarlier ? -unit.buttonStep : nil) : (dir == .increment ? (canGoLater ? unit.buttonStep : nil) : nil) {
                                TactileEngine.shared.faderDetent()
                                stepScroll(by: step, current: currentScroll, maxScroll: maxScroll)
                            }
                        }
                        .simultaneousGesture(MagnifyGesture().onEnded { val in
                            let target: TrendGranularity? = val.magnification > 1.22 ? unit.zoomedIn() : (val.magnification < 0.80 ? unit.zoomedOut() : nil)
                            if let target, target != unit {
                                TactileEngine.shared.lockConfirm()
                                switchUnit(to: target, currentPeriods: periods, currentScroll: currentScroll, defaultScroll: defaultScroll, focusedIdx: focusedIdx)
                            }
                        })
                    if !compact {
                        let showsMA = unit == .day
                        HStack {
                            Spacer()
                            Button {
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : Motion.fluid) { showRollingAvg.toggle() }
                            } label: {
                                HStack(spacing: 5) {
                                    Circle().fill(showRollingAvg ? Palette.amber : Palette.subtleInk).frame(width: 6, height: 6)
                                    Text(L10n.tr("chart.ma7")).font(.caption2.weight(.semibold)).foregroundStyle(showRollingAvg ? Color.primary : Palette.muted)
                                }
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(showRollingAvg ? Palette.amber.opacity(0.14) : Palette.innerWell, in: Capsule())
                                .frame(minHeight: 36).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).opacity(showsMA ? 1 : 0).allowsHitTesting(showsMA).accessibilityHidden(!showsMA)
                            .animation(reduceMotion ? nil : Motion.snappy, value: showsMA).accessibilityIdentifier("\(accessibilityPrefix)-ma-toggle")
                        }
                    }
                }
            } else if totalItems > 0 && winEnd >= winStart {
                VStack(spacing: 8) {
                    ForEach(Array(stride(from: winEnd, through: max(winStart, winEnd - 4), by: -1)), id: \.self) { idx in
                        HStack {
                            Text(periodHeading(itemDate(at: idx, periods: periods))).font(.subheadline)
                            Spacer()
                            Text(duration(itemSeconds(at: idx, periods: periods))).font(.subheadline.weight(.semibold)).monospacedDigit()
                        }
                        EditorialRule()
                    }
                }
            }
        }
        .onAppear {
            animatedYMax = windowStats.targetYMax
            morphCache.committedToken = resetToken
        }
        .onChange(of: windowStats.targetYMax) { _, newYMax in
            withAnimation(reduceMotion ? nil : .spring(duration: 0.36, bounce: 0.0)) { animatedYMax = newYMax }
        }
        .onChange(of: reportToken) { _, _ in
            if let forced = chosenUnit, forced != .day, report.periods(forced.component).count < 2, report.days.count > report.periods(forced.component).count { chosenUnit = nil }
            let nextUnit = unit, nextDefault = resolveScrollIndex(for: nextUnit, periods: nextUnit == .day ? [] : report.periods(nextUnit.component))
            scrollIndex = nextDefault
            programmaticTarget = nextDefault
            programmaticTrigger += 1
            scrubbedIndex = nil
            isDragging = false
        }
        .onChange(of: resetToken) { oldToken, newToken in
            guard oldToken != newToken else { return }
            let captured = morphCache.bars
            morphCache.committedToken = newToken
            guard !captured.isEmpty, !reduceMotion else {
                morphCache.reset(to: morphPhase)
                return
            }
            morphCache.begin(from: captured)
            withAnimation(.spring(duration: 0.44, bounce: 0.0)) { morphPhase = morphCache.target }
        }
    }

    private func continuousHealthPlot(
        periods: [ListeningPeriod], totalItems: Int, visibleCount: Int, currentScroll: CGFloat,
        activeIdx: Int?, focusedIdx: Int?, resetToken: String
    ) -> some View {
        let yAxisWidth: CGFloat = 52, xAxisHeight: CGFloat = 22, topPad: CGFloat = 10
        return GeometryReader { geo in
            let plotWidth = max(1, geo.size.width - yAxisWidth), barStep = plotWidth / CGFloat(visibleCount)
            ZStack(alignment: .topLeading) {
                ContinuousTrendPlotCanvas(
                    yMaxHours: animatedYMax, morphPhase: morphPhase, scrollOffset: currentScroll,
                    yAxisWidth: yAxisWidth, xAxisHeight: xAxisHeight, topPad: topPad,
                    resetToken: resetToken, reduceMotion: reduceMotion, showRollingAvg: showRollingAvg && unit == .day,
                    morphCache: morphCache, visibleCount: visibleCount, totalItems: totalItems,
                    unit: unit, days: report.days, periods: periods, rollingAverage: report.insights.rollingAverage,
                    activeIdx: activeIdx, focusedIdx: focusedIdx, calendar: calendar, themeColor: themeColor,
                    tickLabel: { axisTickLabel($0, includeYear: $1) }
                )
                .allowsHitTesting(false)
                if isDragging, let idx = activeIdx, idx >= 0 && idx < totalItems {
                    StudioChartLoupe(x: yAxisWidth + (CGFloat(idx) + 0.5 - currentScroll) * barStep, minX: yAxisWidth + 62, maxX: geo.size.width - 62, y: max(18, topPad + 10)) {
                        HStack(spacing: 6) {
                            Text(axisTickLabel(itemDate(at: idx, periods: periods), includeYear: false)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
                            Text(L10n.compactLoupeDuration(itemSeconds(at: idx, periods: periods))).font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.primary)
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                }
                ContinuousTimelineScrollSurface(
                    itemCount: totalItems, visibleCount: visibleCount, programmaticTrigger: programmaticTrigger,
                    resetToken: resetToken, initialScrollIndex: currentScroll, programmaticTargetIndex: programmaticTarget, reduceMotion: reduceMotion,
                    onScrollOffsetChanged: { scrollIndex = $0 },
                    onBeginUserScroll: {
                        if scrubbedIndex != nil || isDragging {
                            scrubbedIndex = nil
                            isDragging = false
                        }
                    },
                    onTapBar: { idx in
                        guard idx >= 0 && idx < totalItems else { return }
                        if scrubbedIndex != idx { TactileEngine.shared.faderDetent() }
                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                            isDragging = false
                            scrubbedIndex = idx
                        }
                    },
                    onScrubChanged: { idx, began in
                        guard idx >= 0 && idx < totalItems else { return }
                        if began {
                            TactileEngine.shared.faderDetent(accent: true)
                        } else if scrubbedIndex != idx {
                            let norm = Float(min(max(itemSeconds(at: idx, periods: periods) / max(animatedYMax * 3600.0, 1.0), 0.18), 1.0))
                            TactileEngine.shared.dialTick(intensityNormalized: norm, decibels: (unit == .day && report.days.indices.contains(idx)) ? report.days[idx].decibels : nil)
                        }
                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                            isDragging = true
                            scrubbedIndex = idx
                        }
                    },
                    onScrubEnded: { withAnimation(reduceMotion ? nil : Motion.fluid) { isDragging = false } }
                )
                .frame(width: plotWidth, height: geo.size.height).offset(x: yAxisWidth)
            }
        }
    }

    private func axisTickLabel(_ date: Date, includeYear: Bool) -> String {
        switch unit {
        case .day, .week: "\(calendar.component(.month, from: date))/\(calendar.component(.day, from: date))"
        case .month: includeYear ? "\(String(format: "%02d", calendar.component(.year, from: date) % 100))/\(L10n.monthShort(date))" : L10n.monthShort(date)
        case .year: "\(calendar.component(.year, from: date))"
        }
    }

    private func periodHeading(_ date: Date) -> String {
        switch unit {
        case .day: L10n.dateYMDWeekday(date)
        case .week: L10n.intervalMD(date, calendar.date(byAdding: .day, value: 6, to: date) ?? date)
        case .month: L10n.dateYM(date)
        case .year: L10n.dateYear(date)
        }
    }

    private func windowSpan(_ start: Date, _ end: Date) -> String {
        if start == end { return periodHeading(start) }
        switch unit {
        case .year: return "\(calendar.component(.year, from: start))–\(calendar.component(.year, from: end))"
        case .month: return L10n.intervalYMAbbr(start, end)
        default: return calendar.component(.year, from: start) == calendar.component(.year, from: end) ? L10n.intervalMAbbrD(start, end) : L10n.intervalYMAbbrD(start, end)
        }
    }
}

// MARK: - Precision 24-Hour Capsule Bar Chart

struct OperableHourlyChart: View {
    let hours: [Double]
    let duration: (Double) -> String
    var title: String = L10n.tr("chart.hourly_title")
    var fillsHeight: Bool = false
    var fixedCeilingSeconds: Double? = nil
    var currentHour: Int? = nil
    var externalFocusedHour: Binding<Int?>? = nil
    var animateReveal: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @State private var localFocusedHour: Int?
    @State private var isScrubbing = false
    @State private var revealProgress = 0.0
    private static let niceCeilings: [Double] = [
        600, 1200, 1800, 3600, 7200, 10800, 14400, 21600, 28800, 36000,
        43200, 57600, 72000, 86400, 108000, 144000, 216000, 288000, 360000, 540000, 720000
    ]
    private var focusedHour: Int? {
        get { externalFocusedHour?.wrappedValue ?? localFocusedHour }
        nonmutating set { if let externalFocusedHour { externalFocusedHour.wrappedValue = newValue } else { localFocusedHour = newValue } }
    }
    private var plotHeight: CGFloat { verticalSizeClass == .compact ? 108 : ((horizontalSizeClass == .regular && verticalSizeClass == .regular) ? 148 : 126) }
    private var peakHour: Int { hours.indices.max(by: { hours[$0] < hours[$1] }) ?? 0 }
    private var totalSeconds: Double { hours.reduce(0, +) }
    private var ceilingSeconds: Double {
        if let fixed = fixedCeilingSeconds, fixed > 0 { return fixed }
        let rawMax = hours.max() ?? 0
        guard rawMax > 0 else { return 3600 }
        let target = rawMax * 1.06
        return Self.niceCeilings.first { $0 >= target } ?? ceil(target / 72000.0) * 72000.0
    }

    private func resetFocus() {
        guard focusedHour != nil else { return }
        TactileEngine.shared.faderDetent()
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            focusedHour = nil
            isScrubbing = false
        }
    }

    private func selectHour(_ hour: Int, allowToggleOff: Bool) {
        if allowToggleOff && focusedHour == hour {
            resetFocus()
            return
        }
        guard focusedHour != hour else { return }
        let sec = hours.indices.contains(hour) ? hours[hour] : 0
        TactileEngine.shared.dialTick(intensityNormalized: Float(min(max(sec / max(ceilingSeconds, 1), 0.22), 1.0)))
        withAnimation(reduceMotion ? nil : Motion.snappy) { focusedHour = hour }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let activeHour = focusedHour ?? peakHour
        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            Text(title).font(.headline.weight(.semibold)).tracking(-0.2)
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                .contentShape(Rectangle()).onTapGesture { resetFocus() }
            HourlyReadoutHeader(hours: hours, peakHour: peakHour, totalSeconds: totalSeconds, focusedHour: focusedHour)
                .contentShape(Rectangle()).onTapGesture { resetFocus() }
            if fillsHeight { Spacer(minLength: 0) }
            if !typeSize.isAccessibilitySize {
                let topLabel = L10n.compactLoupeDuration(ceilingSeconds), midLabel = L10n.compactLoupeDuration(ceilingSeconds * 0.5)
                GeometryReader { geo in
                    let m = HourlyBarLayout.metrics(for: geo.size)
                    ZStack(alignment: .topLeading) {
                        Canvas { drawDayPlotGridAndAxes(context: $0, size: $1, plotRect: HourlyBarLayout.metrics(for: $1).plotRect, yTopLabel: topLabel, yMidLabel: midLabel, scheme: scheme) }
                        HourlyBarPlotCanvas(
                            hours: hours, ceilingSeconds: ceilingSeconds, peakHour: peakHour, selectedHour: focusedHour,
                            isScrubbing: isScrubbing, isDark: scheme == .dark, accent: Palette.accent, accentBright: Palette.accentBright, accentDeep: Palette.accentDeep,
                            revealProgress: (reduceMotion || !animateReveal) ? 1.0 : revealProgress, focusProgress: focusedHour != nil ? 1.0 : 0.0
                        )
                        .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: focusedHour != nil)
                        if isScrubbing, let hr = focusedHour {
                            let sec = hours.indices.contains(hr) ? hours[hr] : 0
                            StudioChartLoupe(x: m.barCenterX(for: hr), minX: 64, maxX: m.plotW - 64, y: max(14, m.plotTop + 10), horizontalPadding: 10, verticalPadding: 5) {
                                HStack(spacing: 6) {
                                    Text(String(format: "%02d:00–%02d:00", hr, hr + 1)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
                                    Text(sec > 0 ? L10n.compactLoupeDuration(sec) : "—").font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(sec > 0 ? Color.primary : Palette.muted)
                                }
                            }
                        }
                        TapAndScrubGestureOverlay(
                            mode: .horizontalPan(ratio: 1.25),
                            onTap: { pt, size in
                                if let hr = HourlyBarLayout.hour(at: pt, in: size) {
                                    isScrubbing = false
                                    selectHour(hr, allowToggleOff: true)
                                } else { resetFocus() }
                            },
                            onScrubChanged: { pt, size, _ in
                                guard let hr = HourlyBarLayout.hour(at: pt, in: size, clampToGrid: true) else { return }
                                isScrubbing = true
                                selectHour(hr, allowToggleOff: false)
                            },
                            onScrubEnded: { if isScrubbing { withAnimation(reduceMotion ? nil : Motion.snappy) { isScrubbing = false } } }
                        )
                    }
                }
                .frame(height: plotHeight)
                .task {
                    guard revealProgress < 0.999 else { return }
                    if reduceMotion || !animateReveal {
                        revealProgress = 1.0
                        return
                    }
                    try? await Task.sleep(for: .milliseconds(60))
                    guard !Task.isCancelled else { return }
                    withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 0.72)) { revealProgress = 1.0 }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel(title)
                .accessibilityValue(totalSeconds > 0 ? "\(String(format: "%02d:00–%02d:00", activeHour, activeHour + 1)), \(duration(hours.indices.contains(activeHour) ? hours[activeHour] : 0))" : L10n.tr("chart.hourly_no_data"))
                .studioAudioGraph(lazy: {
                    .duration(StudioDurationSeriesAudioGraph(
                        title: title, summary: totalSeconds > 0 ? L10n.fmt("chart.daily_peak_fmt", String(format: "%02d:00–%02d:00", peakHour, peakHour + 1)) : nil,
                        xAxisTitle: L10n.tr("dial.title"), seriesName: L10n.tr("lens.duration"),
                        points: (0..<24).map { StudioAudioGraphPoint(label: String(format: "%02d:00–%02d:00", $0, $0 + 1), value: (hours.indices.contains($0) ? hours[$0] : 0) / 60.0) },
                        isContinuous: false
                    ))
                })
                .accessibilityAdjustableAction { dir in
                    let cur = focusedHour ?? peakHour
                    selectHour(dir == .increment ? (cur + 1) % 24 : (cur + 23) % 24, allowToggleOff: false)
                }
            }
            if fillsHeight { Spacer(minLength: 0) }
        }
    }
}

private struct HourlyReadoutHeader: View {
    let hours: [Double]
    let peakHour: Int
    let totalSeconds: Double
    let focusedHour: Int?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let activeHour = focusedHour ?? peakHour, activeSec = hours.indices.contains(activeHour) ? hours[activeHour] : 0
        AccessibleHStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                if activeSec > 0 {
                    MetricDurationText(seconds: activeSec, style: .bento)
                } else {
                    Text(L10n.tr("chart.hourly_no_data")).font(.system(size: 24, weight: .bold, design: .rounded)).tracking(-0.45)
                        .foregroundStyle(Palette.muted).lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.75)
                }
                Text(focusedHour != nil ? String(format: "%02d:00–%02d:00", activeHour, activeHour + 1) : (totalSeconds > 0 ? L10n.fmt("chart.daily_peak_fmt", String(format: "%02d:00–%02d:00", peakHour, peakHour + 1)) : "00:00–24:00"))
                    .font(.caption.weight(.medium)).foregroundStyle(focusedHour != nil ? Palette.accentInk : Palette.muted).monospacedDigit()
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
            Text(L10n.fmt("chart.day_share_fmt", L10n.sharePercent(totalSeconds > 0 ? activeSec / totalSeconds : 0)))
                .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.accentInk)
                .padding(.horizontal, 10).padding(.vertical, 5).background(Palette.accent.opacity(0.11), in: Capsule())
                .opacity(activeSec > 0 ? 1 : 0).accessibilityHidden(activeSec <= 0)
        }
    }
}

private enum HourlyBarLayout {
    struct Metrics {
        let plotW, colStep, barW, plotTop, plotBottom, plotH: CGFloat
        var plotRect: CGRect { CGRect(x: 0, y: plotTop, width: plotW, height: plotH) }
        func barCenterX(for hour: Int) -> CGFloat { (CGFloat(hour) + 0.5) * colStep }
    }

    static func metrics(for size: CGSize) -> Metrics {
        let plotW = max(1, size.width - 48), plotTop: CGFloat = 8, plotBottom = max(plotTop + 1, size.height - 22), colStep = plotW / 24.0
        return Metrics(plotW: plotW, colStep: colStep, barW: max(3.5, min(11.0, colStep * 0.62)), plotTop: plotTop, plotBottom: plotBottom, plotH: max(1, plotBottom - plotTop))
    }

    static func hour(at point: CGPoint, in size: CGSize, clampToGrid: Bool = false) -> Int? {
        let m = metrics(for: size)
        if !clampToGrid {
            guard point.x >= -4, point.x <= m.plotW + 4, point.y >= m.plotTop - 8, point.y <= m.plotBottom + 8 else { return nil }
        }
        return max(0, min(23, Int(floor(min(max(point.x, 0), max(0, m.plotW - 0.01)) / m.colStep))))
    }
}

private struct HourlyBarPlotCanvas: View, Animatable {
    let hours: [Double]
    let ceilingSeconds: Double
    let peakHour: Int
    let selectedHour: Int?
    let isScrubbing, isDark: Bool
    let accent, accentBright, accentDeep: Color
    var revealProgress, focusProgress: Double
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(revealProgress, focusProgress) }
        set {
            revealProgress = newValue.first
            focusProgress = newValue.second
        }
    }

    var body: some View {
        let safeCeiling = max(1.0, ceilingSeconds)
        let heroTop = isDark ? accentBright.mix(with: .white, by: 0.12, in: .perceptual) : accentBright
        let heroMid = isDark ? accentBright : accent, heroBottom = isDark ? accent : accentDeep
        Canvas { context, size in
            let m = HourlyBarLayout.metrics(for: size)
            if let sel = selectedHour, sel >= 0, sel < 24 {
                context.fill(Path(roundedRect: CGRect(x: CGFloat(sel) * m.colStep, y: m.plotTop, width: m.colStep, height: m.plotH), cornerRadius: 4.5), with: .color(accent.opacity((isDark ? 0.14 : 0.085) * focusProgress)))
                let cx = m.barCenterX(for: sel)
                context.stroke(Path { $0.addLines([CGPoint(x: cx, y: m.plotTop), CGPoint(x: cx, y: m.plotBottom)]) }, with: .color(accent.opacity((isScrubbing ? 0.45 : 0.28) * focusProgress)), lineWidth: isScrubbing ? 1.0 : 0.75)
            }
            for h in 0..<24 {
                let sec = hours.indices.contains(h) ? max(0.0, hours[h]) : 0.0
                guard sec > 0 else { continue }
                let easedP = 1.0 - pow(1.0 - min(max((revealProgress - (Double(h) / 24.0) * 0.34) / 0.66, 0.0), 1.0), 3.0)
                guard easedP > 0.01 else { continue }
                let animH = max(2.0, max(4.0, CGFloat(min(1.0, sec / safeCeiling)) * m.plotH) * CGFloat(easedP))
                let cx = m.barCenterX(for: h), rect = CGRect(x: cx - m.barW * 0.5, y: m.plotBottom - animH, width: m.barW, height: animH)
                let topR = min(4.5, m.barW * 0.48, animH * 0.5), bottomR = min(1.2, animH * 0.22)
                let barPath = UnevenRoundedRectangle(topLeadingRadius: topR, bottomLeadingRadius: bottomR, bottomTrailingRadius: bottomR, topTrailingRadius: topR, style: .continuous).path(in: rect)
                let isSelected = selectedHour == h, isHero = selectedHour != nil ? isSelected : (h == peakHour)
                let alpha: Double = selectedHour == nil ? 1.0 : (isSelected ? 1.0 : max(0.26, 1.0 - 0.72 * focusProgress))
                let colors: [Color] = isHero
                    ? [heroTop.opacity(alpha), heroMid.opacity(0.96 * alpha), heroBottom.opacity(0.84 * alpha)]
                    : (isDark ? [accentBright.opacity(0.82 * alpha), accent.opacity(0.54 * alpha)] : [accent.opacity(0.78 * alpha), accentDeep.opacity(0.52 * alpha)])
                context.fill(barPath, with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)))
                if isHero { context.stroke(barPath, with: .color(.white.opacity((isDark ? 0.24 : 0.22) * alpha)), lineWidth: 0.65) }
            }
        }
    }
}

// MARK: - Zero-Latency Axis-Locked Horizontal Plot Scrubber

struct HorizontalPlotScrubber: UIViewRepresentable {
    var allowsTap: Bool = true
    let onChange: (CGFloat) -> Void
    var onTap: ((CGFloat) -> Void)? = nil
    var onEnd: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        if allowsTap {
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
            let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
            press.minimumPressDuration = 0.20
            press.allowableMovement = 8
            press.delegate = context.coordinator
            view.addGestureRecognizer(tap)
            view.addGestureRecognizer(press)
        }
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.panRecognizer = pan
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { context.coordinator.parent = self }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: HorizontalPlotScrubber
        weak var panRecognizer: UIPanGestureRecognizer?
        init(parent: HorizontalPlotScrubber) { self.parent = parent }
        private func cancelAncestorVerticalScroll(from view: UIView?) {
            var cursor = view?.superview
            while let current = cursor {
                if let sv = current as? UIScrollView, sv.panGestureRecognizer.isEnabled {
                    sv.panGestureRecognizer.isEnabled = false
                    sv.panGestureRecognizer.isEnabled = true
                }
                cursor = current.superview
            }
        }
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            (gesture as? UIPanGestureRecognizer).map { isHorizontalPan($0, ratio: 1.28) } ?? true
        }
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            (gesture is UIPanGestureRecognizer && other is UILongPressGestureRecognizer)
                || (gesture is UILongPressGestureRecognizer && other is UIPanGestureRecognizer)
        }
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard gesture === panRecognizer, let sv = other.view as? UIScrollView, other === sv.panGestureRecognizer else { return false }
            return sv.contentSize.height > sv.bounds.height + 1 || sv.alwaysBounceVertical
        }
        @objc func picked(_ gesture: UIGestureRecognizer) {
            if gesture is UITapGestureRecognizer, let onTap = parent.onTap {
                if gesture.state == .recognized { onTap(gesture.location(in: gesture.view).x) }
                return
            }
            switch gesture.state {
            case .began:
                if gesture is UILongPressGestureRecognizer { cancelAncestorVerticalScroll(from: gesture.view) }
                parent.onChange(gesture.location(in: gesture.view).x)
            case .changed: parent.onChange(gesture.location(in: gesture.view).x)
            case .ended:
                parent.onChange(gesture.location(in: gesture.view).x)
                parent.onEnd?()
            case .cancelled, .failed: parent.onEnd?()
            default: break
            }
        }
    }
}

// MARK: - Continuous Bar-by-Bar Scroll Engine & @Animatable Metal Plot Canvas

private struct ContinuousTimelineScrollSurface: UIViewRepresentable {
    let itemCount, visibleCount, programmaticTrigger: Int
    let resetToken: String
    let initialScrollIndex: CGFloat
    let programmaticTargetIndex: CGFloat?
    let reduceMotion: Bool
    let onScrollOffsetChanged: (CGFloat) -> Void
    let onBeginUserScroll: () -> Void
    let onTapBar: (Int) -> Void
    let onScrubChanged: (Int, Bool) -> Void
    let onScrubEnded: () -> Void

    final class TimelineScrollView: UIScrollView {
        var onBoundsWidthChanged: ((CGFloat) -> Void)?
        private var lastWidth: CGFloat = 0
        override func layoutSubviews() {
            super.layoutSubviews()
            if bounds.width > 0, abs(bounds.width - lastWidth) > 0.5 {
                lastWidth = bounds.width
                onBoundsWidthChanged?(bounds.width)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> TimelineScrollView {
        let sv = TimelineScrollView()
        sv.backgroundColor = .clear
        sv.showsHorizontalScrollIndicator = false
        sv.showsVerticalScrollIndicator = false
        sv.alwaysBounceVertical = false
        sv.bounces = true
        sv.isDirectionalLockEnabled = true
        sv.contentInsetAdjustmentBehavior = .never
        sv.clipsToBounds = true
        sv.delegate = context.coordinator
        sv.isAccessibilityElement = false
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrub(_:)))
        press.minimumPressDuration = 0.20
        press.allowableMovement = 10
        press.delegate = context.coordinator
        let fallback = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrub(_:)))
        fallback.maximumNumberOfTouches = 1
        fallback.delegate = context.coordinator
        [tap, press, fallback].forEach(sv.addGestureRecognizer)
        let coord = context.coordinator
        coord.scrollView = sv
        coord.longPressRecognizer = press
        coord.fallbackScrubRecognizer = fallback
        coord.lastResetToken = resetToken
        coord.lastProgrammaticTrigger = programmaticTrigger
        coord.pendingInitialIndex = initialScrollIndex
        sv.onBoundsWidthChanged = { [weak coord] w in coord?.applyLayout(width: w, resetToInitial: coord?.pendingInitialIndex != nil) }
        return sv
    }

    func updateUIView(_ sv: TimelineScrollView, context: Context) {
        let coord = context.coordinator
        coord.parent = self
        let effVisible = max(1, visibleCount), canScroll = itemCount > effVisible
        sv.alwaysBounceHorizontal = canScroll
        if !coord.isScrubbing { sv.isScrollEnabled = canScroll }
        coord.fallbackScrubRecognizer?.isEnabled = !canScroll
        let isReset = coord.lastResetToken != resetToken
        if isReset {
            coord.lastResetToken = resetToken
            coord.pendingInitialIndex = initialScrollIndex
        }
        coord.applyLayout(width: sv.bounds.width, resetToInitial: isReset)
        if coord.lastProgrammaticTrigger != programmaticTrigger {
            coord.lastProgrammaticTrigger = programmaticTrigger
            if let target = programmaticTargetIndex, canScroll, sv.bounds.width > 0 {
                let step = sv.bounds.width / CGFloat(effVisible)
                let targetX = min(max(0, target * step), CGFloat(max(0, itemCount - effVisible)) * step)
                sv.setContentOffset(CGPoint(x: targetX, y: 0), animated: !reduceMotion)
                if reduceMotion { onScrollOffsetChanged(targetX / max(step, 1)) }
            }
        }
    }

    @MainActor final class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var parent: ContinuousTimelineScrollSurface
        weak var scrollView: TimelineScrollView?
        weak var longPressRecognizer: UILongPressGestureRecognizer?
        weak var fallbackScrubRecognizer: UIPanGestureRecognizer?
        var lastResetToken = ""
        var lastProgrammaticTrigger = 0
        var pendingInitialIndex: CGFloat?
        var isScrubbing = false
        private var isSyncingLayout = false
        private var currentBarStep: CGFloat = 0
        private var lastReportedIndex: CGFloat = 0
        init(parent: ContinuousTimelineScrollSurface) { self.parent = parent }
        func applyLayout(width: CGFloat, resetToInitial: Bool) {
            guard let sv = scrollView, width > 0 else { return }
            let effVisible = max(1, min(parent.itemCount, max(1, parent.visibleCount)))
            let newStep = width / CGFloat(effVisible), newW = max(width, CGFloat(parent.itemCount) * newStep), newH = max(1, sv.bounds.height)
            guard resetToInitial || abs(sv.contentSize.width - newW) > 0.5 || abs(sv.contentSize.height - newH) > 0.5 || abs(currentBarStep - newStep) > 0.1 else { return }
            let preserved: CGFloat = (resetToInitial ? pendingInitialIndex : nil) ?? (currentBarStep > 0 ? sv.contentOffset.x / currentBarStep : lastReportedIndex)
            isSyncingLayout = true
            currentBarStep = newStep
            sv.contentSize = CGSize(width: newW, height: newH)
            let clamped = min(max(0, preserved), CGFloat(max(0, parent.itemCount - effVisible)))
            sv.contentOffset = CGPoint(x: clamped * newStep, y: 0)
            lastReportedIndex = clamped
            if resetToInitial { pendingInitialIndex = nil }
            isSyncingLayout = false
        }
        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) { parent.onBeginUserScroll() }
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard !isSyncingLayout, currentBarStep > 0 else { return }
            let idx = scrollView.contentOffset.x / currentBarStep
            if abs(idx - lastReportedIndex) > 0.001 {
                lastReportedIndex = idx
                parent.onScrollOffsetChanged(idx)
            }
        }
        func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
            let effVisible = max(1, min(parent.itemCount, max(1, parent.visibleCount)))
            guard parent.itemCount > effVisible, currentBarStep > 0 else { return }
            targetContentOffset.pointee.x = min(max(0, round(targetContentOffset.pointee.x / currentBarStep)), CGFloat(parent.itemCount - effVisible)) * currentBarStep
        }
        private func barIndex(from gesture: UIGestureRecognizer) -> Int? {
            guard let sv = scrollView, currentBarStep > 0, parent.itemCount > 0 else { return nil }
            return max(0, min(parent.itemCount - 1, Int(floor(gesture.location(in: sv).x / currentBarStep))))
        }
        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard gesture === fallbackScrubRecognizer else { return true }
            return (gesture as? UIPanGestureRecognizer).map { isHorizontalPan($0, ratio: 1.25) } ?? false
        }
        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { false }
        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let idx = barIndex(from: gesture) else { return }
            parent.onTapBar(idx)
        }
        @objc func handleScrub(_ gesture: UIGestureRecognizer) {
            let isLong = gesture === longPressRecognizer
            switch gesture.state {
            case .began:
                if isLong {
                    isScrubbing = true
                    scrollView?.isScrollEnabled = false
                }
                if let idx = barIndex(from: gesture) { parent.onScrubChanged(idx, true) }
            case .changed:
                if let idx = barIndex(from: gesture) { parent.onScrubChanged(idx, false) }
            case .ended, .cancelled, .failed:
                if isLong {
                    isScrubbing = false
                    scrollView?.isScrollEnabled = parent.itemCount > max(1, parent.visibleCount)
                }
                parent.onScrubEnded()
            default: break
            }
        }
    }
}

// MARK: - Temporal Bar Morphing Snapshot & Live Cache

private struct TrendBarSnapshot: Sendable {
    let startDate, endDate: Date
    let xFrac, widthFrac, heightFrac: CGFloat
    let isFocused: Bool
    var midDate: Date { startDate.addingTimeInterval(endDate.timeIntervalSince(startDate) * 0.5) }
}

@MainActor
private final class TrendMorphCache {
    var committedToken = ""
    var bars: [TrendBarSnapshot] = []
    var fromBars: [TrendBarSnapshot] = []
    var start: CGFloat = 0
    var target: CGFloat = 0
    var livePhase: CGFloat = 0

    func reset(to phase: CGFloat) {
        fromBars = []
        start = phase
        target = phase
    }

    func begin(from captured: [TrendBarSnapshot]) {
        fromBars = captured
        start = livePhase
        target = floor(livePhase) + 1.0
    }
}

private struct ContinuousTrendPlotCanvas: View, Animatable {
    var yMaxHours: Double
    var morphPhase: CGFloat
    let scrollOffset, yAxisWidth, xAxisHeight, topPad: CGFloat
    let resetToken: String
    let reduceMotion, showRollingAvg: Bool
    let morphCache: TrendMorphCache
    let visibleCount, totalItems: Int
    let unit: TrendGranularity
    let days: [ListeningDay]
    let periods: [ListeningPeriod]
    let rollingAverage: [Double]
    let activeIdx, focusedIdx: Int?
    let calendar: Calendar
    let themeColor: AppThemeColor
    let tickLabel: (Date, Bool) -> String
    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(yMaxHours, morphPhase) }
        set {
            yMaxHours = newValue.first
            morphPhase = newValue.second
        }
    }

    private func secondsAt(_ i: Int) -> Double { unit == .day ? days[i].seconds : periods[i].seconds }
    private func dateAt(_ i: Int) -> Date { unit == .day ? days[i].date : periods[i].date }

    private func intervalEnd(for start: Date) -> Date {
        switch unit {
        case .day: calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        case .week: calendar.date(byAdding: .day, value: 7, to: start) ?? start.addingTimeInterval(7 * 86400)
        case .month: calendar.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 86400)
        case .year: calendar.date(byAdding: .year, value: 1, to: start) ?? start.addingTimeInterval(365 * 86400)
        }
    }

    private func smoothstep(_ e0: CGFloat, _ e1: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = max(0, min(1, (x - e0) / max(0.0001, e1 - e0)))
        return t * t * (3 - 2 * t)
    }
    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    var body: some View {
        let safeYMax = max(0.5, yMaxHours), effVisible = max(1, visibleCount)
        let accent = themeColor.accent, accentBright = themeColor.accentBright, accentDeep = themeColor.accentDeep
        let isPendingMorph = !reduceMotion && !morphCache.committedToken.isEmpty && morphCache.committedToken != resetToken && !morphCache.bars.isEmpty
        let morphSpan = morphCache.target - morphCache.start
        let rawT: CGFloat = reduceMotion ? 1.0 : (isPendingMorph ? 0.0 : ((morphSpan > 0.001 && !morphCache.fromBars.isEmpty) ? max(0, min(1, (morphPhase - morphCache.start) / morphSpan)) : 1.0))
        let activeFromBars = isPendingMorph ? morphCache.bars : morphCache.fromBars
        let isMorphing = rawT < 0.999 && !activeFromBars.isEmpty
        Canvas { ctx, size in
            morphCache.livePhase = morphPhase
            let plotX = yAxisWidth, plotW = max(1, size.width - yAxisWidth)
            let baselineY = max(topPad + 1, size.height - xAxisHeight), usableH = max(1, baselineY - topPad)
            let barStep = plotW / CGFloat(effVisible), barW = min(max(barStep * (effVisible > 10 ? 0.56 : 0.48), 5.0), 30.0)
            for val in [0.0, safeYMax / 2.0, safeYMax] {
                let y = baselineY - CGFloat(val / safeYMax) * usableH
                ctx.stroke(Path { $0.addLines([CGPoint(x: plotX, y: y), CGPoint(x: size.width, y: y)]) }, with: .color(Palette.hairline), style: StrokeStyle(lineWidth: 0.5, dash: [3, 4]))
                ctx.draw(ctx.resolve(Text(L10n.compactDecimalHours(val)).font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)), at: CGPoint(x: plotX - 6, y: y), anchor: .trailing)
            }
            guard totalItems > 0 else { return }
            let firstVisible = max(0, Int(floor(scrollOffset)) - 2), lastVisible = min(totalItems - 1, Int(ceil(scrollOffset)) + effVisible + 1)
            guard firstVisible <= lastVisible else { return }
            func drawBar(in layerCtx: inout GraphicsContext, xFrac: CGFloat, widthFrac: CGFloat, heightFrac: CGFloat, isFocused: Bool, alpha: Double) {
                guard alpha > 0.01, heightFrac > 0.001, widthFrac > 0.001 else { return }
                let cx = plotX + xFrac * plotW, w = max(3.5, widthFrac * plotW), h = max(3.5, min(usableH, heightFrac * usableH))
                let rect = CGRect(x: cx - w / 2.0, y: baselineY - h, width: w, height: h)
                let colors = isFocused ? [accentBright.opacity(alpha), accent.opacity(alpha)] : [accent.opacity(0.68 * alpha), accentDeep.opacity(0.42 * alpha)]
                layerCtx.fill(Path(roundedRect: rect, cornerRadius: min(6.0, w / 2.0)), with: .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: cx, y: rect.minY), endPoint: CGPoint(x: cx, y: rect.maxY)))
            }
            do {
                var layerCtx = ctx
                layerCtx.clip(to: Path(CGRect(x: plotX, y: 0, width: plotW, height: baselineY + 1)))
                if isMorphing {
                    let t = rawT
                    let targetBars: [TrendBarSnapshot] = (firstVisible...lastVisible).compactMap { i in
                        let hrs = secondsAt(i) / 3600.0
                        guard hrs > 0 else { return nil }
                        let start = dateAt(i)
                        return TrendBarSnapshot(startDate: start, endDate: intervalEnd(for: start), xFrac: ((CGFloat(i) + 0.5 - scrollOffset) * barStep) / plotW, widthFrac: barW / plotW, heightFrac: min(1.0, CGFloat(hrs / safeYMax)), isFocused: focusedIdx == i)
                    }
                    let fromMin = activeFromBars.first?.startDate ?? .distantFuture, fromMax = activeFromBars.last?.endDate ?? .distantPast
                    let toMin = targetBars.first?.startDate ?? .distantFuture, toMax = targetBars.last?.endDate ?? .distantPast
                    var matched: Set<Int> = [], liveRendered: [TrendBarSnapshot] = []
                    liveRendered.reserveCapacity(targetBars.count + activeFromBars.count)
                    func emit(_ toBar: TrendBarSnapshot, x: CGFloat, w: CGFloat, h: CGFloat, alpha: Double, keep: Double = 0.3) {
                        drawBar(in: &layerCtx, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused, alpha: alpha)
                        if alpha > keep { liveRendered.append(TrendBarSnapshot(startDate: toBar.startDate, endDate: toBar.endDate, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused)) }
                    }
                    for toBar in targetBars {
                        if let exactIdx = activeFromBars.firstIndex(where: { abs($0.startDate.timeIntervalSince(toBar.startDate)) < 60 && abs($0.endDate.timeIntervalSince(toBar.endDate)) < 60 }) {
                            matched.insert(exactIdx)
                            let f = activeFromBars[exactIdx]
                            emit(toBar, x: lerp(f.xFrac, toBar.xFrac, t), w: lerp(f.widthFrac, toBar.widthFrac, t), h: lerp(f.heightFrac, toBar.heightFrac, t), alpha: 1.0, keep: 0)
                        } else if let p = activeFromBars.first(where: { toBar.midDate >= $0.startDate && toBar.midDate < $0.endDate }) {
                            emit(toBar, x: lerp(p.xFrac, toBar.xFrac, t), w: lerp(min(p.widthFrac, toBar.widthFrac * 1.45), toBar.widthFrac, t), h: lerp(p.heightFrac * 0.86, toBar.heightFrac, t), alpha: Double(smoothstep(0.06, 0.48, t)))
                        } else {
                            let kids = activeFromBars.filter { $0.midDate >= toBar.startDate && $0.midDate < toBar.endDate }
                            if !kids.isEmpty {
                                let n = CGFloat(kids.count)
                                emit(toBar, x: lerp(kids.reduce(0) { $0 + $1.xFrac } / n, toBar.xFrac, t), w: lerp(toBar.widthFrac * 0.72, toBar.widthFrac, t), h: lerp(kids.reduce(0) { $0 + $1.heightFrac } / n, toBar.heightFrac, t), alpha: Double(smoothstep(0.14, 0.62, t)))
                            } else {
                                let shift: CGFloat = toBar.endDate <= fromMin ? -0.05 : (toBar.startDate >= fromMax ? 0.05 : 0)
                                emit(toBar, x: lerp(toBar.xFrac + shift, toBar.xFrac, t), w: toBar.widthFrac, h: lerp(0, toBar.heightFrac, smoothstep(0.05, 0.85, t)), alpha: Double(smoothstep(0.10, 0.72, t)), keep: 0.35)
                            }
                        }
                    }
                    for (idx, fromBar) in activeFromBars.enumerated() where !matched.contains(idx) {
                        if let p = targetBars.first(where: { fromBar.midDate >= $0.startDate && fromBar.midDate < $0.endDate }) {
                            drawBar(in: &layerCtx, xFrac: lerp(fromBar.xFrac, p.xFrac, t), widthFrac: lerp(fromBar.widthFrac, p.widthFrac * 0.65, t), heightFrac: lerp(fromBar.heightFrac, p.heightFrac, t), isFocused: fromBar.isFocused, alpha: Double(1.0 - smoothstep(0.12, 0.65, t)))
                        } else {
                            let shift: CGFloat = fromBar.endDate <= toMin ? -0.08 : (fromBar.startDate >= toMax ? 0.08 : 0)
                            drawBar(in: &layerCtx, xFrac: lerp(fromBar.xFrac, fromBar.xFrac + shift, t), widthFrac: fromBar.widthFrac, heightFrac: lerp(fromBar.heightFrac, fromBar.heightFrac * 0.35, t), isFocused: fromBar.isFocused, alpha: Double(1.0 - smoothstep(0.0, 0.52, t)))
                        }
                    }
                    if !isPendingMorph && !liveRendered.isEmpty { morphCache.bars = liveRendered }
                } else {
                    var snapshot: [TrendBarSnapshot] = []
                    snapshot.reserveCapacity(lastVisible - firstVisible + 1)
                    let widthFrac = barW / plotW
                    for i in firstVisible...lastVisible {
                        let hrs = secondsAt(i) / 3600.0
                        guard hrs > 0 else { continue }
                        let xFrac = ((CGFloat(i) + 0.5 - scrollOffset) * barStep) / plotW, hFrac = min(1.0, CGFloat(hrs / safeYMax))
                        drawBar(in: &layerCtx, xFrac: xFrac, widthFrac: widthFrac, heightFrac: hFrac, isFocused: focusedIdx == i, alpha: (activeIdx != nil && activeIdx != i) ? 0.24 : 1.0)
                        if xFrac >= -0.08 && xFrac <= 1.08 {
                            let start = dateAt(i)
                            snapshot.append(TrendBarSnapshot(startDate: start, endDate: intervalEnd(for: start), xFrac: xFrac, widthFrac: widthFrac, heightFrac: hFrac, isFocused: focusedIdx == i))
                        }
                    }
                    if morphCache.committedToken == resetToken || morphCache.committedToken.isEmpty {
                        morphCache.committedToken = resetToken
                        morphCache.bars = snapshot
                    }
                }
                if showRollingAvg {
                    let pts: [CGPoint] = (firstVisible...lastVisible).compactMap { i in
                        rollingAverage.indices.contains(i) ? CGPoint(x: plotX + (CGFloat(i) + 0.5 - scrollOffset) * barStep, y: baselineY - min(usableH, CGFloat((rollingAverage[i] / 3600.0) / safeYMax) * usableH)) : nil
                    }
                    if pts.count >= 2 {
                        layerCtx.opacity = isMorphing ? Double(smoothstep(0.35, 0.90, rawT)) : 1.0
                        layerCtx.stroke(monotoneCurvePath(through: pts), with: .color(Palette.amber), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    }
                }
                if let activeIdx, activeIdx >= firstVisible && activeIdx <= lastVisible, !isMorphing {
                    let cx = plotX + (CGFloat(activeIdx) + 0.5 - scrollOffset) * barStep
                    layerCtx.stroke(Path { $0.addLines([CGPoint(x: cx, y: topPad), CGPoint(x: cx, y: baselineY)]) }, with: .color(accent.opacity(0.42)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                }
            }
            do {
                var axisCtx = ctx
                let axisAlpha = isMorphing ? Double(smoothstep(0.25, 0.85, rawT)) : 1.0
                axisCtx.clip(to: Path(CGRect(x: plotX, y: baselineY, width: plotW, height: xAxisHeight)))
                let minSpacing: CGFloat = unit == .month ? 46 : (unit == .year ? 42 : 50)
                let tickStep = max(1, Int(ceil(minSpacing / max(barStep, 1))))
                let activeX = activeIdx.map { plotX + (CGFloat($0) + 0.5 - scrollOffset) * barStep }
                var lastDrawnX: CGFloat = -.greatestFiniteMagnitude
                for i in firstVisible...lastVisible {
                    let dt = dateAt(i), isSelected = activeIdx == i, mNum = unit == .month ? calendar.component(.month, from: dt) : 0
                    let isTick = (unit == .month && tickStep == 2) ? (mNum % 2 == 1) : ((unit == .month && tickStep == 3) ? ((mNum - 1) % 3 == 0) : (i % tickStep == 0))
                    guard isSelected || isTick else { continue }
                    let cx = plotX + (CGFloat(i) + 0.5 - scrollOffset) * barStep
                    if !isSelected {
                        if let ax = activeX, abs(cx - ax) < minSpacing { continue }
                        if cx - lastDrawnX < minSpacing - 4 { continue }
                    }
                    let edgeFade = (isSelected ? 1.0 : min(1.0, max(0.0, Double((min(cx - plotX, (plotX + plotW) - cx) - 12.0) / 14.0)))) * axisAlpha
                    guard edgeFade > 0.02 else { continue }
                    let text = axisCtx.resolve(Text(tickLabel(dt, unit == .month && mNum == 1)).font(.caption2.weight(isSelected ? .bold : .medium)).monospacedDigit().foregroundStyle((isSelected ? accent : Palette.subtleInk).opacity(edgeFade)))
                    axisCtx.draw(text, at: CGPoint(x: cx, y: baselineY + xAxisHeight * 0.54), anchor: .center)
                    lastDrawnX = cx
                }
            }
        }
    }

    private func monotoneCurvePath(through pts: [CGPoint]) -> Path {
        Path { path in
            guard let first = pts.first else { return }
            path.move(to: first)
            let n = pts.count
            if n == 2 {
                path.addLine(to: pts[1])
                return
            }
            let dx = (0..<(n - 1)).map { max(0.001, pts[$0 + 1].x - pts[$0].x) }
            let slope = (0..<(n - 1)).map { (pts[$0 + 1].y - pts[$0].y) / dx[$0] }
            var m = [slope[0]] + (1..<(n - 1)).map { slope[$0 - 1] * slope[$0] <= 0 ? 0 : (slope[$0 - 1] + slope[$0]) / 2.0 } + [slope[n - 2]]
            for i in 0..<(n - 1) {
                let s = slope[i]
                if abs(s) < 1e-6 {
                    m[i] = 0
                    m[i + 1] = 0
                } else {
                    let a = m[i] / s, b = m[i + 1] / s, h = hypot(a, b)
                    if h > 3.0 {
                        m[i] = (3.0 / h) * a * s
                        m[i + 1] = (3.0 / h) * b * s
                    }
                }
            }
            for i in 0..<(n - 1) {
                let p0 = pts[i], p1 = pts[i + 1], step = dx[i] / 3.0
                path.addCurve(to: p1, control1: CGPoint(x: p0.x + step, y: p0.y + m[i] * step), control2: CGPoint(x: p1.x - step, y: p1.y - m[i + 1] * step))
            }
        }
    }
}

// MARK: - Interactive Horizontal Time Pager

private struct HorizontalSwipePanGesture: UIGestureRecognizerRepresentable {
    struct Sample { let translationX, velocityX: CGFloat }
    var isEnabled: Bool = true
    var backDirection: LayoutDirection? = nil
    var onChanged: (Sample) -> Void = { _ in }
    var onEnded: (Sample?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator(backDirection: backDirection) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.isEnabled = isEnabled
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        recognizer.isEnabled = isEnabled
        context.coordinator.backDirection = backDirection
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let t = context.converter.localTranslation ?? recognizer.translation(in: recognizer.view)
        let v = context.converter.localVelocity ?? recognizer.velocity(in: recognizer.view)
        let sample = Sample(translationX: t.x, velocityX: v.x)
        switch recognizer.state {
        case .began, .changed: onChanged(sample)
        case .ended: onEnded(sample)
        case .cancelled, .failed: onEnded(nil)
        default: break
        }
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var backDirection: LayoutDirection?
        init(backDirection: LayoutDirection?) { self.backDirection = backDirection }
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer, let view = pan.view else { return false }
            let v = pan.velocity(in: view)
            guard abs(v.x) > abs(v.y) * 1.25 else { return false }
            guard let backDirection else { return true }
            let startX = pan.location(in: view).x - pan.translation(in: view).x
            let toTrailing = backDirection == .leftToRight ? v.x : -v.x
            let inset = backDirection == .leftToRight ? startX - view.bounds.minX : view.bounds.maxX - startX
            return toTrailing > 0 && inset >= 18 && inset <= min(120, view.bounds.width * 0.27)
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard backDirection != nil, other is UIPanGestureRecognizer,
                  let view = gestureRecognizer.view, let otherView = other.view else { return false }
            return otherView !== view && otherView.isDescendant(of: view)
        }
    }
}

struct ListeningChartBackSwipe: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection
    let isEnabled: Bool
    let onBack: () -> Void

    func body(content: Content) -> some View {
        content.gesture(HorizontalSwipePanGesture(isEnabled: isEnabled, backDirection: layoutDirection) { sample in
            guard let sample else { return }
            let dir: CGFloat = layoutDirection == .leftToRight ? 1 : -1, dist = sample.translationX * dir
            if dist >= 38, dist + sample.velocityX * dir * 0.12 >= 78 { onBack() }
        })
    }
}

struct InteractiveTimePager<ResetID: Equatable, PageContent: View>: View {
    let pageCount, currentIndex: Int
    let resetID: ResetID
    var pageGap: CGFloat = 18
    var clipInset: CGFloat = 0
    let onSelectIndex: (Int) -> Void
    @ViewBuilder let pageContent: (Int, Bool) -> PageContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var containerWidth: CGFloat = 0
    @State private var pageHeights: [Int: CGFloat] = [:]
    @State private var visualIndex: CGFloat
    @State private var isPanning = false
    @State private var panBaseIndex: CGFloat = 0
    @State private var draggingNeighbor: Int?
    @State private var retainedIndices: [Int] = []
    @State private var animationToken = 0
    @State private var swipeCommittedTarget: Int?

    init(
        pageCount: Int, currentIndex: Int, resetID: ResetID, pageGap: CGFloat = 18, clipInset: CGFloat = 0,
        onSelectIndex: @escaping (Int) -> Void, @ViewBuilder pageContent: @escaping (Int, Bool) -> PageContent
    ) {
        self.pageCount = pageCount
        self.currentIndex = currentIndex
        self.resetID = resetID
        self.pageGap = pageGap
        self.clipInset = clipInset
        self.onSelectIndex = onSelectIndex
        self.pageContent = pageContent
        self._visualIndex = State(initialValue: CGFloat(currentIndex))
    }
    private var effectiveWidth: CGFloat { max(containerWidth, 240) }
    private var strideWidth: CGFloat { effectiveWidth + pageGap }
    private var renderedIndices: [Int] {
        guard pageCount > 0 else { return [] }
        var set = Set(retainedIndices)
        set.insert(currentIndex)
        if currentIndex > 0 { set.insert(currentIndex - 1) }
        if currentIndex + 1 < pageCount { set.insert(currentIndex + 1) }
        if let draggingNeighbor { set.insert(draggingNeighbor) }
        return set.filter { $0 >= 0 && $0 < pageCount }.sorted()
    }

    private func clearTransientState(target: Int, clearHeights: Bool = false) {
        animationToken += 1
        isPanning = false
        draggingNeighbor = nil
        retainedIndices = []
        swipeCommittedTarget = nil
        if clearHeights { pageHeights = [:] }
        visualIndex = CGFloat(target)
    }

    private func settleVisual(to target: Int, spring: Animation) {
        animationToken += 1
        let token = animationToken
        withAnimation(spring) { visualIndex = CGFloat(target) } completion: {
            if animationToken == token && !isPanning { retainedIndices = [] }
        }
    }

    var body: some View {
        let stride = strideWidth, resolvedHeight = pageHeights[currentIndex]
        ZStack(alignment: .top) {
            ForEach(renderedIndices, id: \.self) { idx in
                let isCurrent = idx == currentIndex
                pageContent(idx, isCurrent)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { h in
                        if h > 0, abs((pageHeights[idx] ?? 0) - h) > 0.5 { pageHeights[idx] = h }
                    }
                    .offset(x: (CGFloat(idx) - visualIndex) * stride)
                    .opacity(reduceMotion ? 1.0 : max(0.68, 1.0 - Double(abs(CGFloat(idx) - visualIndex)) * 0.28))
                    .allowsHitTesting(isCurrent).accessibilityHidden(!isCurrent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top).frame(height: resolvedHeight, alignment: .top)
        .animation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.0), value: resolvedHeight)
        .padding(clipInset).clipped().padding(-clipInset)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { newWidth in
            guard newWidth > 0 else { return }
            if containerWidth > 0, abs(newWidth - containerWidth) > 2 {
                pageHeights = [:]
                if !isPanning { visualIndex = CGFloat(currentIndex) }
            }
            containerWidth = newWidth
        }
        .onAppear { visualIndex = CGFloat(currentIndex) }
        .onChange(of: resetID) { _, _ in clearTransientState(target: currentIndex, clearHeights: true) }
        .onChange(of: currentIndex) { oldIndex, newIndex in
            if swipeCommittedTarget == newIndex {
                swipeCommittedTarget = nil
                return
            }
            swipeCommittedTarget = nil
            if reduceMotion || abs(newIndex - oldIndex) > 1 {
                clearTransientState(target: newIndex)
                return
            }
            var keep = Set(retainedIndices)
            keep.formUnion([oldIndex, newIndex])
            retainedIndices = (keep.count > 3 ? [oldIndex, newIndex] : Array(keep)).sorted()
            settleVisual(to: newIndex, spring: .spring(duration: 0.38, bounce: 0.0))
        }
        .contentShape(Rectangle())
        .gesture(HorizontalSwipePanGesture(
            isEnabled: pageCount > 1,
            onChanged: { handlePanChanged(translationX: $0.translationX) },
            onEnded: { handlePanEnded(translationX: $0?.translationX ?? 0, velocityX: $0?.velocityX ?? 0) }
        ))
    }

    private func handlePanChanged(translationX tx: CGFloat) {
        guard pageCount > 0 else { return }
        let width = effectiveWidth, stride = strideWidth
        if !isPanning {
            isPanning = true
            animationToken += 1
            panBaseIndex = reduceMotion ? CGFloat(currentIndex) : visualIndex
        }
        guard !reduceMotion else { return }
        let maxIdx = CGFloat(max(0, pageCount - 1)), raw = min(max(panBaseIndex, 0), maxIdx) - tx / stride
        let effective: CGFloat = raw < 0
            ? -ApplePhysics.rubberband(-raw * stride, dimension: width, constant: 0.36) / stride
            : (raw > maxIdx
                ? maxIdx + ApplePhysics.rubberband((raw - maxIdx) * stride, dimension: width, constant: 0.36) / stride
                : (abs(raw - CGFloat(currentIndex)) <= 1.0 ? raw : CGFloat(currentIndex) + (raw > CGFloat(currentIndex) ? 1 : -1) * (1.0 + ApplePhysics.rubberband((abs(raw - CGFloat(currentIndex)) - 1.0) * stride, dimension: width, constant: 0.30) / stride)))
        visualIndex = effective
        draggingNeighbor = (effective < CGFloat(currentIndex) - 0.005 && currentIndex > 0)
            ? currentIndex - 1
            : ((effective > CGFloat(currentIndex) + 0.005 && currentIndex + 1 < pageCount) ? currentIndex + 1 : nil)
    }

    private func handlePanEnded(translationX tx: CGFloat, velocityX vx: CGFloat) {
        guard pageCount > 0 else { return }
        let width = effectiveWidth, stride = strideWidth
        let projected = tx + ApplePhysics.project(velocity: vx, decelerationRate: 0.994), threshold = max(48, width * 0.24)
        let delta: Int = ((tx > threshold || (projected > threshold && tx > 12)) && currentIndex > 0)
            ? -1 : (((tx < -threshold || (projected < -threshold && tx < -12)) && currentIndex + 1 < pageCount) ? 1 : 0)
        let target = currentIndex + delta, neighbor = draggingNeighbor
        isPanning = false
        draggingNeighbor = nil
        if delta != 0 {
            TactileEngine.shared.faderDetent()
            swipeCommittedTarget = target
            retainedIndices = [currentIndex, target].sorted()
            onSelectIndex(target)
        } else if let neighbor {
            retainedIndices = [currentIndex, neighbor].sorted()
        }
        guard !reduceMotion else {
            clearTransientState(target: target)
            return
        }
        let rem = CGFloat(target) - visualIndex
        settleVisual(to: target, spring: .interpolatingSpring(duration: 0.38, bounce: 0.0, initialVelocity: abs(rem) > 0.02 ? min(max((-vx / stride) / rem, 0.0), 5.0) : 0))
    }
}

// MARK: - Filter Sheet, Custom Date Sheet, Loading Skeleton & Methodology

@Observable final class ListeningFilterDraft {
    var range: ListeningRange
    var dates: ClosedRange<Date>
    var selectedDevice: String
    let showsRange: Bool

    init(range: ListeningRange, dates: ClosedRange<Date>, selectedDevice: String, showsRange: Bool) {
        self.range = range
        self.dates = dates
        self.selectedDevice = selectedDevice
        self.showsRange = showsRange
    }
}

struct UnifiedFilterSheet: View {
    private struct PreviewRequest: Equatable, Sendable {
        let revision: Int
        let range: ListeningRange
        let dates: ClosedRange<Date>?
        let today: Date
        let calendar: Calendar
    }
    private struct DevicePreview {
        let request: PreviewRequest
        let totals: [String: Double]
    }
    private struct DeviceOption: Identifiable, Equatable {
        let headphone: Headphones
        let seconds: Double?
        var id: String { headphone.id }
    }
    let draft: ListeningFilterDraft
    let samples: [ListeningSample]
    let revision: Int
    let today: Date
    let initialDeviceTotals: [DeviceListeningTotal]
    let allHeadphones: [Headphones]
    let appliesDeviceToActiveSpace: Bool
    let shortRangeLabel: (ListeningRange) -> String
    let duration: (Double) -> String
    let onApply: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheetDetent: PresentationDetent
    @State private var deviceTotals: [String: Double]?
    @State private var previews: [ListeningRange: DevicePreview] = [:]

    init(
        draft: ListeningFilterDraft, samples: [ListeningSample], revision: Int, today: Date,
        initialDeviceTotals: [DeviceListeningTotal], allHeadphones: [Headphones],
        appliesDeviceToActiveSpace: Bool, shortRangeLabel: @escaping (ListeningRange) -> String,
        duration: @escaping (Double) -> String, onApply: @escaping () -> Void
    ) {
        self.draft = draft
        self.samples = samples
        self.revision = revision
        self.today = today
        self.initialDeviceTotals = initialDeviceTotals
        self.allHeadphones = allHeadphones
        self.appliesDeviceToActiveSpace = appliesDeviceToActiveSpace
        self.shortRangeLabel = shortRangeLabel
        self.duration = duration
        self.onApply = onApply
        self._sheetDetent = State(initialValue: draft.showsRange && draft.range == .custom ? .large : .medium)
    }
    private var hasActiveFilter: Bool { draft.selectedDevice != "all" || (draft.showsRange && draft.range != .all) }
    private var selectedDays: ClosedRange<Date> { min(calendar.startOfDay(for: draft.dates.lowerBound), today)...min(calendar.startOfDay(for: draft.dates.upperBound), today) }
    private var previewRequest: PreviewRequest? {
        draft.showsRange ? PreviewRequest(revision: revision, range: draft.range, dates: draft.range == .custom ? selectedDays : nil, today: today, calendar: calendar) : nil
    }

    private func updateDevicePreview(_ request: PreviewRequest) async {
        guard !Task.isCancelled else { return }
        if samples.isEmpty {
            deviceTotals = nil
            return
        }
        if let preview = previews[request.range], preview.request == request {
            deviceTotals = preview.totals
            return
        }
        let samples = samples
        let worker = Task.detached(priority: .userInitiated) {
            ListeningReport.deviceSeconds(samples, range: request.range, today: request.today, calendar: request.calendar, custom: request.dates)
        }
        let totals = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        guard !Task.isCancelled, previewRequest == request else { return }
        previews[request.range] = DevicePreview(request: request, totals: totals)
        deviceTotals = totals
    }
    private var deviceOptions: [DeviceOption] {
        if !draft.showsRange { return allHeadphones.map { DeviceOption(headphone: $0, seconds: nil) } }
        let totals = deviceTotals ?? Dictionary(uniqueKeysWithValues: initialDeviceTotals.map { ($0.id, $0.seconds) })
        var options: [DeviceOption] = allHeadphones.compactMap { hp in
            guard let seconds = totals[hp.id] else { return nil }
            return DeviceOption(headphone: hp, seconds: seconds)
        }
        options.sort { $0.seconds == $1.seconds ? $0.headphone.name < $1.headphone.name : ($0.seconds ?? 0) > ($1.seconds ?? 0) }
        if totals[draft.selectedDevice] == nil, let selected = allHeadphones.first(where: { $0.id == draft.selectedDevice }) {
            options.append(DeviceOption(headphone: selected, seconds: nil))
        }
        return options
    }

    var body: some View {
        let quickRanges: [ListeningRange] = [.week, .month, .quarter, .year, .all, .custom]
        let rangeColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 3)
        let isCustomVisible = draft.showsRange && draft.range == .custom
        let request = previewRequest, options = deviceOptions
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    Button {
                        TactileEngine.shared.lockConfirm()
                        if draft.showsRange { draft.range = .all }
                        draft.selectedDevice = "all"
                    } label: {
                        Text(L10n.tr("menu.reset_filters")).font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }
                    .foregroundStyle(hasActiveFilter ? Color.primary : Palette.muted.opacity(0.65))
                    .disabled(!hasActiveFilter).frame(maxWidth: .infinity, alignment: .trailing).accessibilityIdentifier("filter-reset-button")
                    if draft.showsRange {
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 0) {
                            HStack(spacing: 6) {
                                Image(systemName: "calendar").font(.caption.weight(.semibold)).foregroundStyle(Palette.accentInk)
                                Text(L10n.tr("menu.range_title")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Spacer(minLength: 4)
                                if let dates = request?.dates {
                                    let dayCount = (calendar.dateComponents([.day], from: dates.lowerBound, to: dates.upperBound).day ?? 0) + 1
                                    Text(L10n.fmt("custom.selected_days_fmt", dayCount)).font(.caption2.weight(.semibold)).monospacedDigit()
                                        .foregroundStyle(Palette.accentInk).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                        .contentTransition(reduceMotion ? .identity : .numericText()).animation(reduceMotion ? nil : Motion.snappy, value: dayCount)
                                }
                            }
                            .padding(.bottom, 12)
                            LazyVGrid(columns: rangeColumns, spacing: 8) {
                                ForEach(quickRanges) { item in
                                    let on = draft.range == item
                                    Button {
                                        TactileEngine.shared.faderDetent()
                                        if item == .custom { sheetDetent = .large }
                                        if !on { draft.range = item }
                                    } label: {
                                        Text(shortRangeLabel(item)).font(.subheadline.weight(.semibold)).foregroundStyle(on ? Palette.accentInk : .primary)
                                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.80)
                                            .frame(maxWidth: .infinity).frame(minHeight: 44).padding(.horizontal, 8)
                                            .background(on ? Palette.accent.opacity(scheme == .dark ? 0.16 : 0.10) : Palette.innerWell, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                                            .overlay { RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(on ? Palette.accent.opacity(0.62) : .clear, lineWidth: 1.2) }
                                    }
                                    .animation(reduceMotion ? nil : Motion.snappy, value: on)
                                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
                                    .accessibilityAddTraits(on ? .isSelected : []).accessibilityLabel(item.label).accessibilityIdentifier("filter-range-\(item.rawValue)")
                                }
                            }
                            VStack(spacing: 0) {
                                if isCustomVisible {
                                    VStack(alignment: .leading, spacing: 10) {
                                        EditorialRule()
                                        QuickDatePresetStrip(referenceDate: today, calendar: calendar) { setCustomDates(start: $0, end: $1) }
                                        VStack(spacing: 0) {
                                            DatePicker(L10n.tr("custom.start_date"), selection: Binding(get: { selectedDays.lowerBound }, set: { start in
                                                let d = calendar.startOfDay(for: start)
                                                setCustomDates(start: d, end: max(d, selectedDays.upperBound))
                                            }), in: ...today, displayedComponents: .date).padding(.horizontal, 12).padding(.vertical, 8)
                                            EditorialRule().padding(.horizontal, 12)
                                            DatePicker(L10n.tr("custom.end_date"), selection: Binding(get: { selectedDays.upperBound }, set: { end in
                                                setCustomDates(start: selectedDays.lowerBound, end: max(selectedDays.lowerBound, calendar.startOfDay(for: end)))
                                            }), in: selectedDays.lowerBound...today, displayedComponents: .date).padding(.horizontal, 12).padding(.vertical, 8)
                                        }
                                        .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    }
                                    .frame(maxWidth: .infinity, alignment: .top).padding(.top, 12).transition(reduceMotion ? .identity : .opacity)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .top).clipped()
                        }
                        .zIndex(1).accessibilityElement(children: .contain).accessibilityIdentifier("filter-range-card")
                    }
                    if allHeadphones.count >= 2 {
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "headphones").font(.caption.weight(.semibold)).foregroundStyle(Palette.accentInk)
                                Text(L10n.tr("filter.headphones_section")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Spacer(minLength: 4)
                                if !appliesDeviceToActiveSpace {
                                    Text(L10n.tr("filter.scope_overview_stats_note")).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted)
                                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1).minimumScaleFactor(0.84)
                                }
                            }
                            VStack(spacing: 6) {
                                deviceOptionRow(id: "filter-device-all", isSelected: draft.selectedDevice == "all", title: L10n.tr("common.all_headphones"), detail: nil, headphone: nil) { selectDevice("all") }
                                ForEach(options) { item in
                                    deviceOptionRow(id: "filter-device-\(item.id)", isSelected: draft.selectedDevice == item.id, title: item.headphone.shortDisambiguatedName(among: allHeadphones), detail: item.seconds.map(duration), headphone: item.headphone) { selectDevice(item.id) }
                                        .transition(reduceMotion ? .identity : .opacity)
                                }
                                if draft.showsRange && (deviceTotals?.isEmpty ?? initialDeviceTotals.isEmpty) {
                                    Text(L10n.tr("gear.empty_desc")).font(.caption).foregroundStyle(Palette.muted)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4).transition(reduceMotion ? .identity : .opacity)
                                }
                            }
                        }
                        .zIndex(0).accessibilityElement(children: .contain).accessibilityIdentifier("filter-headphones-card")
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: options)
                    }
                }
                .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: isCustomVisible)
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 20)
            }
            .transaction { $0.scrollContentOffsetAdjustmentBehavior = .disabled }
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(L10n.tr("filter.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }.foregroundStyle(.primary).accessibilityIdentifier("filter-cancel-button")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        TactileEngine.shared.faderDetent()
                        onApply()
                        dismiss()
                    } label: { Text(L10n.tr("common.done")).fontWeight(.semibold).foregroundStyle(.primary) }
                    .tint(.primary).accessibilityIdentifier("filter-done-button")
                }
            }
        }
        .tint(Palette.accentInk)
        .task(id: allHeadphones.count >= 2 ? request : nil) { if let request, allHeadphones.count >= 2 { await updateDevicePreview(request) } }
        .presentationDetents([.medium, .large], selection: $sheetDetent)
        .onChange(of: typeSize.isAccessibilitySize, initial: true) { _, large in if large { sheetDetent = .large } }
        .presentationDragIndicator(.visible).presentationCornerRadius(32)
    }

    private func selectDevice(_ id: String) {
        TactileEngine.shared.faderDetent()
        if draft.selectedDevice != id { draft.selectedDevice = id }
    }

    private func setCustomDates(start: Date, end: Date) {
        let dates = start...end
        if draft.dates != dates { draft.dates = dates }
    }

    private func deviceOptionRow(id: String, isSelected: Bool, title: String, detail: String?, headphone: Headphones?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let headphone {
                    HardwareProductView(kind: headphone.visualKind, assetName: headphone.productAssetName, size: 28).frame(width: 30, height: 30)
                } else {
                    Image(systemName: "headphones").font(.subheadline.weight(.semibold)).foregroundStyle(isSelected ? Palette.accentInk : .primary)
                        .frame(width: 30, height: 30).background(Palette.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                AccessibleHStack(spacing: 6, vSpacing: 3) {
                    Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1).allowsTightening(true)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.84).truncationMode(.tail)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
                    if let detail {
                        Text(detail).font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize)
                            .layoutPriority(1).contentTransition(reduceMotion ? .identity : .opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").font(.body)
                    .foregroundStyle(isSelected ? Palette.accent : Palette.subtleInk.opacity(0.65))
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            }
            .padding(.horizontal, 12).padding(.vertical, 9).frame(minHeight: 44)
            .background(isSelected ? Palette.accent.opacity(scheme == .dark ? 0.16 : 0.09) : Palette.innerWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(isSelected ? Palette.accent.opacity(0.56) : .clear, lineWidth: 1.1) }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: isSelected)
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.985))
        .accessibilityAddTraits(isSelected ? .isSelected : []).accessibilityIdentifier(id)
    }
}

struct CustomDateSheet: View {
    @Binding var customStart: Date
    @Binding var customEnd: Date
    let onApply: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @State private var draftStart: Date
    @State private var draftEnd: Date

    init(customStart: Binding<Date>, customEnd: Binding<Date>, onApply: @escaping () -> Void) {
        self._customStart = customStart
        self._customEnd = customEnd
        self.onApply = onApply
        self._draftStart = State(initialValue: min(customStart.wrappedValue, customEnd.wrappedValue))
        self._draftEnd = State(initialValue: max(customStart.wrappedValue, customEnd.wrappedValue))
    }
    private var dayCount: Int {
        let s = calendar.startOfDay(for: min(draftStart, draftEnd)), e = calendar.startOfDay(for: max(draftStart, draftEnd))
        return (calendar.dateComponents([.day], from: s, to: e).day ?? 0) + 1
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("custom.quick_ranges")) {
                    QuickDatePresetStrip(referenceDate: .now, calendar: calendar, tint: Palette.accent, minTapHeight: nil) {
                        draftStart = $0
                        draftEnd = $1
                    }
                }
                Section(L10n.tr("custom.pick_dates")) {
                    DatePicker(L10n.tr("custom.start_date"), selection: $draftStart, in: ...Date.now, displayedComponents: .date)
                    DatePicker(L10n.tr("custom.end_date"), selection: $draftEnd, in: min(draftStart, Date.now)...Date.now, displayedComponents: .date)
                }
                Section { Text(L10n.fmt("custom.selected_days_fmt", dayCount)).font(.footnote).foregroundStyle(Palette.muted) }
            }
            .navigationTitle(L10n.tr("range.custom_full")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L10n.tr("common.cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.apply")) {
                        TactileEngine.shared.lockConfirm()
                        customStart = min(draftStart, draftEnd)
                        customEnd = max(draftStart, draftEnd)
                        onApply()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onChange(of: draftStart) { _, d in if draftEnd < d { draftEnd = d } }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible).presentationCornerRadius(32)
    }
}

struct DashboardLoadingPlaceholder: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var pulse = false

    private func bone(_ width: CGFloat? = nil, _ height: CGFloat, radius: CGFloat = 6, soft: Bool = false) -> some View {
        let color = scheme == .dark ? Color.white.opacity(soft ? 0.065 : 0.10) : Color.black.opacity(soft ? 0.045 : 0.065)
        return RoundedRectangle(cornerRadius: radius, style: .continuous).fill(color).frame(width: width, height: height)
    }

    private func chartSkeleton(fillsHeight: Bool) -> some View {
        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            bone(116, 16)
            bone(150, 28, radius: 8)
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.065) : Color.black.opacity(0.045))
                .frame(minHeight: 148, maxHeight: fillsHeight ? .infinity : 148)
        }
    }

    var body: some View {
        AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
            SculptedBentoCard(padding: 20, cornerRadius: 30, spacing: 14, fillsHeight: ctx.isWideUnfolded) {
                bone(96, 14, soft: true)
                bone(210, 38, radius: 10)
                bone(140, 13, soft: true)
                EditorialRule()
                HStack(spacing: 16) {
                    ForEach([92.0, 82.0], id: \.self) { w in
                        VStack(alignment: .leading, spacing: 6) {
                            bone(68, 12, radius: 5, soft: true)
                            bone(w, 22, radius: 7)
                        }
                        Spacer()
                    }
                }
                if ctx.isWideUnfolded { Spacer(minLength: 0) }
            }
            .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .leading)
            if ctx.isWideUnfolded {
                chartSkeleton(fillsHeight: true).dashboardColumn(.rowTrailing)
                HStack(spacing: 14) {
                    ForEach(0..<3, id: \.self) { _ in
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 10) {
                            bone(64, 12, radius: 5, soft: true)
                            bone(96, 24, radius: 8)
                            bone(nil, 36, radius: 8, soft: true)
                            bone(86, 11, radius: 5, soft: true)
                        }
                    }
                }
                .dashboardColumn(.fullWidth)
            } else {
                HStack(spacing: 12) {
                    SculptedBentoCard(padding: 16, cornerRadius: 26, spacing: 12, fillsHeight: true) {
                        bone(64, 12, radius: 5, soft: true)
                        bone(108, 26, radius: 8)
                        bone(nil, 68, radius: 10, soft: true)
                        Spacer(minLength: 0)
                        bone(86, 11, radius: 5, soft: true)
                    }
                    VStack(spacing: 12) {
                        ForEach([72.0, 88.0], id: \.self) { w in
                            SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 8) {
                                bone(60, 12, radius: 5, soft: true)
                                bone(w, 24, radius: 8)
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true).dashboardColumn(.trailing)
                chartSkeleton(fillsHeight: false).dashboardColumn(.fullWidth)
            }
        }
        .opacity(pulse ? 0.56 : 0.96)
        .modifier(PulseDriverModifier(reduceMotion: reduceMotion, pulse: $pulse))
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.tr("loading.stats"))
    }
}

struct MethodologySheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView { MethodologyContent().padding(.horizontal, 18).padding(.vertical, 16).frame(maxWidth: 600).frame(maxWidth: .infinity) }
                .background(Palette.canvas)
                .navigationTitle(L10n.tr("menu.methodology")).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } } }
        }
        .presentationCornerRadius(32)
    }
}

struct MethodologyContent: View {
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedFAQID: String?

    private struct Entry: Identifiable { let id, icon, title, body: String }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let faqItems: [Entry] = [
            Entry(id: "source", icon: "waveform.path.ecg", title: L10n.tr("settings.faq.q1"), body: L10n.tr("settings.faq.a1")),
            Entry(id: "scope", icon: "laptopcomputer.and.iphone", title: L10n.tr("settings.faq.q2"), body: L10n.tr("settings.faq.a2")),
            Entry(id: "duration", icon: "clock", title: L10n.tr("settings.faq.q3"), body: L10n.tr("settings.faq.a3")),
            Entry(id: "privacy", icon: "lock.shield", title: L10n.tr("settings.faq.q4"), body: L10n.tr("settings.faq.a4"))
        ]
        let ruleItems: [Entry] = [
            Entry(id: "playback", icon: "waveform", title: L10n.tr("method.rule.playback.title"), body: L10n.tr("method.rule.playback.body")),
            Entry(id: "session", icon: "timer", title: L10n.tr("method.rule.session.title"), body: L10n.tr("method.rule.session.body")),
            Entry(id: "average", icon: "chart.line.uptrend.xyaxis", title: L10n.tr("method.rule.average.title"), body: L10n.tr("method.rule.average.body")),
            Entry(id: "device", icon: "headphones", title: L10n.tr("method.rule.device.title"), body: L10n.tr("method.rule.device.body")),
            Entry(id: "volume", icon: "speaker.wave.2", title: L10n.tr("method.rule.volume.title"), body: L10n.tr("method.rule.volume.body"))
        ]
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(L10n.tr("method.section.rules"))
                SculptedBentoCard(padding: 0, cornerRadius: 22, spacing: 0) {
                    ForEach(Array(ruleItems.enumerated()), id: \.element.id) { idx, rule in
                        HStack(alignment: .top, spacing: 12) {
                            rowBadge(icon: rule.icon, active: true).padding(.top, 1)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rule.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                                Text(rule.body).font(.footnote).foregroundStyle(Palette.muted).lineSpacing(3.5).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 13).accessibilityElement(children: .combine)
                        if idx < ruleItems.count - 1 { EditorialRule().padding(.leading, 56) }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader(L10n.tr("settings.faq.title"))
                SculptedBentoCard(padding: 0, cornerRadius: 22, spacing: 0) {
                    ForEach(Array(faqItems.enumerated()), id: \.element.id) { idx, item in
                        let isExpanded = expandedFAQID == item.id
                        VStack(alignment: .leading, spacing: 0) {
                            Button {
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.30, extraBounce: 0.0)) { expandedFAQID = isExpanded ? nil : item.id }
                            } label: {
                                HStack(alignment: .center, spacing: 12) {
                                    rowBadge(icon: item.icon, active: isExpanded)
                                    Text(item.title).font(.subheadline.weight(isExpanded ? .semibold : .medium)).foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                                        .foregroundStyle(isExpanded ? Palette.accent : Palette.subtleInk)
                                        .rotationEffect(.degrees(isExpanded ? 180 : 0)).accessibilityHidden(true)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 13).contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.99)).zIndex(2)
                            .accessibilityAddTraits(isExpanded ? .isSelected : []).accessibilityIdentifier("faq-item-\(item.id)")
                            VStack(alignment: .leading, spacing: 0) {
                                if isExpanded {
                                    Text(item.body).font(.footnote).foregroundStyle(Palette.muted).lineSpacing(4.5)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.leading, 56).padding(.trailing, 16).padding(.bottom, 14)
                                        .transition(reduceMotion ? .identity : .asymmetric(
                                            insertion: .opacity.animation(.easeOut(duration: 0.20).delay(0.06)),
                                            removal: .opacity.animation(.easeIn(duration: 0.10))
                                        ))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading).clipped().zIndex(1)
                        }
                        if idx < faqItems.count - 1 { EditorialRule().padding(.leading, 56) }
                    }
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title).font(.footnote.weight(.medium)).foregroundStyle(Palette.muted).padding(.horizontal, 6).accessibilityAddTraits(.isHeader)
    }

    private func rowBadge(icon: String, active: Bool) -> some View {
        Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(active ? Palette.accent : Palette.muted)
            .frame(width: 28, height: 28).background(active ? Palette.accent.opacity(0.12) : Palette.innerWell, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }
}
