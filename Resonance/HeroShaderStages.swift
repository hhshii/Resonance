import SwiftUI

// MARK: - Finalist Hero Card Styles: Floating Liquid Glass Island & Apple Health 3-Ring Explorations
// 3 Macro Non-Arbitrary Acoustic Ring Dimensions (0–100%):
// 1. Outer Ring (Sapphire) — 陪伴: activeDayRatio (days with listening / total days in range)
// 2. Middle Ring (Teal)    — 温和: comfortableShare (duration <80 dB(A), factual acoustic ratio, not medical advice)
// 3. Inner Ring (Amber)    — 主力: topDeviceShare (primary headphone's share of total per-device listening time)

enum LiquidHeroStyle: String, CaseIterable, Identifiable {
    case floatingGlassIsland
    case ringsGlassIsland
    case healthThreeRings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .floatingGlassIsland: "悬浮玻璃岛"
        case .ringsGlassIsland: "三环玻璃岛"
        case .healthThreeRings: "健康三环"
        }
    }

    var subtitle: String {
        switch self {
        case .floatingGlassIsland: "24h 极细光刻度 + 居中液态玻璃岛"
        case .ringsGlassIsland: "Apple 三环包裹居中液态玻璃岛（陪伴 / 温和 / 主力）"
        case .healthThreeRings: "经典 Apple 健康三环 + 三维简明读数"
        }
    }
}

struct AcousticRingMetrics {
    let companion: Double   // 陪伴：活跃天数占比
    let gentle: Double      // 温和：<80 dB(A) 时长占比
    let primary: Double     // 主力：主力耳机时长占比
    let hasVolume: Bool
    let primaryDeviceName: String

    init(report: ListeningReport, devices: [DeviceListeningTotal], totalDevicesSeconds: Double) {
        self.companion = min(max(report.insights.activeDayRatio, 0), 1)
        self.hasVolume = report.decibels != nil
        self.gentle = report.decibels != nil ? min(max(1.0 - report.loudShare, 0), 1) : 0
        if let top = devices.first, totalDevicesSeconds > 0 {
            self.primary = min(max(top.seconds / totalDevicesSeconds, 0), 1)
            self.primaryDeviceName = top.headphone.name
        } else {
            self.primary = 0
            self.primaryDeviceName = L10n.tr("common.all_headphones")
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

    private var isDark: Bool { scheme == .dark }

    private var normalized24h: [Double] {
        let ceiling = max(signature.hours.max() ?? 0, 1)
        if signature.total <= 0 {
            return (0..<24).map { i in 0.28 + 0.22 * sin(Double(i) * .pi / 6.0) }
        }
        return signature.hours.map { max(0.08, $0 / ceiling) }
    }

    private var deviceShares: [(share: Double, color: Color)] {
        let top = Array(devices.prefix(4))
        guard !top.isEmpty else { return [(1.0, Palette.accent)] }
        let denom = max(top.reduce(0) { $0 + $1.seconds }, 1)
        return top.enumerated().map { idx, item in
            (max(0.05, item.seconds / denom), stageAccent(for: idx))
        }
    }

    private var rings: AcousticRingMetrics {
        AcousticRingMetrics(report: report, devices: devices, totalDevicesSeconds: totalDevicesSeconds)
    }

    private func stageAccent(for rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.amber
        case 2: Palette.teal
        default: Palette.accentBright
        }
    }

    var body: some View {
        cardShell {
            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                Spacer(minLength: 6)

                Group {
                    switch style {
                    case .floatingGlassIsland:
                        floatingGlassIslandStage
                    case .ringsGlassIsland:
                        ringsGlassIslandStage
                    case .healthThreeRings:
                        healthThreeRingsStage
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 244)
                .contentShape(Rectangle())
                .onTapGesture {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                }

                Spacer(minLength: 6)

                footerBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
            }
            .frame(minHeight: 378)
        }
    }

    // MARK: - Option 1: 悬浮玻璃岛 (Pure Winner from the 20 Styles)

    private var floatingGlassIslandStage: some View {
        let hours = normalized24h
        return ZStack {
            // Whisper-quiet 24h elliptical radial ticks framing the floating glass island
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let rx = min(size.width * 0.43, 144)
                let ry: CGFloat = 86
                for i in 0..<24 {
                    let a = (Double(i) / 24.0) * (.pi * 2.0) - .pi / 2.0
                    let v = hours[i]
                    let isPeak = i == signature.peakHour
                    let p0 = CGPoint(x: c.x + cos(a) * rx, y: c.y + sin(a) * ry)
                    let p1 = CGPoint(x: c.x + cos(a) * (rx + 6 + v * 11), y: c.y + sin(a) * (ry + 6 + v * 11))
                    var seg = Path()
                    seg.move(to: p0)
                    seg.addLine(to: p1)
                    ctx.stroke(
                        seg,
                        with: .color((isPeak ? Palette.accentBright : Palette.accent).opacity(isPeak ? 0.92 : (0.14 + v * 0.46))),
                        style: StrokeStyle(lineWidth: isPeak ? 2.6 : 2.0, lineCap: .round)
                    )
                }
            }
            .drawingGroup()

            // Centered sculpted iOS 26 Liquid Glass island
            VStack(spacing: 4) {
                compactHeroDuration(size: 38)
                Text(persona.levelTag)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 22)
            .glassEffect(.regular, in: .capsule)
        }
    }

