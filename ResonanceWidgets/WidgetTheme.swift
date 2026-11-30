import SwiftUI
import WidgetKit

// MARK: - Widget Studio Theme Palette (Calibrated to Resonance's 8 AppThemeColor Palettes)

enum WidgetThemeColor: String, Sendable {
    case sapphire, emerald, sunset, amethyst, rose, aurora, amber, graphite

    static func resolved(_ raw: String) -> WidgetThemeColor {
        WidgetThemeColor(rawValue: raw) ?? .sapphire
    }

    func accent(isDark: Bool) -> Color {
        switch self {
        case .sapphire: isDark ? Color(red: 0.259, green: 0.576, blue: 1.000) : Color(red: 0.024, green: 0.420, blue: 0.980)
        case .emerald:  isDark ? Color(red: 0.184, green: 0.820, blue: 0.557) : Color(red: 0.051, green: 0.588, blue: 0.408)
        case .sunset:   isDark ? Color(red: 1.000, green: 0.482, blue: 0.259) : Color(red: 0.910, green: 0.341, blue: 0.133)
        case .amethyst: isDark ? Color(red: 0.620, green: 0.482, blue: 1.000) : Color(red: 0.427, green: 0.267, blue: 0.898)
        case .rose:     isDark ? Color(red: 1.000, green: 0.388, blue: 0.573) : Color(red: 0.859, green: 0.216, blue: 0.408)
        case .aurora:   isDark ? Color(red: 0.149, green: 0.769, blue: 0.878) : Color(red: 0.031, green: 0.533, blue: 0.659)
        case .amber:    isDark ? Color(red: 0.941, green: 0.682, blue: 0.180) : Color(red: 0.769, green: 0.478, blue: 0.000)
        case .graphite: isDark ? Color(red: 0.451, green: 0.510, blue: 0.600) : Color(red: 0.227, green: 0.259, blue: 0.322)
        }
    }

    func accentBright(isDark: Bool) -> Color {
        switch self {
        case .sapphire: isDark ? Color(red: 0.460, green: 0.780, blue: 1.000) : Color(red: 0.220, green: 0.620, blue: 1.000)
        case .emerald:  isDark ? Color(red: 0.412, green: 0.922, blue: 0.706) : Color(red: 0.176, green: 0.769, blue: 0.553)
        case .sunset:   isDark ? Color(red: 1.000, green: 0.678, blue: 0.459) : Color(red: 0.996, green: 0.545, blue: 0.322)
        case .amethyst: isDark ? Color(red: 0.761, green: 0.659, blue: 1.000) : Color(red: 0.588, green: 0.431, blue: 0.988)
        case .rose:     isDark ? Color(red: 1.000, green: 0.580, blue: 0.722) : Color(red: 0.973, green: 0.408, blue: 0.580)
        case .aurora:   isDark ? Color(red: 0.388, green: 0.882, blue: 0.961) : Color(red: 0.149, green: 0.729, blue: 0.855)
        case .amber:    isDark ? Color(red: 0.996, green: 0.816, blue: 0.380) : Color(red: 0.945, green: 0.671, blue: 0.157)
        case .graphite: isDark ? Color(red: 0.635, green: 0.698, blue: 0.788) : Color(red: 0.408, green: 0.459, blue: 0.545)
        }
    }

    func accentDeep(isDark: Bool) -> Color {
        switch self {
        case .sapphire: isDark ? Color(red: 0.120, green: 0.380, blue: 0.880) : Color(red: 0.012, green: 0.275, blue: 0.780)
        case .emerald:  isDark ? Color(red: 0.086, green: 0.580, blue: 0.388) : Color(red: 0.024, green: 0.412, blue: 0.282)
        case .sunset:   isDark ? Color(red: 0.820, green: 0.310, blue: 0.125) : Color(red: 0.710, green: 0.212, blue: 0.055)
        case .amethyst: isDark ? Color(red: 0.443, green: 0.314, blue: 0.855) : Color(red: 0.294, green: 0.161, blue: 0.698)
        case .rose:     isDark ? Color(red: 0.808, green: 0.216, blue: 0.416) : Color(red: 0.659, green: 0.118, blue: 0.294)
        case .aurora:   isDark ? Color(red: 0.067, green: 0.545, blue: 0.663) : Color(red: 0.016, green: 0.373, blue: 0.478)
        case .amber:    isDark ? Color(red: 0.753, green: 0.494, blue: 0.059) : Color(red: 0.580, green: 0.333, blue: 0.000)
        case .graphite: isDark ? Color(red: 0.298, green: 0.345, blue: 0.424) : Color(red: 0.129, green: 0.153, blue: 0.196)
        }
    }

