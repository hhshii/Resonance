import SwiftUI

// MARK: - Plain-Language "All Headphones" Hero Cards (Zero Jargon, Instant Comprehension)
// Every label is direct everyday Chinese (no cryptic nicknames like "轻声细语" / "陪伴" / "温和" / "主力").
// Default: Clean Liquid Glass Island + 2 Apple Health 3-Ring variants with concrete units.

enum LiquidHeroStyle: String, CaseIterable, Identifiable {
    case cleanGlassIsland
    case plainHealthRings
    case ringsWithGlassDock

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cleanGlassIsland: L10n.tr("hero.card_style.glass_island")
        case .plainHealthRings: L10n.tr("hero.card_style.health_rings")
        case .ringsWithGlassDock: L10n.tr("hero.card_style.rings_dock")
        }
    }

    var subtitle: String {
        switch self {
        case .cleanGlassIsland: L10n.tr("hero.card_style.glass_island_sub")
        case .plainHealthRings: L10n.tr("hero.card_style.health_rings_sub")
        case .ringsWithGlassDock: L10n.tr("hero.card_style.rings_dock_sub")
        }
    }
}

struct PlainRingSummary {
    let activeDays: Int
    let totalDays: Int
    let activeRatio: Double
    let under80Ratio: Double
    let hasVolume: Bool
    let averageDecibels: String?
    let topDeviceShare: Double
    let topDeviceName: String?

    init(report: ListeningReport, devices: [DeviceListeningTotal], totalDevicesSeconds: Double) {
        self.activeDays = report.insights.activeDays
        self.totalDays = report.insights.totalDays
        self.activeRatio = min(max(report.insights.activeDayRatio, 0), 1)
        self.hasVolume = report.decibels != nil
        self.under80Ratio = report.decibels != nil ? min(max(1.0 - report.loudShare, 0), 1) : 0
        if let db = report.decibels {
            self.averageDecibels = "\(Int(db.rounded())) dB"
        } else {
            self.averageDecibels = nil
        }
        if let top = devices.first, totalDevicesSeconds > 0 {
            self.topDeviceShare = min(max(top.seconds / totalDevicesSeconds, 0), 1)
            self.topDeviceName = top.headphone.localizedName
        } else {
            self.topDeviceShare = 0
            self.topDeviceName = nil
        }
    }
}

// MARK: - Unified Overview Hero Card

struct AllHeadphonesLiquidHeroCard: View {
    let style: LiquidHeroStyle
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let totalDevicesSeconds: Double
    let isActiveSlide: Bool
    let duration: (Double) -> String
    let onOpenHourly: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale

    private var isDark: Bool { scheme == .dark }

    private var summary: PlainRingSummary {
        PlainRingSummary(report: report, devices: devices, totalDevicesSeconds: totalDevicesSeconds)
    }

    private var continuousDaysHint: String? {
        let days = report.seconds / 86_400.0
        if days >= 1.0 {
            let formatted = days >= 10
                ? Int(days.rounded()).formatted()
                : days.formatted(.number.precision(.fractionLength(1)))
            return L10n.fmt("hero.continuous_days_fmt", formatted)
        }
        if report.sessions > 0 {
            return L10n.fmt("hero.total_sessions_fmt", report.sessions.formatted())
        }
        return nil
    }

    var body: some View {
        let _ = locale
        switch style {
        case .cleanGlassIsland:
            cleanGlassIslandCard
        case .plainHealthRings:
            plainHealthRingsCard
        case .ringsWithGlassDock:
            ringsWithGlassDockCard
        }
    }

    // MARK: - Option 1: 极简玻璃岛 (100% Plain Chinese · Calm Liquid Glass Floating Island)

