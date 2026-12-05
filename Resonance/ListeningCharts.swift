import SwiftUI
import Charts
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
    let activeDays: Int
    let sessions: Int
    let longestSession: Double
    let hours: [Double]
    let byVolume: [Double]
    let firstDate: Date?
    let lastDate: Date?
    var soundDose: Double = 0
    var sessionBucketCounts: [Int] = SessionDurationBucket.zeroCounts
    var id: String { headphone.id }
    var activeDayAverage: Double { activeDays > 0 ? seconds / Double(activeDays) : 0 }

    var peakHour: Int? {
        guard let idx = hours.indices.max(by: { hours[$0] < hours[$1] }), hours[idx] > 0 else { return nil }
        return idx
    }

    var peakHourLabel: String {
        guard let h = peakHour else { return "—" }
        return String(format: "%02d:00–%02d:00", h, h + 1)
    }

    /// Half-open `[firstDate, lastDate)` intervals whose endpoint falls exactly on a local midnight
    /// belong to the preceding calendar day rather than adding a phantom extra day.
    func inclusiveEndDate(calendar: Calendar) -> Date? {
        guard let first = firstDate, let last = lastDate else { return lastDate }
        let startDay = calendar.startOfDay(for: first)
        let endDay = calendar.startOfDay(for: last)
        if last > first && last == endDay && endDay > startDay {
            return calendar.date(byAdding: .day, value: -1, to: endDay) ?? startDay
        }
        return endDay
    }

    func companionshipDays(calendar: Calendar) -> Int? {
        guard let first = firstDate, let endDay = inclusiveEndDate(calendar: calendar) else { return nil }
        let s = calendar.startOfDay(for: first)
        let e = calendar.startOfDay(for: endDay)
        return max(1, (calendar.dateComponents([.day], from: s, to: e).day ?? 0) + 1)
    }
}

// MARK: - Listening Awards & Data Fun Facts Engine (Shared by Stats & Share Poster)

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
    enum Kind: String, Sendable {
        case mostDuration, mostFrequent, longestSpan, longestSession, highestDaily
    }

    let id: String
    let kind: Kind
    let device: DeviceListeningTotal
    let badgeTitle: String
    let icon: String
    let accent: HighlightAccent
    let deviceName: String
    let metric: String
    let detail: String
}

struct ListeningFunFact: Identifiable, Sendable {
    let id: String
    let icon: String
    let accent: HighlightAccent
    let title: String
    let value: String
    let detail: String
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

    init(
        report: ListeningReport,
        devices: [DeviceListeningTotal],
        allHeadphones: [Headphones],
        calendar: Calendar,
        duration: (Double) -> String
    ) {
        let totalDevSeconds = devices.reduce(0) { $0 + $1.seconds }

        var builtAwards: [HeadphoneAward] = []
        if devices.count >= 2 {
            // 1. Most Total Listening Time (使用时间最长)
            if let topDuration = devices.max(by: { $0.seconds < $1.seconds }) {
                let share = totalDevSeconds > 0 ? topDuration.seconds / totalDevSeconds : 0
                let shareText = L10n.fmt("hero.share_fmt", L10n.sharePercent(share))
                builtAwards.append(HeadphoneAward(
                    id: "mostDuration",
                    kind: .mostDuration,
                    device: topDuration,
                    badgeTitle: L10n.tr("highlights.award.most_duration"),
                    icon: "crown.fill",
                    accent: .accent,
                    deviceName: topDuration.headphone.shortDisambiguatedName(among: allHeadphones),
                    metric: duration(topDuration.seconds),
                    detail: shareText
                ))
            }

            // 2. Most Frequently Used (使用次数最多)
            if let topFreq = devices.max(by: {
                ($0.sessions, $0.activeDays, $0.seconds) < ($1.sessions, $1.activeDays, $1.seconds)
            }), topFreq.sessions > 0 {
                builtAwards.append(HeadphoneAward(
                    id: "mostFrequent",
                    kind: .mostFrequent,
                    device: topFreq,
                    badgeTitle: L10n.tr("highlights.award.most_frequent"),
                    icon: "bolt.fill",
                    accent: .accent,
                    deviceName: topFreq.headphone.shortDisambiguatedName(among: allHeadphones),
                    metric: L10n.sessions(topFreq.sessions),
                    detail: L10n.fmt("highlights.active_days_fmt", topFreq.activeDays)
                ))
            }

            // 3. Longest Companion Span (陪伴时间最久)
            if let topSpan = devices.max(by: {
                let s0 = $0.companionshipDays(calendar: calendar) ?? 0
                let s1 = $1.companionshipDays(calendar: calendar) ?? 0
                if s0 != s1 { return s0 < s1 }
                return ($0.firstDate ?? .distantFuture) > ($1.firstDate ?? .distantFuture)
            }), let spanDays = topSpan.companionshipDays(calendar: calendar) {
                let sinceText = topSpan.firstDate.map {
                    L10n.fmt("highlights.since_fmt", L10n.dateYMAbbr($0))
                } ?? L10n.fmt("highlights.active_days_fmt", topSpan.activeDays)
                builtAwards.append(HeadphoneAward(
                    id: "longestSpan",
                    kind: .longestSpan,
                    device: topSpan,
                    badgeTitle: L10n.tr("highlights.award.longest_span"),
                    icon: "clock.badge.checkmark",
                    accent: .teal,
                    deviceName: topSpan.headphone.shortDisambiguatedName(among: allHeadphones),
                    metric: L10n.days(spanDays),
                    detail: sinceText
                ))
            }

            // 4. Longest Single Session or Highest Daily Average (单次最沉迷 / 日均最久)
            if let topSession = devices.max(by: {
                ($0.longestSession, $0.activeDayAverage) < ($1.longestSession, $1.activeDayAverage)
            }), topSession.longestSession > 0 {
                builtAwards.append(HeadphoneAward(
                    id: "longestSession",
                    kind: .longestSession,
                    device: topSession,
                    badgeTitle: L10n.tr("highlights.award.longest_session"),
                    icon: "waveform.badge.plus",
                    accent: .accent,
                    deviceName: topSession.headphone.shortDisambiguatedName(among: allHeadphones),
                    metric: duration(topSession.longestSession),
                    detail: L10n.fmt("highlights.daily_avg_fmt", duration(topSession.activeDayAverage))
                ))
            }
        }
        self.awards = builtAwards

        // Pure Superlatives & Records ("什么什么之最")
        var builtFacts: [ListeningFunFact] = []

        // 1. Most-Listened Day of the Week (最偏爱的一天)
        let weekdayTotals = (0..<7).map { day -> Double in
            let base = day * 24
            return report.hoursByWeekday[base..<(base + 24)].reduce(0, +)
        }
        let weekdaySum = weekdayTotals.reduce(0, +)
        let activeWeekdayIndices = weekdayTotals.indices.filter { weekdayTotals[$0] > 0 }
        if weekdaySum > 0, let favIdx = activeWeekdayIndices.max(by: { weekdayTotals[$0] < weekdayTotals[$1] }) {
            let favSec = weekdayTotals[favIdx]
            let shareStr = L10n.sharePercent(favSec / weekdaySum, maxFractionDigits: 0)
            builtFacts.append(ListeningFunFact(
                id: "favoriteWeekday",
                icon: "calendar.badge.clock",
                accent: .accent,
                title: L10n.tr("highlights.fact.fav_weekday"),
                value: L10n.weekdayFull(favIdx, calendar: calendar),
                detail: L10n.fmt("highlights.fact.weekday_detail_fmt", duration(favSec), shareStr)
            ))

            // 2. Quietest Day of the Week (最清静的一天)
            if activeWeekdayIndices.count >= 2,
               let minIdx = activeWeekdayIndices.min(by: { weekdayTotals[$0] < weekdayTotals[$1] }),
               minIdx != favIdx {
                let minSec = weekdayTotals[minIdx]
                let minShare = L10n.sharePercent(minSec / weekdaySum, maxFractionDigits: 0)
                builtFacts.append(ListeningFunFact(
                    id: "quietestWeekday",
                    icon: "leaf.fill",
                    accent: .teal,
                    title: L10n.tr("highlights.fact.quietest_weekday"),
                    value: L10n.weekdayFull(minIdx, calendar: calendar),
                    detail: L10n.fmt("highlights.fact.quietest_weekday_detail_fmt", duration(minSec), minShare)
                ))
            }
        }

        // 3. Peak Hour of the 24h Day (最常听的时段)
        if report.seconds > 0 {
            var hourTotals = Array(repeating: 0.0, count: 24)
            for (slot, sec) in report.hoursByWeekday.enumerated() {
                hourTotals[slot % 24] += sec
            }
            if let bestHour = hourTotals.indices.max(by: { hourTotals[$0] < hourTotals[$1] }), hourTotals[bestHour] > 0 {
                let bestSec = hourTotals[bestHour]
                let rangeStr = String(format: "%02d:00–%02d:00", bestHour, bestHour + 1)
                let shareStr = L10n.sharePercent(bestSec / report.seconds)
                builtFacts.append(ListeningFunFact(
                    id: "goldenHour",
                    icon: "clock.fill",
                    accent: .accent,
                    title: L10n.tr("highlights.fact.golden_hour"),
                    value: rangeStr,
                    detail: L10n.fmt("highlights.fact.golden_hour_detail_fmt", duration(bestSec), shareStr)
                ))
            }
        }

        // 4. Peak Single-Day Listening Record (单日听得最久)
        if let peakDay = report.insights.peak, peakDay.seconds > 0 {
            builtFacts.append(ListeningFunFact(
                id: "peakSingleDay",
                icon: "flame.fill",
                accent: .amber,
                title: L10n.tr("highlights.fact.peak_day"),
                value: duration(peakDay.seconds),
                detail: L10n.dateYMAbbrD(peakDay.date)
            ))
        }

        // 5. Longest Continuous Single Session (单次听得最久)
        if report.longest > 0 {
            let sessionDetail = report.longestSessionDate.map {
                L10n.dateYMAbbrD($0)
            } ?? L10n.fmt("rhythm.avg_session_fmt", duration(report.averageSessionSeconds))
            builtFacts.append(ListeningFunFact(
                id: "longestSessionRecord",
                icon: "waveform.path",
                accent: .accent,
                title: L10n.tr("highlights.fact.longest_session"),
                value: duration(report.longest),
                detail: sessionDetail
            ))
        }

        // 6. Longest Consecutive Listening Streak (最长连续聆听)
        if report.insights.longestStreak >= 2 {
            builtFacts.append(ListeningFunFact(
                id: "longestStreakRecord",
                icon: "bolt.fill",
                accent: .amber,
                title: L10n.tr("highlights.fact.longest_streak"),
                value: L10n.days(report.insights.longestStreak),
                detail: L10n.tr("highlights.fact.longest_streak_detail")
            ))
        }

        // 7. Peak Listening Week (听得最多的一周)
        let weeks = report.periods(.weekOfYear)
        if weeks.count >= 2, let bestWeek = weeks.max(by: { $0.seconds < $1.seconds }), bestWeek.seconds > 0 {
            let weekLabel = L10n.dateYMAbbrD(bestWeek.date)
            builtFacts.append(ListeningFunFact(
                id: "peakWeek",
                icon: "chart.bar.fill",
                accent: .accent,
                title: L10n.tr("highlights.fact.peak_week"),
                value: duration(bestWeek.seconds),
                detail: L10n.fmt("highlights.fact.week_detail_fmt", weekLabel)
            ))
        }

        // 8. Peak Listening Month (听得最多的月份)
        let months = report.periods(.month)
        if months.count >= 2, let bestMonth = months.max(by: { $0.seconds < $1.seconds }), bestMonth.seconds > 0 {
            builtFacts.append(ListeningFunFact(
                id: "peakMonth",
                icon: "sparkles",
                accent: .accent,
                title: L10n.tr("highlights.fact.peak_month"),
                value: L10n.dateYM(bestMonth.date),
                detail: duration(bestMonth.seconds)
            ))
        }

        // 9. Longest Ear-Care Streak (最长连续护耳)
        if report.quietSafeStreak >= 3 {
            builtFacts.append(ListeningFunFact(
                id: "safeStreak",
                icon: "ear.badge.checkmark",
                accent: .teal,
                title: L10n.tr("highlights.fact.safe_streak"),
                value: L10n.days(report.quietSafeStreak),
                detail: L10n.tr("highlights.fact.safe_streak_detail")
            ))
        }

        // 10. Loudest & Softest Day (最响亮的一天 / 最轻柔的一天)
        if let hiDay = report.loudestDay, let hiDb = hiDay.decibels {
            builtFacts.append(ListeningFunFact(
                id: "loudestDay",
                icon: "speaker.wave.3.fill",
                accent: hiDb >= 80 ? .volume : .accent,
                title: L10n.tr("highlights.fact.loudest_day"),
                value: "\(hiDb.formatted(.number.precision(.fractionLength(1)))) dB",
                detail: L10n.dateYMAbbrD(hiDay.date)
            ))
            if let loDay = report.quietestDay, let loDb = loDay.decibels, (hiDb - loDb) >= 6.0 {
                builtFacts.append(ListeningFunFact(
                    id: "quietestDay",
                    icon: "speaker.wave.1.fill",
                    accent: .teal,
                    title: L10n.tr("highlights.fact.quietest_day"),
                    value: "\(loDb.formatted(.number.precision(.fractionLength(1)))) dB",
                    detail: L10n.dateYMAbbrD(loDay.date)
                ))
            }
        }

        // Compute Weekday vs Weekend Style Tag (for DNA Share Poster) using active-day averages only
        var wdSeconds = 0.0, wdDays = 0, weSeconds = 0.0, weDays = 0
        for day in report.days where day.seconds > 0 {
            let wd = (calendar.component(.weekday, from: day.date) + 5) % 7
            if wd < 5 {
                wdDays += 1
                wdSeconds += day.seconds
            } else {
                weDays += 1
                weSeconds += day.seconds
            }
        }
        let wdAvg = wdDays > 0 ? wdSeconds / Double(wdDays) : 0
        let weAvg = weDays > 0 ? weSeconds / Double(weDays) : 0
        if wdAvg > 0 && weAvg > 0 {
            if weAvg >= wdAvg * 1.12 {
                self.rhythmStyleTag = L10n.tr("highlights.fact.weekend_more")
            } else if wdAvg >= weAvg * 1.12 {
                self.rhythmStyleTag = L10n.tr("highlights.fact.weekday_more")
            } else {
                self.rhythmStyleTag = L10n.tr("highlights.fact.balanced")
            }
        } else {
            self.rhythmStyleTag = nil
        }

        self.facts = builtFacts
    }
}

// MARK: - Apple Fluid Interfaces Physics & Spring Constants

enum ApplePhysics {
    /// Apple Designing Fluid Interfaces exact rubber-banding curve (constant = 0.55).
    static func rubberband(_ overshoot: CGFloat, dimension: CGFloat, constant: CGFloat = 0.55) -> CGFloat {
        guard dimension > 0 else { return 0 }
        return (overshoot * dimension * constant) / (dimension + constant * abs(overshoot))
    }

    /// Apple Designing Fluid Interfaces exact exponential-decay momentum projection.
    static func project(velocity: CGFloat, decelerationRate: CGFloat = 0.998) -> CGFloat {
        (velocity / 1000.0) * decelerationRate / (1.0 - decelerationRate)
    }
}

enum Motion {
    /// Critically damped default UI spring — poised, silky, zero jitter.
    static let fluid = Animation.spring(response: 0.36, dampingFraction: 0.96)
    /// Crisp interactive control spring (tabs, chips, scrubbers).
    static let snappy = Animation.spring(response: 0.25, dampingFraction: 0.92)
    /// Physical release / throw momentum spring.
    static let momentum = Animation.spring(response: 0.42, dampingFraction: 0.80)
    /// Instant press-down tactile feedback.
    static let tactile = Animation.spring(response: 0.18, dampingFraction: 0.92)
    /// Asymmetric press-down curve — snaps immediately under the finger.
    static let tactilePress = Animation.spring(duration: 0.12, bounce: 0.0)
    /// Asymmetric release curve — settles back with gentle spring momentum.
    static let tactileRelease = Animation.spring(duration: 0.24, bounce: 0.12)
}

// MARK: - Curated Apple Hardware Studio Theme Color Engine (8 Light/Dark Calibrated Themes)

enum AppThemeColor: String, CaseIterable, Identifiable, Sendable {
    case sapphire
    case emerald
    case sunset
    case amethyst
    case rose
    case aurora
    case amber
    case graphite

    var id: String { rawValue }

    static func resolved(rawValue: String) -> AppThemeColor {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-ResonanceTheme"),
           args.indices.contains(idx + 1),
           let override = AppThemeColor(rawValue: args[idx + 1]) {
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

    private struct CachedColors {
        let accent: Color
        let accentBright: Color
        let accentDeep: Color
    }

    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    private static let colorTable: [AppThemeColor: CachedColors] = [
        .sapphire: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.024, green: 0.420, blue: 0.980, alpha: 1.0),
                dark: UIColor(red: 0.259, green: 0.576, blue: 1.000, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.220, green: 0.620, blue: 1.000, alpha: 1.0),
                dark: UIColor(red: 0.460, green: 0.780, blue: 1.000, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.012, green: 0.275, blue: 0.780, alpha: 1.0),
                dark: UIColor(red: 0.120, green: 0.380, blue: 0.880, alpha: 1.0)
            )
        ),
        .emerald: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.051, green: 0.588, blue: 0.408, alpha: 1.0),
                dark: UIColor(red: 0.184, green: 0.820, blue: 0.557, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.176, green: 0.769, blue: 0.553, alpha: 1.0),
                dark: UIColor(red: 0.412, green: 0.922, blue: 0.706, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.024, green: 0.412, blue: 0.282, alpha: 1.0),
                dark: UIColor(red: 0.086, green: 0.580, blue: 0.388, alpha: 1.0)
            )
        ),
        .sunset: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.910, green: 0.341, blue: 0.133, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.482, blue: 0.259, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.996, green: 0.545, blue: 0.322, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.678, blue: 0.459, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.710, green: 0.212, blue: 0.055, alpha: 1.0),
                dark: UIColor(red: 0.820, green: 0.310, blue: 0.125, alpha: 1.0)
            )
        ),
        .amethyst: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.427, green: 0.267, blue: 0.898, alpha: 1.0),
                dark: UIColor(red: 0.620, green: 0.482, blue: 1.000, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.588, green: 0.431, blue: 0.988, alpha: 1.0),
                dark: UIColor(red: 0.761, green: 0.659, blue: 1.000, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.294, green: 0.161, blue: 0.698, alpha: 1.0),
                dark: UIColor(red: 0.443, green: 0.314, blue: 0.855, alpha: 1.0)
            )
        ),
        .rose: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.859, green: 0.216, blue: 0.408, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.388, blue: 0.573, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.973, green: 0.408, blue: 0.580, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.580, blue: 0.722, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.659, green: 0.118, blue: 0.294, alpha: 1.0),
                dark: UIColor(red: 0.808, green: 0.216, blue: 0.416, alpha: 1.0)
            )
        ),
        .aurora: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.031, green: 0.533, blue: 0.659, alpha: 1.0),
                dark: UIColor(red: 0.149, green: 0.769, blue: 0.878, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.149, green: 0.729, blue: 0.855, alpha: 1.0),
                dark: UIColor(red: 0.388, green: 0.882, blue: 0.961, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.016, green: 0.373, blue: 0.478, alpha: 1.0),
                dark: UIColor(red: 0.067, green: 0.545, blue: 0.663, alpha: 1.0)
            )
        ),
        .amber: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.769, green: 0.478, blue: 0.000, alpha: 1.0),
                dark: UIColor(red: 0.941, green: 0.682, blue: 0.180, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.945, green: 0.671, blue: 0.157, alpha: 1.0),
                dark: UIColor(red: 0.996, green: 0.816, blue: 0.380, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.580, green: 0.333, blue: 0.000, alpha: 1.0),
                dark: UIColor(red: 0.753, green: 0.494, blue: 0.059, alpha: 1.0)
            )
        ),
        .graphite: CachedColors(
            accent: dynamic(
                light: UIColor(red: 0.227, green: 0.259, blue: 0.322, alpha: 1.0),
                dark: UIColor(red: 0.451, green: 0.510, blue: 0.600, alpha: 1.0)
            ),
            accentBright: dynamic(
                light: UIColor(red: 0.408, green: 0.459, blue: 0.545, alpha: 1.0),
                dark: UIColor(red: 0.635, green: 0.698, blue: 0.788, alpha: 1.0)
            ),
            accentDeep: dynamic(
                light: UIColor(red: 0.129, green: 0.153, blue: 0.196, alpha: 1.0),
                dark: UIColor(red: 0.298, green: 0.345, blue: 0.424, alpha: 1.0)
            )
        )
    ]

    var accent: Color {
        Self.colorTable[self]!.accent
    }

    var accentBright: Color {
        Self.colorTable[self]!.accentBright
    }

    var accentDeep: Color {
        Self.colorTable[self]!.accentDeep
    }

    /// Overhead ambient softbox glow harmonized with the selected theme color.
    func stageSpotlight(scheme: ColorScheme) -> [Color] {
        switch self {
        case .sapphire:
            return scheme == .dark
                ? [Color(red: 0.16, green: 0.42, blue: 0.88).opacity(0.44), Color(red: 0.10, green: 0.20, blue: 0.44).opacity(0.18), .clear]
                : [Color(red: 0.62, green: 0.79, blue: 1.00).opacity(0.46), Color(red: 0.86, green: 0.92, blue: 1.00).opacity(0.22), .clear]
        case .emerald:
            return scheme == .dark
                ? [Color(red: 0.12, green: 0.58, blue: 0.40).opacity(0.40), Color(red: 0.07, green: 0.28, blue: 0.20).opacity(0.16), .clear]
                : [Color(red: 0.58, green: 0.90, blue: 0.76).opacity(0.42), Color(red: 0.86, green: 0.96, blue: 0.92).opacity(0.22), .clear]
        case .sunset:
            return scheme == .dark
                ? [Color(red: 0.82, green: 0.34, blue: 0.16).opacity(0.38), Color(red: 0.38, green: 0.16, blue: 0.08).opacity(0.16), .clear]
                : [Color(red: 1.00, green: 0.76, blue: 0.64).opacity(0.42), Color(red: 1.00, green: 0.92, blue: 0.87).opacity(0.22), .clear]
        case .amethyst:
            return scheme == .dark
                ? [Color(red: 0.46, green: 0.30, blue: 0.88).opacity(0.42), Color(red: 0.22, green: 0.14, blue: 0.44).opacity(0.18), .clear]
                : [Color(red: 0.78, green: 0.71, blue: 1.00).opacity(0.44), Color(red: 0.92, green: 0.89, blue: 1.00).opacity(0.22), .clear]
        case .rose:
            return scheme == .dark
                ? [Color(red: 0.78, green: 0.24, blue: 0.44).opacity(0.40), Color(red: 0.36, green: 0.12, blue: 0.22).opacity(0.16), .clear]
                : [Color(red: 0.99, green: 0.72, blue: 0.82).opacity(0.42), Color(red: 1.00, green: 0.90, blue: 0.94).opacity(0.22), .clear]
        case .aurora:
            return scheme == .dark
                ? [Color(red: 0.12, green: 0.54, blue: 0.68).opacity(0.42), Color(red: 0.07, green: 0.26, blue: 0.36).opacity(0.18), .clear]
                : [Color(red: 0.60, green: 0.88, blue: 0.96).opacity(0.44), Color(red: 0.86, green: 0.96, blue: 0.99).opacity(0.22), .clear]
        case .amber:
            return scheme == .dark
                ? [Color(red: 0.74, green: 0.50, blue: 0.12).opacity(0.38), Color(red: 0.34, green: 0.23, blue: 0.06).opacity(0.16), .clear]
                : [Color(red: 0.98, green: 0.85, blue: 0.58).opacity(0.40), Color(red: 0.99, green: 0.95, blue: 0.84).opacity(0.22), .clear]
        case .graphite:
            return scheme == .dark
                ? [Color(red: 0.34, green: 0.40, blue: 0.50).opacity(0.38), Color(red: 0.18, green: 0.21, blue: 0.26).opacity(0.16), .clear]
                : [Color(red: 0.76, green: 0.80, blue: 0.86).opacity(0.42), Color(red: 0.91, green: 0.93, blue: 0.96).opacity(0.22), .clear]
        }
    }

    /// 5-step calibrated GitHub-style annual contribution heatmap ramp (level 0..4).
    func heatmapColor(level: Int, scheme: ColorScheme) -> Color {
        if level <= 0 {
            return scheme == .dark
                ? Color(red: 0.086, green: 0.106, blue: 0.149)
                : Color(red: 0.933, green: 0.949, blue: 0.969)
        }
        if self == .sapphire {
            if scheme == .dark {
                switch level {
                case 1: return Color(red: 0.075, green: 0.173, blue: 0.314)
                case 2: return Color(red: 0.094, green: 0.306, blue: 0.592)
                case 3: return Color(red: 0.145, green: 0.478, blue: 0.965)
                default: return Color(red: 0.424, green: 0.714, blue: 1.000)
                }
            } else {
                switch level {
                case 1: return Color(red: 0.784, green: 0.878, blue: 1.000)
                case 2: return Color(red: 0.486, green: 0.718, blue: 1.000)
                case 3: return Color(red: 0.169, green: 0.502, blue: 1.000)
                default: return Color(red: 0.000, green: 0.310, blue: 0.843)
                }
            }
        }
        // Perceptually spaced 4-level ramp derived cleanly from each theme's calibrated light/dark tokens
        if scheme == .dark {
            switch level {
            case 1: return accentDeep.opacity(0.42)
            case 2: return accentDeep.opacity(0.76)
            case 3: return accent.opacity(0.92)
            default: return accentBright
            }
        } else {
            switch level {
            case 1: return accentBright.opacity(0.26)
            case 2: return accentBright.opacity(0.56)
            case 3: return accent.opacity(0.86)
            default: return accentDeep
            }
        }
    }

    /// WCAG AA foreground ink for text/icons placed directly on top of a filled `accent` surface.
    func onAccentInk(scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return .white }
        switch self {
        case .amber, .emerald, .aurora, .sunset, .rose:
            return Color(red: 0.05, green: 0.06, blue: 0.09)
        case .sapphire, .amethyst, .graphite:
            return .white
        }
    }
}