    func heatmapColor(level: Int, isDark: Bool, isAccented: Bool) -> Color {
        if isAccented {
            switch level {
            case 0: return Color.primary.opacity(0.14)
            case 1: return Color.primary.opacity(0.32)
            case 2: return Color.primary.opacity(0.54)
            case 3: return Color.primary.opacity(0.76)
            default: return Color.primary
            }
        }
        if level <= 0 {
            return isDark
                ? Color(red: 0.105, green: 0.125, blue: 0.172)
                : Color(red: 0.933, green: 0.949, blue: 0.969)
        }
        if self == .sapphire {
            if isDark {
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
        if isDark {
            switch level {
            case 1: return accentDeep(isDark: true).opacity(0.45)
            case 2: return accentDeep(isDark: true).opacity(0.78)
            case 3: return accent(isDark: true).opacity(0.92)
            default: return accentBright(isDark: true)
            }
        } else {
            switch level {
            case 1: return accentBright(isDark: false).opacity(0.28)
            case 2: return accentBright(isDark: false).opacity(0.56)
            case 3: return accent(isDark: false).opacity(0.86)
            default: return accentDeep(isDark: false)
            }
        }
    }
}

struct WidgetSurfacePalette {
    let theme: WidgetThemeColor
    let isDark: Bool
    let isAccented: Bool

    var accent: Color { theme.accent(isDark: isDark) }
    var accentBright: Color { theme.accentBright(isDark: isDark) }
    var accentDeep: Color { theme.accentDeep(isDark: isDark) }

    var amber: Color {
        if theme == .amber {
            return isDark ? Color(red: 1.0, green: 0.50, blue: 0.28) : Color(red: 0.91, green: 0.34, blue: 0.15)
        }
        return isDark ? Color(red: 1.0, green: 0.569, blue: 0.278) : Color(red: 0.949, green: 0.412, blue: 0.165)
    }

    var teal: Color {
        isDark ? Color(red: 0.220, green: 0.820, blue: 0.760) : Color(red: 0.047, green: 0.620, blue: 0.580)
    }

    var volume: Color {
        isDark ? Color(red: 1.0, green: 0.36, blue: 0.34) : Color(red: 0.86, green: 0.21, blue: 0.20)
    }

    var muted: Color {
        isAccented
            ? Color.primary.opacity(0.68)
            : (isDark ? Color(red: 0.580, green: 0.616, blue: 0.690) : Color(red: 0.345, green: 0.373, blue: 0.435))
    }

    var subtle: Color {
        isAccented
            ? Color.primary.opacity(0.50)
            : (isDark ? Color(red: 0.440, green: 0.475, blue: 0.550) : Color(red: 0.490, green: 0.520, blue: 0.580))
    }

    var innerWell: Color {
        isAccented
            ? Color.primary.opacity(0.12)
            : (isDark ? Color.white.opacity(0.085) : Color(red: 0.04, green: 0.09, blue: 0.20).opacity(0.055))
    }

    var hairline: Color {
        isAccented
            ? Color.primary.opacity(0.18)
            : (isDark ? Color.white.opacity(0.11) : Color(red: 0.04, green: 0.09, blue: 0.20).opacity(0.08))
    }
}

/// Studio container background supporting iOS 26 Full Color (Light Porcelain / Dark Titanium) and Clear/Tinted Liquid Glass.
struct ResonanceWidgetBackground: View {
    let theme: WidgetThemeColor
    var glowCenter: UnitPoint = UnitPoint(x: 0.82, y: 0.12)
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        if renderingMode != .fullColor {
            Color.clear
        } else {
            let isDark = scheme == .dark
            ZStack {
                LinearGradient(
                    colors: isDark
                        ? [Color(red: 0.086, green: 0.098, blue: 0.133), Color(red: 0.047, green: 0.055, blue: 0.082)]
                        : [Color.white, Color(red: 0.955, green: 0.965, blue: 0.985)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [
                        theme.accent(isDark: isDark).opacity(isDark ? 0.20 : 0.11),
                        theme.accentBright(isDark: isDark).opacity(isDark ? 0.06 : 0.04),
                        .clear
                    ],
                    center: glowCenter,
                    startRadius: 6,
                    endRadius: 155
                )
            }
        }
    }
}

// MARK: - Compact Widget Duration & Text Helpers

enum WidgetFormat {
    private static func ceilingMinutes(for seconds: Double) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return max(1, Int(ceil(max(0, seconds - 1e-4) / 60.0)))
    }

    static func compactHM(_ seconds: Double) -> String {
        if seconds <= 0 { return "0m" }
        if seconds < 60 { return "<1m" }
        let minutes = ceilingMinutes(for: seconds)
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60
        let m = minutes % 60
        return m > 0 ? "\(h)h \(m)m" : "\(h)h"
    }

    static func compactDecimalHours(_ seconds: Double) -> String {
        if seconds <= 0 { return "0h" }
        let minutes = ceilingMinutes(for: seconds)
        if minutes < 60 {
            return "\(minutes)m"
        }
        let hrs = Double(minutes) / 60.0
        if hrs >= 100 {
            return "\(Int(hrs.rounded()))h"
        }
        return hrs.formatted(.number.precision(.fractionLength(0...1))) + "h"
    }

    static func splitHoursMinutes(_ seconds: Double) -> (hours: Int, minutes: Int)? {
        guard seconds >= 60 else { return nil }
        let totalMinutes = ceilingMinutes(for: seconds)
        guard totalMinutes >= 60 else { return nil }
        return (totalMinutes / 60, totalMinutes % 60)
    }
}

// MARK: - Shared Widget Empty State & Header Kicker

struct WidgetEmptyStateView: View {
    let palette: WidgetSurfacePalette
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            HStack(spacing: 5) {
                Image(systemName: "waveform")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.accent)
                    .widgetAccentable()
                Text(L10n.tr("app.title"))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(L10n.tr("widget.empty.title"))
                .font(.system(size: compact ? 15 : 17, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text(L10n.tr("widget.empty.subtitle"))
                .font(.caption2)
                .foregroundStyle(palette.muted)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct WidgetKickerHeader: View {
    let title: String
    let palette: WidgetSurfacePalette

    var body: some View {
        HStack(spacing: 4.5) {
            Circle()
                .fill(palette.accent)
                .frame(width: 6, height: 6)
                .widgetAccentable()
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(palette.muted)
                .lineLimit(1)
        }
    }
}
