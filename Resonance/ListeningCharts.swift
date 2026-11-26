import SwiftUI
import Charts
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
    case accent, amber, teal, indigo

    var color: Color {
        switch self {
        case .accent: Palette.accent
        case .amber: Palette.amber
        case .teal: Palette.teal
        case .indigo: Palette.accentBright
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
    let awards: [HeadphoneAward]
    let facts: [ListeningFunFact]
    let rhythmStyleTag: String?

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
                    accent: .amber,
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
                    accent: .indigo,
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
                    accent: .amber,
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
                accent: .accent,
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
                accent: .indigo,
                title: L10n.tr("highlights.fact.longest_session"),
                value: duration(report.longest),
                detail: sessionDetail
            ))
        }

        // 6. Longest Consecutive Listening Streak (最长连续聆听)
        if report.insights.longestStreak >= 2 {
            builtFacts.append(ListeningFunFact(
                id: "longestStreakRecord",
                icon: "bolt.circle.fill",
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
                accent: .teal,
                title: L10n.tr("highlights.fact.peak_week"),
                value: duration(bestWeek.seconds),
                detail: L10n.fmt("highlights.fact.week_detail_fmt", weekLabel, bestWeek.activeDays)
            ))
        }

        // 8. Peak Listening Month (听得最多的月份)
        let months = report.periods(.month)
        if months.count >= 2, let bestMonth = months.max(by: { $0.seconds < $1.seconds }), bestMonth.seconds > 0 {
            builtFacts.append(ListeningFunFact(
                id: "peakMonth",
                icon: "sparkles",
                accent: .amber,
                title: L10n.tr("highlights.fact.peak_month"),
                value: L10n.dateYM(bestMonth.date),
                detail: L10n.fmt("highlights.fact.month_detail_fmt", duration(bestMonth.seconds), bestMonth.activeDays)
            ))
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

    private func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    var accent: Color {
        switch self {
        case .sapphire:
            return dynamic(
                light: UIColor(red: 0.024, green: 0.420, blue: 0.980, alpha: 1.0), // #066BFA
                dark: UIColor(red: 0.259, green: 0.576, blue: 1.000, alpha: 1.0)  // #4293FF
            )
        case .emerald:
            return dynamic(
                light: UIColor(red: 0.051, green: 0.588, blue: 0.408, alpha: 1.0), // #0D9668
                dark: UIColor(red: 0.184, green: 0.820, blue: 0.557, alpha: 1.0)  // #2FD18E
            )
        case .sunset:
            return dynamic(
                light: UIColor(red: 0.910, green: 0.341, blue: 0.133, alpha: 1.0), // #E85722
                dark: UIColor(red: 1.000, green: 0.482, blue: 0.259, alpha: 1.0)  // #FF7B42
            )
        case .amethyst:
            return dynamic(
                light: UIColor(red: 0.427, green: 0.267, blue: 0.898, alpha: 1.0), // #6D44E5
                dark: UIColor(red: 0.620, green: 0.482, blue: 1.000, alpha: 1.0)  // #9E7BFF
            )
        case .rose:
            return dynamic(
                light: UIColor(red: 0.859, green: 0.216, blue: 0.408, alpha: 1.0), // #DB3768
                dark: UIColor(red: 1.000, green: 0.388, blue: 0.573, alpha: 1.0)  // #FF6392
            )
        case .aurora:
            return dynamic(
                light: UIColor(red: 0.031, green: 0.533, blue: 0.659, alpha: 1.0), // #0888A8
                dark: UIColor(red: 0.149, green: 0.769, blue: 0.878, alpha: 1.0)  // #26C4E0
            )
        case .amber:
            return dynamic(
                light: UIColor(red: 0.769, green: 0.478, blue: 0.000, alpha: 1.0), // #C47A00
                dark: UIColor(red: 0.941, green: 0.682, blue: 0.180, alpha: 1.0)  // #F0AE2E
            )
        case .graphite:
            return dynamic(
                light: UIColor(red: 0.227, green: 0.259, blue: 0.322, alpha: 1.0), // #3A4252
                dark: UIColor(red: 0.451, green: 0.510, blue: 0.600, alpha: 1.0)  // #738299
            )
        }
    }

    var accentBright: Color {
        switch self {
        case .sapphire:
            return dynamic(
                light: UIColor(red: 0.220, green: 0.620, blue: 1.000, alpha: 1.0),
                dark: UIColor(red: 0.460, green: 0.780, blue: 1.000, alpha: 1.0)
            )
        case .emerald:
            return dynamic(
                light: UIColor(red: 0.176, green: 0.769, blue: 0.553, alpha: 1.0),
                dark: UIColor(red: 0.412, green: 0.922, blue: 0.706, alpha: 1.0)
            )
        case .sunset:
            return dynamic(
                light: UIColor(red: 0.996, green: 0.545, blue: 0.322, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.678, blue: 0.459, alpha: 1.0)
            )
        case .amethyst:
            return dynamic(
                light: UIColor(red: 0.588, green: 0.431, blue: 0.988, alpha: 1.0),
                dark: UIColor(red: 0.761, green: 0.659, blue: 1.000, alpha: 1.0)
            )
        case .rose:
            return dynamic(
                light: UIColor(red: 0.973, green: 0.408, blue: 0.580, alpha: 1.0),
                dark: UIColor(red: 1.000, green: 0.580, blue: 0.722, alpha: 1.0)
            )
        case .aurora:
            return dynamic(
                light: UIColor(red: 0.149, green: 0.729, blue: 0.855, alpha: 1.0),
                dark: UIColor(red: 0.388, green: 0.882, blue: 0.961, alpha: 1.0)
            )
        case .amber:
            return dynamic(
                light: UIColor(red: 0.945, green: 0.671, blue: 0.157, alpha: 1.0),
                dark: UIColor(red: 0.996, green: 0.816, blue: 0.380, alpha: 1.0)
            )
        case .graphite:
            return dynamic(
                light: UIColor(red: 0.408, green: 0.459, blue: 0.545, alpha: 1.0),
                dark: UIColor(red: 0.635, green: 0.698, blue: 0.788, alpha: 1.0)
            )
        }
    }

    var accentDeep: Color {
        switch self {
        case .sapphire:
            return dynamic(
                light: UIColor(red: 0.012, green: 0.275, blue: 0.780, alpha: 1.0),
                dark: UIColor(red: 0.120, green: 0.380, blue: 0.880, alpha: 1.0)
            )
        case .emerald:
            return dynamic(
                light: UIColor(red: 0.024, green: 0.412, blue: 0.282, alpha: 1.0),
                dark: UIColor(red: 0.086, green: 0.580, blue: 0.388, alpha: 1.0)
            )
        case .sunset:
            return dynamic(
                light: UIColor(red: 0.710, green: 0.212, blue: 0.055, alpha: 1.0),
                dark: UIColor(red: 0.820, green: 0.310, blue: 0.125, alpha: 1.0)
            )
        case .amethyst:
            return dynamic(
                light: UIColor(red: 0.294, green: 0.161, blue: 0.698, alpha: 1.0),
                dark: UIColor(red: 0.443, green: 0.314, blue: 0.855, alpha: 1.0)
            )
        case .rose:
            return dynamic(
                light: UIColor(red: 0.659, green: 0.118, blue: 0.294, alpha: 1.0),
                dark: UIColor(red: 0.808, green: 0.216, blue: 0.416, alpha: 1.0)
            )
        case .aurora:
            return dynamic(
                light: UIColor(red: 0.016, green: 0.373, blue: 0.478, alpha: 1.0),
                dark: UIColor(red: 0.067, green: 0.545, blue: 0.663, alpha: 1.0)
            )
        case .amber:
            return dynamic(
                light: UIColor(red: 0.580, green: 0.333, blue: 0.000, alpha: 1.0),
                dark: UIColor(red: 0.753, green: 0.494, blue: 0.059, alpha: 1.0)
            )
        case .graphite:
            return dynamic(
                light: UIColor(red: 0.129, green: 0.153, blue: 0.196, alpha: 1.0),
                dark: UIColor(red: 0.298, green: 0.345, blue: 0.424, alpha: 1.0)
            )
        }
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

enum Palette {
    private static let themeLock = OSAllocatedUnfairLock<AppThemeColor>(
        initialState: AppThemeColor.resolved(
            rawValue: UserDefaults.standard.string(forKey: "appThemeColor") ?? AppThemeColor.sapphire.rawValue
        )
    )

    static var currentTheme: AppThemeColor {
        themeLock.withLock { $0 }
    }

    static func setTheme(_ theme: AppThemeColor) {
        themeLock.withLock { $0 = theme }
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
    static let subtleInk = dynamic(
        light: UIColor(red: 0.490, green: 0.520, blue: 0.580, alpha: 1.0),
        dark: UIColor(red: 0.420, green: 0.455, blue: 0.525, alpha: 1.0)
    )

    // Active User-Selected Theme Accent (Default: Apple Spatial Sapphire)
    static var accent: Color { currentTheme.accent }
    static var accentBright: Color { currentTheme.accentBright }
    static var accentDeep: Color { currentTheme.accentDeep }

    // Warm Titanium Amber / Coral (Streaks, 7d Moving Average, Secondary Comparison Series)
    static let amber = dynamic(
        light: UIColor(red: 0.949, green: 0.412, blue: 0.165, alpha: 1.0), // #F2692A
        dark: UIColor(red: 1.0, green: 0.569, blue: 0.278, alpha: 1.0)     // #FF9147
    )
    static let timing = amber

    // Calibrated Studio Teal / Emerald (Safe <80 dB Semantic Accent & Tertiary Series)
    static let teal = dynamic(
        light: UIColor(red: 0.047, green: 0.620, blue: 0.580, alpha: 1.0),
        dark: UIColor(red: 0.220, green: 0.820, blue: 0.760, alpha: 1.0)
    )
    static let safe = teal
    static let volume = dynamic(
        light: UIColor(red: 0.86, green: 0.21, blue: 0.20, alpha: 1.0),
        dark: UIColor(red: 1.0, green: 0.36, blue: 0.34, alpha: 1.0)
    )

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
        case .airPodsPro, .airPodsProCase:
            // Ceramic Pearl & Glacial Sapphire
            return scheme == .dark
                ? [Color(red: 0.14, green: 0.44, blue: 0.92).opacity(0.46), Color(red: 0.08, green: 0.24, blue: 0.56).opacity(0.18), .clear]
                : [Color(red: 0.58, green: 0.78, blue: 1.0).opacity(0.44), Color(red: 0.84, green: 0.91, blue: 1.0).opacity(0.22), .clear]
        case .airPodsOpen, .airPodsClassic:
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
            .animation(.easeInOut(duration: 0.45), value: spotlightKind)
            .animation(.easeInOut(duration: 0.35), value: themeColor)

            // Subtle bottom optical ambient reflection for native Liquid Glass tab bar refraction
            RadialGradient(
                colors: scheme == .dark
                    ? [themeColor.accent.opacity(0.14), .clear]
                    : [themeColor.accentBright.opacity(0.12), .clear],
                center: UnitPoint(x: 0.5, y: 1.0),
                startRadius: 10,
                endRadius: 310
            )
            .animation(.easeInOut(duration: 0.35), value: themeColor)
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

// MARK: - Downsampled & Shadow-Baked Hardware Render Cache (Eliminates Per-Frame GPU Alpha Blur!)

@MainActor
private final class HardwareRenderCache {
    static let shared = HardwareRenderCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 48
    }

    func rendered(assetName: String, size: CGFloat, isDark: Bool) -> (image: UIImage, pad: CGFloat)? {
        let quantized = max(24, Int((size / 2.0).rounded()) * 2)
        let qSize = CGFloat(quantized)
        let pad = ceil(max(10, qSize * 0.24))
        let key = "\(assetName)-\(quantized)-\(isDark ? 1 : 0)" as NSString
        if let hit = cache.object(forKey: key) {
            return (hit, pad)
        }
        guard let source = UIImage(named: assetName) else { return nil }

        let totalSide = qSize + pad * 2
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        format.opaque = false

        let rendered = UIGraphicsImageRenderer(size: CGSize(width: totalSide, height: totalSide), format: format).image { ctx in
            let cg = ctx.cgContext
            let aspect = source.size.width / max(source.size.height, 1)
            let drawW = aspect >= 1 ? qSize : qSize * aspect
            let drawH = aspect >= 1 ? qSize / aspect : qSize
            let targetRect = CGRect(
                x: (totalSide - drawW) / 2.0,
                y: (totalSide - drawH) / 2.0,
                width: drawW,
                height: drawH
            )

            // Single crisp pass: bake one soft optical shadow without double-drawing semi-transparent alpha edges!
            cg.saveGState()
            cg.setShadow(
                offset: CGSize(width: 0, height: max(2, qSize * (isDark ? 0.045 : 0.05))),
                blur: max(3, qSize * (isDark ? 0.085 : 0.075)) * 2.0,
                color: UIColor.black.withAlphaComponent(isDark ? 0.44 : 0.15).cgColor
            )
            source.draw(in: targetRect)
            cg.restoreGState()
        }

        cache.setObject(rendered, forKey: key)
        return (rendered, pad)
    }
}

// MARK: - Photorealistic Studio Hardware Render (With Apple.com AirPods 3D Floating & Spatial Aura Motion)

struct HardwareProductView: View {
    let kind: HeadphoneVisualKind
    var size: CGFloat = 140
    var usesTilt: Bool = false
    var isAnimating: Bool = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isAirPods: Bool {
        switch kind {
        case .airPodsPro, .airPodsProCase, .airPodsOpen, .airPodsClassic, .airPodsMax:
            return true
        default:
            return false
        }
    }

    private var isWhiteShell: Bool {
        switch kind {
        case .airPodsPro, .airPodsProCase, .airPodsOpen, .airPodsClassic:
            return true
        default:
            return false
        }
    }

    var body: some View {
        if isAnimating && !reduceMotion && size >= 110 {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                animatedStage(t: t)
            }
            .frame(width: size, height: size)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            staticStage
                .frame(width: size, height: size)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var staticStage: some View {
        ZStack {
            lightModeBackdrop
            hardwareBitmap
        }
    }

    @ViewBuilder
    private func animatedStage(t: TimeInterval) -> some View {
        // Apple.com zero-gravity product showcase physics:
        // Slow harmonic levitation + subtle 3D perspective yaw/pitch + synchronized breathing contact shadow
        let liftAmp: Double = kind == .airPodsMax ? 5.2 : 6.2
        let floatY = -sin(t * 1.12) * liftAmp - cos(t * 2.04) * (liftAmp * 0.22)
        let yawDeg = sin(t * 0.78) * (isAirPods ? 5.4 : 3.2)
        let pitchDeg = cos(t * 0.62) * (isAirPods ? 2.6 : 1.6)
        let liftNorm = (sin(t * 1.12) + 1.0) * 0.5 // 0 = low, 1 = high
        let shadowScale = 1.0 - liftNorm * 0.16
        let shadowOpacity = (scheme == .dark ? 0.42 : 0.14) * (1.0 - liftNorm * 0.30)

        ZStack {
            lightModeBackdrop

            // Apple.com AirPods Spatial Audio concentric expanding acoustic ripples
            if isAirPods {
                airPodsSpatialRipples(t: t)
            }

            // Synchronized physical contact shadow breathing beneath floating AirPods
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.black.opacity(shadowOpacity),
                            Color.black.opacity(shadowOpacity * 0.35),
                            .clear
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.30
                    )
                )
                .frame(width: size * 0.54 * shadowScale, height: size * 0.11 * shadowScale)
                .offset(y: size * 0.43)

            hardwareBitmap
                .rotation3DEffect(
                    .degrees(yawDeg),
                    axis: (x: 0.12, y: 1.0, z: 0.0),
                    perspective: 0.52
                )
                .rotation3DEffect(
                    .degrees(pitchDeg),
                    axis: (x: 1.0, y: 0.0, z: 0.0),
                    perspective: 0.52
                )
                .offset(y: floatY)
        }
    }

    @ViewBuilder
    private func airPodsSpatialRipples(t: TimeInterval) -> some View {
        let waveCount = kind == .airPodsMax ? 2 : 3
        let cycleSeconds: Double = kind == .airPodsMax ? 4.4 : 3.8
        let waveTint: Color = kind == .airPodsMax ? Palette.teal : Palette.accent

        ZStack {
            ForEach(0..<waveCount, id: \.self) { idx in
                let raw = (t / cycleSeconds + Double(idx) / Double(waveCount))
                let phase = raw - floor(raw) // 0...1
                let eased = 1.0 - pow(1.0 - phase, 1.8)
                let ringScale = 0.56 + eased * 0.58
                let ringOpacity = sin(phase * .pi) * (scheme == .dark ? 0.30 : 0.22)

                Circle()
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                waveTint.opacity(ringOpacity),
                                Palette.accentBright.opacity(ringOpacity * 0.65),
                                waveTint.opacity(ringOpacity * 0.25),
                                waveTint.opacity(ringOpacity)
                            ],
                            center: .center,
                            angle: .degrees(t * 22.0 + Double(idx) * 120.0)
                        ),
                        lineWidth: kind == .airPodsMax ? 1.4 : 1.15
                    )
                    .frame(width: size * 0.94, height: size * 0.94)
                    .scaleEffect(ringScale)
            }
        }
    }

    @ViewBuilder
    private var lightModeBackdrop: some View {
        if scheme == .light && isWhiteShell && size >= 90 {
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
    }

    @ViewBuilder
    private var hardwareBitmap: some View {
        if let cached = HardwareRenderCache.shared.rendered(
            assetName: kind.assetName,
            size: size,
            isDark: scheme == .dark
        ) {
            Image(uiImage: cached.image)
                .resizable()
                .scaledToFit()
                .frame(width: size + cached.pad * 2, height: size + cached.pad * 2)
        } else {
            Image(systemName: kind.fallbackSymbol)
                .resizable()
                .scaledToFit()
                .padding(size * 0.22)
                .foregroundStyle(.secondary)
                .frame(width: size, height: size)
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

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var normalizedCurve: [Double] {
        let count = 24
        guard !hours.isEmpty else {
            return (0..<count).map { i in
                let x = Double(i) / Double(count - 1)
                return 0.18 + 0.72 * pow(sin(x * .pi), 1.6)
            }
        }
        let maxVal = max(hours.max() ?? 1, 1)
        // Smooth circular 3-tap box filter so the wave sculpture flows effortlessly like Apple Spatial Audio
        let raw = (0..<count).map { h in hours.indices.contains(h) ? hours[h] / maxVal : 0 }
        return (0..<count).map { h in
            let prev = raw[(h + count - 1) % count]
            let curr = raw[h]
            let next = raw[(h + 1) % count]
            return 0.22 * prev + 0.56 * curr + 0.22 * next
        }
    }

    var body: some View {
        if animated && !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                waveSculpture(phase: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            waveSculpture(phase: 0)
        }
    }

    private func waveSculpture(phase: Double) -> some View {
        let curve = normalizedCurve
        let auraBreath = animated ? (1.0 + 0.08 * sin(phase * 1.15)) : 1.0

        return ZStack {
            // Whisper-soft atmospheric sapphire aura breathing in open space
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [
                            Palette.accent.opacity(scheme == .dark ? 0.30 : 0.16),
                            Palette.accentBright.opacity(scheme == .dark ? 0.12 : 0.06),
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
                let samples = 120

                func sampleEnergy(at t: Double) -> Double {
                    let pos = t * Double(curve.count - 1)
                    let i0 = min(curve.count - 1, max(0, Int(floor(pos))))
                    let i1 = min(curve.count - 1, i0 + 1)
                    let f = pos - Double(i0)
                    let smoothF = f * f * (3 - 2 * f)
                    let env = pow(sin(t * .pi), 1.35)
                    let val = curve[i0] * (1 - smoothF) + curve[i1] * smoothF
                    let breathe = animated ? (0.88 + 0.14 * sin(phase * 1.35 + t * 5.2)) : 1.0
                    return env * (0.14 + 0.86 * val) * breathe
                }

                // Subtle horizon baseline
                var horizon = Path()
                horizon.move(to: CGPoint(x: w * 0.06, y: midY))
                horizon.addLine(to: CGPoint(x: w * 0.94, y: midY))
                ctx.stroke(
                    horizon,
                    with: .linearGradient(
                        Gradient(colors: [.clear, Palette.accent.opacity(scheme == .dark ? 0.28 : 0.18), .clear]),
                        startPoint: CGPoint(x: w * 0.06, y: midY),
                        endPoint: CGPoint(x: w * 0.94, y: midY)
                    ),
                    lineWidth: 0.9
                )

                let layers: [(scale: Double, phase: Double, speed: Double, fillTop: Color, fillBottom: Color, stroke: Color, width: CGFloat)] = [
                    (
                        0.72, 1.35, -1.15,
                        Palette.accentBright.opacity(scheme == .dark ? 0.22 : 0.14),
                        .clear,
                        Palette.accentBright.opacity(scheme == .dark ? 0.36 : 0.26),
                        1.4
                    ),
                    (
                        0.88, -0.75, 1.55,
                        Palette.teal.opacity(scheme == .dark ? 0.24 : 0.15),
                        .clear,
                        Palette.teal.opacity(scheme == .dark ? 0.45 : 0.34),
                        1.6
                    ),
                    (
                        1.0, 0.0, 1.95,
                        Palette.accent.opacity(scheme == .dark ? 0.42 : 0.25),
                        Palette.accent.opacity(0.02),
                        Palette.accent,
                        2.6
                    )
                ]

                for layer in layers {
                    var upper = Path()
                    var lower = Path()
                    var fillRibbon = Path()

                    var topPts: [CGPoint] = []
                    var botPts: [CGPoint] = []
                    topPts.reserveCapacity(samples + 1)
                    botPts.reserveCapacity(samples + 1)

                    for s in 0...samples {
                        let t = Double(s) / Double(samples)
                        let x = w * (0.04 + 0.92 * t)
                        let energy = sampleEnergy(at: t)
                        let travel = animated ? phase * layer.speed : 0.0
                        let carrier = 0.72 + 0.28 * sin(t * .pi * 5.0 + layer.phase + travel)
                        let amp = maxAmp * layer.scale * energy * carrier
                        topPts.append(CGPoint(x: x, y: midY - amp))
                        botPts.append(CGPoint(x: x, y: midY + amp * 0.54))
                    }

                    upper.move(to: topPts[0])
                    lower.move(to: botPts[0])
                    fillRibbon.move(to: topPts[0])
                    for i in 1..<topPts.count {
                        upper.addLine(to: topPts[i])
                        lower.addLine(to: botPts[i])
                        fillRibbon.addLine(to: topPts[i])
                    }
                    for i in stride(from: botPts.count - 1, through: 0, by: -1) {
                        fillRibbon.addLine(to: botPts[i])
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
                            Gradient(colors: [layer.stroke.opacity(0.15), layer.stroke, Palette.amber.opacity(layer.scale == 1.0 ? 0.85 : 0.35), layer.stroke, layer.stroke.opacity(0.15)]),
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
                    let e = sampleEnergy(at: t)
                    let pulse = animated ? (0.82 + 0.24 * sin(phase * 2.4 - Double(i) * 0.42)) : 1.0
                    let barH = max(4.0, maxAmp * 0.92 * e * pulse)
                    let x = startX + CGFloat(i) * barSpacing
                    let rect = CGRect(x: x - 1.6, y: midY - barH * 0.68, width: 3.2, height: barH)
                    let capsule = Path(roundedRect: rect, cornerRadius: 1.6)
                    let barColor = e > 0.78
                        ? Palette.amber.opacity(scheme == .dark ? 0.90 : 0.82)
                        : Palette.accent.opacity(scheme == .dark ? (0.35 + 0.55 * e) : (0.24 + 0.60 * e))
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
                                .foregroundStyle(Palette.accent)
                                .symbolEffect(.variableColor.iterative.reversing, options: .repeating, isActive: animated && !reduceMotion)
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
                        (scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.86)),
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
            for i in 0..<48 {
                let hrFloat = Double(i) / 2.0
                let h0 = Int(hrFloat) % 24
                let h1 = (h0 + 1) % 24
                let frac = hrFloat - floor(hrFloat)
                let val = (hours.indices.contains(h0) ? hours[h0] : 0) * (1 - frac)
                        + (hours.indices.contains(h1) ? hours[h1] : 0) * frac
                let ratio = val / maxVal
                let rad = (Double(i) / 48.0) * (.pi * 2.0) - .pi / 2.0
                let len = 4.0 + ratio * 20.0
                let r0 = baseR + 4.0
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
        .drawingGroup()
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

    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor)
                if clamped > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.75), color],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(height, proxy.size.width * clamped))
                }
            }
        }
        .frame(height: height)
        .animation(reduceMotion ? nil : Motion.fluid, value: clamped)
        .accessibilityHidden(true)
    }
}

