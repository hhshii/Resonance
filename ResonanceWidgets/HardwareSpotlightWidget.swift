import SwiftUI
import UIKit
import WidgetKit

// MARK: - Proposal D · Hardware Spotlight Stage (Small + Medium) & Lock Screen G (Top Gear Rectangular)

struct HardwareSpotlightWidget: Widget {
    static let kind = "ResonanceHardwareSpotlightWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ResonanceTimelineProvider()) { entry in
            HardwareSpotlightWidgetView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("widget.gear.display_name"))
        .description(L10n.tr("widget.gear.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct HardwareSpotlightWidgetView: View {
    let entry: ResonanceWidgetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var palette: WidgetSurfacePalette {
        WidgetSurfacePalette(
            theme: entry.themeColor,
            isDark: scheme == .dark,
            isAccented: renderingMode != .fullColor
        )
    }

    var body: some View {
        Group {
            if let snap = entry.snapshot, let top = snap.topDevices.first {
                switch family {
                case .systemSmall:
                    smallHardware(top)
                case .systemMedium:
                    mediumHardware(top, allTop: snap.topDevices)
                case .accessoryRectangular:
                    rectangularLockHardware(top, streak: snap.currentStreak)
                default:
                    smallHardware(top)
                }
            } else {
                if family == .accessoryRectangular {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(L10n.tr("app.title"), systemImage: "airpodspro")
                            .font(.caption.weight(.bold))
                        Text(L10n.tr("widget.empty.title"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    WidgetEmptyStateView(palette: palette, compact: family == .systemSmall)
                }
            }
        }
        .widgetURL(URL(string: "resonance://headphones"))
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium {
                ResonanceWidgetBackground(theme: entry.themeColor, glowCenter: UnitPoint(x: 0.28, y: 0.20))
            } else {
                Color.clear
            }
        }
    }

    // MARK: - Small 2x2

    private func smallHardware(_ top: WidgetDeviceSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.tr("widget.gear.primary"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(L10n.sharePercent(top.share, maxFractionDigits: 0))
                    .font(.system(size: 10, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2)
                    .background(palette.accent.opacity(palette.isAccented ? 0.18 : 0.14), in: Capsule())
                    .widgetAccentable()
            }

            ZStack {
                WidgetHardwareHalo(hours: top.hours24, tint: palette.accent)
                    .frame(width: 82, height: 82)
                    .widgetAccentable()

                hardwareArtwork(assetName: top.assetName, fallbackSymbol: top.fallbackSymbol, size: 66)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(top.name)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                let detail: String = {
                    let hrs = WidgetFormat.compactDecimalHours(top.seconds)
                    if let span = top.companionshipDays {
                        return "\(hrs) · \(L10n.fmt("gear.companion_days_fmt", span))"
                    }
                    return hrs
                }()
                Text(detail)
                    .font(.system(size: 10, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(top.name) \(L10n.duration(top.seconds)) \(L10n.sharePercent(top.share, maxFractionDigits: 0))")
    }

    // MARK: - Medium 4x2

    private func mediumHardware(_ top: WidgetDeviceSummary, allTop: [WidgetDeviceSummary]) -> some View {
        let top2 = Array(allTop.prefix(2))
        let top2Share = top2.reduce(0) { $0 + $1.share }
        let otherShare = max(0, 1.0 - top2Share)

        return HStack(alignment: .center, spacing: 14) {
            GeometryReader { geo in
                let stageSide = min(geo.size.width, geo.size.height)
                ZStack {
                    WidgetHardwareHalo(hours: top.hours24, tint: palette.accent)
                        .frame(width: stageSide, height: stageSide)
                        .widgetAccentable()

                    hardwareArtwork(
                        assetName: top.assetName,
                        fallbackSymbol: top.fallbackSymbol,
                        size: stageSide * 0.78
                    )
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(top.subtitle ?? L10n.tr("widget.gear.primary"))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .widgetAccentable()
                    Spacer(minLength: 4)
                    if let span = top.companionshipDays {
                        Text(L10n.fmt("gear.companion_days_fmt", span))
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.muted)
                            .lineLimit(1)
                    }
                }

                Text(top.name)
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 2)

                Text(WidgetFormat.compactHM(top.seconds))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .tracking(-0.5)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.top, 2)

                Spacer(minLength: 6)

                // Multi-device 100% proportion strip
                Canvas { ctx, size in
                    let r = size.height / 2
                    let segs: [(Double, Color)] = {
                        var arr: [(Double, Color)] = []
                        if allTop.indices.contains(0) { arr.append((allTop[0].share, palette.accent)) }
                        if allTop.indices.contains(1) { arr.append((allTop[1].share, palette.amber)) }
                        if otherShare > 0.005 { arr.append((otherShare, palette.teal)) }
                        return arr
                    }()
                    guard !segs.isEmpty else { return }
                    let gap: CGFloat = segs.count > 1 ? 2.5 : 0
                    let minSegW: CGFloat = 5
                    let totalGap = gap * CGFloat(segs.count - 1)
                    let usable = max(1, size.width - totalGap)
                    var x: CGFloat = 0
                    for (idx, seg) in segs.enumerated() {
                        let remainingCount = segs.count - 1 - idx
                        let reservedRight = CGFloat(remainingCount) * (minSegW + gap)
                        let maxAllowed = max(0, size.width - x - reservedRight)
                        let clampedW: CGFloat
                        if idx == segs.count - 1 {
                            clampedW = max(0, size.width - x)
                        } else {
                            let ideal = max(minSegW, usable * CGFloat(seg.0))
                            clampedW = min(ideal, maxAllowed)
                        }
                        if clampedW > 0 {
                            ctx.fill(
                                Path(roundedRect: CGRect(x: x, y: 0, width: clampedW, height: size.height), cornerRadius: r),
                                with: .color(seg.1)
                            )
                            x += clampedW + gap
                        }
                    }
                }
                .frame(height: 6.5)
                .widgetAccentable()
                .padding(.bottom, 5)

                HStack(spacing: 6) {
                    legendChip(name: top.shortName, share: top.share, color: palette.accent)
                    if allTop.count >= 2 {
                        legendChip(name: allTop[1].shortName, share: allTop[1].share, color: palette.amber)
                    }
                    if otherShare > 0.01 {
                        Text("\(L10n.tr("widget.gear.other")) \(L10n.sharePercent(otherShare, maxFractionDigits: 0))")
                            .font(.system(size: 9, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.subtle)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(top.name) \(L10n.duration(top.seconds)) \(L10n.sharePercent(top.share, maxFractionDigits: 0))")
    }

    // MARK: - Lock Screen Rectangular (Proposal G)

    private func rectangularLockHardware(_ top: WidgetDeviceSummary, streak: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(top.shortName)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(WidgetFormat.compactDecimalHours(top.seconds))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                if streak >= 2 {
                    HStack(spacing: 1.5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(L10n.days(streak))
                            .font(.system(size: 11, weight: .bold))
                    }
                    .monospacedDigit()
                    .widgetAccentable()
                }
                Spacer(minLength: 0)
                Text(L10n.sharePercent(top.share, maxFractionDigits: 0))
                    .font(.system(size: 10.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Canvas { ctx, size in
                let r = size.height / 2
                ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r), with: .color(Color.primary.opacity(0.22)))
                let w = max(size.height, size.width * CGFloat(min(1, max(0, top.share))))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: size.height), cornerRadius: r), with: .color(Color.primary))
            }
            .frame(height: 4.5)
            .widgetAccentable()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Artwork & Subviews

    @ViewBuilder
    private func hardwareArtwork(assetName: String, fallbackSymbol: String, size: CGFloat) -> some View {
        if UIImage(named: assetName) != nil {
            Image(assetName)
                .resizable()
                .widgetAccentedRenderingMode(.accentedDesaturated)
                .scaledToFit()
                .frame(width: size, height: size)
                .shadow(color: Color.black.opacity(palette.isDark ? 0.34 : 0.14), radius: 7, x: 0, y: 4)
        } else {
            Image(systemName: fallbackSymbol)
                .resizable()
                .scaledToFit()
                .padding(size * 0.2)
                .foregroundStyle(palette.accent)
                .frame(width: size, height: size)
        }
    }

    private func legendChip(name: String, share: Double, color: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text("\(name) \(L10n.sharePercent(share, maxFractionDigits: 0))")
                .font(.system(size: 9, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(palette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }
}

private struct WidgetHardwareHalo: View {
    let hours: [Double]
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseR = min(size.width, size.height) * 0.37
            let maxVal = max(hours.max() ?? 1, 1)

            let ring = CGRect(x: center.x - baseR, y: center.y - baseR, width: baseR * 2, height: baseR * 2)
            ctx.stroke(Path(ellipseIn: ring), with: .color(tint.opacity(0.18)), lineWidth: 0.75)

            for i in 0..<36 {
                let rad = (Double(i) / 36.0) * (.pi * 2.0) - .pi / 2.0
                let hr = Int((Double(i) / 36.0) * 24.0) % 24
                let ratio = hours.indices.contains(hr) ? hours[hr] / maxVal : 0
                let len = 2.0 + ratio * (size.width * 0.08)
                let r0 = baseR + 2.0
                var p = Path()
                p.move(to: CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0))
                p.addLine(to: CGPoint(x: center.x + cos(rad) * (r0 + len), y: center.y + sin(rad) * (r0 + len)))
                ctx.stroke(p, with: .color(tint.opacity(0.14 + 0.52 * ratio)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
