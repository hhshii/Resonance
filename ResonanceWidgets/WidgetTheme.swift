import SwiftUI
import WidgetKit

// MARK: - Widget Studio Theme Palette (Calibrated to Resonance's 8 AppThemeColor Palettes)

enum WidgetThemeColor: String, Sendable {
    case sapphire, emerald, sunset, amethyst, rose, aurora, amber, graphite
    typealias RGB = (Double, Double, Double)

    static func resolved(_ raw: String) -> WidgetThemeColor { Self(rawValue: raw) ?? .sapphire }
    static func rgb(_ c: RGB) -> Color { Color(red: c.0, green: c.1, blue: c.2) }

    private func tones(isDark: Bool) -> (accent: RGB, bright: RGB, deep: RGB, base: RGB) {
        switch (self, isDark) {
        case (.sapphire, true):  ((0.286, 0.608, 1.000), (0.506, 0.808, 1.000), (0.145, 0.420, 0.890), (0.035, 0.051, 0.090))
        case (.sapphire, false): ((0.039, 0.435, 0.965), (0.247, 0.627, 1.000), (0.016, 0.294, 0.769), (0.976, 0.980, 0.988))
        case (.emerald, true):   ((0.165, 0.804, 0.565), (0.424, 0.929, 0.725), (0.082, 0.569, 0.396), (0.031, 0.067, 0.059))
        case (.emerald, false):  ((0.035, 0.549, 0.392), (0.165, 0.745, 0.545), (0.016, 0.388, 0.275), (0.976, 0.980, 0.988))
        case (.sunset, true):    ((1.000, 0.494, 0.290), (1.000, 0.690, 0.490), (0.835, 0.325, 0.149), (0.082, 0.043, 0.039))
        case (.sunset, false):   ((0.878, 0.333, 0.165), (0.980, 0.533, 0.341), (0.686, 0.212, 0.075), (0.976, 0.980, 0.988))
        case (.amethyst, true):  ((0.651, 0.514, 1.000), (0.796, 0.694, 1.000), (0.478, 0.341, 0.871), (0.059, 0.043, 0.098))
        case (.amethyst, false): ((0.451, 0.282, 0.894), (0.612, 0.455, 0.980), (0.318, 0.173, 0.710), (0.976, 0.980, 0.988))
        case (.rose, true):      ((0.988, 0.416, 0.592), (1.000, 0.620, 0.753), (0.804, 0.235, 0.431), (0.082, 0.039, 0.059))
        case (.rose, false):     ((0.835, 0.212, 0.416), (0.957, 0.412, 0.584), (0.643, 0.122, 0.302), (0.976, 0.980, 0.988))
        case (.aurora, true):    ((0.165, 0.773, 0.878), (0.443, 0.898, 0.969), (0.075, 0.557, 0.678), (0.027, 0.063, 0.082))
        case (.aurora, false):   ((0.024, 0.518, 0.647), (0.157, 0.714, 0.839), (0.012, 0.369, 0.475), (0.976, 0.980, 0.988))
        case (.amber, true):     ((0.957, 0.706, 0.227), (1.000, 0.835, 0.431), (0.769, 0.514, 0.094), (0.078, 0.059, 0.031))
        case (.amber, false):    ((0.753, 0.463, 0.024), (0.922, 0.655, 0.180), (0.569, 0.325, 0.008), (0.976, 0.980, 0.988))
        case (.graphite, true):  ((0.533, 0.592, 0.686), (0.753, 0.808, 0.886), (0.365, 0.416, 0.502), (0.047, 0.051, 0.063))
        case (.graphite, false): ((0.247, 0.278, 0.341), (0.424, 0.475, 0.561), (0.145, 0.169, 0.216), (0.976, 0.980, 0.988))
        }
    }

    private static func blend(_ a: RGB, _ b: RGB, _ t: Double) -> Color {
        rgb((a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t))
    }

    func accent(isDark: Bool) -> Color { Self.rgb(tones(isDark: isDark).accent) }
    func accentBright(isDark: Bool) -> Color { Self.rgb(tones(isDark: isDark).bright) }