private struct AppThemeColorKey: EnvironmentKey {
    static let defaultValue: AppThemeColor = .sapphire
}

extension EnvironmentValues {
    var appThemeColor: AppThemeColor {
        get { self[AppThemeColorKey.self] }
        set { self[AppThemeColorKey.self] = newValue }
    }
}

// MARK: - Resonance 6.0 Apple Hardware Studio Palette (Cupertino Porcelain / Pro Titanium Obsidian)

private final class ObservedThemeStorage: Observable, @unchecked Sendable {
    private let registrar = ObservationRegistrar()
    private let lock: OSAllocatedUnfairLock<AppThemeColor>

    init(initial: AppThemeColor) {
        self.lock = OSAllocatedUnfairLock(initialState: initial)
    }

    var theme: AppThemeColor {
        get {
            registrar.access(self, keyPath: \.theme)
            return lock.withLock { $0 }
        }
        set {
            let needsUpdate = lock.withLock { $0 != newValue }
            guard needsUpdate else { return }
            registrar.withMutation(of: self, keyPath: \.theme) {
                lock.withLock { $0 = newValue }
            }
        }
    }
}

enum Palette {
    private static let themeStorage = ObservedThemeStorage(
        initial: AppThemeColor.resolved(
            rawValue: UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue
        )
    )

    static var currentTheme: AppThemeColor {
        themeStorage.theme
    }

    static func setTheme(_ theme: AppThemeColor) {
        themeStorage.theme = theme
    }

    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    // Optical Studio Backgrounds
    static let canvas = dynamic(
        light: UIColor(red: 0.949, green: 0.957, blue: 0.973, alpha: 1.0), // Luminous Cupertino Porcelain #F2F4F8
        dark: UIColor(red: 0.024, green: 0.027, blue: 0.039, alpha: 1.0)   // Pro Studio Obsidian #06070A
    )
    static let surface = dynamic(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),       // Crisp Optical White
        dark: UIColor(red: 0.075, green: 0.082, blue: 0.106, alpha: 1.0)   // Machined Anodized Titanium #13151B
    )
    static let surfaceElevated = dynamic(
        light: UIColor(red: 0.914, green: 0.929, blue: 0.957, alpha: 1.0), // Soft Silver Mist
        dark: UIColor(red: 0.125, green: 0.137, blue: 0.173, alpha: 1.0)   // Brushed Space Slate
    )
    static let innerWell = dynamic(
        light: UIColor(red: 0.04, green: 0.09, blue: 0.20, alpha: 0.055),
        dark: UIColor(red: 0.85, green: 0.91, blue: 1.0, alpha: 0.08)
    )
    static let hairline = dynamic(
        light: UIColor(red: 0.04, green: 0.09, blue: 0.20, alpha: 0.075),
        dark: UIColor(red: 0.85, green: 0.92, blue: 1.0, alpha: 0.11)
    )
    static let muted = dynamic(
        light: UIColor(red: 0.345, green: 0.373, blue: 0.435, alpha: 1.0),
        dark: UIColor(red: 0.580, green: 0.616, blue: 0.690, alpha: 1.0)
    )
    static let subtleInk = Color(uiColor: UIColor { traits in
        if traits.accessibilityContrast == .high {
            return UIColor.label.resolvedColor(with: traits)
        }
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.638, green: 0.677, blue: 0.753, alpha: 1)
            : UIColor(red: 0.365, green: 0.404, blue: 0.466, alpha: 1)
    })

    static var accentInk: Color {
        let light = UIColor(currentTheme.accentDeep)
        let dark = UIColor(currentTheme.accentBright)
        return Color(uiColor: UIColor { traits in
            if traits.accessibilityContrast == .high {
                return UIColor.label.resolvedColor(with: traits)
            }
            return (traits.userInterfaceStyle == .dark ? dark : light).resolvedColor(with: traits)
        })
    }

    /// Primary theme accent (default: Apple Spatial Sapphire).
    /// All single-dimension continuous intensity ramps (annual heatmap, 7x24 schedule, monthly calendar, hourly bars)
    /// must stay monotonically within this hue and never jump hues at the top tier.
    static var accent: Color { currentTheme.accent }
    static var accentBright: Color { currentTheme.accentBright }
    static var accentDeep: Color { currentTheme.accentDeep }

    /// Warm micro-anchor (<5% screen area only): today sun icon, streak flame & 7-day dots,
    /// 7-day moving average line, 360° dial bead. Never use for card backgrounds or large text blocks.
    static let amber = dynamic(
        light: UIColor(red: 0.949, green: 0.412, blue: 0.165, alpha: 1.0), // #F2692A
        dark: UIColor(red: 1.0, green: 0.569, blue: 0.278, alpha: 1.0)     // #FF9147
    )
    static let timing = amber

    /// Secondary comparison series (weekend vs weekday, second headphone, typical range band) & `<80 dB(A)` safe status.
    static let teal = dynamic(
        light: UIColor(red: 0.047, green: 0.620, blue: 0.580, alpha: 1.0),
        dark: UIColor(red: 0.220, green: 0.820, blue: 0.760, alpha: 1.0)
    )
    static let safe = teal

    /// High-volume warning (`>=80 dB(A)` exposure threshold & alerts only; never use in duration heatmaps).
    static let volume = dynamic(
        light: UIColor(red: 0.86, green: 0.21, blue: 0.20, alpha: 1.0),
        dark: UIColor(red: 1.0, green: 0.36, blue: 0.34, alpha: 1.0)
    )

    /// Returns true when the 1-decimal displayed exposure level meets or exceeds `80.0 dB(A)`
    /// (prevents `79.96 dB` rendering as `80.0 dB` with a contradictory `<80 dB` safe badge).
    static func isHighExposure(_ decibels: Double) -> Bool {
        guard decibels.isFinite else { return false }
        return (decibels * 10.0).rounded() / 10.0 >= 80.0
    }

    /// Typed semantic color for sound-level thresholds (`>=80.0 dB(A)` warning vs `<80.0 dB(A)` safe).
    static func exposureColor(for decibels: Double) -> Color {
        isHighExposure(decibels) ? volume : teal
    }

    static func barGradient(highlighted: Bool) -> LinearGradient {
        LinearGradient(
            colors: highlighted
                ? [accentBright, accent]
                : [accent.opacity(0.68), accentDeep.opacity(0.42)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func heatmapColor(level: Int, scheme: ColorScheme) -> Color {
        currentTheme.heatmapColor(level: level, scheme: scheme)
    }

    /// Bespoke restrained hardware spotlight tone per product family (real anodized Apple lighting, zero neon slop)
    static func stageSpotlight(for kind: HeadphoneVisualKind?, scheme: ColorScheme) -> [Color] {
        switch kind {
        case .airPodsMax:
            // Starlight Silver & Warm Champagne Aluminum
            return scheme == .dark
                ? [Color(red: 0.34, green: 0.42, blue: 0.56).opacity(0.42), Color(red: 0.20, green: 0.22, blue: 0.28).opacity(0.18), .clear]
                : [Color(red: 0.74, green: 0.82, blue: 0.94).opacity(0.48), Color(red: 0.92, green: 0.94, blue: 0.98).opacity(0.24), .clear]
        case .airPodsPro, .airPodsProCase, .genericInEar:
            // Ceramic Pearl & Glacial Sapphire
            return scheme == .dark
                ? [Color(red: 0.14, green: 0.44, blue: 0.92).opacity(0.46), Color(red: 0.08, green: 0.24, blue: 0.56).opacity(0.18), .clear]
                : [Color(red: 0.58, green: 0.78, blue: 1.0).opacity(0.44), Color(red: 0.84, green: 0.91, blue: 1.0).opacity(0.22), .clear]
        case .airPodsOpen, .airPodsClassic, .genericOpenEar, .genericEarClip:
            // Pure Daylight Mist & Crisp Cobalt
            return scheme == .dark
                ? [Color(red: 0.16, green: 0.54, blue: 0.66).opacity(0.42), Color(red: 0.08, green: 0.28, blue: 0.38).opacity(0.16), .clear]
                : [Color(red: 0.64, green: 0.86, blue: 0.92).opacity(0.42), Color(red: 0.88, green: 0.95, blue: 0.98).opacity(0.20), .clear]
        case .studioOverEar:
            // Machined Graphite & Warm Studio Tungsten
            return scheme == .dark
                ? [Color(red: 0.56, green: 0.36, blue: 0.22).opacity(0.38), Color(red: 0.24, green: 0.16, blue: 0.12).opacity(0.15), .clear]
                : [Color(red: 0.92, green: 0.80, blue: 0.70).opacity(0.42), Color(red: 0.96, green: 0.92, blue: 0.88).opacity(0.20), .clear]
        case .unknown, nil:
            // All Headphones: Harmonizes with user-selected Studio Theme Color
            return currentTheme.stageSpotlight(scheme: scheme)
        }
    }
}

// MARK: - Photographic Studio Atmosphere Backdrop (Reacts Subtly to Active Headphone & Theme)

struct StudioAtmosphereBackdrop: View {
    var spotlightKind: HeadphoneVisualKind? = nil
    @Environment(\.colorScheme) private var scheme
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let colors = spotlightKind == nil ? themeColor.stageSpotlight(scheme: scheme) : Palette.stageSpotlight(for: spotlightKind, scheme: scheme)
        ZStack(alignment: .top) {
            Palette.canvas

            // Overhead photographic softbox cone (zero GeometryReader layout thrash!)
            RadialGradient(
                colors: colors,
                center: UnitPoint(x: 0.5, y: 0.14),
                startRadius: 12,
                endRadius: 380
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: spotlightKind)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: themeColor)

            // Subtle bottom optical ambient reflection for native Liquid Glass tab bar refraction
            RadialGradient(
                colors: scheme == .dark
                    ? [themeColor.accent.opacity(0.14), .clear]
                    : [themeColor.accentBright.opacity(0.12), .clear],
                center: UnitPoint(x: 0.5, y: 1.0),
                startRadius: 10,
                endRadius: 310
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: themeColor)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Sculpted Tactile Bento Card (Hardware shadowPath — Zero Offscreen Pass at 120Hz!)

struct SculptedBentoCard<Content: View>: View {
    var padding: CGFloat = 18
    var cornerRadius: CGFloat = 26
    var spacing: CGFloat = 12
    var fillsHeight: Bool = false
    @ViewBuilder let content: Content

    @Environment(\.colorScheme) private var scheme

    init(
        padding: CGFloat = 18,
        cornerRadius: CGFloat = 26,
        spacing: CGFloat = 12,
        fillsHeight: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.spacing = spacing
        self.fillsHeight = fillsHeight
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: spacing) {
            content
        }
        .padding(padding)
        .frame(
            maxWidth: .infinity,
            maxHeight: fillsHeight ? .infinity : nil,
            alignment: fillsHeight ? .topLeading : .leading
        )
        .background {
            // Putting .shadow directly on the solid shape uses a hardware shadowPath (0 offscreen rasterization!)
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.30 : 0.055),
                    radius: scheme == .dark ? 14 : 16,
                    x: 0,
                    y: scheme == .dark ? 6 : 6
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color.white.opacity(0.15), Color.white.opacity(0.04)]
                        : [Color.white.opacity(0.95), Color.black.opacity(0.055)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        }
    }
}

struct EditorialRule: View {
    var opacity: Double = 1.0
    var body: some View {
        Rectangle()
            .fill(Palette.hairline.opacity(opacity))
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }
}

/// Elevated solid surface for transient floating chart loupes inside scroll views (never stacks `.glassEffect` inside scroll content).
private struct StudioFloatingLoupeModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .background {
                Capsule()
                    .fill(Palette.surfaceElevated)
                    .shadow(
                        color: Color.black.opacity(scheme == .dark ? 0.42 : 0.14),
                        radius: 10,
                        y: 4
                    )
            }
            .overlay {
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: scheme == .dark
                                ? [Color.white.opacity(0.22), Color.white.opacity(0.06)]
                                : [Color.white.opacity(0.96), Color.black.opacity(0.08)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.75
                    )
            }
    }
}

extension View {
    func studioFloatingLoupe() -> some View {
        modifier(StudioFloatingLoupeModifier())
    }
}

// MARK: - Downsampled & Shadow-Baked Hardware Render Cache (Thread-Safe + Off-Main Prewarm)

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
        let clamped = min(3.0, max(2.0, scale))
        scaleLock.withLock { $0 = clamped }
    }

    private var activeScale: CGFloat {
        scaleLock.withLock { $0 }
    }

    private func metrics(for size: CGFloat) -> (quantized: Int, qSize: CGFloat, pad: CGFloat) {
        // 3 canonical render buckets matching all list/card/hero sizes so prewarm hits 100% of views
        let quantized: Int
        if size <= 56 {
            quantized = 48
        } else if size <= 160 {
            quantized = 160
        } else {
            quantized = 210
        }
        let qSize = CGFloat(quantized)
        let pad = ceil(max(10, qSize * 0.24))
        return (quantized, qSize, pad)
    }

    private func cacheKey(assetName: String, quantized: Int, isDark: Bool) -> NSString {
        "\(assetName)-\(quantized)-\(isDark ? 1 : 0)" as NSString
    }

    func cached(assetName: String, size: CGFloat, isDark: Bool) -> (image: UIImage, pad: CGFloat)? {
        let m = metrics(for: size)
        let key = cacheKey(assetName: assetName, quantized: m.quantized, isDark: isDark)
        guard let hit = cache.object(forKey: key) else { return nil }
        return (hit, m.pad * (size / m.qSize))
    }

    private static func loadHardwareSourceImage(named assetName: String, maxPixelSize: Int) -> UIImage? {
        if let url = Bundle.main.url(forResource: assetName, withExtension: "heic", subdirectory: "HardwareAssets"),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                kCGImageSourceShouldCacheImmediately: true
            ]
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) {
                return UIImage(cgImage: cg)
            }
        }
        return UIImage(named: assetName)
    }

    func rendered(assetName: String, size: CGFloat, isDark: Bool) -> (image: UIImage, pad: CGFloat)? {
        let m = metrics(for: size)
        let scaledPad = m.pad * (size / m.qSize)
        let key = cacheKey(assetName: assetName, quantized: m.quantized, isDark: isDark)
        if let hit = cache.object(forKey: key) {
            return (hit, scaledPad)
        }
        let renderScale = activeScale
        guard let source = Self.loadHardwareSourceImage(named: assetName, maxPixelSize: Int(ceil(m.qSize * renderScale))) else { return nil }

        let totalSide = m.qSize + m.pad * 2
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = false

        let rendered = UIGraphicsImageRenderer(size: CGSize(width: totalSide, height: totalSide), format: format).image { ctx in
            let cg = ctx.cgContext
            let aspect = source.size.width / max(source.size.height, 1)
            let drawW = aspect >= 1 ? m.qSize : m.qSize * aspect
            let drawH = aspect >= 1 ? m.qSize / aspect : m.qSize
            let targetRect = CGRect(
                x: (totalSide - drawW) / 2.0,
                y: (totalSide - drawH) / 2.0,
                width: drawW,
                height: drawH
            )

            // Single crisp pass: bake one soft optical shadow without double-drawing semi-transparent alpha edges!
            cg.saveGState()
            cg.setShadow(
                offset: CGSize(width: 0, height: max(2, m.qSize * (isDark ? 0.045 : 0.05))),
                blur: max(3, m.qSize * (isDark ? 0.085 : 0.075)) * 2.0,
                color: UIColor.black.withAlphaComponent(isDark ? 0.44 : 0.15).cgColor
            )
            source.draw(in: targetRect)
            cg.restoreGState()
        }

        let cost = Int(rendered.size.width * rendered.scale * rendered.size.height * rendered.scale * 4)
        cache.setObject(rendered, forKey: key, cost: cost)
        return (rendered, scaledPad)
    }

    func renderAsync(assetName: String, size: CGFloat, isDark: Bool) async -> (image: UIImage, pad: CGFloat)? {
        let m = metrics(for: size)
        let scaledPad = m.pad * (size / m.qSize)
        let key = cacheKey(assetName: assetName, quantized: m.quantized, isDark: isDark)
        if let hit = cache.object(forKey: key) {
            return (hit, scaledPad)
        }
        let keyStr = key as String
        let task: Task<UIImage?, Never> = inFlightLock.withLock { inflight in
            if let existing = inflight[keyStr] {
                return existing
            }
            let created = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
                guard let self else { return nil }
                defer {
                    _ = self.inFlightLock.withLock { $0.removeValue(forKey: keyStr) }
                }
                return self.rendered(assetName: assetName, size: m.qSize, isDark: isDark)?.image
            }
            inflight[keyStr] = created
            return created
        }
        guard let image = await task.value else { return nil }
        return (image, scaledPad)
    }

    /// Warms standard Gear gallery & list sizes on a background thread so tab switches hit RAM directly.
    func prewarm(headphones: [Headphones]) {
        let slice = Array(headphones.prefix(16))
        guard !slice.isEmpty else { return }
        Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            let (currentDark, scale) = await MainActor.run { () -> (Bool, CGFloat) in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first
                let traits = keyWindow?.traitCollection ?? UITraitCollection.current
                return (traits.userInterfaceStyle == .dark, traits.displayScale)
            }
            self.updateDisplayScale(scale)

            var thumbAssets: [String] = []
            var seenThumb: Set<String> = []
            var heroAssets: Set<String> = []
            for (idx, hp) in slice.enumerated() {
                let asset = hp.productAssetName
                if seenThumb.insert(asset).inserted {
                    thumbAssets.append(asset)
                }
                if idx < 6 {
                    heroAssets.insert(asset)
                }
            }

            let pending = self.prewarmLock.withLock { warmed -> [String] in
                var todo: [String] = []
                for asset in thumbAssets {
                    let warmKey = "\(asset)#\(currentDark ? 1 : 0)"
                    let stillCached = self.cached(assetName: asset, size: 48, isDark: currentDark) != nil
                    if !stillCached || warmed.insert(warmKey).inserted {
                        warmed.insert(warmKey)
                        todo.append(asset)
                    }
                }
                return todo
            }
            for asset in pending {
                _ = self.rendered(assetName: asset, size: 48, isDark: currentDark)
                if heroAssets.contains(asset) {
                    _ = self.rendered(assetName: asset, size: 160, isDark: currentDark)
                    _ = self.rendered(assetName: asset, size: 210, isDark: currentDark)
                }
            }
        }
    }
}

// MARK: - Photorealistic Studio Hardware Render (Zero Offscreen Shadow Passes, Off-Main Decode + Smooth Reveal)