/// Tactile Pill Segmented Control (supports native Liquid Glass when floating above ScrollView)
struct TactileSegmentedBar<Option: Hashable & Identifiable>: View {
    let title: String
    let options: [Option]
    @Binding var selection: Option
    var usesGlass: Bool = false
    var accessibilityId: String? = nil
    let label: (Option) -> String
    var optionId: ((Option) -> String)? = nil

    @Namespace private var pillNS
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let bar = HStack(spacing: 3) {
            ForEach(options) { option in
                let active = option == selection
                Button {
                    guard selection != option else { return }
                    TactileEngine.shared.faderDetent()
                    withAnimation(reduceMotion ? nil : Motion.fluid) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.subheadline.weight(active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.primary : Palette.muted)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if active {
                                Capsule()
                                    .fill(usesGlass
                                          ? (scheme == .dark ? Color.white.opacity(0.18) : Color.white.opacity(0.92))
                                          : Palette.surface)
                                    .shadow(color: Color.black.opacity(scheme == .dark ? 0.25 : 0.08),
                                            radius: 5, x: 0, y: 2)
                                    .matchedGeometryEffect(id: "tactile-seg-pill", in: pillNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
                .modifier(OptionalAccessibilityIdentifier(id: optionId?(option)))
            }
        }
        .padding(4)

        if usesGlass {
            bar
                .glassEffect(.regular, in: .capsule)
                .modifier(OptionalAccessibilityIdentifier(id: optionId == nil ? accessibilityId : nil))
        } else {
            bar
                .background(Palette.innerWell, in: Capsule())
                .modifier(OptionalAccessibilityIdentifier(id: optionId == nil ? accessibilityId : nil))
        }
    }
}

private struct OptionalAccessibilityIdentifier: ViewModifier {
    let id: String?
    func body(content: Content) -> some View {
        if let id { content.accessibilityIdentifier(id) } else { content }
    }
}

// MARK: - Instant Press-Down Tactile Button Style (apple-design §1)

struct TactileCardPressStyle: ButtonStyle {
    let reduceMotion: Bool
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(reduceMotion ? nil : Motion.tactile, value: configuration.isPressed)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.locale) private var locale
    @State private var chosenUnit: TrendGranularity?
    @State private var showRollingAvg = false
    @State private var pageBack = 0
    @State private var scrubbedIndex: Int?
    @State private var isDragging = false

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

    private var visibleSlice: (rows: [ListeningPeriod], startOffset: Int, canGoBack: Bool) {
        let count = unit.pageSize
        if unit == .day {
            let total = report.days.count
            let end = max(0, total - pageBack * count)
            let start = max(0, end - count)
            let mapped = report.days[start..<end].map { day -> ListeningPeriod in
                var p = ListeningPeriod(date: day.date)
                p.seconds = day.seconds
                p.activeDays = day.seconds > 0 ? 1 : 0
                return p
            }
            return (mapped, start, start > 0)
        }
        let data = report.periods(unit.component)
        let end = max(0, data.count - pageBack * count)
        let start = max(0, end - count)
        return (Array(data[start..<end]), start, start > 0)
    }

    private func computeDefaultPageBack() -> Int {
        let pageSize = unit.pageSize
        guard pageSize > 0 else { return 0 }
        if unit == .day {
            guard let lastActiveIdx = report.days.lastIndex(where: { $0.seconds > 0 }) else { return 0 }
            return ((report.days.count - 1) - lastActiveIdx) / pageSize
        }
        let periods = report.periods(unit.component)
        guard let lastActiveIdx = periods.lastIndex(where: { $0.seconds > 0 }) else { return 0 }
        return ((periods.count - 1) - lastActiveIdx) / pageSize
    }

    var body: some View {
        let _ = locale
        let slice = visibleSlice
        let rows = slice.rows
        let activeIdx = scrubbedIndex.flatMap { rows.indices.contains($0) ? $0 : nil }
        let defaultHighlightedIdx = rows.lastIndex(where: { $0.seconds > 0 }) ?? (rows.isEmpty ? nil : rows.count - 1)
        let focusedIdx = activeIdx ?? defaultHighlightedIdx
        let highlighted = focusedIdx.map { rows[$0] }
        let sliceTotal = rows.reduce(0) { $0 + $1.seconds }
        let activeCount = rows.filter { $0.seconds > 0 }.count
        let sliceAvg = activeCount > 0 ? sliceTotal / Double(activeCount) : 0

        SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 14, fillsHeight: fillsHeight) {
            // Header + Compact Granularity Switch
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .tracking(-0.2)
                        .accessibilityAddTraits(.isHeader)
                    if sliceAvg > 0 {
                        Text(L10n.fmt("chart.window_avg_fmt", compactDuration(sliceAvg)))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(Palette.muted)
                    }
                }
                Spacer(minLength: 4)
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: 2) {
                        ForEach(TrendGranularity.allCases) { g in
                            let on = unit == g
                            Button {
                                guard unit != g else { return }
                                TactileEngine.shared.faderDetent()
                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                    chosenUnit = g
                                    pageBack = 0
                                    scrubbedIndex = nil
                                }
                            } label: {
                                Text(g.localizedLabel)
                                    .font(.caption.weight(on ? .bold : .medium))
                                    .foregroundStyle(on ? .white : Palette.muted)
                                    .frame(width: 28, height: 26)
                                    .background(on ? Palette.accent : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("\(accessibilityPrefix)-unit-\(g.rawValue)")
                        }
                    }
                    .padding(3)
                    .background(Palette.innerWell, in: Capsule())
                }
            }

            // Live 1:1 Synchronized Readout
            if let item = highlighted {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.seconds > 0 ? duration(item.seconds) : L10n.tr("common.no_playback"))
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .tracking(-0.6)
                            .monospacedDigit()
                            .foregroundStyle(item.seconds > 0 ? Color.primary : Palette.muted)
                            .contentTransition(.numericText())
                            .animation(reduceMotion ? nil : Motion.snappy, value: item.seconds)
                            .accessibilityIdentifier("\(accessibilityPrefix)-readout")

                        HStack(spacing: 5) {
                            Text(periodHeading(item.date))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Palette.accent)
                                .monospacedDigit()
                                .lineLimit(1)
                            if let first = rows.first, let last = rows.last, activeIdx == nil {
                                Text("· \(windowSpan(first.date, last.date))")
                                    .font(.caption)
                                    .foregroundStyle(Palette.subtleInk)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                        }
                        .minimumScaleFactor(0.84)
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 2) {
                        pageButton("chevron.left", label: L10n.tr("chart.earlier"), enabled: slice.canGoBack) {
                            pageBack += 1; scrubbedIndex = nil
                        }
                        pageButton("chevron.right", label: L10n.tr("chart.later"), enabled: pageBack > 0) {
                            pageBack = max(0, pageBack - 1); scrubbedIndex = nil
                        }
                    }
                }
            }

            // Luminous Gradient Bar Chart + Pinch-to-Zoom + Floating Liquid Glass Loupe
            if !rows.isEmpty && !typeSize.isAccessibilitySize {
                chartPlot(rows: rows, startOffset: slice.startOffset, activeIdx: activeIdx, highlightedIdx: focusedIdx)
                    .frame(height: plotHeight)
                    .gesture(
                        MagnifyGesture()
                            .onEnded { value in
                                let scale = value.magnification
                                if scale > 1.22 {
                                    let target = unit.zoomedIn()
                                    if target != unit {
                                        TactileEngine.shared.lockConfirm()
                                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                                            chosenUnit = target
                                            pageBack = 0
                                            scrubbedIndex = nil
                                        }
                                    }
                                } else if scale < 0.80 {
                                    let target = unit.zoomedOut()
                                    if target != unit {
                                        TactileEngine.shared.lockConfirm()
                                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                                            chosenUnit = target
                                            pageBack = 0
                                            scrubbedIndex = nil
                                        }
                                    }
                                }
                            }
                    )

                if unit == .day && !compact {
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
                                    .foregroundStyle(showRollingAvg ? Palette.amber : Palette.muted)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(showRollingAvg ? Palette.amber.opacity(0.14) : Palette.innerWell, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("\(accessibilityPrefix)-ma-toggle")
                    }
                }
            } else if !rows.isEmpty {
                VStack(spacing: 8) {
                    ForEach(rows.suffix(5).reversed()) { item in
                        HStack {
                            Text(periodHeading(item.date)).font(.subheadline)
                            Spacer()
                            Text(duration(item.seconds)).font(.subheadline.weight(.semibold)).monospacedDigit()
                        }
                        EditorialRule()
                    }
                }
            }
        }
        .onAppear {
            pageBack = computeDefaultPageBack()
        }
        .onChange(of: report.seconds) { _, _ in
            pageBack = computeDefaultPageBack()
            scrubbedIndex = nil
        }
        .onChange(of: report.days.count) { _, _ in
            pageBack = computeDefaultPageBack()
            scrubbedIndex = nil
        }
        .onChange(of: chosenUnit) { _, _ in
            pageBack = computeDefaultPageBack()
            scrubbedIndex = nil
        }
    }

    private func chartPlot(rows: [ListeningPeriod], startOffset: Int, activeIdx: Int?, highlightedIdx: Int?) -> some View {
        let maxBarHours = (rows.map(\.seconds).max() ?? 0) / 3600.0
        let maxMAHours: Double = {
            guard showRollingAvg && unit == .day else { return 0 }
            var best = 0.0
            for i in rows.indices {
                let globalIdx = startOffset + i
                if report.insights.rollingAverage.indices.contains(globalIdx) {
                    best = max(best, report.insights.rollingAverage[globalIdx] / 3600.0)
                }
            }
            return best
        }()
        let maxHours = max(maxBarHours, maxMAHours, 0.5)
        let yMaxHours = ceil(maxHours * 1.15 * 2) / 2
        let halfBar: Double = rows.count > 10 ? 0.30 : 0.25

        return Chart {
            ForEach(rows.indices, id: \.self) { i in
                let hrs = rows[i].seconds / 3600.0
                let isFocused = highlightedIdx == i
                let dimmed = activeIdx != nil && activeIdx != i
                let xL = Double(i) - halfBar
                let xR = Double(i) + halfBar
                if hrs > 0 {
                    RectangleMark(
                        xStart: .value("左", xL),
                        xEnd: .value("右", xR),
                        yStart: .value("底", 0.0),
                        yEnd: .value("小时", hrs)
                    )
                    .cornerRadius(6)
                    .foregroundStyle(Palette.barGradient(highlighted: isFocused))
                    .opacity(dimmed ? 0.24 : 1.0)
                }
            }

            if showRollingAvg && unit == .day {
                ForEach(rows.indices, id: \.self) { i in
                    let globalIdx = startOffset + i
                    if report.insights.rollingAverage.indices.contains(globalIdx) {
                        let maHours = report.insights.rollingAverage[globalIdx] / 3600.0
                        LineMark(
                            x: .value("区间", Double(i)),
                            y: .value("7日均线", maHours)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(Palette.amber)
                        .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round))
                    }
                }
            }

            if let activeIdx {
                RuleMark(x: .value("选中", Double(activeIdx)))
                    .foregroundStyle(Palette.accent.opacity(0.42))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            }
        }
        .chartXScale(domain: -0.5...(Double(rows.count) - 0.5), range: .plotDimension(padding: 0))
        .chartYScale(domain: 0...max(1, yMaxHours))
        .chartXAxis {
            AxisMarks(values: axisIndices(count: rows.count).map { Double($0) }) { value in
                if let raw = value.as(Double.self), rows.indices.contains(Int(raw)) {
                    let i = Int(raw)
                    AxisValueLabel {
                        Text(shortTickLabel(rows[i].date))
                            .font(.caption2.weight(activeIdx == i ? .bold : .medium))
                            .monospacedDigit()
                            .foregroundStyle(activeIdx == i ? Palette.accent : Palette.subtleInk)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 4]))
                    .foregroundStyle(Palette.hairline)
                if let val = value.as(Double.self) {
                    AxisValueLabel {
                        Text("\(val.formatted(.number.precision(.fractionLength(0...1))))h")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Palette.subtleInk)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                if let anchor = proxy.plotFrame {
                    let plot = geo[anchor]
                    ZStack(alignment: .topLeading) {
                        if isDragging, let idx = activeIdx, rows.indices.contains(idx) {
                            let row = rows[idx]
                            let frac = (CGFloat(idx) + 0.5) / CGFloat(max(1, rows.count))
                            let rawX = plot.minX + plot.width * frac
                            let clampedX = min(max(plot.minX + 68, rawX), plot.maxX - 68)
                            HStack(spacing: 6) {
                                Text(shortTickLabel(row.date))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Palette.muted)
                                Text(compactDuration(row.seconds))
                                    .font(.caption.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glassEffect(.regular, in: .capsule)
                            .position(x: clampedX, y: max(18, plot.minY + 14))
                            .transition(.opacity.combined(with: .scale(scale: 0.94)))
                            .allowsHitTesting(false)
                        }

                        HorizontalPlotScrubber(
                            onChange: { x in
                                guard plot.width > 0, !rows.isEmpty else { return }
                                let idx = max(0, min(Int(x / plot.width * CGFloat(rows.count)), rows.count - 1))
                                if scrubbedIndex != idx || !isDragging {
                                    if scrubbedIndex != idx { TactileEngine.shared.faderDetent() }
                                    withAnimation(reduceMotion ? nil : Motion.snappy) {
                                        isDragging = true
                                        scrubbedIndex = idx
                                    }
                                }
                            },
                            onEnd: {
                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                    isDragging = false
                                }
                            }
                        )
                        .frame(width: plot.width, height: plot.height)
                        .position(x: plot.midX, y: plot.midY)
                    }
                }
            }
        }
    }

    private func pageButton(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            TactileEngine.shared.faderDetent()
            withAnimation(reduceMotion ? nil : Motion.fluid) { action() }
        } label: {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .frame(width: 32, height: 32)
                .background(Palette.innerWell, in: Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(enabled ? Color.primary : Palette.subtleInk.opacity(0.35))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func axisIndices(count: Int) -> [Int] {
        guard count > 0 else { return [] }
        if count <= 6 { return Array(0..<count) }
        let step = max(1, count / 4)
        var result = Array(stride(from: 0, to: count, by: step))
        if let last = result.last, last != count - 1 {
            if count - 1 - last < step / 2 { result.removeLast() }
            result.append(count - 1)
        }
        return result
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
        if seconds <= 0 { return "0m" }
        if seconds >= 3600 {
            return (seconds / 3600).formatted(.number.precision(.fractionLength(0...1))) + "h"
        }
        return Int((seconds / 60).rounded()).formatted() + "m"
    }
}

// MARK: - Luminous Continuous 24-Hour Circadian Soundwave Chart (Replaces Blunt Grey Sticks!)

struct OperableHourlyChart: View {
    let hours: [Double]
    let duration: (Double) -> String
    var title: String = L10n.tr("chart.hourly_title")
    var fillsHeight: Bool = false
    var onOpenDetail: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.locale) private var locale
    @State private var scrubbedHour: Int?
    @State private var isDragging = false

    private var plotHeight: CGFloat {
        if verticalSizeClass == .compact { return 124 }
        if horizontalSizeClass == .regular && verticalSizeClass == .regular { return 188 }
        return 148
    }

    private var peakHour: Int {
        hours.indices.max(by: { hours[$0] < hours[$1] }) ?? 0
    }

    private var totalSeconds: Double {
        hours.reduce(0, +)
    }

    var body: some View {
        let _ = locale
        let activeHour = scrubbedHour ?? peakHour
        let activeSec = hours.indices.contains(activeHour) ? hours[activeHour] : 0
        let activeShare = totalSeconds > 0 ? activeSec / totalSeconds : 0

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

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeSec > 0 ? duration(activeSec) : L10n.tr("chart.hourly_no_data"))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .tracking(-0.5)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : Motion.snappy, value: activeHour)
                        .foregroundStyle(activeSec > 0 ? Color.primary : Palette.muted)
                    Text(scrubbedHour != nil
                         ? String(format: "%02d:00–%02d:00", activeHour, activeHour + 1)
                         : L10n.fmt("chart.daily_peak_fmt", String(format: "%02d:00–%02d:00", peakHour, peakHour + 1)))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Palette.muted)
                        .monospacedDigit()
                }
                Spacer()
                if activeSec > 0 {
                    Text(L10n.fmt("chart.day_share_fmt", L10n.sharePercent(activeShare)))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Palette.accent.opacity(0.11), in: Capsule())
                }
            }

            if !typeSize.isAccessibilitySize {
                let maxSec = max(hours.max() ?? 1, 1)
                Chart {
                    ForEach(0..<24, id: \.self) { h in
                        let val = hours[h] / maxSec
                        AreaMark(
                            x: .value("小时", h),
                            y: .value("时长", val)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Palette.accent.opacity(0.36), Palette.accentBright.opacity(0.06), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("小时", h),
                            y: .value("时长", val)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Palette.accentBright, Palette.accent],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round))
                    }

                    let focusVal = hours.indices.contains(activeHour) ? hours[activeHour] / maxSec : 0
                    RuleMark(x: .value("小时", activeHour))
                        .foregroundStyle(Palette.accent.opacity(0.45))
                        .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))

                    PointMark(
                        x: .value("小时", activeHour),
                        y: .value("时长", focusVal)
                    )
                    .symbolSize(96)
                    .foregroundStyle(Palette.accent)
                }
                .chartXScale(domain: 0...23)
                .chartYScale(domain: 0...1.15)
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: [0, 6, 12, 18, 23]) { value in
                        if let h = value.as(Int.self) {
                            AxisValueLabel {
                                Text(L10n.hourAxis(h))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.subtleInk)
                            }
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        if let anchor = proxy.plotFrame {
                            let plot = geo[anchor]
                            ZStack(alignment: .topLeading) {
                                if isDragging, let h = scrubbedHour {
                                    let frac = CGFloat(h) / 23.0
                                    let clampedX = min(max(plot.minX + 60, plot.minX + plot.width * frac), plot.maxX - 60)
                                    HStack(spacing: 5) {
                                        Text(String(format: "%02d:00", h))
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(Palette.muted)
                                        Text(hours[h] > 0 ? duration(hours[h]) : L10n.tr("common.no_record"))
                                            .font(.caption.weight(.bold))
                                            .monospacedDigit()
                                    }
                                    .padding(.horizontal, 11).padding(.vertical, 6)
                                    .glassEffect(.regular, in: .capsule)
                                    .position(x: clampedX, y: max(16, plot.minY + 12))
                                    .allowsHitTesting(false)
                                }

                                HorizontalPlotScrubber(
                                    onChange: { x in
                                        guard plot.width > 0 else { return }
                                        let h = max(0, min(Int(round(x / plot.width * 23.0)), 23))
                                        if scrubbedHour != h || !isDragging {
                                            if scrubbedHour != h {
                                                let norm = Float(min(max(hours[h] / maxSec, 0.2), 1.0))
                                                TactileEngine.shared.dialTick(intensityNormalized: norm)
                                            }
                                            withAnimation(reduceMotion ? nil : Motion.snappy) {
                                                isDragging = true
                                                scrubbedHour = h
                                            }
                                        }
                                    },
                                    onEnd: {
                                        withAnimation(reduceMotion ? nil : Motion.fluid) {
                                            isDragging = false
                                        }
                                    }
                                )
                                .frame(width: plot.width, height: plot.height)
                                .position(x: plot.midX, y: plot.midY)
                            }
                        }
                    }
                }
                .frame(height: plotHeight)
            }
        }
    }
}