    func heatmapColor(level: Int, isDark: Bool, isAccented: Bool) -> Color {
        if isAccented { return Color.primary.opacity([0.14, 0.32, 0.54, 0.76, 1.0][min(max(level, 0), 4)]) }
        let t = tones(isDark: isDark), clamped = min(max(level, 0), 4)
        if isDark {
            switch clamped {
            case 0: return Self.blend(t.base, t.deep, 0.14)
            case 1: return Self.blend(t.base, t.deep, 0.38)
            case 2: return Self.blend(t.base, t.accent, 0.56)
            case 3: return Self.rgb(t.accent)
            default: return Self.rgb(t.bright)
            }
        } else {
            switch clamped {
            case 0: return Self.blend(t.base, t.accent, 0.06)
            case 1: return Self.blend(t.base, t.accent, 0.22)
            case 2: return Self.blend(t.base, t.accent, 0.50)
            case 3: return Self.rgb(t.accent)
            default: return Self.rgb(t.deep)
            }
        }
    }
}

struct WidgetSurfacePalette {
    let theme: WidgetThemeColor
    let isDark, isAccented: Bool

    var accent: Color { theme.accent(isDark: isDark) }
    var accentBright: Color { theme.accentBright(isDark: isDark) }
    var amber: Color {
        WidgetThemeColor.rgb(theme == .amber
            ? (isDark ? (1.0, 0.50, 0.28) : (0.91, 0.34, 0.15))
            : (isDark ? (1.0, 0.569, 0.278) : (0.949, 0.412, 0.165)))
    }
    var teal: Color { WidgetThemeColor.rgb(isDark ? (0.220, 0.820, 0.760) : (0.047, 0.620, 0.580)) }
    var volume: Color { WidgetThemeColor.rgb(isDark ? (1.0, 0.36, 0.34) : (0.86, 0.21, 0.20)) }
    var muted: Color { tone(0.68, WidgetThemeColor.rgb((0.580, 0.616, 0.690)), WidgetThemeColor.rgb((0.345, 0.373, 0.435))) }
    var subtle: Color { tone(0.50, WidgetThemeColor.rgb((0.440, 0.475, 0.550)), WidgetThemeColor.rgb((0.490, 0.520, 0.580))) }
    var innerWell: Color { tone(0.12, .white.opacity(0.085), WidgetThemeColor.rgb((0.04, 0.09, 0.20)).opacity(0.055)) }
    var hairline: Color { tone(0.18, .white.opacity(0.11), WidgetThemeColor.rgb((0.04, 0.09, 0.20)).opacity(0.08)) }

    private func tone(_ alpha: Double, _ dark: Color, _ light: Color) -> Color {
        isAccented ? Color.primary.opacity(alpha) : (isDark ? dark : light)
    }
}

// MARK: - Shared Container, Empty States, Primitives & Formatting

struct ResonanceWidgetContainer<Content: View>: View {
    let entry: ResonanceWidgetEntry
    let url: String
    let glowCenter: UnitPoint
    var lockEmptySymbol: String = "waveform"
    var isAvailable: (ResonanceWidgetSnapshot) -> Bool = { _ in true }
    @ViewBuilder let content: (ResonanceWidgetSnapshot, WidgetFamily, WidgetSurfacePalette) -> Content

    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let isDark = scheme == .dark, isAccented = renderingMode != .fullColor
        let palette = WidgetSurfacePalette(theme: entry.themeColor, isDark: isDark, isAccented: isAccented)
        let isHome = family == .systemSmall || family == .systemMedium
        Group {
            if let snap = entry.snapshot, isAvailable(snap) {
                content(snap, family, palette)
            } else {
                WidgetLockEmptyView(family: family, symbol: lockEmptySymbol, palette: palette)
            }
        }
        .widgetURL(URL(string: url))
        .containerBackground(for: .widget) {
            if isHome, !isAccented {
                let bg: [Color] = isDark
                    ? [WidgetThemeColor.rgb((0.086, 0.098, 0.133)), WidgetThemeColor.rgb((0.047, 0.055, 0.082))]
                    : [.white, WidgetThemeColor.rgb((0.955, 0.965, 0.985))]
                ZStack {
                    LinearGradient(colors: bg, startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(
                        colors: [palette.accent.opacity(isDark ? 0.20 : 0.11), palette.accentBright.opacity(isDark ? 0.06 : 0.04), .clear],
                        center: glowCenter, startRadius: 6, endRadius: 155
                    )
                }
            } else {
                Color.clear
            }
        }
    }
}