private struct HardwareLoadingPlaceholder: View {
    let fallbackSymbol: String
    let size: CGFloat
    let isDark: Bool
    let reduceMotion: Bool

    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            (isDark ? Color.white : Palette.accent).opacity(isDark ? (pulse ? 0.13 : 0.06) : (pulse ? 0.14 : 0.06)),
                            (isDark ? Palette.accent : Color.secondary).opacity(isDark ? 0.05 : 0.04),
                            .clear
                        ],
                        center: .center,
                        startRadius: size * 0.04,
                        endRadius: size * 0.50
                    )
                )
                .frame(width: size * 0.96, height: size * 0.96)

            Image(systemName: fallbackSymbol)
                .resizable()
                .scaledToFit()
                .padding(size * 0.23)
                .foregroundStyle(.secondary.opacity(isDark ? (pulse ? 0.52 : 0.28) : (pulse ? 0.46 : 0.24)))
                .frame(width: size, height: size)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onDisappear {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { pulse = false }
        }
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

    private var resolvedAssetName: String {
        assetName ?? kind.assetName
    }

    private var renderKey: String {
        "\(resolvedAssetName)-\(Int(size.rounded()))-\(scheme == .dark ? 1 : 0)"
    }

    private var isWhiteShell: Bool {
        switch resolvedAssetName {
        case "HardwareBeatsInEar",
             "HardwareHeadphonesStudio",
             "HardwareGenericOverEar",
             "HardwareGenericInEar",
             "HardwareGenericEarClip",
             "HardwareHuaweiFreeBudsPro4",
             "HardwareHuaweiFreeBudsOpen",
             "HardwareHuaweiFreeClip",
             "HardwareHuaweiFreeArc",
             "HardwareHuaweiFreeLace",
             "HardwareHuaweiFreeBudsStudio",
             "HardwareRedmiBuds",
             "HardwareRedmiOverEar",
             "HardwareOnePlusBuds",
             "HardwareIQOOTWS",
             "HardwareHonorEarbuds",
             "HardwareRealmeBuds",
             "HardwareSonyWH",
             "HardwareBoseEarbuds",
             "HardwareBoseOpen",
             "HardwareSennheiserOverEar",
             "HardwareSennheiserMTW",
             "HardwareShokzOpenRun",
             "HardwareMarshallOverEar",
             "HardwareMarshallBuds",
             "HardwareJBLOverEar",
             "HardwareNothingEar",
             "HardwareSoundcoreOverEar",
             "HardwareSoundcoreBuds",
             "HardwareEdifierOverEar",
             "HardwareEdifierBuds",
             "HardwareBWOverEar",
             "HardwareBWBuds",
             "HardwareBOBuds",
             "HardwareQCYOverEar",
             "HardwareBaseusBuds",
             "HardwareBaseusOverEar",
             "Hardware1MoreBuds",
             "Hardware1MoreOverEar",
             "HardwareFIILBuds",
             "HardwareRoseTechnicsBuds",
             "HardwareNankBone",
             "HardwareFiiOBuds",
             "HardwareFiiOOverEar",
             "HardwareUGREENOverEar",
             "HardwareSoundPEATSBuds",
             "HardwareSanagClip",
             "HardwareCleerOpen",
             "HardwareOladanceOpen",
             "HardwareHiFiMANOverEar":
            return false
        case "HardwareGenericOpenEar",
             "HardwareHuaweiFreeBudsPro",
             "HardwareHuaweiFreeBuds4",
             "HardwareHuaweiFreeBudsI",
             "HardwareXiaomiBuds",
             "HardwareXiaomiBudsPro",
             "HardwareXiaomiOpenWear",
             "HardwareRedmiBudsOpen",
             "HardwareOppoEnco",
             "HardwareOppoEncoOpen",
             "HardwareOppoEncoClip",
             "HardwareVivoTWS",
             "HardwareVivoTWSAir",
             "HardwareHonorOpen",
             "HardwareHonorOpenFit",
             "HardwareMeizuBuds",
             "HardwareSonyWF",
             "HardwareBoseQC",
             "HardwareSamsungBuds",
             "HardwareShokzOpenFit",
             "HardwareJBLBuds",
             "HardwareBOOverEar",
             "HardwareQCYBuds",
             "HardwareMoondropBuds",
             "HardwareMoondropOverEar",
             "HardwareNankOpen",
             "HardwareUGREENBuds":
            return true
        default:
            break
        }
        switch kind {
        case .airPodsPro, .airPodsProCase, .airPodsOpen, .airPodsClassic:
            return true
        default:
            return false
        }
    }

    var body: some View {
        let isDark = scheme == .dark
        let cacheHit = HardwareRenderCache.shared.cached(assetName: resolvedAssetName, size: size, isDark: isDark)
        let stateHit: (image: UIImage, pad: CGFloat)? = {
            if let loaded = asyncResult, loaded.key == renderKey {
                return (loaded.image, loaded.pad)
            }
            return nil
        }()
        let immediate: (image: UIImage, pad: CGFloat)? = {
            if let stateHit { return stateHit }
            if let cacheHit { return cacheHit }
            if synchronous {
                return HardwareRenderCache.shared.rendered(assetName: resolvedAssetName, size: size, isDark: isDark)
            }
            return nil
        }()
        let isInstantReady = synchronous || (cacheHit != nil && stateHit == nil) || (revealedKey == renderKey && isSharpRevealed)
        let isMissingImage = immediate == nil

        ZStack {
            // Feather-soft cool studio backdrop behind white ceramic AirPods in Light mode
            if !isDark && isWhiteShell && size >= 90 {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.78, green: 0.84, blue: 0.93).opacity(0.24),
                                Color(red: 0.85, green: 0.90, blue: 0.96).opacity(0.09),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.05,
                            endRadius: size * 0.48
                        )
                    )
                    .frame(width: size * 1.06, height: size * 1.06)
            }

            if isMissingImage || (!isInstantReady && !reduceMotion) {
                HardwareLoadingPlaceholder(
                    fallbackSymbol: kind.fallbackSymbol,
                    size: size,
                    isDark: isDark,
                    reduceMotion: reduceMotion
                )
                .opacity(isMissingImage ? 1.0 : 0.0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: isMissingImage)
            }

            if let ready = immediate {
                Image(uiImage: ready.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size + ready.pad * 2, height: size + ready.pad * 2)
                    .opacity(isInstantReady ? 1.0 : 0.0)
                    .scaleEffect(isInstantReady || reduceMotion ? 1.0 : 0.96)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isMissingImage) { _, missing in
            if missing && !synchronous {
                evictionRetry &+= 1
            }
        }
        .task(id: "\(renderKey)#\(evictionRetry)") {
            guard !synchronous else { return }
            let key = renderKey
            if let hit = HardwareRenderCache.shared.cached(assetName: resolvedAssetName, size: size, isDark: isDark) {
                // Pin cache hit in @State so an NSCache eviction can never blank out an on-screen card.
                if asyncResult?.key != key {
                    asyncResult = (key, hit.image, hit.pad)
                }
                revealedKey = key
                isSharpRevealed = true
                return
            }
            if revealedKey != key {
                isSharpRevealed = false
            }
            if let rendered = await HardwareRenderCache.shared.renderAsync(
                assetName: resolvedAssetName,
                size: size,
                isDark: isDark
            ), !Task.isCancelled {
                asyncResult = (key, rendered.image, rendered.pad)
                if reduceMotion {
                    revealedKey = key
                    isSharpRevealed = true
                } else {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    withAnimation(.smooth(duration: 0.26, extraBounce: 0.0)) {
                        revealedKey = key
                        isSharpRevealed = true
                    }
                }
            }
        }
    }
}

// MARK: - Serene Spatial Acoustic Wave Sculpture (Used on "All Headphones" Hero Stage & Animated Onboarding)

struct LivingAcousticCore: View {
    let hours: [Double]
    var deviceShares: [(color: Color, share: Double)] = []
    var badgeText: String? = nil
    var subBadgeText: String? = nil
    var size: CGFloat = 214
    var animated: Bool = false

    private let precomputedCurve: [Double]

    private static let sampleCount = 96
    private static let sampleEnvelopes: [Double] = (0...sampleCount).map { s in
        let t = Double(s) / Double(sampleCount)
        return pow(sin(t * .pi), 1.35)
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appThemeColor) private var themeColor

    init(
        hours: [Double],
        deviceShares: [(color: Color, share: Double)] = [],
        badgeText: String? = nil,
        subBadgeText: String? = nil,
        size: CGFloat = 214,
        animated: Bool = false
    ) {
        self.hours = hours
        self.deviceShares = deviceShares
        self.badgeText = badgeText
        self.subBadgeText = subBadgeText
        self.size = size
        self.animated = animated

        let count = 24
        if hours.isEmpty {
            self.precomputedCurve = (0..<count).map { i in
                let x = Double(i) / Double(count - 1)
                return 0.18 + 0.72 * pow(sin(x * .pi), 1.6)
            }
        } else {
            let maxVal = max(hours.max() ?? 1, 1)
            let raw = (0..<count).map { h in hours.indices.contains(h) ? hours[h] / maxVal : 0 }
            self.precomputedCurve = (0..<count).map { h in
                let prev = raw[(h + count - 1) % count]
                let curr = raw[h]
                let next = raw[(h + 1) % count]
                return 0.22 * prev + 0.56 * curr + 0.22 * next
            }
        }
    }

    var body: some View {
        let _ = themeColor
        if animated && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: scenePhase != .active)) { timeline in
                waveSculpture(phase: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            waveSculpture(phase: 0)
        }
    }

    private func waveSculpture(phase: Double) -> some View {
        let curve = precomputedCurve
        let auraBreath = animated ? (1.0 + 0.08 * sin(phase * 1.15)) : 1.0
        let accent = Palette.accent
        let accentBright = Palette.accentBright
        let teal = Palette.teal
        let isDark = scheme == .dark

        return ZStack {
            // Whisper-soft atmospheric sapphire aura breathing in open space
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            accent.opacity(isDark ? 0.30 : 0.16),
                            accentBright.opacity(isDark ? 0.12 : 0.06),
                            .clear
                        ],
                        center: .center,
                        startRadius: 12,
                        endRadius: size * 0.78
                    )
                )
                .frame(width: size * 1.55, height: size * 0.76)
                .scaleEffect(auraBreath)

            // Three-layer gossamer Apple Spatial Audio wave sculpture
            Canvas { ctx, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height
                let midY = h * 0.54
                let maxAmp = h * 0.36
                let samples = Self.sampleCount
                let envelopes = Self.sampleEnvelopes

                func sampleEnergy(sampleIndex s: Int, t: Double) -> Double {
                    let pos = t * Double(curve.count - 1)
                    let i0 = min(curve.count - 1, max(0, Int(floor(pos))))
                    let i1 = min(curve.count - 1, i0 + 1)
                    let f = pos - Double(i0)
                    let smoothF = f * f * (3 - 2 * f)
                    let val = curve[i0] * (1 - smoothF) + curve[i1] * smoothF
                    let breathe = animated ? (0.88 + 0.14 * sin(phase * 1.35 + t * 5.2)) : 1.0
                    return envelopes[s] * (0.14 + 0.86 * val) * breathe
                }

                // Subtle horizon baseline
                var horizon = Path()
                horizon.move(to: CGPoint(x: w * 0.06, y: midY))
                horizon.addLine(to: CGPoint(x: w * 0.94, y: midY))
                ctx.stroke(
                    horizon,
                    with: .linearGradient(
                        Gradient(colors: [.clear, accent.opacity(isDark ? 0.28 : 0.18), .clear]),
                        startPoint: CGPoint(x: w * 0.06, y: midY),
                        endPoint: CGPoint(x: w * 0.94, y: midY)
                    ),
                    lineWidth: 0.9
                )

                let layers: [(scale: Double, phase: Double, speed: Double, fillTop: Color, fillBottom: Color, stroke: Color, width: CGFloat)] = [
                    (
                        0.72, 1.35, -1.15,
                        accentBright.opacity(isDark ? 0.22 : 0.14),
                        .clear,
                        accentBright.opacity(isDark ? 0.36 : 0.26),
                        1.4
                    ),
                    (
                        0.88, -0.75, 1.55,
                        teal.opacity(isDark ? 0.24 : 0.15),
                        .clear,
                        teal.opacity(isDark ? 0.45 : 0.34),
                        1.6
                    ),
                    (
                        1.0, 0.0, 1.95,
                        accent.opacity(isDark ? 0.42 : 0.25),
                        accent.opacity(0.02),
                        accent,
                        2.6
                    )
                ]

                for layer in layers {
                    var upper = Path()
                    var lower = Path()
                    var fillRibbon = Path()
                    var lowerPoints: [CGPoint] = []
                    lowerPoints.reserveCapacity(samples + 1)
                    let travel = animated ? phase * layer.speed : 0.0

                    for s in 0...samples {
                        let t = Double(s) / Double(samples)
                        let x = w * (0.04 + 0.92 * t)
                        let energy = sampleEnergy(sampleIndex: s, t: t)
                        let carrier = 0.72 + 0.28 * sin(t * .pi * 5.0 + layer.phase + travel)
                        let amp = maxAmp * layer.scale * energy * carrier
                        let topPt = CGPoint(x: x, y: midY - amp)
                        let botPt = CGPoint(x: x, y: midY + amp * 0.54)
                        lowerPoints.append(botPt)
                        if s == 0 {
                            upper.move(to: topPt)
                            lower.move(to: botPt)
                            fillRibbon.move(to: topPt)
                        } else {
                            upper.addLine(to: topPt)
                            lower.addLine(to: botPt)
                            fillRibbon.addLine(to: topPt)
                        }
                    }
                    for botPt in lowerPoints.reversed() {
                        fillRibbon.addLine(to: botPt)
                    }
                    fillRibbon.closeSubpath()

                    ctx.fill(
                        fillRibbon,
                        with: .linearGradient(
                            Gradient(colors: [layer.fillTop, layer.fillBottom, layer.fillTop.opacity(0.35)]),
                            startPoint: CGPoint(x: w / 2, y: midY - maxAmp),
                            endPoint: CGPoint(x: w / 2, y: midY + maxAmp * 0.56)
                        )
                    )
                    ctx.stroke(
                        upper,
                        with: .linearGradient(
                            Gradient(colors: [layer.stroke.opacity(0.15), layer.stroke, accentBright.opacity(layer.scale == 1.0 ? 0.85 : 0.35), layer.stroke, layer.stroke.opacity(0.15)]),
                            startPoint: CGPoint(x: w * 0.04, y: midY),
                            endPoint: CGPoint(x: w * 0.96, y: midY)
                        ),
                        style: StrokeStyle(lineWidth: layer.width, lineCap: .round, lineJoin: .round)
                    )
                    ctx.stroke(
                        lower,
                        with: .color(layer.stroke.opacity(0.28)),
                        style: StrokeStyle(lineWidth: max(1.0, layer.width * 0.55), lineCap: .round, lineJoin: .round)
                    )
                }

                // Crisp sculpted vertical acoustic resonance bars gently breathing at wave center
                let barCount = 21
                let barSpacing = (w * 0.78) / CGFloat(barCount - 1)
                let startX = w * 0.11
                for i in 0..<barCount {
                    let t = Double(i) / Double(barCount - 1)
                    let sIdx = min(samples, Int((t * Double(samples)).rounded()))
                    let e = sampleEnergy(sampleIndex: sIdx, t: t)
                    let pulse = animated ? (0.82 + 0.24 * sin(phase * 2.4 - Double(i) * 0.42)) : 1.0
                    let barH = max(4.0, maxAmp * 0.92 * e * pulse)
                    let x = startX + CGFloat(i) * barSpacing
                    let rect = CGRect(x: x - 1.6, y: midY - barH * 0.68, width: 3.2, height: barH)
                    let capsule = Path(roundedRect: rect, cornerRadius: 1.6)
                    let barColor = e > 0.78
                        ? accentBright.opacity(isDark ? 0.94 : 0.88)
                        : accent.opacity(isDark ? (0.35 + 0.55 * e) : (0.24 + 0.60 * e))
                    ctx.fill(capsule, with: .color(barColor))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: size * 0.86)

            // Whisper-clean minimal floating pill at bottom (only when badgeText is set)
            if let badgeText, !badgeText.isEmpty {
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        if !deviceShares.isEmpty {
                            HStack(spacing: -2.5) {
                                ForEach(Array(deviceShares.prefix(4).enumerated()), id: \.offset) { _, seg in
                                    Circle()
                                        .fill(seg.color)
                                        .frame(width: 7, height: 7)
                                        .overlay(Circle().strokeBorder(Palette.surface, lineWidth: 1))
                                }
                            }
                        } else {
                            Image(systemName: "waveform")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(accent)
                                .symbolEffect(.variableColor.iterative.reversing, options: .repeating, isActive: animated && !reduceMotion && scenePhase == .active)
                        }
                        Text(badgeText)
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        if let subBadgeText, !subBadgeText.isEmpty {
                            Text("· \(subBadgeText)")
                                .font(.caption2.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                        }
                    }
                    .padding(.horizontal, 12).padding(.vertical, 5.5)
                    .background(
                        (isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.86)),
                        in: Capsule()
                    )
                    .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 0.6))
                }
                .frame(height: size)
                .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Ambient 24-Hour Radial Halo Ring Drawn Behind Floating Hero Hardware

struct AmbientAcousticHalo: View {
    let hours: [Double]
    var tint: Color = Palette.accent
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseR = min(size.width, size.height) * 0.39
            let maxVal = max(hours.max() ?? 1, 1)

            // Fine concentric studio reference ring
            let ringRect = CGRect(x: center.x - baseR, y: center.y - baseR, width: baseR * 2, height: baseR * 2)
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)),
                lineWidth: 0.75
            )

            // 48 luminous micro-pulses interpolating the 24h listening rhythm around the AirPods
            let r0 = baseR + 4.0
            let maxLen = min(20.0, max(4.0, min(size.width, size.height) * 0.5 - r0 - 2.0))
            for i in 0..<48 {
                let hrFloat = Double(i) / 2.0
                let h0 = Int(hrFloat) % 24
                let h1 = (h0 + 1) % 24
                let frac = hrFloat - floor(hrFloat)
                let val = (hours.indices.contains(h0) ? hours[h0] : 0) * (1 - frac)
                        + (hours.indices.contains(h1) ? hours[h1] : 0) * frac
                let ratio = val / maxVal
                let rad = (Double(i) / 48.0) * (.pi * 2.0) - .pi / 2.0
                let len = 3.5 + ratio * (maxLen - 3.5)
                let r1 = r0 + len
                var p = Path()
                p.move(to: CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0))
                p.addLine(to: CGPoint(x: center.x + cos(rad) * r1, y: center.y + sin(rad) * r1))

                let alpha = ratio > 0.05 ? (0.16 + 0.56 * ratio) : 0.06
                context.stroke(
                    p,
                    with: .color(tint.opacity(alpha)),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Luminous Progress Meter & Sliding Liquid Glass Segmented Switch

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
        AnimatableProgressCanvas(
            fraction: clamped,
            color: color,
            trackColor: trackColor
        )
        .frame(height: height)
        .animation(reduceMotion ? nil : .smooth(duration: 0.36, extraBounce: 0.0), value: clamped)
        .accessibilityHidden(true)
    }
}

private struct AnimatableProgressCanvas: View, Animatable {
    var fraction: Double
    let color: Color
    let trackColor: Color

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        Canvas { ctx, size in
            let radius = size.height / 2
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: radius), with: .color(trackColor))
            if fraction > 0.001 {
                let fillW = min(size.width, max(size.height, size.width * fraction))
                let fillRect = CGRect(x: 0, y: 0, width: fillW, height: size.height)
                ctx.fill(
                    Path(roundedRect: fillRect, cornerRadius: radius),
                    with: .linearGradient(
                        Gradient(colors: [color.opacity(0.75), color]),
                        startPoint: CGPoint(x: 0, y: size.height / 2),
                        endPoint: CGPoint(x: fillW, y: size.height / 2)
                    )
                )
            }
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
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.24, extraBounce: 0.0)) {
                    selection = newValue
                }
            }
        )
        Picker(title, selection: animatedSelection) {
            ForEach(options) { option in
                Text(label(option)).tag(option).accessibilityIdentifier(optionId(option))
            }
        }
        .pickerStyle(.segmented)
        .controlSize(compactHeight ? .small : .regular)
        .frame(minHeight: usesGlass ? nil : 44)
        .accessibilityIdentifier(accessibilityId)
    }
}

// MARK: - Instant Press-Down Tactile Button Style (apple-design §1)

struct TactileCardPressStyle: ButtonStyle {
    let reduceMotion: Bool
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(
                reduceMotion ? nil : (configuration.isPressed ? Motion.tactilePress : Motion.tactileRelease),
                value: configuration.isPressed
            )
    }
}

// MARK: - Luminous Multi-Scale Listening Trend Chart (Apple Stocks / Flighty Caliber)

enum TrendGranularity: String, CaseIterable, Identifiable {
    case day = "日"
    case week = "周"
    case month = "月"
    case year = "年"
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

    var pageSize: Int {
        switch self {
        case .day: 14
        case .week: 12
        case .month: 12
        case .year: 8
        }
    }

    /// Number of bars shifted when tapping the `<` / `>` stepper buttons.
    /// Swipe scrolling always moves continuously bar-by-bar (1 day / 1 week / 1 month / 1 year).
    var buttonStep: Int {
        switch self {
        case .day: 7
        case .week: 4
        case .month: 1
        case .year: 1
        }
    }

    func zoomedIn() -> TrendGranularity {
        switch self {
        case .year: .month
        case .month: .week
        case .week: .day
        case .day: .day
        }
    }