    private var cleanGlassIslandCard: some View {
        let s = summary

        return VStack(spacing: 0) {
            // Top bar: All Headphones left, device count / 24h sheet button right
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("common.all_headphones"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                } label: {
                    HStack(spacing: 4) {
                        Text(devices.isEmpty ? L10n.tr("hero.hours_24") : L10n.fmt("hero.swipe_hint_fmt", devices.count))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(isActiveSlide ? "overview-persona-button" : "overview-persona-button-all")
            }

            Spacer(minLength: 14)

            // Centered sculpted Liquid Glass Island (NO mystery graphics, pure clarity)
            VStack(spacing: 6) {
                Text(L10n.tr("hero.total_listening"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                heroDurationText(size: 40, showMinutes: true)

                if let hint = continuousDaysHint {
                    Text(hint)
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Palette.muted)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 26)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
            .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

            Spacer(minLength: 14)

            // Bottom: 2 crystal-clear volume facts (zero duplication with Bento below)
            HStack(spacing: 10) {
                plainStatChip(
                    icon: "speaker.wave.2.fill",
                    tint: Palette.accent,
                    label: L10n.tr("hero.avg_volume"),
                    value: s.averageDecibels ?? "—"
                )
                plainStatChip(
                    icon: "ear.badge.checkmark",
                    tint: Palette.teal,
                    label: L10n.tr("hero.under_80db"),
                    value: s.hasVolume ? L10n.sharePercent(s.under80Ratio, maxFractionDigits: 0) : "—"
                )
            }
        }
        .padding(20)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    private func plainStatChip(icon: String, tint: Color, label: String, value: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Option 2: 健康三环 (Apple Health 3-Ring with Concrete Everyday Chinese Labels)

    private var plainHealthRingsCard: some View {
        let s = summary

        return VStack(spacing: 0) {
            // Top bar: All Headphones left, total duration pill right
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("common.all_headphones"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 6)

                Button {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                } label: {
                    HStack(spacing: 5) {
                        Text(L10n.fmt("hero.total_compact_fmt", duration(report.seconds)))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(isActiveSlide ? "overview-persona-button" : "overview-persona-button-all")
            }

            Spacer(minLength: 14)

            // Main Apple Fitness left/right layout — every ring has an unmistakable concrete meaning
            HStack(alignment: .center, spacing: 20) {
                AppleFitnessRingsCanvas(
                    outer: s.activeRatio,
                    middle: s.under80Ratio,
                    inner: s.topDeviceShare,
                    thickness: 16.5,
                    gap: 4.5,
                    isDark: isDark
                )
                .frame(width: 184, height: 184)

                VStack(alignment: .leading, spacing: 14) {
                    // Ring 1 (Blue): Concrete Days X / Y
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(L10n.tr("hero.listening_days"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(s.activeDays.formatted())
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                            Text(L10n.fmt("hero.of_total_days_fmt", s.totalDays.formatted()))
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }

                    // Ring 2 (Teal): Concrete <80 dB share
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(L10n.tr("hero.under_80db"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.teal)
                        Text(s.hasVolume ? L10n.sharePercent(s.under80Ratio, maxFractionDigits: 0) : "—")
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }

                    // Ring 3 (Amber): Concrete Top Headphone + real device name
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(L10n.tr("hero.top_headphone"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Palette.amber)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text(s.topDeviceName != nil ? L10n.sharePercent(s.topDeviceShare, maxFractionDigits: 0) : "—")
                                .font(.system(size: 21, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                            if let name = s.topDeviceName {
                                Text(name)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
            .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

            Spacer(minLength: 14)

            // Clean factual bottom line
            HStack(spacing: 8) {
                if let db = s.averageDecibels {
                    Text(L10n.fmt("hero.avg_volume_fmt", db))
                }
                if !devices.isEmpty {
                    if s.averageDecibels != nil { Text("·").foregroundStyle(.tertiary) }
                    Text(L10n.fmt("gear.count_hint_fmt", devices.count))
                }
            }
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    // MARK: - Option 3: 三环玻璃岛 (3 Rings Above + Plain-Chinese Liquid Glass Dock Below)

    private var ringsWithGlassDockCard: some View {
        let s = summary

        return VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("common.all_headphones"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                } label: {
                    HStack(spacing: 4.5) {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Palette.accent)
                        Text(s.averageDecibels.map { L10n.fmt("hero.avg_short_fmt", $0) } ?? L10n.tr("hero.hours_24"))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(isActiveSlide ? "overview-persona-button" : "overview-persona-button-all")
            }

            Spacer(minLength: 10)

            ZStack {
                AppleFitnessRingsCanvas(
                    outer: s.activeRatio,
                    middle: s.under80Ratio,
                    inner: s.topDeviceShare,
                    thickness: 15,
                    gap: 4.5,
                    isDark: isDark
                )
                .frame(width: 172, height: 172)

                Image(systemName: "headphones")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Palette.subtleInk.opacity(0.70))
            }

            Spacer(minLength: 14)

            // Full-width iOS 26 Liquid Glass dock with plain direct labels
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr("hero.total_listening"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                    heroDurationText(size: 22, showMinutes: false)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                Spacer(minLength: 4)

                HStack(spacing: 11) {
                    dockMetric(color: Palette.accent, label: L10n.tr("hero.dock.days"), value: L10n.sharePercent(s.activeRatio, maxFractionDigits: 0))
                    dockMetric(color: Palette.teal, label: "<80dB", value: s.hasVolume ? L10n.sharePercent(s.under80Ratio, maxFractionDigits: 0) : "—")
                    dockMetric(color: Palette.amber, label: L10n.tr("hero.dock.top"), value: s.topDeviceName != nil ? L10n.sharePercent(s.topDeviceShare, maxFractionDigits: 0) : "—")
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .glassEffect(.regular, in: .capsule)
        }
        .padding(20)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    private func dockMetric(color: Color, label: String, value: String) -> some View {
        VStack(alignment: .center, spacing: 2) {
            HStack(spacing: 3) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
    }

    @ViewBuilder
    private func heroDurationText(size: CGFloat, showMinutes: Bool) -> some View {
        let seconds = report.seconds
        let totalMinutes = Int(seconds / 60)
        if seconds >= 3600 && !typeSize.isAccessibilitySize {
            let h = totalMinutes / 60
            let m = totalMinutes % 60
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(h.formatted())
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Text(L10n.tr("unit.hour"))
                    .font(.system(size: max(12, size * 0.42), weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
                if showMinutes && m > 0 {
                    Text(String(format: "%02d", m))
                        .font(.system(size: size * 0.72, weight: .bold, design: .rounded))
                        .tracking(-0.6)
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .padding(.leading, 2)
                    Text(L10n.tr("unit.minute_short"))
                        .font(.system(size: max(12, size * 0.42), weight: .semibold, design: .rounded))
                        .foregroundStyle(Palette.muted)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        } else {
            Text(duration(seconds))
                .font(.system(size: max(20, size * 0.78), weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
    }
}

private struct HeroCardChrome: ViewModifier {
    let isDark: Bool
    @Environment(\.appThemeColor) private var themeColor

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = themeColor.stageSpotlight(scheme: isDark ? .dark : .light)

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.45) },
                center: UnitPoint(x: 0.5, y: 0.22),
                startRadius: 12,
                endRadius: 230
            )
            .clipShape(shape)

            content
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(isDark ? 0.28 : 0.055),
                    radius: 20,
                    x: 0,
                    y: 8
                )
                .shadow(
                    color: Color.black.opacity(isDark ? 0.16 : 0.028),
                    radius: 4,
                    x: 0,
                    y: 1
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: isDark
                        ? [Color.white.opacity(0.18), Color.white.opacity(0.05)]
                        : [Color.white.opacity(0.96), Color.black.opacity(0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.8
            )
        }
    }
}

// MARK: - Authentic Apple Fitness / Health Bold 3-Ring Renderer

private struct AppleFitnessRingsCanvas: View {
    let outer: Double
    let middle: Double
    let inner: Double
    let thickness: CGFloat
    let gap: CGFloat
    let isDark: Bool

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = min(size.width, size.height) / 2 - thickness / 2 - 4

            let specs: [(radius: CGFloat, value: Double, startColor: Color, endColor: Color)] = [
                (maxR, outer, Palette.accentDeep, Palette.accentBright),
                (maxR - (thickness + gap), middle, Color(red: 0.02, green: 0.54, blue: 0.52), Color(red: 0.24, green: 0.90, blue: 0.82)),
                (maxR - 2 * (thickness + gap), inner, Color(red: 0.90, green: 0.36, blue: 0.14), Color(red: 1.0, green: 0.72, blue: 0.34))
            ]

            for spec in specs where spec.radius > 10 {
                let r = spec.radius
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)

                ctx.stroke(
                    Path(ellipseIn: rect),
                    with: .color(spec.endColor.opacity(isDark ? 0.17 : 0.14)),
                    lineWidth: thickness
                )

                let clamped = min(max(spec.value, 0.02), 1.0)
                let startRad = -Double.pi / 2.0
                let endRad = startRad + clamped * (.pi * 2.0)

                var arc = Path()
                arc.addArc(
                    center: center,
                    radius: r,
                    startAngle: .radians(startRad),
                    endAngle: .radians(endRad),
                    clockwise: false
                )

                if isDark {
                    ctx.stroke(
                        arc,
                        with: .color(spec.endColor.opacity(0.18)),
                        style: StrokeStyle(lineWidth: thickness + 6, lineCap: .round)
                    )
                }

                ctx.stroke(
                    arc,
                    with: .conicGradient(
                        Gradient(stops: [
                            .init(color: spec.startColor, location: 0.0),
                            .init(color: spec.endColor, location: max(0.08, clamped)),
                            .init(color: spec.endColor, location: 1.0)
                        ]),
                        center: center,
                        angle: .radians(startRad)
                    ),
                    style: StrokeStyle(lineWidth: thickness, lineCap: .round)
                )

                if clamped > 0.85 {
                    let tip = CGPoint(x: center.x + cos(endRad) * r, y: center.y + sin(endRad) * r)
                    let capR = thickness / 2
                    let capRect = CGRect(x: tip.x - capR, y: tip.y - capR, width: capR * 2, height: capR * 2)
                    ctx.drawLayer { layer in
                        layer.addFilter(.shadow(color: Color.black.opacity(isDark ? 0.45 : 0.24), radius: 3.5, x: 0, y: 0))
                        layer.fill(Path(ellipseIn: capRect), with: .color(spec.endColor))
                    }
                }
            }
        }
        .drawingGroup()
    }
}

// MARK: - Settings Live Preview Switcher

struct HeroStyleGalleryView: View {
    @Binding var selectedRaw: String
    let previewReport: ListeningReport
    let previewSignature: ListeningSignature
    let previewPersona: AcousticPersona
    let previewDevices: [DeviceListeningTotal]
    let duration: (Double) -> String
    @Environment(\.locale) private var locale

    private var selected: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: selectedRaw) ?? .cleanGlassIsland
    }

    private var totalDevicesSeconds: Double {
        max(previewDevices.reduce(0) { $0 + $1.seconds }, 1)
    }

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                AllHeadphonesLiquidHeroCard(
                    style: selected,
                    report: previewReport,
                    signature: previewSignature,
                    persona: previewPersona,
                    devices: previewDevices,
                    totalDevicesSeconds: totalDevicesSeconds,
                    isActiveSlide: false,
                    duration: duration,
                    onOpenHourly: {}
                )
                .allowsHitTesting(false)
                .padding(.horizontal, 18)
                .padding(.top, 8)

                VStack(spacing: 10) {
                    ForEach(LiquidHeroStyle.allCases) { item in
                        let isChosen = item == selected
                        Button {
                            TactileEngine.shared.faderDetent(accent: true)
                            withAnimation(.snappy(duration: 0.24)) {
                                selectedRaw = item.rawValue
                            }
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(item.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isChosen ? Palette.accent : Palette.hairline)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(
                                        isChosen ? Palette.accent : Palette.hairline,
                                        lineWidth: isChosen ? 1.5 : 0.75
                                    )
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
            }
            .padding(.bottom, 30)
        }
        .background(Palette.canvas)
        .navigationTitle(L10n.tr("settings.hero_style"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