enum WidgetFormat {
    static func compactHM(_ seconds: Double) -> String {
        L10n.compactCenterDuration(seconds)
    }

    static func compactDecimalHours(_ seconds: Double) -> String {
        if seconds <= 0 { return L10n.compactDecimalHours(0) }
        let m = L10n.ceilingMinutes(for: seconds)
        if m < 60 { return L10n.fmt("duration.compact_m_fmt", m) }
        return L10n.compactDecimalHours(Double(m) / 60.0)
    }

    static func splitHoursMinutes(_ seconds: Double) -> (hours: Int, minutes: Int)? {
        guard seconds >= 60 else { return nil }
        let m = L10n.ceilingMinutes(for: seconds)
        return m >= 60 ? (m / 60, m % 60) : nil
    }
}

struct WidgetLockEmptyView: View {
    let family: WidgetFamily
    let symbol: String
    let palette: WidgetSurfacePalette

    var body: some View {
        switch family {
        case .systemSmall, .systemMedium:
            let compact = family == .systemSmall
            VStack(alignment: .leading, spacing: compact ? 6 : 8) {
                HStack(spacing: 5) {
                    Image(systemName: "waveform").font(.caption.weight(.bold)).foregroundStyle(palette.accent).widgetAccentable()
                    Text(L10n.tr("app.title")).font(.caption.weight(.bold)).foregroundStyle(palette.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(L10n.tr("widget.empty.title")).widgetText(compact ? 15 : 17, .bold, color: .primary, design: .rounded)
                Text(L10n.tr("widget.empty.subtitle")).font(.caption2).foregroundStyle(palette.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        case .accessoryInline:
            Label(L10n.tr("app.title"), systemImage: symbol)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: symbol).font(.title3.weight(.semibold))
            }
        default:
            VStack(alignment: .leading, spacing: 2) {
                Label(L10n.tr("app.title"), systemImage: symbol).font(.caption.weight(.bold))
                Text(L10n.tr("widget.empty.title")).font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct WidgetKickerHeader: View {
    let title: String
    let palette: WidgetSurfacePalette

    var body: some View {
        HStack(spacing: 4.5) {
            Circle().fill(palette.accent).frame(width: 6, height: 6).widgetAccentable()
            Text(title).widgetText(11, .bold, color: palette.muted)
        }
    }
}

struct WidgetProgressBarCanvas: View {
    let fraction: Double
    let track, fill: Color
    var drawZero: Bool = false

    var body: some View {
        Canvas { ctx, size in
            let r = size.height / 2, clamped = min(1, max(0, fraction))
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(track))
            if clamped > 0 || drawZero {
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: max(size.height, size.width * CGFloat(clamped)), height: size.height), cornerRadius: r), with: .color(fill))
            }
        }
    }
}

extension View {
    @ViewBuilder
    func widgetText(_ size: CGFloat, _ weight: Font.Weight = .medium, color: Color? = nil, design: Font.Design = .default, mono: Bool = false, minScale: CGFloat = 1) -> some View {
        let base = font(.system(size: size, weight: weight, design: design)).lineLimit(1).minimumScaleFactor(minScale)
        if let color {
            if mono { base.monospacedDigit().foregroundStyle(color) } else { base.foregroundStyle(color) }
        } else {
            if mono { base.monospacedDigit() } else { base }
        }
    }

    func widgetPill(bg: Color, h: CGFloat = 7.5, v: CGFloat = 3) -> some View {
        padding(.horizontal, h).padding(.vertical, v).background(bg, in: Capsule()).widgetAccentable()
    }

    func widgetAccessible(_ label: String) -> some View {
        accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

extension Path {
    static func smoothCurve(through points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for i in 1..<points.count {
            let prev = points[i - 1], curr = points[i], midX = (prev.x + curr.x) * 0.5
            path.addCurve(to: curr, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: curr.y))
        }
        return path
    }

    static func horizontalLine(y: CGFloat, from x0: CGFloat, to x1: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x0, y: y))
        path.addLine(to: CGPoint(x: x1, y: y))
        return path
    }
}