// MARK: - Zero-Latency Touch-Down Horizontal Plot Scrubber

struct HorizontalPlotScrubber: UIViewRepresentable {
    let onChange: (CGFloat) -> Void
    var onEnd: (() -> Void)? = nil

    init(select: @escaping (CGFloat) -> Void) {
        self.onChange = select
        self.onEnd = nil
    }

    init(onChange: @escaping (CGFloat) -> Void, onEnd: (() -> Void)? = nil) {
        self.onChange = onChange
        self.onEnd = onEnd
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange, onEnd: onEnd) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
        press.minimumPressDuration = 0.22
        press.allowableMovement = 8
        press.delegate = context.coordinator
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.picked(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(press)
        view.addGestureRecognizer(pan)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.onEnd = onEnd
    }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onChange: (CGFloat) -> Void
        var onEnd: (() -> Void)?

        init(onChange: @escaping (CGFloat) -> Void, onEnd: (() -> Void)?) {
            self.onChange = onChange
            self.onEnd = onEnd
        }

        func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
            guard let pan = gesture as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.25
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            if gesture is UIPanGestureRecognizer && other is UILongPressGestureRecognizer { return true }
            if gesture is UILongPressGestureRecognizer && other is UIPanGestureRecognizer { return true }
            return false
        }

        @objc func picked(_ gesture: UIGestureRecognizer) {
            switch gesture.state {
            case .began, .changed:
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

// MARK: - Custom Date Range Sheet, Loading Skeleton & Methodology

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
        .presentationDetents([.medium])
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
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 30)
                .fill(Palette.surface)
                .frame(height: 290)
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 24).fill(Palette.surface).frame(height: 120)
                RoundedRectangle(cornerRadius: 24).fill(Palette.surface).frame(height: 120)
            }
            RoundedRectangle(cornerRadius: 28)
                .fill(Palette.surface)
                .frame(height: 220)
        }
        .opacity(pulse ? 0.45 : 0.90)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) { pulse = true }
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
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }
}

struct MethodologyContent: View {
    @Environment(\.locale) private var locale

    var body: some View {
        let _ = locale
        VStack(alignment: .leading, spacing: 16) {
            methodCard(
                icon: "clock",
                color: Palette.accent,
                title: L10n.tr("method.card1.title"),
                items: [
                    L10n.tr("method.card1.b1"),
                    L10n.tr("method.card1.b2"),
                    L10n.tr("method.card1.b3")
                ]
            )
            methodCard(
                icon: "airpodspro",
                color: Palette.amber,
                title: L10n.tr("method.card2.title"),
                items: [
                    L10n.tr("method.card2.b1"),
                    L10n.tr("method.card2.b2")
                ]
            )
            methodCard(
                icon: "lock.shield",
                color: Palette.teal,
                title: L10n.tr("method.card3.title"),
                items: [
                    L10n.tr("method.card3.b1"),
                    L10n.tr("method.card3.b2")
                ]
            )
        }
    }

    private func methodCard(icon: String, color: Color, title: String, items: [String]) -> some View {
        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            }
            ForEach(items, id: \.self) { text in
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