    func zoomedOut() -> TrendGranularity {
        switch self {
        case .day: .week
        case .week: .month
        case .month: .year
        case .year: .year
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
    @State private var programmaticTrigger: Int = 0
    @State private var scrubbedIndex: Int?
    @State private var isDragging = false
    @State private var animatedYMax: Double = 1.0
    @State private var morphFromBars: [TrendBarSnapshot] = []
    @State private var morphStart: CGFloat = 0
    @State private var morphTarget: CGFloat = 0
    @State private var morphPhase: CGFloat = 0
    @State private var morphCache = TrendMorphCache()
    @Namespace private var unitPillNS

    private var plotHeight: CGFloat {
        if verticalSizeClass == .compact { return compact ? 132 : 148 }
        if horizontalSizeClass == .regular && verticalSizeClass == .regular { return compact ? 196 : 254 }
        return compact ? 182 : 220
    }

    private var unit: TrendGranularity {
        if let chosenUnit { return chosenUnit }
        if report.days.count <= 14 { return .day }
        if report.days.count <= 90 { return .week }
        return .month
    }

    private func totalCount(for targetUnit: TrendGranularity, periods: [ListeningPeriod]) -> Int {
        targetUnit == .day ? report.days.count : periods.count
    }

    private func itemDate(at index: Int, periods: [ListeningPeriod]) -> Date {
        unit == .day ? report.days[index].date : periods[index].date
    }

    private func itemSeconds(at index: Int, periods: [ListeningPeriod]) -> Double {
        unit == .day ? report.days[index].seconds : periods[index].seconds
    }

    private func computeDefaultScrollIndex(for targetUnit: TrendGranularity, periods: [ListeningPeriod]) -> CGFloat {
        let total = totalCount(for: targetUnit, periods: periods)
        let visible = min(total, targetUnit.pageSize)
        let maxScroll = max(0, total - visible)
        guard maxScroll > 0 else { return 0 }

        let lastActiveIdx: Int? = {
            if targetUnit == .day {
                return report.days.lastIndex(where: { $0.seconds > 0 })
            }
            return periods.lastIndex(where: { $0.seconds > 0 })
        }()

        guard let lastActiveIdx else { return CGFloat(maxScroll) }
        return CGFloat(max(0, min(maxScroll, lastActiveIdx - visible + 1)))
    }

    private func anchoredScrollIndex(
        for targetUnit: TrendGranularity,
        anchorDate: Date?
    ) -> CGFloat {
        let targetPeriods = targetUnit == .day ? [] : report.periods(targetUnit.component)
        let total = totalCount(for: targetUnit, periods: targetPeriods)
        let visible = max(1, min(total, targetUnit.pageSize))
        let maxScroll = max(0, total - visible)
        guard maxScroll > 0 else { return 0 }
        guard let anchorDate else {
            return computeDefaultScrollIndex(for: targetUnit, periods: targetPeriods)
        }
        let targetIdx: Int = {
            if targetUnit == .day {
                return report.days.lastIndex(where: { $0.date <= anchorDate }) ?? max(0, total - 1)
            }
            return targetPeriods.lastIndex(where: { $0.date <= anchorDate }) ?? max(0, total - 1)
        }()
        let centered = targetIdx - visible / 2
        return CGFloat(max(0, min(maxScroll, centered)))
    }

    private func switchUnit(
        to target: TrendGranularity,
        currentPeriods: [ListeningPeriod],
        currentScroll: CGFloat,
        defaultScroll: CGFloat,
        focusedIdx: Int?
    ) {
        guard unit != target else { return }
        let userMovedAway = scrubbedIndex != nil || abs(currentScroll - defaultScroll) > 0.55
        let anchorDate: Date? = {
            guard userMovedAway, let idx = focusedIdx else { return nil }
            let count = totalCount(for: unit, periods: currentPeriods)
            guard idx >= 0 && idx < count else { return nil }
            return itemDate(at: idx, periods: currentPeriods)
        }()
        let nextScroll = anchoredScrollIndex(for: target, anchorDate: anchorDate)

        withAnimation(reduceMotion ? nil : Motion.snappy) {
            chosenUnit = target
        }
        scrollIndex = nextScroll
        programmaticTarget = nil
        scrubbedIndex = nil
        isDragging = false
    }

    private func stepScroll(by delta: Int, current: CGFloat, maxScroll: Int) {
        guard maxScroll > 0 else { return }
        let base: CGFloat = {
            if let prev = programmaticTarget,
               abs(prev - current) > 0.05,
               (delta < 0 && prev < current) || (delta > 0 && prev > current) {
                return round(prev)
            }
            return round(current)
        }()
        let target = min(max(0, base + CGFloat(delta)), CGFloat(maxScroll))
        guard abs(target - current) > 0.01 else { return }
        scrubbedIndex = nil
        isDragging = false
        if reduceMotion {
            scrollIndex = target
        }
        programmaticTarget = target
        programmaticTrigger += 1
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let periods = unit == .day ? [] : report.periods(unit.component)
        let totalItems = totalCount(for: unit, periods: periods)
        let effectiveVisibleCount = max(1, min(totalItems, unit.pageSize))
        let maxScroll = max(0, totalItems - effectiveVisibleCount)
        let currentScroll: CGFloat = scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods)
        let clampedWindowStart = totalItems > 0
            ? max(0, min(maxScroll, Int(round(currentScroll))))
            : 0
        let clampedWindowEnd = totalItems > 0
            ? max(clampedWindowStart, min(totalItems - 1, clampedWindowStart + effectiveVisibleCount - 1))
            : -1

        let activeIdx: Int? = scrubbedIndex.flatMap { idx in
            guard idx >= 0 && idx < totalItems else { return nil }
            return idx
        }
        let defaultHighlightedIdx: Int? = {
            guard totalItems > 0, clampedWindowEnd >= clampedWindowStart else { return nil }
            for i in stride(from: clampedWindowEnd, through: clampedWindowStart, by: -1) {
                if itemSeconds(at: i, periods: periods) > 0 { return i }
            }
            return clampedWindowEnd
        }()
        let focusedIdx = activeIdx ?? defaultHighlightedIdx

        let windowStats: (avg: Double, targetYMax: Double) = {
            guard totalItems > 0, clampedWindowEnd >= clampedWindowStart else { return (0, 1.0) }
            // Readout average uses the snapped visible window; Y-axis uses the live fractional viewport so heights smoothly adapt while dragging.
            var sum = 0.0
            var active = 0
            for i in clampedWindowStart...clampedWindowEnd {
                let sec = itemSeconds(at: i, periods: periods)
                if sec > 0 {
                    sum += sec
                    active += 1
                }
            }
            let avg = active > 0 ? sum / Double(active) : 0

            let liveLo = max(0, min(totalItems - 1, Int(floor(currentScroll))))
            let liveHi = max(liveLo, min(totalItems - 1, Int(ceil(currentScroll)) + effectiveVisibleCount - 1))
            var maxBarHours = 0.0
            var maxMAHours = 0.0
            for i in liveLo...liveHi {
                maxBarHours = max(maxBarHours, itemSeconds(at: i, periods: periods) / 3600.0)
                if showRollingAvg && unit == .day && report.insights.rollingAverage.indices.contains(i) {
                    maxMAHours = max(maxMAHours, report.insights.rollingAverage[i] / 3600.0)
                }
            }
            let rawMax = max(maxBarHours, maxMAHours, 0.5)
            let padded = rawMax * 1.15
            let yMax: Double
            if padded >= 10 {
                // Crisp even integer ceiling (e.g. 46h -> 23h mid, 48h -> 24h mid) matching Apple Health Y-axis labels
                yMax = ceil(padded / 2.0) * 2.0
            } else {
                yMax = max(1.0, ceil(padded * 2.0) / 2.0)
            }
            return (avg, yMax)
        }()

        let canGoEarlier = maxScroll > 0 && currentScroll > 0.08
        let canGoLater = maxScroll > 0 && currentScroll < CGFloat(maxScroll) - 0.08
        let firstStamp = Int(report.days.first?.date.timeIntervalSince1970 ?? 0)
        let lastStamp = Int(report.days.last?.date.timeIntervalSince1970 ?? 0)
        let reportToken = "\(firstStamp)-\(lastStamp)-\(report.days.count)-\(Int(report.seconds.rounded()))"
        let resetToken = "\(unit.rawValue)-\(totalItems)-\(reportToken)"

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            // Header + Compact Granularity Switch
            let headerLayout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
            headerLayout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                        .accessibilityAddTraits(.isHeader)
                    let hasWindowAvg = windowStats.avg > 0
                    Text(hasWindowAvg ? L10n.fmt("chart.window_avg_fmt", compactDuration(windowStats.avg)) : " ")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : Motion.snappy, value: windowStats.avg)
                        .opacity(hasWindowAvg ? 1 : 0)
                        .accessibilityHidden(!hasWindowAvg)
                }
                if typeSize.isAccessibilitySize {
                    Picker(title, selection: Binding(
                        get: { unit },
                        set: { granularity in
                            guard unit != granularity else { return }
                            TactileEngine.shared.faderDetent()
                            switchUnit(
                                to: granularity,
                                currentPeriods: periods,
                                currentScroll: currentScroll,
                                defaultScroll: scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods),
                                focusedIdx: focusedIdx
                            )
                        }
                    )) {
                        ForEach(TrendGranularity.allCases) { granularity in
                            Text(granularity.localizedLabel).tag(granularity)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.primary)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("\(accessibilityPrefix)-granularity")
                } else {
                    Spacer(minLength: 4)
                    HStack(spacing: 2) {
                        ForEach(TrendGranularity.allCases) { g in
                            let on = unit == g
                            Button {
                                guard unit != g else { return }
                                TactileEngine.shared.faderDetent()
                                switchUnit(
                                    to: g,
                                    currentPeriods: periods,
                                    currentScroll: currentScroll,
                                    defaultScroll: scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods),
                                    focusedIdx: focusedIdx
                                )
                            } label: {
                                Text(g.localizedLabel)
                                    .font(.caption.weight(on ? .semibold : .medium))
                                    .foregroundStyle(on ? Color.primary : Palette.muted)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .background {
                                        if on {
                                            Capsule()
                                                .fill(scheme == .dark ? Color.white.opacity(0.16) : Palette.surface)
                                                .overlay {
                                                    Capsule()
                                                        .strokeBorder(
                                                            scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.05),
                                                            lineWidth: 0.5
                                                        )
                                                }
                                                .shadow(
                                                    color: Color.black.opacity(scheme == .dark ? 0.28 : 0.09),
                                                    radius: 3.5, x: 0, y: 1.5
                                                )
                                                .matchedGeometryEffect(id: "trend-unit-pill", in: unitPillNS)
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .hoverEffect(.highlight)
                            .accessibilityAddTraits(on ? .isSelected : [])
                            .accessibilityIdentifier("\(accessibilityPrefix)-unit-\(g.rawValue)")
                        }
                    }
                    .padding(3)
                    .background {
                        Capsule()
                            .fill(Palette.innerWell)
                            .overlay {
                                Capsule()
                                    .strokeBorder(
                                        scheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.04),
                                        lineWidth: 0.5
                                    )
                            }
                    }
                }
            }

            // Live 1:1 Synchronized Readout (updates smoothly as you scroll month-by-month / week-by-week / day-by-day)
            if let focusedIdx, totalItems > 0 {
                let itemSec = itemSeconds(at: focusedIdx, periods: periods)
                let itemDateVal = itemDate(at: focusedIdx, periods: periods)
                let readoutLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                let dateLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                    : AnyLayout(HStackLayout(spacing: 5))
                readoutLayout {
                    VStack(alignment: .leading, spacing: 2) {
                        Group {
                            if itemSec > 0 {
                                MetricDurationText(seconds: itemSec, style: .display)
                            } else {
                                Text(L10n.tr("common.no_playback"))
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .tracking(-0.6)
                                    .foregroundStyle(Palette.muted)
                                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                    .minimumScaleFactor(0.75)
                            }
                        }
                        .accessibilityIdentifier("\(accessibilityPrefix)-readout")

                        dateLayout {
                            Text(periodHeading(itemDateVal))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                                .monospacedDigit()
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                .contentTransition(.numericText())
                                .animation(reduceMotion ? nil : Motion.snappy, value: itemDateVal)
                                .accessibilityIdentifier("\(accessibilityPrefix)-heading")
                            if clampedWindowEnd >= clampedWindowStart, activeIdx == nil {
                                let firstDate = itemDate(at: clampedWindowStart, periods: periods)
                                let lastDate = itemDate(at: clampedWindowEnd, periods: periods)
                                let span = windowSpan(firstDate, lastDate)
                                Text(typeSize.isAccessibilitySize ? span : "· \(span)")
                                    .font(.caption)
                                    .foregroundStyle(Palette.subtleInk)
                                    .monospacedDigit()
                                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                    .accessibilityIdentifier("\(accessibilityPrefix)-span")
                            }
                        }
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.84)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    HStack(spacing: 2) {
                        pageButton(
                            "chevron.left",
                            label: L10n.tr("chart.earlier"),
                            enabled: canGoEarlier,
                            accessibilityId: "\(accessibilityPrefix)-page-earlier"
                        ) {
                            stepScroll(by: -unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        }
                        pageButton(
                            "chevron.right",
                            label: L10n.tr("chart.later"),
                            enabled: canGoLater,
                            accessibilityId: "\(accessibilityPrefix)-page-later"
                        ) {
                            stepScroll(by: unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        }
                    }
                }
            }

            // Apple Health-Caliber Continuous Scrollable Bar Chart + Dynamic @Animatable Y-Axis + Liquid Glass Loupe + Pinch-to-Zoom
            if totalItems > 0 && !typeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    continuousHealthPlot(
                        periods: periods,
                        totalItems: totalItems,
                        effectiveVisibleCount: effectiveVisibleCount,
                        maxScroll: maxScroll,
                        defaultScroll: scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods),
                        currentScroll: currentScroll,
                        yMaxHours: animatedYMax,
                        activeIdx: activeIdx,
                        focusedIdx: focusedIdx,
                        resetToken: resetToken
                    )
                    .frame(height: plotHeight)
                    .studioAudioGraph(lazy: {
                        let windowPoints: [StudioAudioGraphPoint] = (clampedWindowStart...max(clampedWindowStart, clampedWindowEnd)).compactMap { idx in
                            guard idx >= 0 && idx < totalItems else { return nil }
                            return StudioAudioGraphPoint(
                                label: periodHeading(itemDate(at: idx, periods: periods)),
                                value: itemSeconds(at: idx, periods: periods) / 60.0
                            )
                        }
                        let maPoints: [StudioAudioGraphPoint] = (showRollingAvg && unit == .day)
                            ? (clampedWindowStart...max(clampedWindowStart, clampedWindowEnd)).compactMap { idx in
                                guard idx >= 0 && idx < totalItems, report.insights.rollingAverage.indices.contains(idx) else { return nil }
                                return StudioAudioGraphPoint(
                                    label: periodHeading(itemDate(at: idx, periods: periods)),
                                    value: report.insights.rollingAverage[idx] / 60.0
                                )
                            }
                            : []
                        return .duration(
                            StudioDurationSeriesAudioGraph(
                                title: title,
                                summary: windowStats.avg > 0 ? L10n.fmt("chart.window_avg_fmt", duration(windowStats.avg)) : nil,
                                xAxisTitle: unit.localizedLabel,
                                seriesName: L10n.tr("lens.duration"),
                                points: windowPoints,
                                secondarySeriesName: maPoints.isEmpty ? nil : L10n.tr("chart.ma7"),
                                secondaryPoints: maPoints,
                                isContinuous: false
                            )
                        )
                    })
                    .accessibilityIdentifier("\(accessibilityPrefix)-plot")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .decrement:
                            guard canGoEarlier else { return }
                            TactileEngine.shared.faderDetent()
                            stepScroll(by: -unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        case .increment:
                            guard canGoLater else { return }
                            TactileEngine.shared.faderDetent()
                            stepScroll(by: unit.buttonStep, current: currentScroll, maxScroll: maxScroll)
                        @unknown default:
                            break
                        }
                    }
                    .simultaneousGesture(
                        MagnifyGesture()
                            .onEnded { value in
                                let scale = value.magnification
                                if scale > 1.22 {
                                    let target = unit.zoomedIn()
                                    if target != unit {
                                        TactileEngine.shared.lockConfirm()
                                        switchUnit(
                                            to: target,
                                            currentPeriods: periods,
                                            currentScroll: currentScroll,
                                            defaultScroll: scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods),
                                            focusedIdx: focusedIdx
                                        )
                                    }
                                } else if scale < 0.80 {
                                    let target = unit.zoomedOut()
                                    if target != unit {
                                        TactileEngine.shared.lockConfirm()
                                        switchUnit(
                                            to: target,
                                            currentPeriods: periods,
                                            currentScroll: currentScroll,
                                            defaultScroll: scrollIndex ?? computeDefaultScrollIndex(for: unit, periods: periods),
                                            focusedIdx: focusedIdx
                                        )
                                    }
                                }
                            }
                    )

                    if !compact {
                        let showsMAToggle = unit == .day
                        HStack {
                            Spacer()
                            Button {
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                    showRollingAvg.toggle()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(showRollingAvg ? Palette.amber : Palette.subtleInk)
                                        .frame(width: 6, height: 6)
                                    Text(L10n.tr("chart.ma7"))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(showRollingAvg ? Color.primary : Palette.muted)
                                }
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(showRollingAvg ? Palette.amber.opacity(0.14) : Palette.innerWell, in: Capsule())
                                .frame(minHeight: 36)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .opacity(showsMAToggle ? 1 : 0)
                            .allowsHitTesting(showsMAToggle)
                            .accessibilityHidden(!showsMAToggle)
                            .animation(reduceMotion ? nil : Motion.snappy, value: showsMAToggle)
                            .accessibilityIdentifier("\(accessibilityPrefix)-ma-toggle")
                        }
                    }
                }
            } else if totalItems > 0 && clampedWindowEnd >= clampedWindowStart {
                let tailStart = max(clampedWindowStart, clampedWindowEnd - 4)
                VStack(spacing: 8) {
                    ForEach(Array(stride(from: clampedWindowEnd, through: tailStart, by: -1)), id: \.self) { idx in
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
            if reduceMotion {
                animatedYMax = newYMax
            } else {
                withAnimation(.spring(duration: 0.36, bounce: 0.0)) {
                    animatedYMax = newYMax
                }
            }
        }
        .onChange(of: reportToken) { _, _ in
            if let forced = chosenUnit, forced != .day {
                let forcedCount = report.periods(forced.component).count
                if forcedCount < 2 && report.days.count > forcedCount {
                    chosenUnit = nil
                }
            }
            let nextUnit = unit
            let nextPeriods = (nextUnit == .day) ? [] : report.periods(nextUnit.component)
            let nextDefault = computeDefaultScrollIndex(for: nextUnit, periods: nextPeriods)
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
                morphFromBars = []
                morphStart = morphPhase
                morphTarget = morphPhase
                return
            }
            morphFromBars = captured
            let start = morphCache.livePhase
            let target = floor(start) + 1.0
            morphStart = start
            morphTarget = target
            withAnimation(.spring(duration: 0.44, bounce: 0.0)) {
                morphPhase = target
            }
        }
    }

    private func continuousHealthPlot(
        periods: [ListeningPeriod],
        totalItems: Int,
        effectiveVisibleCount: Int,
        maxScroll: Int,
        defaultScroll: CGFloat,
        currentScroll: CGFloat,
        yMaxHours: Double,
        activeIdx: Int?,
        focusedIdx: Int?,
        resetToken: String
    ) -> some View {
        let yAxisWidth: CGFloat = 52
        let xAxisHeight: CGFloat = 22
        let topPad: CGFloat = 10

        return GeometryReader { geo in
            let plotWidth = max(1, geo.size.width - yAxisWidth)
            let barAreaHeight = max(1, geo.size.height - xAxisHeight)
            let barStep = plotWidth / CGFloat(effectiveVisibleCount)

            ZStack(alignment: .topLeading) {
                // Stationary Leading Y-Axis + Dashed Gridlines + Smoothly Scrolling Metal Canvas Bars & X-Axis
                ContinuousTrendPlotCanvas(
                    yMaxHours: yMaxHours,
                    morphPhase: morphPhase,
                    morphStart: morphStart,
                    morphTarget: morphTarget,
                    morphFromBars: morphFromBars,
                    resetToken: resetToken,
                    reduceMotion: reduceMotion,
                    morphCache: morphCache,
                    scrollOffset: currentScroll,
                    visibleCount: effectiveVisibleCount,
                    totalItems: totalItems,
                    yAxisWidth: yAxisWidth,
                    xAxisHeight: xAxisHeight,
                    topPad: topPad,
                    unit: unit,
                    days: report.days,
                    periods: periods,
                    rollingAverage: report.insights.rollingAverage,
                    showRollingAvg: showRollingAvg && unit == .day,
                    activeIdx: activeIdx,
                    focusedIdx: focusedIdx,
                    calendar: calendar,
                    isDark: scheme == .dark,
                    themeColor: themeColor,
                    tickLabel: { date, includeYear in
                        axisTickLabel(date, includeYear: includeYear)
                    }
                )
                .allowsHitTesting(false)

                // Floating Liquid Glass Loupe when actively holding & scrubbing a bar
                if isDragging, let idx = activeIdx, idx >= 0 && idx < totalItems {
                    let centerX = yAxisWidth + (CGFloat(idx) + 0.5 - currentScroll) * barStep
                    let clampedX = min(max(yAxisWidth + 62, centerX), geo.size.width - 62)
                    let sec = itemSeconds(at: idx, periods: periods)
                    let dt = itemDate(at: idx, periods: periods)
                    HStack(spacing: 6) {
                        Text(shortTickLabel(dt))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                        Text(compactDuration(sec))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .studioFloatingLoupe()
                    .position(x: clampedX, y: max(18, topPad + 10))
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .allowsHitTesting(false)
                }

                // Real UIScrollView Surface driving native iOS bar-by-bar scrolling, momentum, snap-to-bar, tap & hold-to-scrub
                ContinuousTimelineScrollSurface(
                    itemCount: totalItems,
                    visibleCount: effectiveVisibleCount,
                    resetToken: resetToken,
                    initialScrollIndex: currentScroll,
                    programmaticTargetIndex: programmaticTarget,
                    programmaticTrigger: programmaticTrigger,
                    reduceMotion: reduceMotion,
                    onScrollOffsetChanged: { newOffset in
                        scrollIndex = newOffset
                    },
                    onBeginUserScroll: {
                        if scrubbedIndex != nil || isDragging {
                            scrubbedIndex = nil
                            isDragging = false
                        }
                    },
                    onTapBar: { idx in
                        guard idx >= 0 && idx < totalItems else { return }
                        if scrubbedIndex != idx {
                            TactileEngine.shared.faderDetent()
                        }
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
                            let sec = itemSeconds(at: idx, periods: periods)
                            let peakSec = max(animatedYMax * 3600.0, 1.0)
                            let norm = Float(min(max(sec / peakSec, 0.18), 1.0))
                            let dayDB = (unit == .day && report.days.indices.contains(idx)) ? report.days[idx].decibels : nil
                            TactileEngine.shared.dialTick(intensityNormalized: norm, decibels: dayDB)
                        }
                        withAnimation(reduceMotion ? nil : Motion.snappy) {
                            isDragging = true
                            scrubbedIndex = idx
                        }
                    },
                    onScrubEnded: {
                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                            isDragging = false
                        }
                    }
                )
                .frame(width: plotWidth, height: barAreaHeight + xAxisHeight)
                .offset(x: yAxisWidth, y: 0)
            }
        }
    }

    private func pageButton(
        _ icon: String,
        label: String,
        enabled: Bool,
        accessibilityId: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .frame(width: 32, height: 32)
                .background(Palette.innerWell, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Palette.subtleInk.opacity(0.35))
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(accessibilityId)
    }

    private func axisTickLabel(_ date: Date, includeYear: Bool) -> String {
        switch unit {
        case .day, .week:
            return "\(calendar.component(.month, from: date))/\(calendar.component(.day, from: date))"
        case .month:
            if includeYear {
                let yr = calendar.component(.year, from: date) % 100
                return "\(String(format: "%02d", yr))/\(L10n.monthShort(date))"
            }
            return L10n.monthShort(date)
        case .year:
            return "\(calendar.component(.year, from: date))"
        }
    }

    private func shortTickLabel(_ date: Date) -> String {
        switch unit {
        case .day: "\(calendar.component(.month, from: date))/\(calendar.component(.day, from: date))"
        case .week: "\(calendar.component(.month, from: date))/\(calendar.component(.day, from: date))"
        case .month: L10n.monthShort(date)
        case .year: "\(calendar.component(.year, from: date))"
        }
    }

    private func periodHeading(_ date: Date) -> String {
        switch unit {
        case .day: return L10n.dateYMDWeekday(date)
        case .week:
            let end = calendar.date(byAdding: .day, value: 6, to: date) ?? date
            return L10n.intervalMD(date, end)
        case .month: return L10n.dateYM(date)
        case .year: return L10n.dateYear(date)
        }
    }

    private func windowSpan(_ start: Date, _ end: Date) -> String {
        if start == end { return periodHeading(start) }
        switch unit {
        case .year: return "\(calendar.component(.year, from: start))–\(calendar.component(.year, from: end))"
        case .month: return L10n.intervalYMAbbr(start, end)
        default:
            let sameYear = calendar.component(.year, from: start) == calendar.component(.year, from: end)
            return sameYear
                ? L10n.intervalMAbbrD(start, end)
                : L10n.intervalYMAbbrD(start, end)
        }
    }

    private func compactDuration(_ seconds: Double) -> String {
        L10n.compactLoupeDuration(seconds)
    }
}