    // MARK: - Option 2: 三环玻璃岛 (Apple Health 3 Rings + Centered Floating Liquid Glass Island)

    private var ringsGlassIslandStage: some View {
        let m = rings
        return ZStack {
            AppleAcousticRingsCanvas(
                outer: m.companion,
                middle: m.gentle,
                inner: m.primary,
                ringThickness: 12.5,
                ringGap: 5.5,
                isDark: isDark
            )
            .frame(width: 234, height: 234)

            // Floating Liquid Glass island suspended right inside the 3 rings
            VStack(spacing: 2) {
                compactHeroDuration(size: 25)
                Text(persona.levelTag)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassEffect(.regular, in: .capsule)
        }
    }

    // MARK: - Option 3: 健康三环 (Classic Apple Fitness / Health 3-Ring Layout)

    private var healthThreeRingsStage: some View {
        let m = rings
        return HStack(alignment: .center, spacing: 18) {
            AppleAcousticRingsCanvas(
                outer: m.companion,
                middle: m.gentle,
                inner: m.primary,
                ringThickness: 15,
                ringGap: 5.5,
                isDark: isDark
            )
            .frame(width: 178, height: 178)

            VStack(alignment: .leading, spacing: 14) {
                ringLegendItem(
                    color: Palette.accent,
                    title: "陪伴",
                    detail: "活跃日",
                    value: L10n.sharePercent(m.companion, maxFractionDigits: 0)
                )
                ringLegendItem(
                    color: Palette.teal,
                    title: "温和",
                    detail: "<80 dB",
                    value: m.hasVolume ? L10n.sharePercent(m.gentle, maxFractionDigits: 0) : "—"
                )
                ringLegendItem(
                    color: Palette.amber,
                    title: "主力",
                    detail: m.primaryDeviceName,
                    value: devices.isEmpty ? "—" : L10n.sharePercent(m.primary, maxFractionDigits: 0)
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 20)
    }

    private func ringLegendItem(color: Color, title: String, detail: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Text(value)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            Text(detail)
                .font(.caption2)
                .foregroundStyle(Palette.subtleInk)
                .lineLimit(1)
                .padding(.leading, 13)
        }
    }

    // MARK: - Shared Header, Footer & Card Shell

    private var headerBar: some View {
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
                    Image(systemName: persona.symbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                    Text(persona.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .glassEffect(.regular.interactive(), in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(isActiveSlide ? "overview-persona-button" : "overview-persona-button-all")
        }
    }

    @ViewBuilder
    private var footerBar: some View {
        let m = rings
        if style == .ringsGlassIsland {
            // Whisper-clean 3-ring legend pill row (matches outer/middle/inner ring colors)
            HStack(spacing: 14) {
                miniRingTag(color: Palette.accent, text: "陪伴 \(L10n.sharePercent(m.companion, maxFractionDigits: 0))")
                miniRingTag(color: Palette.teal, text: m.hasVolume ? "温和 \(L10n.sharePercent(m.gentle, maxFractionDigits: 0))" : "温和 —")
                miniRingTag(color: Palette.amber, text: devices.isEmpty ? "主力 —" : "主力 \(L10n.sharePercent(m.primary, maxFractionDigits: 0))")
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
            .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")
        } else if style == .healthThreeRings {
            // Clean total duration anchor at bottom for classic 3-ring layout
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                compactHeroDuration(size: 30)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                    .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                Spacer(minLength: 6)

                Text(persona.levelTag)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)
            }
        } else {
            // Floating Glass Island clean footer
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(Palette.accent)
                        .frame(width: 6, height: 6)
                    Text(persona.levelTag)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                Spacer(minLength: 6)

                if devices.count > 1 {
                    HStack(spacing: 5.5) {
                        ForEach(Array(deviceShares.enumerated()), id: \.offset) { _, item in
                            Circle()
                                .fill(item.color)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .glassEffect(.regular, in: .capsule)
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private func miniRingTag(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6.5, height: 6.5)
            Text(text)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func cardShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = Palette.stageSpotlight(for: nil, scheme: scheme)

        return ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.55) },
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 12,
                endRadius: 235
            )
            .clipShape(shape)

            content()
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(isDark ? 0.32 : 0.06),
                    radius: 18,
                    x: 0,
                    y: 8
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

    @ViewBuilder
    private func compactHeroDuration(size: CGFloat) -> some View {
        let seconds = report.seconds
        let totalMinutes = Int(seconds / 60)
        if seconds >= 3600 && !typeSize.isAccessibilitySize {
            let h = totalMinutes / 60
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(h.formatted())
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Text(L10n.tr("unit.hour"))
                    .font(.system(size: max(13, size * 0.42), weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.72)
        } else {
            Text(duration(seconds))
                .font(.system(size: max(22, size * 0.78), weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
    }
}

// MARK: - Apple Health / Fitness Style 3 Concentric Luminous Rings

private struct AppleAcousticRingsCanvas: View {
    let outer: Double
    let middle: Double
    let inner: Double
    let ringThickness: CGFloat
    let ringGap: CGFloat
    let isDark: Bool

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = min(size.width, size.height) / 2 - ringThickness / 2 - 4

            let specs: [(radius: CGFloat, value: Double, startColor: Color, endColor: Color)] = [
                (maxR, outer, Palette.accentDeep, Palette.accentBright),
                (maxR - (ringThickness + ringGap), middle, Palette.teal.opacity(0.85), Color(red: 0.25, green: 0.90, blue: 0.82)),
                (maxR - 2 * (ringThickness + ringGap), inner, Palette.amber.opacity(0.88), Color(red: 1.0, green: 0.74, blue: 0.36))
            ]

            for spec in specs where spec.radius > 12 {
                let r = spec.radius
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)

                // 1. Subtle recessed track
                ctx.stroke(
                    Path(ellipseIn: rect),
                    with: .color(spec.endColor.opacity(isDark ? 0.16 : 0.13)),
                    lineWidth: ringThickness
                )

                // 2. Filled rounded-cap gradient arc
                let clamped = min(max(spec.value, 0.02), 1.0)
                let startRad = -Double.pi / 2.0
                let sweep = clamped * (.pi * 2.0)
                let endRad = startRad + sweep

                var arc = Path()
                arc.addArc(
                    center: center,
                    radius: r,
                    startAngle: .radians(startRad),
                    endAngle: .radians(endRad),
                    clockwise: false
                )

                // Soft glow under active ring
                if isDark {
                    ctx.stroke(
                        arc,
                        with: .color(spec.endColor.opacity(0.20)),
                        style: StrokeStyle(lineWidth: ringThickness + 6, lineCap: .round)
                    )
                }

                // Directional conic gradient along the ring (Apple Fitness signature)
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
                    style: StrokeStyle(lineWidth: ringThickness, lineCap: .round)
                )

                // 3. Crisp rounded leading-cap shadow + subtle specular highlight bead
                let tip = CGPoint(x: center.x + cos(endRad) * r, y: center.y + sin(endRad) * r)
                let capR = ringThickness / 2
                let capRect = CGRect(x: tip.x - capR, y: tip.y - capR, width: capR * 2, height: capR * 2)
                if clamped > 0.86 {
                    ctx.drawLayer { layer in
                        layer.addFilter(.shadow(color: Color.black.opacity(isDark ? 0.42 : 0.22), radius: 3.5, x: 0, y: 0))
                        layer.fill(Path(ellipseIn: capRect), with: .color(spec.endColor))
                    }
                }
                let sheenR = capR * 0.42
                ctx.fill(
                    Path(ellipseIn: CGRect(x: tip.x - sheenR, y: tip.y - sheenR, width: sheenR * 2, height: sheenR * 2)),
                    with: .color(Color.white.opacity(isDark ? 0.36 : 0.48))
                )
            }
        }
        .drawingGroup()
    }
}

// MARK: - Settings Live Preview Switcher (3 Finalists)

struct HeroStyleGalleryView: View {
    @Binding var selectedRaw: String
    let previewReport: ListeningReport
    let previewSignature: ListeningSignature
    let previewPersona: AcousticPersona
    let previewDevices: [DeviceListeningTotal]
    let duration: (Double) -> String

    private var selected: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: selectedRaw) ?? .floatingGlassIsland
    }

    private var totalDevicesSeconds: Double {
        max(previewDevices.reduce(0) { $0 + $1.seconds }, 1)
    }

    var body: some View {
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

                // Concise explanation of the 3 ring dimensions
                VStack(alignment: .leading, spacing: 6) {
                    Text("三环维度说明")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("外环（蓝）陪伴：所选区间内有聆听记录的天数占比\n中环（青）温和：声压低于 80 dB(A) 的聆听时长占比\n内环（橙）主力：使用最多那副耳机的时长占比")
                        .font(.caption2)
                        .foregroundStyle(Palette.subtleInk)
                        .lineSpacing(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.top, 2)
            }
            .padding(.bottom, 30)
        }
        .background(Palette.canvas)
        .navigationTitle("总览主卡样式")
        .navigationBarTitleDisplayMode(.inline)
    }
}
