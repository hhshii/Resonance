import AppIntents
import ImageIO
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Proposal D · Hardware Spotlight Stage (Small + Medium, Configurable) & Lock Screen G (Top Gear Rectangular)

private struct HardwareSpotlightEntry: TimelineEntry {
    let date: Date
    let snapshot: ResonanceWidgetSnapshot?
    let isPreview: Bool
    let selectedDeviceID: String?
    var themeColor: WidgetThemeColor { .resolved(snapshot?.themeColorRaw ?? "sapphire") }
    var baseEntry: ResonanceWidgetEntry {
        ResonanceWidgetEntry(date: date, snapshot: snapshot, isPreview: isPreview)
    }
}

private struct HardwareSpotlightTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HardwareSpotlightEntry {
        HardwareSpotlightEntry(date: .now, snapshot: .placeholder(calendar: .current, now: .now), isPreview: true, selectedDeviceID: nil)
    }

    func snapshot(for configuration: HardwareSpotlightConfigurationIntent, in context: Context) async -> HardwareSpotlightEntry {
        let live = ResonanceWidgetBridge.load()
        let snap = context.isPreview ? (live ?? .placeholder(calendar: .current, now: .now)) : live
        return HardwareSpotlightEntry(date: .now, snapshot: snap, isPreview: context.isPreview && live == nil, selectedDeviceID: configuration.headphone?.id)
    }

    func timeline(for configuration: HardwareSpotlightConfigurationIntent, in context: Context) async -> Timeline<HardwareSpotlightEntry> {
        let now = Date.now, snapshot = ResonanceWidgetBridge.load(), selectedID = configuration.headphone?.id
        var entries = [HardwareSpotlightEntry(date: now, snapshot: snapshot, isPreview: false, selectedDeviceID: selectedID)]
        if let tomorrow = Calendar.current.dateInterval(of: .day, for: now)?.end {
            entries.append(HardwareSpotlightEntry(date: tomorrow, snapshot: snapshot, isPreview: false, selectedDeviceID: selectedID))
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct HardwareSpotlightWidget: Widget {
    static let kind = "ResonanceHardwareSpotlightWidget"
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: HardwareSpotlightConfigurationIntent.self, provider: HardwareSpotlightTimelineProvider()) {
            HardwareSpotlightWidgetView(entry: $0)
        }
        .configurationDisplayName(L10n.tr("widget.gear.display_name"))
        .description(L10n.tr("widget.gear.description"))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct HardwareSpotlightWidgetView: View {
    let entry: HardwareSpotlightEntry
    @Environment(\.calendar) private var calendar

    private struct BreakdownItem: Identifiable {
        let id, label: String
        let share: Double
        let color: Color
        let isPrimary: Bool
    }

    var body: some View {
        ResonanceWidgetContainer(
            entry: entry.baseEntry, url: "resonance://headphones", glowCenter: UnitPoint(x: 0.28, y: 0.20),
            lockEmptySymbol: "airpodspro", isAvailable: { $0.topDevices.first != nil }
        ) { snap, family, palette in
            let featured = entry.selectedDeviceID.flatMap { id in snap.topDevices.first(where: { $0.id == id }) } ?? snap.topDevices[0]
            let isPinned = entry.selectedDeviceID != nil && featured.id == entry.selectedDeviceID && featured.id != snap.topDevices[0].id
            let orderedForBreakdown = isPinned ? ([featured] + snap.topDevices.filter { $0.id != featured.id }) : snap.topDevices
            switch family {
            case .systemMedium: mediumHardware(featured, allTop: orderedForBreakdown, totalDevicesCount: snap.totalDevicesCount, isPinned: isPinned, palette: palette)
            case .accessoryRectangular: rectangularLockHardware(featured, streak: snap.effectiveCurrentStreak(at: entry.date, calendar: calendar))
            default: smallHardware(featured, isPinned: isPinned, palette: palette)
            }
        }
    }

    private func smallHardware(_ top: WidgetDeviceSummary, isPinned: Bool, palette: WidgetSurfacePalette) -> some View {
        let hrs = WidgetFormat.compactDecimalHours(top.seconds)
        let detail = top.companionshipDays.map { "\(hrs) · \(L10n.fmt("gear.companion_days_fmt", $0))" } ?? hrs
        let kicker = isPinned ? L10n.tr("widget.gear.pinned") : L10n.tr("widget.gear.primary")
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(kicker).widgetText(10, .bold, color: palette.muted)
                Spacer(minLength: 2)
                Text(L10n.sharePercent(top.share, maxFractionDigits: 0))
                    .widgetText(10, .bold, color: palette.accent, mono: true)
                    .widgetPill(bg: palette.accent.opacity(palette.isAccented ? 0.18 : 0.14), h: 6.5, v: 2)
            }
            hardwareStage(top, palette: palette).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 1.5) {
                Text(top.name).widgetText(12, .bold, color: .primary, minScale: 0.72)
                Text(detail).widgetText(10, .semibold, color: palette.muted, mono: true, minScale: 0.75)
            }
        }
        .widgetAccessible("\(top.name) \(L10n.duration(top.seconds)) \(L10n.sharePercent(top.share, maxFractionDigits: 0))")
    }

    private func mediumHardware(_ top: WidgetDeviceSummary, allTop: [WidgetDeviceSummary], totalDevicesCount: Int, isPinned: Bool, palette: WidgetSurfacePalette) -> some View {
        let items = breakdownItems(allTop: allTop, totalDevicesCount: totalDevicesCount, palette: palette)
        let isMulti = items.count >= 2
        let kicker = isPinned ? L10n.tr("widget.gear.pinned") : L10n.tr("widget.gear.primary")

        return HStack(alignment: .center, spacing: 12) {
            hardwareStage(top, palette: palette).aspectRatio(1, contentMode: .fit).frame(maxWidth: 110, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    WidgetKickerHeader(title: kicker, palette: palette)
                    Spacer(minLength: 4)
                    if let span = top.companionshipDays {
                        Text(L10n.fmt("gear.companion_days_fmt", span)).widgetText(10, .medium, color: palette.muted, mono: true).fixedSize()
                    }
                }
                Text(top.name).widgetText(14.5, .bold, color: .primary, minScale: 0.75).padding(.top, 2.5)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(WidgetFormat.compactHM(top.seconds)).widgetText(21, .bold, color: .primary, design: .rounded, mono: true, minScale: 0.76).tracking(-0.5)
                    Spacer(minLength: 4)
                    if top.activeDays > 0 {
                        Text(L10n.fmt("gear.detail.active_fmt", top.activeDays)).widgetText(10, .medium, color: palette.subtle, mono: true).fixedSize()
                    }
                }.padding(.top, 1)
                Spacer(minLength: 5)

                if !isMulti, let subtitle = top.subtitle, !subtitle.isEmpty {
                    Text(subtitle).widgetText(10, .semibold, color: palette.accent, minScale: 0.8).widgetAccentable().padding(.bottom, 5)
                }
                proportionStrip(segments: isMulti ? items.map { ($0.share, $0.color) } : [(1.0, palette.accent)]).frame(height: 5.5).widgetAccentable().padding(.bottom, 5)

                if isMulti {
                    VStack(spacing: items.count == 2 ? 4 : 2.5) {
                        ForEach(items) { item in
                            HStack(spacing: 5) {
                                Circle().fill(item.color).frame(width: 5.5, height: 5.5).widgetAccentable()
                                Text(item.label).widgetText(10, item.isPrimary ? .semibold : .medium, color: item.isPrimary ? .primary : palette.muted, minScale: 0.82).truncationMode(.tail)
                                Spacer(minLength: 6)
                                Text(L10n.sharePercent(item.share, maxFractionDigits: 0)).widgetText(10, item.isPrimary ? .bold : .semibold, color: item.isPrimary ? palette.accent : palette.muted, mono: true).fixedSize().widgetAccentable()
                            }
                        }
                    }
                } else {
                    HStack(spacing: 5) {
                        if let peak = top.peakHour { Text("\(L10n.tr("gear.peak_hour")) \(String(format: "%02d:00", peak))").widgetText(10, .medium, color: palette.muted, mono: true) }
                        Spacer(minLength: 4)
                        Text(L10n.sharePercent(top.share, maxFractionDigits: 0)).widgetText(10, .bold, color: palette.accent, mono: true).fixedSize().widgetAccentable()
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .widgetAccessible("\(top.name) \(L10n.duration(top.seconds)) \(L10n.sharePercent(top.share, maxFractionDigits: 0))")
    }

    private func rectangularLockHardware(_ top: WidgetDeviceSummary, streak: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(top.shortName).widgetText(10.5, .semibold).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(WidgetFormat.compactDecimalHours(top.seconds)).widgetText(15, .bold, design: .rounded, mono: true)
                if streak >= 2 {
                    HStack(spacing: 1.5) {
                        Image(systemName: "flame.fill").font(.system(size: 9.5, weight: .bold))
                        Text(L10n.days(streak)).font(.system(size: 11, weight: .bold))
                    }.monospacedDigit().widgetAccentable()
                }
                Spacer(minLength: 0)
                Text(L10n.sharePercent(top.share, maxFractionDigits: 0)).widgetText(10.5, .bold, mono: true).foregroundStyle(.secondary)
            }
            WidgetProgressBarCanvas(fraction: top.share, track: Color.primary.opacity(0.22), fill: Color.primary, drawZero: true).frame(height: 4.5).widgetAccentable()
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func hardwareStage(_ top: WidgetDeviceSummary, palette: WidgetSurfacePalette) -> some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                WidgetHardwareHalo(hours: top.hours24, tint: palette.accent).frame(width: side, height: side).widgetAccentable()
                hardwareArtwork(assetName: top.assetName, fallbackSymbol: top.fallbackSymbol, size: side * 0.78, palette: palette)
            }.frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func breakdownItems(allTop: [WidgetDeviceSummary], totalDevicesCount: Int, palette: WidgetSurfacePalette) -> [BreakdownItem] {
        var items = allTop.prefix(2).enumerated().map { idx, dev in
            BreakdownItem(id: dev.id, label: dev.shortName, share: dev.share, color: idx == 0 ? palette.accent : palette.amber, isPrimary: idx == 0)
        }
        let otherShare = max(0, 1.0 - items.reduce(0) { $0 + $1.share })
        if totalDevicesCount == 3, allTop.indices.contains(2), allTop[2].share > 0.005 {
            items.append(BreakdownItem(id: allTop[2].id, label: allTop[2].shortName, share: allTop[2].share, color: palette.teal, isPrimary: false))
        } else if otherShare > 0.005 {
            items.append(BreakdownItem(id: "__other__", label: L10n.tr("widget.gear.other"), share: otherShare, color: palette.teal, isPrimary: false))
        }
        return items
    }

    private func proportionStrip(segments: [(Double, Color)]) -> some View {
        Canvas { ctx, size in
            guard !segments.isEmpty else { return }
            let r = size.height / 2, gap: CGFloat = segments.count > 1 ? 2.5 : 0, minSegW: CGFloat = 5
            let usable = max(1, size.width - gap * CGFloat(segments.count - 1))
            var x: CGFloat = 0
            for (idx, seg) in segments.enumerated() {
                let reservedRight = CGFloat(segments.count - 1 - idx) * (minSegW + gap)
                let w = idx == segments.count - 1 ? max(0, size.width - x) : min(max(minSegW, usable * CGFloat(seg.0)), max(0, size.width - x - reservedRight))
                if w > 0 {
                    ctx.fill(Path(roundedRect: CGRect(x: x, y: 0, width: w, height: size.height), cornerRadius: r), with: .color(seg.1))
                    x += w + gap
                }
            }
        }
    }

    private static func loadWidgetHardwareImage(named assetName: String) -> UIImage? {
        if let url = Bundle.main.url(forResource: assetName, withExtension: "heic", subdirectory: "WidgetHardwareAssets"),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let cg = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(named: assetName)
    }

    @ViewBuilder
    private func hardwareArtwork(assetName: String, fallbackSymbol: String, size: CGFloat, palette: WidgetSurfacePalette) -> some View {
        if let uiImage = Self.loadWidgetHardwareImage(named: assetName) {
            Image(uiImage: uiImage).resizable().widgetAccentedRenderingMode(.accentedDesaturated).scaledToFit()
                .frame(width: size, height: size).shadow(color: .black.opacity(palette.isDark ? 0.34 : 0.14), radius: 7, x: 0, y: 4)
        } else {
            Image(systemName: fallbackSymbol).resizable().scaledToFit().padding(size * 0.2).foregroundStyle(palette.accent).frame(width: size, height: size)
        }
    }
}

private struct WidgetHardwareHalo: View {
    let hours: [Double]
    let tint: Color

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseR = min(size.width, size.height) * 0.37, maxVal = max(hours.max() ?? 1, 1)
            ctx.stroke(Path(ellipseIn: CGRect(x: center.x - baseR, y: center.y - baseR, width: baseR * 2, height: baseR * 2)),
                       with: .color(tint.opacity(0.18)), lineWidth: 0.75)

            for i in 0..<36 {
                let rad = (Double(i) / 36.0) * (.pi * 2.0) - .pi / 2.0, hr = Int((Double(i) / 36.0) * 24.0) % 24
                let ratio = hours.indices.contains(hr) ? hours[hr] / maxVal : 0
                let r0 = baseR + 2.0, r1 = r0 + 2.0 + CGFloat(ratio) * (size.width * 0.08)
                var p = Path()
                p.move(to: CGPoint(x: center.x + cos(rad) * r0, y: center.y + sin(rad) * r0))
                p.addLine(to: CGPoint(x: center.x + cos(rad) * r1, y: center.y + sin(rad) * r1))
                ctx.stroke(p, with: .color(tint.opacity(0.14 + 0.52 * ratio)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