// MARK: - Precision 24-Hour Capsule Bar Chart (24-Hour Distribution)

struct OperableHourlyChart: View {
    let hours: [Double]
    let duration: (Double) -> String
    var title: String = L10n.tr("chart.hourly_title")
    var fillsHeight: Bool = false
    /// When set (e.g. 3600s for Today's single-day view), fixes the Y-axis ceiling to 1 hour.
    var fixedCeilingSeconds: Double? = nil
    /// Optional current clock hour (0...23) for single-day Today view.
    var currentHour: Int? = nil
    var externalFocusedHour: Binding<Int?>? = nil
    var animateReveal: Bool = true
    var onOpenDetail: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @State private var localFocusedHour: Int?
    @State private var isScrubbing = false
    @State private var revealProgress: Double = 0

    private static let niceCeilings: [Double] = [
        600, 1200, 1800, 3600,
        7200, 10800, 14400, 21600, 28800, 36000,
        43200, 57600, 72000, 86400,
        108000, 144000, 216000, 288000, 360000, 540000, 720000
    ]

    private var focusedHour: Int? {
        get { externalFocusedHour?.wrappedValue ?? localFocusedHour }
        nonmutating set {
            if let externalFocusedHour {
                externalFocusedHour.wrappedValue = newValue
            } else {
                localFocusedHour = newValue
            }
        }
    }

    private var plotHeight: CGFloat {
        if verticalSizeClass == .compact { return 108 }
        if horizontalSizeClass == .regular && verticalSizeClass == .regular { return 148 }
        return 126
    }

    private var peakHour: Int {
        hours.indices.max(by: { hours[$0] < hours[$1] }) ?? 0
    }

    private var totalSeconds: Double {
        hours.reduce(0, +)
    }

    private var ceilingSeconds: Double {
        if let fixed = fixedCeilingSeconds, fixed > 0 {
            return fixed
        }
        let rawMax = hours.max() ?? 0
        guard rawMax > 0 else { return 3600 }
        let target = rawMax * 1.06
        if let match = Self.niceCeilings.first(where: { $0 >= target }) {
            return match
        }
        return ceil(target / 72000.0) * 72000.0
    }

    private var audioGraphDescriptor: StudioAudioGraphDescriptor {
        let points = (0..<24).map { h in
            let sec = hours.indices.contains(h) ? hours[h] : 0
            return StudioAudioGraphPoint(
                label: String(format: "%02d:00–%02d:00", h, h + 1),
                value: sec / 60.0
            )
        }
        return .duration(
            StudioDurationSeriesAudioGraph(
                title: title,
                summary: totalSeconds > 0
                    ? L10n.fmt("chart.daily_peak_fmt", String(format: "%02d:00–%02d:00", peakHour, peakHour + 1))
                    : nil,
                xAxisTitle: L10n.tr("dial.title"),
                seriesName: L10n.tr("lens.duration"),
                points: points,
                isContinuous: false
            )
        )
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
        let norm = Float(min(max(sec / max(ceilingSeconds, 1), 0.22), 1.0))
        TactileEngine.shared.dialTick(intensityNormalized: norm)
        withAnimation(reduceMotion ? nil : Motion.snappy) {
            focusedHour = hour
        }
    }

    var body: some View {
        let _ = locale
        let _ = themeColor
        let activeHour = focusedHour ?? peakHour

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .tracking(-0.2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                if let onOpenDetail {
                    Button {
                        TactileEngine.shared.faderDetent()
                        onOpenDetail()
                    } label: {
                        HStack(spacing: 3) {
                            Text(L10n.tr("chart.hourly_detail_btn"))
                            Image(systemName: "chevron.right").font(.caption2.bold())
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("open-hourly-detail")
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { resetFocus() }

            HourlyReadoutHeader(
                hours: hours,
                peakHour: peakHour,
                totalSeconds: totalSeconds,
                focusedHour: focusedHour,
                duration: duration
            )
            .contentShape(Rectangle())
            .onTapGesture { resetFocus() }

            if fillsHeight {
                Spacer(minLength: 0)
            }

            if !typeSize.isAccessibilitySize {
                let topLabel = L10n.compactLoupeDuration(ceilingSeconds)
                let midLabel = L10n.compactLoupeDuration(ceilingSeconds * 0.5)
                GeometryReader { geo in
                    let m = HourlyBarLayout.metrics(for: geo.size)
                    ZStack(alignment: .topLeading) {
                        HourlyBarStaticBackdropCanvas(
                            topLabel: topLabel,
                            midLabel: midLabel,
                            isDark: scheme == .dark
                        )

                        HourlyBarPlotCanvas(
                            hours: hours,
                            ceilingSeconds: ceilingSeconds,
                            peakHour: peakHour,
                            selectedHour: focusedHour,
                            isScrubbing: isScrubbing,
                            accent: Palette.accent,
                            accentBright: Palette.accentBright,
                            accentDeep: Palette.accentDeep,
                            isDark: scheme == .dark,
                            revealProgress: (reduceMotion || !animateReveal) ? 1.0 : revealProgress,
                            focusProgress: focusedHour != nil ? 1.0 : 0.0
                        )
                        .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.0), value: focusedHour != nil)

                        if isScrubbing, let hr = focusedHour {
                            let sec = hours.indices.contains(hr) ? hours[hr] : 0
                            let cx = m.barCenterX(for: hr)
                            let clampedX = min(max(64, cx), max(64, m.plotW - 64))
                            HStack(spacing: 6) {
                                Text(String(format: "%02d:00–%02d:00", hr, hr + 1))
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                                Text(sec > 0 ? L10n.compactLoupeDuration(sec) : "—")
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(sec > 0 ? Color.primary : Palette.muted)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .studioFloatingLoupe()
                            .position(x: clampedX, y: max(14, m.plotTop + 10))
                            .allowsHitTesting(false)
                        }

                        HourlyMatrixGestureOverlay(
                            onTap: { pt, size in
                                if let hr = HourlyBarLayout.hour(at: pt, in: size) {
                                    if isScrubbing { isScrubbing = false }
                                    selectHour(hr, allowToggleOff: true)
                                } else {
                                    resetFocus()
                                }
                            },
                            onScrub: { pt, size in
                                guard let hr = HourlyBarLayout.hour(at: pt, in: size, clampToGrid: true) else { return }
                                if !isScrubbing { isScrubbing = true }
                                selectHour(hr, allowToggleOff: false)
                            },
                            onScrubEnd: {
                                guard isScrubbing else { return }
                                withAnimation(reduceMotion ? nil : Motion.snappy) {
                                    isScrubbing = false
                                }
                            }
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
                    withAnimation(.timingCurve(0.22, 0.85, 0.32, 1.0, duration: 0.72)) {
                        revealProgress = 1.0
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityValue(
                    totalSeconds > 0
                        ? "\(String(format: "%02d:00–%02d:00", activeHour, activeHour + 1)), \(duration(hours.indices.contains(activeHour) ? hours[activeHour] : 0))"
                        : L10n.tr("chart.hourly_no_data")
                )
                .studioAudioGraph(lazy: { audioGraphDescriptor })
                .accessibilityAdjustableAction { direction in
                    let current = focusedHour ?? peakHour
                    let next = direction == .increment ? (current + 1) % 24 : (current + 23) % 24
                    selectHour(next, allowToggleOff: false)
                }
            }

            if fillsHeight {
                Spacer(minLength: 0)
            }
        }
    }
}

private struct HourlyReadoutHeader: View {
    let hours: [Double]
    let peakHour: Int
    let totalSeconds: Double
    let focusedHour: Int?
    let duration: (Double) -> String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let activeHour = focusedHour ?? peakHour
        let activeSec = hours.indices.contains(activeHour) ? hours[activeHour] : 0
        let activeShare = totalSeconds > 0 ? activeSec / totalSeconds : 0

        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))

        layout {
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if activeSec > 0 {
                        MetricDurationText(seconds: activeSec, style: .bento)
                    } else {
                        Text(L10n.tr("chart.hourly_no_data"))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .tracking(-0.45)
                            .foregroundStyle(Palette.muted)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .minimumScaleFactor(0.75)
                    }
                }
                Text(focusedHour != nil
                     ? String(format: "%02d:00–%02d:00", activeHour, activeHour + 1)
                     : (totalSeconds > 0
                        ? L10n.fmt("chart.daily_peak_fmt", String(format: "%02d:00–%02d:00", peakHour, peakHour + 1))
                        : "00:00–24:00"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(focusedHour != nil ? Palette.accentInk : Palette.muted)
                    .monospacedDigit()
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
            let hasShare = activeSec > 0
            Text(L10n.fmt("chart.day_share_fmt", L10n.sharePercent(activeShare)))
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.accentInk)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Palette.accent.opacity(0.11), in: Capsule())
                .opacity(hasShare ? 1 : 0)
                .accessibilityHidden(!hasShare)
        }
    }
}

private enum HourlyBarLayout {
    struct Metrics {
        let plotW: CGFloat
        let colStep: CGFloat
        let barW: CGFloat
        let plotTop: CGFloat
        let plotBottom: CGFloat
        let plotH: CGFloat

        func barCenterX(for hour: Int) -> CGFloat {
            (CGFloat(hour) + 0.5) * colStep
        }
    }

    static func metrics(for size: CGSize) -> Metrics {
        let rightAxisW: CGFloat = 40
        let axisGap: CGFloat = 8
        let topPad: CGFloat = 8
        let bottomAxisH: CGFloat = 22
        let plotW = max(1, size.width - rightAxisW - axisGap)
        let plotTop = topPad
        let plotBottom = max(topPad + 1, size.height - bottomAxisH)
        let plotH = max(1, plotBottom - plotTop)
        let colStep = plotW / 24.0
        let barW = max(3.5, min(11.0, colStep * 0.62))
        return Metrics(
            plotW: plotW,
            colStep: colStep,
            barW: barW,
            plotTop: plotTop,
            plotBottom: plotBottom,
            plotH: plotH
        )
    }

    static func hour(at point: CGPoint, in size: CGSize, clampToGrid: Bool = false) -> Int? {
        let m = metrics(for: size)
        if !clampToGrid {
            guard point.x >= -4,
                  point.x <= m.plotW + 4,
                  point.y >= m.plotTop - 8,
                  point.y <= m.plotBottom + 8 else {
                return nil
            }
        }
        let clampedX = min(max(point.x, 0), max(0, m.plotW - 0.01))
        return max(0, min(23, Int(floor(clampedX / m.colStep))))
    }
}

private struct HourlyBarStaticBackdropCanvas: View {
    let topLabel: String
    let midLabel: String
    let isDark: Bool

    var body: some View {
        Canvas { context, size in
            let m = HourlyBarLayout.metrics(for: size)
            let gridInk = isDark ? Color.white : Color(red: 0.07, green: 0.09, blue: 0.14)
            let vGuideColor = gridInk.opacity(isDark ? 0.075 : 0.06)
            let hGuideColor = gridInk.opacity(isDark ? 0.11 : 0.085)
            let baselineColor = gridInk.opacity(isDark ? 0.16 : 0.12)
            let axisTextColor = gridInk.opacity(isDark ? 0.46 : 0.45)

            // 1. Subtle 6-hour vertical rhythm dividers matching TodayPaceTrajectoryCard
            var vGuides = Path()
            for hr in [0, 6, 12, 18, 24] {
                let gx = min(max(0.5, CGFloat(hr) * m.colStep), m.plotW - 0.5)
                vGuides.move(to: CGPoint(x: gx, y: m.plotTop))
                vGuides.addLine(to: CGPoint(x: gx, y: m.plotBottom))
            }
            context.stroke(vGuides, with: .color(vGuideColor), lineWidth: 0.6)

            // 2. Dashed horizontal reference lines at top & midpoint + solid baseline
            let midY = (m.plotTop + m.plotBottom) * 0.5
            var hGuides = Path()
            for y in [m.plotTop, midY] {
                hGuides.move(to: CGPoint(x: 0, y: y))
                hGuides.addLine(to: CGPoint(x: m.plotW, y: y))
            }
            context.stroke(
                hGuides,
                with: .color(hGuideColor),
                style: StrokeStyle(lineWidth: 0.6, dash: [3.0, 3.5])
            )

            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: m.plotBottom))
            baseline.addLine(to: CGPoint(x: m.plotW, y: m.plotBottom))
            context.stroke(baseline, with: .color(baselineColor), lineWidth: 0.75)

            // 3. Right-aligned Y-axis scale ticks (static, zero redraws during 120Hz reveal/focus)
            let yTicks: [(String, CGFloat)] = [
                (topLabel, m.plotTop + 1),
                (midLabel, midY),
                ("0", m.plotBottom - 1)
            ]
            for (text, ty) in yTicks {
                let resolved = context.resolve(
                    Text(text)
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(axisTextColor)
                )
                context.draw(resolved, at: CGPoint(x: size.width - 1, y: ty), anchor: .trailing)
            }

            // 4. Bottom X-axis 6-hour clock marks
            let axisY = m.plotBottom + 13.5
            let xTicks: [(Int, CGFloat, UnitPoint)] = [
                (0, 0, .leading),
                (6, CGFloat(6) * m.colStep, .center),
                (12, CGFloat(12) * m.colStep, .center),
                (18, CGFloat(18) * m.colStep, .center),
                (23, m.plotW, .trailing)
            ]
            for (hourVal, tx, anchor) in xTicks {
                let resolved = context.resolve(
                    Text(L10n.hourAxis(hourVal))
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(axisTextColor)
                )
                context.draw(resolved, at: CGPoint(x: tx, y: axisY), anchor: anchor)
            }
        }
    }
}

private struct HourlyBarPlotCanvas: View, Animatable {
    let hours: [Double]
    let ceilingSeconds: Double
    let peakHour: Int
    let selectedHour: Int?
    let isScrubbing: Bool
    let accent: Color
    let accentBright: Color
    let accentDeep: Color
    let isDark: Bool

    var revealProgress: Double
    var focusProgress: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(revealProgress, focusProgress) }
        set {
            revealProgress = newValue.first
            focusProgress = newValue.second
        }
    }

    var body: some View {
        let safeCeiling = max(1.0, ceilingSeconds)
        let heroTop = isDark
            ? accentBright.mix(with: .white, by: 0.12, in: .perceptual)
            : accentBright
        let heroMid = isDark ? accentBright : accent
        let heroBottom = isDark ? accent : accentDeep

        Canvas { context, size in
            let m = HourlyBarLayout.metrics(for: size)

            // 1. Selected column crisp spotlight band & guide
            if let sel = selectedHour, sel >= 0, sel < 24 {
                let colRect = CGRect(
                    x: CGFloat(sel) * m.colStep,
                    y: m.plotTop,
                    width: m.colStep,
                    height: m.plotH
                )
                let pill = Path(roundedRect: colRect, cornerRadius: 4.5)
                context.fill(
                    pill,
                    with: .color(accent.opacity((isDark ? 0.14 : 0.085) * focusProgress))
                )
                let cx = m.barCenterX(for: sel)
                var guide = Path()
                guide.move(to: CGPoint(x: cx, y: m.plotTop))
                guide.addLine(to: CGPoint(x: cx, y: m.plotBottom))
                context.stroke(
                    guide,
                    with: .color(accent.opacity((isScrubbing ? 0.45 : 0.28) * focusProgress)),
                    lineWidth: isScrubbing ? 1.0 : 0.75
                )
            }

            // 2. 24 precision rounded-top vertical bars with smooth wave rise & luminous depth
            for h in 0..<24 {
                let sec = hours.indices.contains(h) ? max(0.0, hours[h]) : 0.0
                guard sec > 0 else { continue }

                let colStart = (Double(h) / 24.0) * 0.34
                let localP = min(max((revealProgress - colStart) / 0.66, 0.0), 1.0)
                let easedP = 1.0 - pow(1.0 - localP, 3.0)
                guard easedP > 0.01 else { continue }

                let rawFrac = min(1.0, max(0.0, sec / safeCeiling))
                let targetH = max(4.0, CGFloat(rawFrac) * m.plotH)
                let animH = max(2.0, targetH * CGFloat(easedP))

                let cx = m.barCenterX(for: h)
                let rect = CGRect(
                    x: cx - m.barW * 0.5,
                    y: m.plotBottom - animH,
                    width: m.barW,
                    height: animH
                )

                let topR = min(4.5, m.barW * 0.48, animH * 0.5)
                let bottomR = min(1.2, animH * 0.22)
                let barPath = UnevenRoundedRectangle(
                    topLeadingRadius: topR,
                    bottomLeadingRadius: bottomR,
                    bottomTrailingRadius: bottomR,
                    topTrailingRadius: topR,
                    style: .continuous
                ).path(in: rect)

                let isSelected = (selectedHour == h)
                let isHeroBar = (selectedHour != nil) ? isSelected : (h == peakHour)
                let colAlpha: Double = (selectedHour == nil)
                    ? 1.0
                    : (isSelected ? 1.0 : max(0.26, 1.0 - 0.72 * focusProgress))

                let gradientColors: [Color] = isHeroBar
                    ? [
                        heroTop.opacity(colAlpha),
                        heroMid.opacity(0.96 * colAlpha),
                        heroBottom.opacity(0.84 * colAlpha)
                    ]
                    : (isDark
                        ? [accentBright.opacity(0.82 * colAlpha), accent.opacity(0.54 * colAlpha)]
                        : [accent.opacity(0.78 * colAlpha), accentDeep.opacity(0.52 * colAlpha)])

                context.fill(
                    barPath,
                    with: .linearGradient(
                        Gradient(colors: gradientColors),
                        startPoint: CGPoint(x: cx, y: rect.minY),
                        endPoint: CGPoint(x: cx, y: rect.maxY)
                    )
                )

                if isHeroBar {
                    context.stroke(
                        barPath,
                        with: .color(Color.white.opacity((isDark ? 0.24 : 0.22) * colAlpha)),
                        lineWidth: 0.65
                    )
                }
            }
        }
    }
}

// MARK: - Scroll-Safe Tap & Horizontal Swipe Gesture Overlay for 24×6 Matrix

private struct HourlyMatrixGestureOverlay: UIViewRepresentable {
    let onTap: (CGPoint, CGSize) -> Void
    let onScrub: (CGPoint, CGSize) -> Void
    let onScrubEnd: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap, onScrub: onScrub, onScrubEnd: onScrubEnd)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        view.addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onTap = onTap
        context.coordinator.onScrub = onScrub
        context.coordinator.onScrubEnd = onScrubEnd
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onTap: (CGPoint, CGSize) -> Void
        var onScrub: (CGPoint, CGSize) -> Void
        var onScrubEnd: () -> Void

        init(
            onTap: @escaping (CGPoint, CGSize) -> Void,
            onScrub: @escaping (CGPoint, CGSize) -> Void,
            onScrubEnd: @escaping () -> Void
        ) {
            self.onTap = onTap
            self.onScrub = onScrub
            self.onScrubEnd = onScrubEnd
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            let t = pan.translation(in: pan.view)
            let dx = abs(t.x) > 1 ? abs(t.x) : abs(v.x)
            let dy = abs(t.y) > 1 ? abs(t.y) : abs(v.y)
            return dx > dy * 1.25
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let view = gesture.view else { return }
            onTap(gesture.location(in: view), view.bounds.size)
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            switch gesture.state {
            case .began, .changed:
                onScrub(gesture.location(in: view), view.bounds.size)
            case .ended, .cancelled, .failed:
                onScrubEnd()
            default:
                break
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

    init(allowsTap: Bool = true, select: @escaping (CGFloat) -> Void) {
        self.allowsTap = allowsTap
        self.onChange = select
        self.onEnd = nil
    }

    init(
        allowsTap: Bool = true,
        onChange: @escaping (CGFloat) -> Void,
        onTap: ((CGFloat) -> Void)? = nil,
        onEnd: (() -> Void)? = nil
    ) {
        self.allowsTap = allowsTap
        self.onChange = onChange
        self.onTap = onTap
        self.onEnd = onEnd
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange, onTap: onTap, onEnd: onEnd) }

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

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.onTap = onTap
        context.coordinator.onEnd = onEnd
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onChange: (CGFloat) -> Void
        var onTap: ((CGFloat) -> Void)?
        var onEnd: (() -> Void)?
        weak var panRecognizer: UIPanGestureRecognizer?

        init(onChange: @escaping (CGFloat) -> Void, onTap: ((CGFloat) -> Void)?, onEnd: (() -> Void)?) {
            self.onChange = onChange
            self.onTap = onTap
            self.onEnd = onEnd
        }

        private func isVerticalScrollViewPan(_ other: UIGestureRecognizer) -> Bool {
            guard let scrollView = other.view as? UIScrollView,
                  other === scrollView.panGestureRecognizer else { return false }
            return scrollView.contentSize.height > scrollView.bounds.height + 1 || scrollView.alwaysBounceVertical
        }

        private func cancelAncestorVerticalScroll(from view: UIView?) {
            var cursor = view?.superview
            while let current = cursor {
                if let scrollView = current as? UIScrollView,
                   scrollView.panGestureRecognizer.isEnabled {
                    scrollView.panGestureRecognizer.isEnabled = false
                    scrollView.panGestureRecognizer.isEnabled = true
                }
                cursor = current.superview
            }
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            let t = pan.translation(in: pan.view)
            let dx = abs(t.x) > 1 ? abs(t.x) : abs(v.x)
            let dy = abs(t.y) > 1 ? abs(t.y) : abs(v.y)
            return dx > dy * 1.28
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            if gesture is UIPanGestureRecognizer && other is UILongPressGestureRecognizer { return true }
            if gesture is UILongPressGestureRecognizer && other is UIPanGestureRecognizer { return true }
            return false
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            // Once horizontal pan passes direction check, lock out ancestor vertical ScrollView bounce mid-scrub.
            guard gesture === panRecognizer else { return false }
            return isVerticalScrollViewPan(other)
        }

        @objc func picked(_ gesture: UIGestureRecognizer) {
            if gesture is UITapGestureRecognizer, let onTap {
                if gesture.state == .recognized {
                    onTap(gesture.location(in: gesture.view).x)
                }
                return
            }
            switch gesture.state {
            case .began:
                if gesture is UILongPressGestureRecognizer {
                    cancelAncestorVerticalScroll(from: gesture.view)
                }
                onChange(gesture.location(in: gesture.view).x)
            case .changed:
                onChange(gesture.location(in: gesture.view).x)
            case .ended:
                onChange(gesture.location(in: gesture.view).x)
                onEnd?()
            case .cancelled, .failed:
                onEnd?()
            default:
                break
            }
        }
    }
}

// MARK: - Apple Health-Style Continuous Bar-by-Bar Scroll Engine & @Animatable Metal Plot Canvas

/// Transparent native `UIScrollView` surface providing genuine iOS horizontal scrolling physics:
/// - Continuous bar-by-bar scrolling (1 month / 1 week / 1 day at a time, or rapid momentum flick)
/// - `scrollViewWillEndDragging` snaps cleanly to integer bar boundaries
/// - Genuine iOS edge rubber-banding and mid-flight touch-to-stop
/// - Single tap selects any bar; 0.20s hold + drag scrubs bars with Liquid Glass loupe
/// - Vertical swipes pass directly through to outer ScrollViews
private struct ContinuousTimelineScrollSurface: UIViewRepresentable {
    let itemCount: Int
    let visibleCount: Int
    let resetToken: String
    let initialScrollIndex: CGFloat
    let programmaticTargetIndex: CGFloat?
    let programmaticTrigger: Int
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
            let w = bounds.width
            if w > 0, abs(w - lastWidth) > 0.5 {
                lastWidth = w
                onBoundsWidthChanged?(w)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            itemCount: itemCount,
            visibleCount: visibleCount,
            onScrollOffsetChanged: onScrollOffsetChanged,
            onBeginUserScroll: onBeginUserScroll,
            onTapBar: onTapBar,
            onScrubChanged: onScrubChanged,
            onScrubEnded: onScrubEnded
        )
    }

    func makeUIView(context: Context) -> TimelineScrollView {
        let sv = TimelineScrollView()
        sv.backgroundColor = .clear
        sv.showsHorizontalScrollIndicator = false
        sv.showsVerticalScrollIndicator = false
        sv.alwaysBounceVertical = false
        sv.bounces = true
        sv.isDirectionalLockEnabled = true
        sv.decelerationRate = .normal
        sv.contentInsetAdjustmentBehavior = .never
        sv.clipsToBounds = true
        sv.delegate = context.coordinator
        sv.isAccessibilityElement = false

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.numberOfTouchesRequired = 1

        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleLongPress(_:)))
        press.minimumPressDuration = 0.20
        press.allowableMovement = 10
        press.numberOfTouchesRequired = 1
        press.delegate = context.coordinator

        let fallbackScrub = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleFallbackScrub(_:)))
        fallbackScrub.maximumNumberOfTouches = 1
        fallbackScrub.delegate = context.coordinator

        sv.addGestureRecognizer(tap)
        sv.addGestureRecognizer(press)
        sv.addGestureRecognizer(fallbackScrub)

        context.coordinator.scrollView = sv
        context.coordinator.longPressRecognizer = press
        context.coordinator.fallbackScrubRecognizer = fallbackScrub
        context.coordinator.lastResetToken = resetToken
        context.coordinator.lastProgrammaticTrigger = programmaticTrigger
        context.coordinator.pendingInitialIndex = initialScrollIndex

        sv.onBoundsWidthChanged = { [weak coordinator = context.coordinator] width in
            coordinator?.handleBoundsWidthChanged(width)
        }
        return sv
    }

    func updateUIView(_ sv: TimelineScrollView, context: Context) {
        let coord = context.coordinator
        coord.itemCount = itemCount
        coord.visibleCount = max(1, visibleCount)
        coord.onScrollOffsetChanged = onScrollOffsetChanged
        coord.onBeginUserScroll = onBeginUserScroll
        coord.onTapBar = onTapBar
        coord.onScrubChanged = onScrubChanged
        coord.onScrubEnded = onScrubEnded

        let canScroll = itemCount > max(1, visibleCount)
        sv.alwaysBounceHorizontal = canScroll
        if !coord.isScrubbing {
            sv.isScrollEnabled = canScroll
        }
        coord.fallbackScrubRecognizer?.isEnabled = !canScroll

        if coord.lastResetToken != resetToken {
            coord.lastResetToken = resetToken
            coord.pendingInitialIndex = initialScrollIndex
            coord.applyLayout(width: sv.bounds.width, resetToInitial: true)
        } else {
            coord.applyLayout(width: sv.bounds.width, resetToInitial: false)
        }

        if coord.lastProgrammaticTrigger != programmaticTrigger {
            coord.lastProgrammaticTrigger = programmaticTrigger
            if let target = programmaticTargetIndex, canScroll, sv.bounds.width > 0 {
                let step = sv.bounds.width / CGFloat(max(1, visibleCount))
                let maxX = CGFloat(max(0, itemCount - max(1, visibleCount))) * step
                let targetX = min(max(0, target * step), maxX)
                sv.setContentOffset(CGPoint(x: targetX, y: 0), animated: !reduceMotion)
                if reduceMotion {
                    onScrollOffsetChanged(targetX / max(step, 1))
                }
            }
        }
    }

    @MainActor final class Coordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var itemCount: Int
        var visibleCount: Int
        var onScrollOffsetChanged: (CGFloat) -> Void
        var onBeginUserScroll: () -> Void
        var onTapBar: (Int) -> Void
        var onScrubChanged: (Int, Bool) -> Void
        var onScrubEnded: () -> Void

        weak var scrollView: TimelineScrollView?
        weak var longPressRecognizer: UILongPressGestureRecognizer?
        weak var fallbackScrubRecognizer: UIPanGestureRecognizer?

        var lastResetToken: String = ""
        var lastProgrammaticTrigger: Int = 0
        var pendingInitialIndex: CGFloat?
        var isScrubbing = false
        private var isSyncingLayout = false
        private var currentBarStep: CGFloat = 0
        private var lastReportedIndex: CGFloat = 0

        init(
            itemCount: Int,
            visibleCount: Int,
            onScrollOffsetChanged: @escaping (CGFloat) -> Void,
            onBeginUserScroll: @escaping () -> Void,
            onTapBar: @escaping (Int) -> Void,
            onScrubChanged: @escaping (Int, Bool) -> Void,
            onScrubEnded: @escaping () -> Void
        ) {
            self.itemCount = itemCount
            self.visibleCount = max(1, visibleCount)
            self.onScrollOffsetChanged = onScrollOffsetChanged
            self.onBeginUserScroll = onBeginUserScroll
            self.onTapBar = onTapBar
            self.onScrubChanged = onScrubChanged
            self.onScrubEnded = onScrubEnded
        }

        func handleBoundsWidthChanged(_ width: CGFloat) {
            applyLayout(width: width, resetToInitial: pendingInitialIndex != nil)
        }

        func applyLayout(width: CGFloat, resetToInitial: Bool) {
            guard let sv = scrollView, width > 0 else { return }
            let effVisible = max(1, min(itemCount, visibleCount))
            let newStep = width / CGFloat(effVisible)
            let newContentW = max(width, CGFloat(itemCount) * newStep)
            let newContentH = max(1, sv.bounds.height)

            let sizeChanged = abs(sv.contentSize.width - newContentW) > 0.5 || abs(sv.contentSize.height - newContentH) > 0.5
            let stepChanged = abs(currentBarStep - newStep) > 0.1

            guard sizeChanged || stepChanged || resetToInitial else { return }

            let preservedIndex: CGFloat = {
                if let initial = pendingInitialIndex, resetToInitial {
                    return initial
                }
                if currentBarStep > 0 {
                    return sv.contentOffset.x / currentBarStep
                }
                return lastReportedIndex
            }()

            isSyncingLayout = true
            currentBarStep = newStep
            sv.contentSize = CGSize(width: newContentW, height: newContentH)
            let maxIdx = CGFloat(max(0, itemCount - effVisible))
            let clamped = min(max(0, preservedIndex), maxIdx)
            sv.contentOffset = CGPoint(x: clamped * newStep, y: 0)
            lastReportedIndex = clamped
            if resetToInitial {
                pendingInitialIndex = nil
            }
            isSyncingLayout = false
        }

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            onBeginUserScroll()
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard !isSyncingLayout, currentBarStep > 0 else { return }
            let idx = scrollView.contentOffset.x / currentBarStep
            if abs(idx - lastReportedIndex) > 0.001 {
                lastReportedIndex = idx
                onScrollOffsetChanged(idx)
            }
        }

        func scrollViewWillEndDragging(
            _ scrollView: UIScrollView,
            withVelocity velocity: CGPoint,
            targetContentOffset: UnsafeMutablePointer<CGPoint>
        ) {
            let effVisible = max(1, min(itemCount, visibleCount))
            guard itemCount > effVisible, currentBarStep > 0 else { return }
            let maxIdx = CGFloat(itemCount - effVisible)
            let rawIdx = targetContentOffset.pointee.x / currentBarStep
            let snappedIdx = min(max(0, round(rawIdx)), maxIdx)
            targetContentOffset.pointee.x = snappedIdx * currentBarStep
        }

        private func barIndex(from gesture: UIGestureRecognizer) -> Int? {
            guard let sv = scrollView, currentBarStep > 0, itemCount > 0 else { return nil }
            let xInContent = gesture.location(in: sv).x
            let raw = Int(floor(xInContent / currentBarStep))
            return max(0, min(itemCount - 1, raw))
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            if gesture === fallbackScrubRecognizer {
                guard let pan = gesture as? UIPanGestureRecognizer else { return false }
                let v = pan.velocity(in: pan.view)
                return abs(v.x) > abs(v.y) * 1.25
            }
            return true
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            false
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let idx = barIndex(from: gesture) else { return }
            onTapBar(idx)
        }

        @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
            switch gesture.state {
            case .began:
                isScrubbing = true
                scrollView?.isScrollEnabled = false
                if let idx = barIndex(from: gesture) {
                    onScrubChanged(idx, true)
                }
            case .changed:
                if let idx = barIndex(from: gesture) {
                    onScrubChanged(idx, false)
                }
            case .ended, .cancelled, .failed:
                isScrubbing = false
                scrollView?.isScrollEnabled = itemCount > max(1, visibleCount)
                onScrubEnded()
            default:
                break
            }
        }

        @objc func handleFallbackScrub(_ gesture: UIPanGestureRecognizer) {
            switch gesture.state {
            case .began:
                if let idx = barIndex(from: gesture) {
                    onScrubChanged(idx, true)
                }
            case .changed:
                if let idx = barIndex(from: gesture) {
                    onScrubChanged(idx, false)
                }
            case .ended, .cancelled, .failed:
                onScrubEnded()
            default:
                break
            }
        }
    }
}

// MARK: - Temporal Bar Morphing Snapshot & Live Cache (Smooth Zoom In/Out Without Reload Flash)

private struct TrendBarSnapshot: Sendable {
    let startDate: Date
    let endDate: Date
    let xFrac: CGFloat
    let widthFrac: CGFloat
    let heightFrac: CGFloat
    let isFocused: Bool

    var midDate: Date {
        startDate.addingTimeInterval(endDate.timeIntervalSince(startDate) * 0.5)
    }
}

@MainActor
private final class TrendMorphCache {
    var committedToken: String = ""
    var bars: [TrendBarSnapshot] = []
    var livePhase: CGFloat = 0
}

/// High-precision Metal-backed Canvas for Apple Health-style continuous trend chart:
/// Only draws the ~16 visible bars inside the current viewport (zero O(N) mark overhead on multi-year histories),
/// smoothly animates Y-axis rescaling, AND temporally morphs existing bars across range/granularity changes.
private struct ContinuousTrendPlotCanvas: View, Animatable {
    var yMaxHours: Double
    var morphPhase: CGFloat
    let morphStart: CGFloat
    let morphTarget: CGFloat
    let morphFromBars: [TrendBarSnapshot]
    let resetToken: String
    let reduceMotion: Bool
    let morphCache: TrendMorphCache
    let scrollOffset: CGFloat
    let visibleCount: Int
    let totalItems: Int
    let yAxisWidth: CGFloat
    let xAxisHeight: CGFloat
    let topPad: CGFloat
    let unit: TrendGranularity
    let days: [ListeningDay]
    let periods: [ListeningPeriod]
    let rollingAverage: [Double]
    let showRollingAvg: Bool
    let activeIdx: Int?
    let focusedIdx: Int?
    let calendar: Calendar
    let isDark: Bool
    let themeColor: AppThemeColor
    let tickLabel: (Date, Bool) -> String

    var animatableData: AnimatablePair<Double, CGFloat> {
        get { AnimatablePair(yMaxHours, morphPhase) }
        set {
            yMaxHours = newValue.first
            morphPhase = newValue.second
        }
    }

    private func secondsAt(_ i: Int) -> Double {
        unit == .day ? days[i].seconds : periods[i].seconds
    }

    private func dateAt(_ i: Int) -> Date {
        unit == .day ? days[i].date : periods[i].date
    }

    private func intervalEnd(for start: Date) -> Date {
        switch unit {
        case .day: calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        case .week: calendar.date(byAdding: .day, value: 7, to: start) ?? start.addingTimeInterval(7 * 86400)
        case .month: calendar.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 86400)
        case .year: calendar.date(byAdding: .year, value: 1, to: start) ?? start.addingTimeInterval(365 * 86400)
        }
    }

    private func smoothstep(_ edge0: CGFloat, _ edge1: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = max(0, min(1, (x - edge0) / max(0.0001, edge1 - edge0)))
        return t * t * (3 - 2 * t)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    var body: some View {
        let safeYMax = max(0.5, yMaxHours)
        let effVisible = max(1, visibleCount)
        let accent = themeColor.accent
        let accentBright = themeColor.accentBright
        let accentDeep = themeColor.accentDeep

        let isPendingMorph = !reduceMotion && !morphCache.committedToken.isEmpty
            && morphCache.committedToken != resetToken && !morphCache.bars.isEmpty
        let morphSpan = morphTarget - morphStart
        let rawT: CGFloat = {
            if reduceMotion { return 1.0 }
            if isPendingMorph { return 0.0 }
            guard morphSpan > 0.001, !morphFromBars.isEmpty else { return 1.0 }
            return max(0, min(1, (morphPhase - morphStart) / morphSpan))
        }()
        let activeFromBars = isPendingMorph ? morphCache.bars : morphFromBars
        let isMorphing = rawT < 0.999 && !activeFromBars.isEmpty

        Canvas { ctx, size in
            morphCache.livePhase = morphPhase
            let plotX = yAxisWidth
            let plotW = max(1, size.width - yAxisWidth)
            let baselineY = max(topPad + 1, size.height - xAxisHeight)
            let usableH = max(1, baselineY - topPad)
            let barStep = plotW / CGFloat(effVisible)
            let barW = min(max(barStep * (effVisible > 10 ? 0.56 : 0.48), 5.0), 30.0)
            let cornerR = min(6.0, barW / 2.0)

            // 1. Stationary Leading Y-Axis Labels & Horizontal Dashed Gridlines (0h, mid, yMax)
            let yTicks: [Double] = [0.0, safeYMax / 2.0, safeYMax]
            for val in yTicks {
                let frac = CGFloat(val / safeYMax)
                let y = baselineY - frac * usableH

                var grid = Path()
                grid.move(to: CGPoint(x: plotX, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(
                    grid,
                    with: .color(Palette.hairline),
                    style: StrokeStyle(lineWidth: 0.5, dash: [3, 4])
                )

                let labelStr = L10n.compactDecimalHours(val)
                let resolved = ctx.resolve(
                    Text(labelStr)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(Palette.subtleInk)
                )
                ctx.draw(resolved, at: CGPoint(x: plotX - 6, y: y), anchor: .trailing)
            }

            guard totalItems > 0 else { return }

            // Compute virtualized visible index range (+2 overscan on both sides for smooth entry/exit)
            let firstVisible = max(0, Int(floor(scrollOffset)) - 2)
            let lastVisible = min(totalItems - 1, Int(ceil(scrollOffset)) + effVisible + 1)
            guard firstVisible <= lastVisible else { return }

            // Helper to draw a single bar in plot coordinates
            func drawBar(
                in layerCtx: inout GraphicsContext,
                xFrac: CGFloat,
                widthFrac: CGFloat,
                heightFrac: CGFloat,
                isFocused: Bool,
                alpha: Double
            ) {
                guard alpha > 0.01, heightFrac > 0.001, widthFrac > 0.001 else { return }
                let cx = plotX + xFrac * plotW
                let w = max(3.5, widthFrac * plotW)
                let h = max(3.5, min(usableH, heightFrac * usableH))
                let rect = CGRect(x: cx - w / 2.0, y: baselineY - h, width: w, height: h)
                let r = min(6.0, w / 2.0)
                let path = Path(roundedRect: rect, cornerRadius: r)
                let colors = isFocused
                    ? [accentBright.opacity(alpha), accent.opacity(alpha)]
                    : [accent.opacity(0.68 * alpha), accentDeep.opacity(0.42 * alpha)]
                layerCtx.fill(
                    path,
                    with: .linearGradient(
                        Gradient(colors: colors),
                        startPoint: CGPoint(x: cx, y: rect.minY),
                        endPoint: CGPoint(x: cx, y: rect.maxY)
                    )
                )
            }

            // 2. Clipped Plot Region: Zero-Offscreen Clip (direct context copy, no render-target switch!)
            do {
                var layerCtx = ctx
                let plotClip = CGRect(x: plotX, y: 0, width: plotW, height: baselineY + 1)
                layerCtx.clip(to: Path(plotClip))

                if isMorphing {
                    let t = rawT
                    var targetBars: [TrendBarSnapshot] = []
                    targetBars.reserveCapacity(lastVisible - firstVisible + 1)
                    for i in firstVisible...lastVisible {
                        let hrs = secondsAt(i) / 3600.0
                        guard hrs > 0 else { continue }
                        let start = dateAt(i)
                        let end = intervalEnd(for: start)
                        let xFrac = ((CGFloat(i) + 0.5 - scrollOffset) * barStep) / plotW
                        let hFrac = min(1.0, CGFloat(hrs / safeYMax))
                        targetBars.append(TrendBarSnapshot(
                            startDate: start,
                            endDate: end,
                            xFrac: xFrac,
                            widthFrac: barW / plotW,
                            heightFrac: hFrac,
                            isFocused: focusedIdx == i
                        ))
                    }

                    let fromStartMin = activeFromBars.first?.startDate ?? .distantFuture
                    let fromEndMax = activeFromBars.last?.endDate ?? .distantPast
                    let toStartMin = targetBars.first?.startDate ?? .distantFuture
                    let toEndMax = targetBars.last?.endDate ?? .distantPast

                    var matchedFromIndices: Set<Int> = []
                    var liveRendered: [TrendBarSnapshot] = []
                    liveRendered.reserveCapacity(targetBars.count + activeFromBars.count)

                    // Pass 1: Draw target bars morphing from exact date matches, parent coarse bars, or child fine bars
                    for toBar in targetBars {
                        if let exactIdx = activeFromBars.firstIndex(where: {
                            abs($0.startDate.timeIntervalSince(toBar.startDate)) < 60
                            && abs($0.endDate.timeIntervalSince(toBar.endDate)) < 60
                        }) {
                            // Exact same bucket (e.g. 7d <-> 30d in Day mode): glide directly from old rect to new rect!
                            matchedFromIndices.insert(exactIdx)
                            let from = activeFromBars[exactIdx]
                            let x = lerp(from.xFrac, toBar.xFrac, t)
                            let w = lerp(from.widthFrac, toBar.widthFrac, t)
                            let h = lerp(from.heightFrac, toBar.heightFrac, t)
                            drawBar(in: &layerCtx, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused, alpha: 1.0)
                            liveRendered.append(TrendBarSnapshot(startDate: toBar.startDate, endDate: toBar.endDate, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused))
                        } else if let parentIdx = activeFromBars.firstIndex(where: {
                            toBar.midDate >= $0.startDate && toBar.midDate < $0.endDate
                        }) {
                            // Zooming IN (Large -> Small): fan out smoothly from parent coarse bar!
                            let parent = activeFromBars[parentIdx]
                            let x = lerp(parent.xFrac, toBar.xFrac, t)
                            let w = lerp(min(parent.widthFrac, toBar.widthFrac * 1.45), toBar.widthFrac, t)
                            let h = lerp(parent.heightFrac * 0.86, toBar.heightFrac, t)
                            let alpha = Double(smoothstep(0.06, 0.48, t))
                            drawBar(in: &layerCtx, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused, alpha: alpha)
                            if alpha > 0.3 {
                                liveRendered.append(TrendBarSnapshot(startDate: toBar.startDate, endDate: toBar.endDate, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused))
                            }
                        } else {
                            // Check if zooming OUT (Small -> Large): aggregate child fine bars into this coarse bar!
                            let childIndices = activeFromBars.indices.filter {
                                let mid = activeFromBars[$0].midDate
                                return mid >= toBar.startDate && mid < toBar.endDate
                            }
                            if !childIndices.isEmpty {
                                let avgX = childIndices.reduce(CGFloat(0)) { $0 + activeFromBars[$1].xFrac } / CGFloat(childIndices.count)
                                let avgH = childIndices.reduce(CGFloat(0)) { $0 + activeFromBars[$1].heightFrac } / CGFloat(childIndices.count)
                                let x = lerp(avgX, toBar.xFrac, t)
                                let w = lerp(toBar.widthFrac * 0.72, toBar.widthFrac, t)
                                let h = lerp(avgH, toBar.heightFrac, t)
                                let alpha = Double(smoothstep(0.14, 0.62, t))
                                drawBar(in: &layerCtx, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused, alpha: alpha)
                                if alpha > 0.3 {
                                    liveRendered.append(TrendBarSnapshot(startDate: toBar.startDate, endDate: toBar.endDate, xFrac: x, widthFrac: w, heightFrac: h, isFocused: toBar.isFocused))
                                }
                            } else {
                                // Newly revealed period outside previous window: emerge smoothly from baseline with subtle directional slide
                                let enterShift: CGFloat = toBar.endDate <= fromStartMin ? -0.05 : (toBar.startDate >= fromEndMax ? 0.05 : 0)
                                let x = lerp(toBar.xFrac + enterShift, toBar.xFrac, t)
                                let h = lerp(0.0, toBar.heightFrac, smoothstep(0.05, 0.85, t))
                                let alpha = Double(smoothstep(0.10, 0.72, t))
                                drawBar(in: &layerCtx, xFrac: x, widthFrac: toBar.widthFrac, heightFrac: h, isFocused: toBar.isFocused, alpha: alpha)
                                if alpha > 0.35 {
                                    liveRendered.append(TrendBarSnapshot(startDate: toBar.startDate, endDate: toBar.endDate, xFrac: x, widthFrac: toBar.widthFrac, heightFrac: h, isFocused: toBar.isFocused))
                                }
                            }
                        }
                    }

                    // Pass 2: Draw outgoing old bars (converging into coarse parents or gliding softly away)
                    for (idx, fromBar) in activeFromBars.enumerated() where !matchedFromIndices.contains(idx) {
                        if let coarseParent = targetBars.first(where: {
                            fromBar.midDate >= $0.startDate && fromBar.midDate < $0.endDate
                        }) {
                            // Zooming OUT: old fine bars converge smoothly into their new coarse parent bar
                            let x = lerp(fromBar.xFrac, coarseParent.xFrac, t)
                            let w = lerp(fromBar.widthFrac, coarseParent.widthFrac * 0.65, t)
                            let h = lerp(fromBar.heightFrac, coarseParent.heightFrac, t)
                            let alpha = Double(1.0 - smoothstep(0.12, 0.65, t))
                            drawBar(in: &layerCtx, xFrac: x, widthFrac: w, heightFrac: h, isFocused: fromBar.isFocused, alpha: alpha)
                        } else {
                            let exitShift: CGFloat = fromBar.endDate <= toStartMin ? -0.08 : (fromBar.startDate >= toEndMax ? 0.08 : 0)
                            let x = lerp(fromBar.xFrac, fromBar.xFrac + exitShift, t)
                            let h = lerp(fromBar.heightFrac, fromBar.heightFrac * 0.35, t)
                            let alpha = Double(1.0 - smoothstep(0.0, 0.52, t))
                            drawBar(in: &layerCtx, xFrac: x, widthFrac: fromBar.widthFrac, heightFrac: h, isFocused: fromBar.isFocused, alpha: alpha)
                        }
                    }

                    if !isPendingMorph && !liveRendered.isEmpty {
                        morphCache.bars = liveRendered
                    }
                } else {
                    var snapshot: [TrendBarSnapshot] = []
                    snapshot.reserveCapacity(lastVisible - firstVisible + 1)

                    for i in firstVisible...lastVisible {
                        let hrs = secondsAt(i) / 3600.0
                        guard hrs > 0 else { continue }
                        let cx = plotX + (CGFloat(i) + 0.5 - scrollOffset) * barStep
                        let barH = max(3.5, min(usableH, CGFloat(hrs / safeYMax) * usableH))
                        let rect = CGRect(x: cx - barW / 2.0, y: baselineY - barH, width: barW, height: barH)
                        let path = Path(roundedRect: rect, cornerRadius: cornerR)

                        let isFocused = focusedIdx == i
                        let dimmed = activeIdx != nil && activeIdx != i
                        let alpha: Double = dimmed ? 0.24 : 1.0
                        let colors = isFocused
                            ? [accentBright.opacity(alpha), accent.opacity(alpha)]
                            : [accent.opacity(0.68 * alpha), accentDeep.opacity(0.42 * alpha)]

                        layerCtx.fill(
                            path,
                            with: .linearGradient(
                                Gradient(colors: colors),
                                startPoint: CGPoint(x: cx, y: rect.minY),
                                endPoint: CGPoint(x: cx, y: rect.maxY)
                            )
                        )

                        let xFrac = (cx - plotX) / plotW
                        if xFrac >= -0.08 && xFrac <= 1.08 {
                            let start = dateAt(i)
                            snapshot.append(TrendBarSnapshot(
                                startDate: start,
                                endDate: intervalEnd(for: start),
                                xFrac: xFrac,
                                widthFrac: barW / plotW,
                                heightFrac: min(1.0, CGFloat(hrs / safeYMax)),
                                isFocused: isFocused
                            ))
                        }
                    }

                    if morphCache.committedToken == resetToken || morphCache.committedToken.isEmpty {
                        morphCache.committedToken = resetToken
                        morphCache.bars = snapshot
                    }
                }

                // Smooth continuous 7-day rolling average curve in Day mode
                if showRollingAvg {
                    var pts: [CGPoint] = []
                    pts.reserveCapacity(lastVisible - firstVisible + 1)
                    for i in firstVisible...lastVisible where rollingAverage.indices.contains(i) {
                        let maHrs = rollingAverage[i] / 3600.0
                        let cx = plotX + (CGFloat(i) + 0.5 - scrollOffset) * barStep
                        let y = baselineY - min(usableH, CGFloat(maHrs / safeYMax) * usableH)
                        pts.append(CGPoint(x: cx, y: y))
                    }
                    if pts.count >= 2 {
                        let linePath = monotoneCurvePath(through: pts)
                        layerCtx.opacity = isMorphing ? Double(smoothstep(0.35, 0.90, rawT)) : 1.0
                        layerCtx.stroke(
                            linePath,
                            with: .color(Palette.amber),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                        )
                    }
                }

                // Vertical dashed rule for actively tapped/scrubbed bar
                if let activeIdx, activeIdx >= firstVisible && activeIdx <= lastVisible, !isMorphing {
                    let cx = plotX + (CGFloat(activeIdx) + 0.5 - scrollOffset) * barStep
                    var rule = Path()
                    rule.move(to: CGPoint(x: cx, y: topPad))
                    rule.addLine(to: CGPoint(x: cx, y: baselineY))
                    layerCtx.stroke(
                        rule,
                        with: .color(accent.opacity(0.42)),
                        style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])
                    )
                }
            }

            // 3. Clipped Scrolling X-Axis Labels (zero-offscreen direct clip on 120Hz scroll path!)
            do {
                var axisCtx = ctx
                let axisAlpha = isMorphing ? Double(smoothstep(0.25, 0.85, rawT)) : 1.0
                let axisClip = CGRect(x: plotX, y: baselineY, width: plotW, height: xAxisHeight)
                axisCtx.clip(to: Path(axisClip))

                let minLabelSpacing: CGFloat = (unit == .month) ? 46 : (unit == .year ? 42 : 50)
                let tickStep = max(1, Int(ceil(minLabelSpacing / max(barStep, 1))))
                let labelY = baselineY + xAxisHeight * 0.54
                let activeX: CGFloat? = activeIdx.map { plotX + (CGFloat($0) + 0.5 - scrollOffset) * barStep }
                var lastDrawnX: CGFloat = -.greatestFiniteMagnitude

                for i in firstVisible...lastVisible {
                    let dt = dateAt(i)
                    let isSelected = activeIdx == i
                    let monthNum = (unit == .month) ? calendar.component(.month, from: dt) : 0
                    let isJan = (unit == .month) && monthNum == 1
                    let isRegularTick: Bool = {
                        if unit == .month && tickStep == 2 {
                            // Anchor to odd calendar months (1, 3, 5, 7, 9, 11) so January ("26/1月") always lands cleanly on-grid!
                            return monthNum % 2 == 1
                        }
                        if unit == .month && tickStep == 3 {
                            return (monthNum - 1) % 3 == 0
                        }
                        return i % tickStep == 0
                    }()
                    guard isSelected || isRegularTick else { continue }

                    let cx = plotX + (CGFloat(i) + 0.5 - scrollOffset) * barStep
                    if !isSelected {
                        if let ax = activeX, abs(cx - ax) < minLabelSpacing { continue }
                        if cx - lastDrawnX < minLabelSpacing - 4 { continue }
                    }

                    // Smooth edge fade so entering/leaving labels never look abruptly sliced in half
                    let distFromLeft = cx - plotX
                    let distFromRight = (plotX + plotW) - cx
                    let minEdgeDist = min(distFromLeft, distFromRight)
                    let edgeFade = (isSelected ? 1.0 : min(1.0, max(0.0, Double((minEdgeDist - 12.0) / 14.0)))) * axisAlpha
                    guard edgeFade > 0.02 else { continue }

                    let text = tickLabel(dt, isJan)
                    let resolved = axisCtx.resolve(
                        Text(text)
                            .font(.caption2.weight(isSelected ? .bold : .medium))
                            .monospacedDigit()
                            .foregroundStyle((isSelected ? accent : Palette.subtleInk).opacity(edgeFade))
                    )
                    axisCtx.draw(resolved, at: CGPoint(x: cx, y: labelY), anchor: .center)
                    lastDrawnX = cx
                }
            }
        }
    }

    /// Fritsch-Carlson monotone cubic spline matching Swift Charts `.monotone` interpolation (zero overshoot).
    private func monotoneCurvePath(through pts: [CGPoint]) -> Path {
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        let n = pts.count
        if n == 2 {
            path.addLine(to: pts[1])
            return path
        }
        var dx = [CGFloat](repeating: 0, count: n - 1)
        var slope = [CGFloat](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) {
            dx[i] = max(0.001, pts[i + 1].x - pts[i].x)
            slope[i] = (pts[i + 1].y - pts[i].y) / dx[i]
        }
        var m = [CGFloat](repeating: 0, count: n)
        m[0] = slope[0]
        m[n - 1] = slope[n - 2]
        for i in 1..<(n - 1) {
            if slope[i - 1] * slope[i] <= 0 {
                m[i] = 0
            } else {
                m[i] = (slope[i - 1] + slope[i]) / 2.0
            }
        }
        for i in 0..<(n - 1) {
            let s = slope[i]
            if abs(s) < 1e-6 {
                m[i] = 0
                m[i + 1] = 0
            } else {
                let a = m[i] / s
                let b = m[i + 1] / s
                let h = hypot(a, b)
                if h > 3.0 {
                    let t = 3.0 / h
                    m[i] = t * a * s
                    m[i + 1] = t * b * s
                }
            }
        }
        for i in 0..<(n - 1) {
            let p0 = pts[i]
            let p1 = pts[i + 1]
            let step = dx[i] / 3.0
            let c1 = CGPoint(x: p0.x + step, y: p0.y + m[i] * step)
            let c2 = CGPoint(x: p1.x - step, y: p1.y - m[i + 1] * step)
            path.addCurve(to: p1, control1: c1, control2: c2)
        }
        return path
    }
}

// MARK: - Interactive Horizontal Time Pager (For Calendar Month Grid & Year Jump Grid)

private struct HorizontalSwipePanGesture: UIGestureRecognizerRepresentable {
    struct Sample {
        let translationX: CGFloat
        let velocityX: CGFloat
    }

    var isEnabled: Bool = true
    var backDirection: LayoutDirection? = nil
    var onChanged: (Sample) -> Void = { _ in }
    var onEnded: (Sample?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator(backDirection: backDirection)
    }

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
        let translation = context.converter.localTranslation ?? recognizer.translation(in: recognizer.view)
        let velocity = context.converter.localVelocity ?? recognizer.velocity(in: recognizer.view)
        let sample = Sample(translationX: translation.x, velocityX: velocity.x)
        switch recognizer.state {
        case .began, .changed:
            onChanged(sample)
        case .ended:
            onEnded(sample)
        case .cancelled, .failed:
            onEnded(nil)
        default:
            break
        }
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var backDirection: LayoutDirection?

        init(backDirection: LayoutDirection?) {
            self.backDirection = backDirection
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer, let view = pan.view else { return false }
            let velocity = pan.velocity(in: view)
            guard abs(velocity.x) > abs(velocity.y) * 1.25 else { return false }
            guard let backDirection else { return true }

            let startX = pan.location(in: view).x - pan.translation(in: view).x
            let toTrailing = backDirection == .leftToRight ? velocity.x : -velocity.x
            let inset = backDirection == .leftToRight ? startX - view.bounds.minX : view.bounds.maxX - startX
            // Keep the system's screen-edge gesture and reserve the rest of the chart for paging.
            return toTrailing > 0 && inset >= 18 && inset <= min(120, view.bounds.width * 0.27)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            guard backDirection != nil, otherGestureRecognizer is UIPanGestureRecognizer,
                  let view = gestureRecognizer.view, let otherView = otherGestureRecognizer.view else { return false }
            return otherView !== view && otherView.isDescendant(of: view)
        }
    }
}

struct ListeningChartBackSwipe: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection
    let isEnabled: Bool
    let onBack: () -> Void

    func body(content: Content) -> some View {
        content.gesture(HorizontalSwipePanGesture(
            isEnabled: isEnabled,
            backDirection: layoutDirection,
            onEnded: finishSwipe
        ))
    }

    private func finishSwipe(_ sample: HorizontalSwipePanGesture.Sample?) {
        guard let sample else { return }
        let direction: CGFloat = layoutDirection == .leftToRight ? 1 : -1
        let distance = sample.translationX * direction
        let projected = distance + sample.velocityX * direction * 0.12
        if distance >= 38, projected >= 78 {
            onBack()
        }
    }
}

struct InteractiveTimePager<ResetID: Equatable, PageContent: View>: View {
    let pageCount: Int
    let currentIndex: Int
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
    @State private var animationToken: Int = 0
    @State private var swipeCommittedTarget: Int?

    init(
        pageCount: Int,
        currentIndex: Int,
        resetID: ResetID,
        pageGap: CGFloat = 18,
        clipInset: CGFloat = 0,
        onSelectIndex: @escaping (Int) -> Void,
        @ViewBuilder pageContent: @escaping (Int, Bool) -> PageContent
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

    private var strideWidth: CGFloat {
        max(containerWidth, 240) + pageGap
    }

    private func pageOpacity(for index: Int) -> Double {
        if reduceMotion { return 1.0 }
        let dist = abs(CGFloat(index) - visualIndex)
        return max(0.68, 1.0 - Double(dist) * 0.28)
    }

    /// Always keeps `[current - 1, current, current + 1]` plus any mid-flight retained pages inside ONE single `ForEach`.
    /// Because pages never swap containers or lose their `ForEach` identity on release, both the drag phase and
    /// the post-release spring settle (as well as `<` / `>` button taps) animate smoothly from exact pixel position.
    private var renderedIndices: [Int] {
        guard pageCount > 0 else { return [] }
        var set = Set(retainedIndices)
        set.insert(currentIndex)
        if currentIndex > 0 { set.insert(currentIndex - 1) }
        if currentIndex + 1 < pageCount { set.insert(currentIndex + 1) }
        if let draggingNeighbor { set.insert(draggingNeighbor) }
        return set.filter { $0 >= 0 && $0 < pageCount }.sorted()
    }

    var body: some View {
        let stride = strideWidth
        let resolvedHeight = pageHeights[currentIndex]

        ZStack(alignment: .top) {
            ForEach(renderedIndices, id: \.self) { idx in
                let isCurrent = idx == currentIndex
                pageContent(idx, isCurrent)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                        if h > 0, abs((pageHeights[idx] ?? 0) - h) > 0.5 {
                            pageHeights[idx] = h
                        }
                    }
                    .offset(x: (CGFloat(idx) - visualIndex) * stride)
                    .opacity(pageOpacity(for: idx))
                    .allowsHitTesting(isCurrent)
                    .accessibilityHidden(!isCurrent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .frame(height: resolvedHeight, alignment: .top)
        .animation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.0), value: resolvedHeight)
        .padding(clipInset)
        .clipped()
        .padding(-clipInset)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
            if newWidth > 0 {
                if containerWidth > 0, abs(newWidth - containerWidth) > 2 {
                    pageHeights = [:]
                    if !isPanning {
                        visualIndex = CGFloat(currentIndex)
                    }
                }
                containerWidth = newWidth
            }
        }
        .onAppear {
            visualIndex = CGFloat(currentIndex)
        }
        .onChange(of: resetID) { _, _ in
            animationToken += 1
            isPanning = false
            draggingNeighbor = nil
            retainedIndices = []
            swipeCommittedTarget = nil
            pageHeights = [:]
            visualIndex = CGFloat(currentIndex)
        }
        .onChange(of: currentIndex) { oldIndex, newIndex in
            if swipeCommittedTarget == newIndex {
                swipeCommittedTarget = nil
                return
            }
            swipeCommittedTarget = nil
            if reduceMotion || abs(newIndex - oldIndex) > 1 {
                animationToken += 1
                retainedIndices = []
                draggingNeighbor = nil
                visualIndex = CGFloat(newIndex)
                return
            }
            var keep = Set(retainedIndices)
            keep.insert(oldIndex)
            keep.insert(newIndex)
            if keep.count > 3 {
                keep = Set([oldIndex, newIndex])
            }
            retainedIndices = Array(keep).sorted()
            animationToken += 1
            let token = animationToken
            withAnimation(.spring(duration: 0.38, bounce: 0.0)) {
                visualIndex = CGFloat(newIndex)
            } completion: {
                if animationToken == token && !isPanning {
                    retainedIndices = []
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            HorizontalSwipePanGesture(
                isEnabled: pageCount > 1,
                onChanged: { pan in
                    handlePanChanged(translationX: pan.translationX)
                },
                onEnded: { pan in
                    handlePanEnded(translationX: pan?.translationX ?? 0, velocityX: pan?.velocityX ?? 0)
                }
            )
        )
    }

    private func handlePanChanged(translationX tx: CGFloat) {
        guard pageCount > 0 else { return }
        let width = max(containerWidth, 240)
        let stride = width + pageGap

        if !isPanning {
            isPanning = true
            animationToken += 1
            panBaseIndex = reduceMotion ? CGFloat(currentIndex) : visualIndex
        }

        if reduceMotion {
            // Keep view stable when Reduce Motion is enabled; page switches cleanly on release
            return
        }

        let minIdx: CGFloat = 0
        let maxIdx = CGFloat(max(0, pageCount - 1))
        let clampedBase = min(max(panBaseIndex, minIdx), maxIdx)
        let rawTarget = clampedBase - tx / stride

        let effectiveVisual: CGFloat
        if rawTarget < minIdx {
            let overshootPx = (minIdx - rawTarget) * stride
            effectiveVisual = minIdx - ApplePhysics.rubberband(overshootPx, dimension: width, constant: 0.36) / stride
        } else if rawTarget > maxIdx {
            let overshootPx = (rawTarget - maxIdx) * stride
            effectiveVisual = maxIdx + ApplePhysics.rubberband(overshootPx, dimension: width, constant: 0.36) / stride
        } else {
            let delta = rawTarget - CGFloat(currentIndex)
            if abs(delta) <= 1.0 {
                effectiveVisual = rawTarget
            } else {
                let sign: CGFloat = delta > 0 ? 1 : -1
                let extraPx = (abs(delta) - 1.0) * stride
                effectiveVisual = CGFloat(currentIndex) + sign * (1.0 + ApplePhysics.rubberband(extraPx, dimension: width, constant: 0.30) / stride)
            }
        }

        visualIndex = effectiveVisual

        if effectiveVisual < CGFloat(currentIndex) - 0.005, currentIndex > 0 {
            draggingNeighbor = currentIndex - 1
        } else if effectiveVisual > CGFloat(currentIndex) + 0.005, currentIndex + 1 < pageCount {
            draggingNeighbor = currentIndex + 1
        } else {
            draggingNeighbor = nil
        }
    }

    private func handlePanEnded(translationX tx: CGFloat, velocityX vx: CGFloat) {
        guard pageCount > 0 else { return }
        let width = max(containerWidth, 240)
        let stride = width + pageGap
        let projected = tx + ApplePhysics.project(velocity: vx, decelerationRate: 0.994)
        let threshold = max(48, width * 0.24)

        let delta: Int
        if (tx > threshold || (projected > threshold && tx > 12)) && currentIndex > 0 {
            delta = -1
        } else if (tx < -threshold || (projected < -threshold && tx < -12)) && currentIndex + 1 < pageCount {
            delta = 1
        } else {
            delta = 0
        }

        let targetIndex = currentIndex + delta
        let neighborToKeep = draggingNeighbor
        isPanning = false
        draggingNeighbor = nil

        if delta != 0 {
            TactileEngine.shared.faderDetent()
            swipeCommittedTarget = targetIndex
            retainedIndices = [currentIndex, targetIndex].sorted()
            onSelectIndex(targetIndex)
        } else if let neighborToKeep {
            retainedIndices = [currentIndex, neighborToKeep].sorted()
        }

        animationToken += 1
        let token = animationToken

        if reduceMotion {
            visualIndex = CGFloat(targetIndex)
            retainedIndices = []
            return
        }

        let remaining = CGFloat(targetIndex) - visualIndex
        let velocityPages = -vx / stride
        let initialVelocity: CGFloat = abs(remaining) > 0.02
            ? min(max(velocityPages / remaining, 0.0), 5.0)
            : 0

        let spring = Animation.interpolatingSpring(duration: 0.38, bounce: 0.0, initialVelocity: initialVelocity)
        withAnimation(spring) {
            visualIndex = CGFloat(targetIndex)
        } completion: {
            if animationToken == token && !isPanning {
                retainedIndices = []
            }
        }
    }
}

// MARK: - Custom Date Range Sheet, Loading Skeleton & Methodology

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
        draft: ListeningFilterDraft,
        samples: [ListeningSample],
        revision: Int,
        today: Date,
        initialDeviceTotals: [DeviceListeningTotal],
        allHeadphones: [Headphones],
        appliesDeviceToActiveSpace: Bool,
        shortRangeLabel: @escaping (ListeningRange) -> String,
        duration: @escaping (Double) -> String,
        onApply: @escaping () -> Void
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

    private var hasActiveFilter: Bool {
        draft.selectedDevice != "all" || (draft.showsRange && draft.range != .all)
    }

    private var selectedDays: ClosedRange<Date> {
        let start = min(calendar.startOfDay(for: draft.dates.lowerBound), today)
        let end = min(calendar.startOfDay(for: draft.dates.upperBound), today)
        return start...end
    }

    private var previewRequest: PreviewRequest? {
        guard draft.showsRange else { return nil }
        let range = draft.range
        let dates = range == .custom ? selectedDays : nil
        return PreviewRequest(revision: revision, range: range, dates: dates, today: today, calendar: calendar)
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
            ListeningReport.deviceSeconds(samples, range: request.range, today: request.today,
                                          calendar: request.calendar, custom: request.dates)
        }
        let totals = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        guard !Task.isCancelled, previewRequest == request else { return }
        previews[request.range] = DevicePreview(request: request, totals: totals)
        deviceTotals = totals
    }

    private var deviceOptions: [DeviceOption] {
        if !draft.showsRange {
            return allHeadphones.map { DeviceOption(headphone: $0, seconds: nil) }
        }
        let deviceTotals = deviceTotals ?? Dictionary(uniqueKeysWithValues: initialDeviceTotals.map { ($0.id, $0.seconds) })
        var options = allHeadphones.compactMap { headphone -> DeviceOption? in
            guard let seconds = deviceTotals[headphone.id] else { return nil }
            return DeviceOption(headphone: headphone, seconds: seconds)
        }.sorted {
            if $0.seconds == $1.seconds { return $0.headphone.name < $1.headphone.name }
            return ($0.seconds ?? 0) > ($1.seconds ?? 0)
        }
        if deviceTotals[draft.selectedDevice] == nil,
           let selected = allHeadphones.first(where: { $0.id == draft.selectedDevice }) {
            options.append(DeviceOption(headphone: selected, seconds: nil))
        }
        return options
    }

    var body: some View {
        let quickRanges: [ListeningRange] = [.week, .month, .quarter, .year, .all, .custom]
        let rangeColumns = Array(
            repeating: GridItem(.flexible(), spacing: 8),
            count: typeSize.isAccessibilitySize ? 2 : 3
        )

        let isCustomVisible = draft.showsRange && draft.range == .custom
        let request = previewRequest
        let disclosureSpring: Animation? = reduceMotion ? nil : .smooth(duration: 0.24)
        let options = deviceOptions

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    Button {
                        TactileEngine.shared.lockConfirm()
                        if draft.showsRange { draft.range = .all }
                        draft.selectedDevice = "all"
                    } label: {
                        Text(L10n.tr("menu.reset_filters"))
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .foregroundStyle(hasActiveFilter ? Color.primary : Palette.muted.opacity(0.65))
                    .disabled(!hasActiveFilter)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityIdentifier("filter-reset-button")

                    if draft.showsRange {
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 0) {
                            HStack(spacing: 6) {
                                Image(systemName: "calendar")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.accentInk)
                                Text(L10n.tr("menu.range_title"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 4)
                                if let dates = request?.dates {
                                    let dayCount = (calendar.dateComponents([.day], from: dates.lowerBound, to: dates.upperBound).day ?? 0) + 1
                                    Text(L10n.fmt("custom.selected_days_fmt", dayCount))
                                        .font(.caption2.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Palette.accentInk)
                                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                        .contentTransition(reduceMotion ? .identity : .numericText())
                                        .animation(reduceMotion ? nil : Motion.snappy, value: dayCount)
                                }
                            }
                            .padding(.bottom, 12)

                            LazyVGrid(columns: rangeColumns, spacing: 8) {
                                ForEach(quickRanges) { item in
                                    let isSelected = draft.range == item
                                    Button {
                                        TactileEngine.shared.faderDetent()
                                        if item == .custom {
                                            sheetDetent = .large
                                        }
                                        if !isSelected { draft.range = item }
                                    } label: {
                                        Text(shortRangeLabel(item))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(isSelected ? Palette.accentInk : .primary)
                                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                            .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.80)
                                            .frame(maxWidth: .infinity)
                                            .frame(minHeight: 44)
                                            .padding(.horizontal, 8)
                                            .background(
                                                isSelected
                                                    ? Palette.accent.opacity(scheme == .dark ? 0.16 : 0.10)
                                                    : Palette.innerWell,
                                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            )
                                            .overlay {
                                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                    .strokeBorder(isSelected ? Palette.accent.opacity(0.62) : Color.clear, lineWidth: 1.2)
                                            }
                                    }
                                    .animation(reduceMotion ? nil : Motion.snappy, value: isSelected)
                                    .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.97))
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                    .accessibilityLabel(item.label)
                                    .accessibilityIdentifier("filter-range-\(item.rawValue)")
                                }
                            }

                            VStack(spacing: 0) {
                                if isCustomVisible {
                                    VStack(alignment: .leading, spacing: 10) {
                                        EditorialRule()

                                        ScrollView(.horizontal, showsIndicators: false) {
                                            HStack(spacing: 8) {
                                                preset(L10n.tr("custom.last_14")) {
                                                    let now = today
                                                    setCustomDates(start: calendar.date(byAdding: .day, value: -13, to: now) ?? now, end: now)
                                                }
                                                preset(L10n.tr("custom.this_month")) {
                                                    let now = today
                                                    setCustomDates(start: calendar.dateInterval(of: .month, for: now)?.start ?? now, end: now)
                                                }
                                                preset(L10n.tr("custom.last_month")) {
                                                    if let cur = calendar.dateInterval(of: .month, for: today)?.start,
                                                       let pEnd = calendar.date(byAdding: .day, value: -1, to: cur),
                                                       let pStart = calendar.dateInterval(of: .month, for: pEnd)?.start {
                                                        setCustomDates(start: pStart, end: pEnd)
                                                    }
                                                }
                                                preset(L10n.tr("custom.ytd")) {
                                                    let now = today
                                                    setCustomDates(start: calendar.dateInterval(of: .year, for: now)?.start ?? now, end: now)
                                                }
                                            }
                                            .padding(.vertical, 2)
                                        }

                                        VStack(spacing: 0) {
                                            DatePicker(
                                                L10n.tr("custom.start_date"),
                                                selection: Binding {
                                                    selectedDays.lowerBound
                                                } set: { start in
                                                    let day = calendar.startOfDay(for: start)
                                                    setCustomDates(start: day, end: max(day, selectedDays.upperBound))
                                                },
                                                in: ...today,
                                                displayedComponents: .date
                                            )
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            EditorialRule()
                                                .padding(.horizontal, 12)
                                            DatePicker(
                                                L10n.tr("custom.end_date"),
                                                selection: Binding {
                                                    selectedDays.upperBound
                                                } set: { end in
                                                    let start = selectedDays.lowerBound
                                                    setCustomDates(start: start, end: max(start, calendar.startOfDay(for: end)))
                                                },
                                                in: selectedDays.lowerBound...today,
                                                displayedComponents: .date
                                            )
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                        }
                                        .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    }
                                    .frame(maxWidth: .infinity, alignment: .top)
                                    .padding(.top, 12)
                                    .transition(reduceMotion ? .identity : .opacity)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .top)
                            .clipped()
                        }
                        .zIndex(1)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("filter-range-card")
                    }

                    if allHeadphones.count >= 2 {
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "headphones")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.accentInk)
                                Text(L10n.tr("filter.headphones_section"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Spacer(minLength: 4)
                                if !appliesDeviceToActiveSpace {
                                    Text(L10n.tr("filter.scope_overview_stats_note"))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(Palette.muted)
                                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                        .minimumScaleFactor(0.84)
                                }
                            }

                            VStack(spacing: 6) {
                                deviceOptionRow(
                                    id: "filter-device-all",
                                    isSelected: draft.selectedDevice == "all",
                                    title: L10n.tr("common.all_headphones"),
                                    detail: nil,
                                    headphone: nil
                                ) {
                                    selectDevice("all")
                                }

                                ForEach(options) { item in
                                    deviceOptionRow(
                                        id: "filter-device-\(item.id)",
                                        isSelected: draft.selectedDevice == item.id,
                                        title: item.headphone.shortDisambiguatedName(among: allHeadphones),
                                        detail: item.seconds.map(duration),
                                        headphone: item.headphone
                                    ) {
                                        selectDevice(item.id)
                                    }
                                    .transition(reduceMotion ? .identity : .opacity)
                                }

                                if draft.showsRange && (deviceTotals?.isEmpty ?? initialDeviceTotals.isEmpty) {
                                    Text(L10n.tr("gear.empty_desc"))
                                        .font(.caption)
                                        .foregroundStyle(Palette.muted)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 4)
                                        .transition(reduceMotion ? .identity : .opacity)
                                }
                            }
                        }
                        .zIndex(0)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("filter-headphones-card")
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: options)
                    }
                }
                .animation(disclosureSpring, value: isCustomVisible)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .transaction { $0.scrollContentOffsetAdjustmentBehavior = .disabled }
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(L10n.tr("filter.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("filter-cancel-button")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        TactileEngine.shared.faderDetent()
                        onApply()
                        dismiss()
                    } label: {
                        Text(L10n.tr("common.done"))
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityIdentifier("filter-done-button")
                }
            }
        }
        .tint(Palette.accentInk)
        .task(id: allHeadphones.count >= 2 ? request : nil) {
            if let request, allHeadphones.count >= 2 { await updateDevicePreview(request) }
        }
        .presentationDetents([.medium, .large], selection: $sheetDetent)
        .onChange(of: typeSize.isAccessibilitySize, initial: true) { _, largeText in
            if largeText { sheetDetent = .large }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    private func selectDevice(_ id: String) {
        TactileEngine.shared.faderDetent()
        if draft.selectedDevice != id { draft.selectedDevice = id }
    }

    private func setCustomDates(start: Date, end: Date) {
        let dates = start...end
        if draft.dates != dates { draft.dates = dates }
    }

    private func deviceOptionRow(
        id: String,
        isSelected: Bool,
        title: String,
        detail: String?,
        headphone: Headphones?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let headphone {
                    HardwareProductView(
                        kind: headphone.visualKind,
                        assetName: headphone.productAssetName,
                        size: 28
                    )
                    .frame(width: 30, height: 30)
                } else {
                    Image(systemName: "headphones")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? Palette.accentInk : .primary)
                        .frame(width: 30, height: 30)
                        .background(Palette.surfaceElevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                let textLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                    : AnyLayout(HStackLayout(spacing: 6))
                textLayout {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .allowsTightening(true)
                        .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.84)
                        .truncationMode(.tail)

                    if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }

                    if let detail {
                        Text(detail)
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize)
                            .layoutPriority(1)
                            .contentTransition(reduceMotion ? .identity : .opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected ? Palette.accent : Palette.subtleInk.opacity(0.65))
                    .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(minHeight: 44)
            .background(
                isSelected
                    ? Palette.accent.opacity(scheme == .dark ? 0.16 : 0.09)
                    : Palette.innerWell,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Palette.accent.opacity(0.56) : Color.clear, lineWidth: 1.1)
            }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: isSelected)
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.985))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func preset(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.accentInk)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Palette.accent.opacity(0.11), in: Capsule())
        }
        .buttonStyle(.plain)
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
        let lo = min(customStart.wrappedValue, customEnd.wrappedValue)
        let hi = max(customStart.wrappedValue, customEnd.wrappedValue)
        self._draftStart = State(initialValue: lo)
        self._draftEnd = State(initialValue: hi)
    }

    private var dayCount: Int {
        let s = calendar.startOfDay(for: min(draftStart, draftEnd))
        let e = calendar.startOfDay(for: max(draftStart, draftEnd))
        return (calendar.dateComponents([.day], from: s, to: e).day ?? 0) + 1
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("custom.quick_ranges")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            preset(L10n.tr("custom.last_14")) {
                                draftEnd = .now
                                draftStart = calendar.date(byAdding: .day, value: -13, to: .now) ?? .now
                            }
                            preset(L10n.tr("custom.this_month")) {
                                draftEnd = .now
                                draftStart = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
                            }
                            preset(L10n.tr("custom.last_month")) {
                                if let cur = calendar.dateInterval(of: .month, for: .now)?.start,
                                   let pEnd = calendar.date(byAdding: .day, value: -1, to: cur),
                                   let pStart = calendar.dateInterval(of: .month, for: pEnd)?.start {
                                    draftStart = pStart
                                    draftEnd = pEnd
                                }
                            }
                            preset(L10n.tr("custom.ytd")) {
                                draftEnd = .now
                                draftStart = calendar.dateInterval(of: .year, for: .now)?.start ?? .now
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                Section(L10n.tr("custom.pick_dates")) {
                    DatePicker(L10n.tr("custom.start_date"), selection: $draftStart, in: ...Date.now, displayedComponents: .date)
                    DatePicker(L10n.tr("custom.end_date"), selection: $draftEnd, in: min(draftStart, Date.now)...Date.now, displayedComponents: .date)
                }
                Section {
                    Text(L10n.fmt("custom.selected_days_fmt", dayCount))
                        .font(.footnote)
                        .foregroundStyle(Palette.muted)
                }
            }
            .navigationTitle(L10n.tr("range.custom_full"))
            .navigationBarTitleDisplayMode(.inline)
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    private func preset(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.accent)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Palette.accent.opacity(0.11), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct DashboardLoadingPlaceholder: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var pulse = false

    private var boneColor: Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.065)
    }

    private var softBoneColor: Color {
        scheme == .dark ? Color.white.opacity(0.065) : Color.black.opacity(0.045)
    }

    var body: some View {
        AdaptiveDashboardColumns(columnSpacing: 18, rowSpacing: 18, leadingWeight: 0.50) { ctx in
            // Hero skeleton card
            SculptedBentoCard(padding: 20, cornerRadius: 30, spacing: 14, fillsHeight: ctx.isWideUnfolded) {
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(softBoneColor).frame(width: 96, height: 14)
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(boneColor).frame(width: 210, height: 38)
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(softBoneColor).frame(width: 140, height: 13)
                EditorialRule()
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 68, height: 12)
                        RoundedRectangle(cornerRadius: 7).fill(boneColor).frame(width: 92, height: 22)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 68, height: 12)
                        RoundedRectangle(cornerRadius: 7).fill(boneColor).frame(width: 82, height: 22)
                    }
                    Spacer()
                }
                if ctx.isWideUnfolded { Spacer(minLength: 0) }
            }
            .dashboardColumn(ctx.isWideUnfolded ? .rowLeading : .leading)

            if ctx.isWideUnfolded {
                // Wide Row 1 Trailing: 24h Distribution skeleton card
                SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: true) {
                    RoundedRectangle(cornerRadius: 6).fill(boneColor).frame(width: 116, height: 16)
                    RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 150, height: 28)
                    RoundedRectangle(cornerRadius: 14).fill(softBoneColor).frame(minHeight: 148, maxHeight: .infinity)
                }
                .dashboardColumn(.rowTrailing)

                // Wide Row 2 Full-Width: 3-column KPI strip skeleton
                HStack(spacing: 14) {
                    ForEach(0..<3, id: \.self) { _ in
                        SculptedBentoCard(padding: 16, cornerRadius: 24, spacing: 10) {
                            RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 64, height: 12)
                            RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 96, height: 24)
                            RoundedRectangle(cornerRadius: 8).fill(softBoneColor).frame(height: 36)
                            RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 86, height: 11)
                        }
                    }
                }
                .dashboardColumn(.fullWidth)
            } else {
                // Compact Metric Bento skeleton pair
                HStack(spacing: 12) {
                    SculptedBentoCard(padding: 16, cornerRadius: 26, spacing: 12, fillsHeight: true) {
                        RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 64, height: 12)
                        RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 108, height: 26)
                        RoundedRectangle(cornerRadius: 10).fill(softBoneColor).frame(height: 68)
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 86, height: 11)
                    }
                    VStack(spacing: 12) {
                        SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 8) {
                            RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 60, height: 12)
                            RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 72, height: 24)
                        }
                        SculptedBentoCard(padding: 15, cornerRadius: 24, spacing: 8) {
                            RoundedRectangle(cornerRadius: 5).fill(softBoneColor).frame(width: 60, height: 12)
                            RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 88, height: 24)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .dashboardColumn(.trailing)

                // Compact chart skeleton card
                SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14) {
                    RoundedRectangle(cornerRadius: 6).fill(boneColor).frame(width: 116, height: 16)
                    RoundedRectangle(cornerRadius: 8).fill(boneColor).frame(width: 150, height: 28)
                    RoundedRectangle(cornerRadius: 14).fill(softBoneColor).frame(height: 148)
                }
                .dashboardColumn(.fullWidth)
            }
        }
        .opacity(pulse ? 0.56 : 0.96)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) { pulse = true }
        }
        .onDisappear {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { pulse = false }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("loading.stats"))
    }
}

struct MethodologySheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                MethodologyContent()
                    .padding(.horizontal, 18).padding(.vertical, 16)
                    .frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
            .background(Palette.canvas)
            .navigationTitle(L10n.tr("menu.methodology"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L10n.tr("common.done")) { dismiss() } } }
        }
        .presentationCornerRadius(32)
    }
}

struct MethodologyContent: View {
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedFAQID: String? = nil

    private struct FAQEntry: Identifiable {
        let id: String
        let icon: String
        let question: String
        let answer: String
    }

    private struct RuleEntry: Identifiable {
        let id: String
        let icon: String
        let title: String
        let detail: String
    }

    var body: some View {
        let _ = locale
        let _ = themeColor

        let faqItems: [FAQEntry] = [
            FAQEntry(
                id: "source",
                icon: "waveform.path.ecg",
                question: L10n.tr("settings.faq.q1"),
                answer: L10n.tr("settings.faq.a1")
            ),
            FAQEntry(
                id: "scope",
                icon: "laptopcomputer.and.iphone",
                question: L10n.tr("settings.faq.q2"),
                answer: L10n.tr("settings.faq.a2")
            ),
            FAQEntry(
                id: "duration",
                icon: "clock",
                question: L10n.tr("settings.faq.q3"),
                answer: L10n.tr("settings.faq.a3")
            ),
            FAQEntry(
                id: "privacy",
                icon: "lock.shield",
                question: L10n.tr("settings.faq.q4"),
                answer: L10n.tr("settings.faq.a4")
            ),
        ]

        let ruleItems: [RuleEntry] = [
            RuleEntry(
                id: "playback",
                icon: "waveform",
                title: L10n.tr("method.rule.playback.title"),
                detail: L10n.tr("method.rule.playback.body")
            ),
            RuleEntry(
                id: "session",
                icon: "timer",
                title: L10n.tr("method.rule.session.title"),
                detail: L10n.tr("method.rule.session.body")
            ),
            RuleEntry(
                id: "average",
                icon: "chart.line.uptrend.xyaxis",
                title: L10n.tr("method.rule.average.title"),
                detail: L10n.tr("method.rule.average.body")
            ),
            RuleEntry(
                id: "device",
                icon: "headphones",
                title: L10n.tr("method.rule.device.title"),
                detail: L10n.tr("method.rule.device.body")
            ),
            RuleEntry(
                id: "volume",
                icon: "speaker.wave.2",
                title: L10n.tr("method.rule.volume.title"),
                detail: L10n.tr("method.rule.volume.body")
            ),
        ]

        VStack(alignment: .leading, spacing: 22) {
            // Section 1: Calculation Rules (Unified Theme-Tinted Spec Card)
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("method.section.rules"))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)

                SculptedBentoCard(padding: 0, cornerRadius: 22, spacing: 0) {
                    ForEach(Array(ruleItems.enumerated()), id: \.element.id) { idx, rule in
                        HStack(alignment: .top, spacing: 12) {
                            rowBadge(icon: rule.icon, active: true)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(rule.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(rule.detail)
                                    .font(.footnote)
                                    .foregroundStyle(Palette.muted)
                                    .lineSpacing(3.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 13)
                        .accessibilityElement(children: .combine)

                        if idx < ruleItems.count - 1 {
                            EditorialRule()
                                .padding(.leading, 56)
                        }
                    }
                }
            }

            // Section 2: FAQ (Quiet Neutral Accordion -> Illuminates in Theme Accent When Expanded)
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("settings.faq.title"))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .padding(.horizontal, 6)
                    .accessibilityAddTraits(.isHeader)

                SculptedBentoCard(padding: 0, cornerRadius: 22, spacing: 0) {
                    ForEach(Array(faqItems.enumerated()), id: \.element.id) { idx, item in
                        let isExpanded = expandedFAQID == item.id
                        VStack(alignment: .leading, spacing: 0) {
                            Button {
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : .smooth(duration: 0.30, extraBounce: 0.0)) {
                                    expandedFAQID = isExpanded ? nil : item.id
                                }
                            } label: {
                                HStack(alignment: .center, spacing: 12) {
                                    rowBadge(icon: item.icon, active: isExpanded)

                                    Text(item.question)
                                        .font(.subheadline.weight(isExpanded ? .semibold : .medium))
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)

                                    Spacer(minLength: 8)

                                    Image(systemName: "chevron.down")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(isExpanded ? Palette.accent : Palette.subtleInk)
                                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                                        .accessibilityHidden(true)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.99))
                            .zIndex(2)
                            .accessibilityAddTraits(isExpanded ? .isSelected : [])
                            .accessibilityIdentifier("faq-item-\(item.id)")

                            VStack(alignment: .leading, spacing: 0) {
                                if isExpanded {
                                    Text(item.answer)
                                        .font(.footnote)
                                        .foregroundStyle(Palette.muted)
                                        .lineSpacing(4.5)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.leading, 56)
                                        .padding(.trailing, 16)
                                        .padding(.bottom, 14)
                                        .transition(
                                            reduceMotion
                                                ? .identity
                                                : .asymmetric(
                                                    insertion: .opacity.animation(.easeOut(duration: 0.20).delay(0.06)),
                                                    removal: .opacity.animation(.easeIn(duration: 0.10))
                                                )
                                        )
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .clipped()
                            .zIndex(1)
                        }

                        if idx < faqItems.count - 1 {
                            EditorialRule()
                                .padding(.leading, 56)
                        }
                    }
                }
            }
        }
    }

    private func rowBadge(icon: String, active: Bool) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(active ? Palette.accent : Palette.muted)
            .frame(width: 28, height: 28)
            .background(
                active ? Palette.accent.opacity(0.12) : Palette.innerWell,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}
