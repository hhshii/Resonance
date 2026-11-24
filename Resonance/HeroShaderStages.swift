import SwiftUI

// MARK: - Reimagined "All Headphones" Hero Card Philosophies
// Clean Apple architectural hierarchy: zero 4-corner clutter, zero cryptic labels ("轻声细语" removed),
// zero overlapping shape collisions, and authentic Apple Fitness / iOS 26 Liquid Glass proportions.

enum LiquidHeroStyle: String, CaseIterable, Identifiable {
    case glassIslandStage
    case appleFitnessRings
    case ringsAndGlassDeck

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glassIslandStage: "浮岛声场"
        case .appleFitnessRings: "健康三环"
        case .ringsAndGlassDeck: "流光三环岛"
        }
    }

    var subtitle: String {
        switch self {
        case .glassIslandStage: "柔和声波背景 + 居中液态玻璃岛（直白数据，无玄学词）"
        case .appleFitnessRings: "纯正 Apple 健康圆环左右构图 · 陪伴 / 温和 / 主力"
        case .ringsAndGlassDeck: "上方粗体健康三环 + 下方通栏液态玻璃浮岛"
        }
    }
}

struct AcousticRingMetrics {
    let companion: Double   // 陪伴：所选区间有记录天数占比
    let gentle: Double      // 温和：<80 dB(A) 实际时长占比（统计比例，非医疗判断）
    let primary: Double     // 主力：主力耳机时长占比
    let hasVolume: Bool
    let decibelsText: String?

    init(report: ListeningReport, devices: [DeviceListeningTotal], totalDevicesSeconds: Double) {
        self.companion = min(max(report.insights.activeDayRatio, 0), 1)
        self.hasVolume = report.decibels != nil
        self.gentle = report.decibels != nil ? min(max(1.0 - report.loudShare, 0), 1) : 0
        if let db = report.decibels {
            self.decibelsText = "\(db.formatted(.number.precision(.fractionLength(1)))) dB"
        } else {
            self.decibelsText = nil
        }
        if let top = devices.first, totalDevicesSeconds > 0 {
            self.primary = min(max(top.seconds / totalDevicesSeconds, 0), 1)
        } else {
            self.primary = 0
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
            return (0..<24).map { i in 0.28 + 0.20 * sin(Double(i) * .pi / 6.0) }
        }
        return signature.hours.map { max(0.08, $0 / ceiling) }
    }

    private var rings: AcousticRingMetrics {
        AcousticRingMetrics(report: report, devices: devices, totalDevicesSeconds: totalDevicesSeconds)
    }

    var body: some View {
        switch style {
        case .glassIslandStage:
            glassIslandStageCard
        case .appleFitnessRings:
            appleFitnessRingsCard
        case .ringsAndGlassDeck:
            ringsAndGlassDeckCard
        }
    }

    // MARK: - Philosophy 1: 浮岛声场 (Atmospheric Fluid Backdrop + Sculpted Center Liquid Glass Island)

    private var glassIslandStageCard: some View {
        let m = rings
        let hours = normalized24h
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)

        return ZStack {
            // Full-bleed calm acoustic fluid wave backdrop (no harsh ticks, pure atmosphere)
            Canvas { ctx, size in
                let baseY = size.height * 0.72
                let amp = size.height * 0.24

                // Back mist wave
                let backWave = smoothFluidArea(size: size, baseline: baseY + 12, amp: amp * 0.85, hours: hours.reversed(), phaseShift: 0.22)
                ctx.fill(
                    backWave,
                    with: .linearGradient(
                        Gradient(colors: [
                            Palette.teal.opacity(isDark ? 0.16 : 0.10),
                            Palette.accent.opacity(0.02),
                            .clear
                        ]),
                        startPoint: CGPoint(x: 0, y: baseY - amp),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // Front primary 24h fluid wave
                let frontWave = smoothFluidArea(size: size, baseline: baseY, amp: amp, hours: hours, phaseShift: 0)
                ctx.fill(
                    frontWave,
                    with: .linearGradient(
                        Gradient(colors: [
                            Palette.accentBright.opacity(isDark ? 0.28 : 0.18),
                            Palette.accent.opacity(isDark ? 0.10 : 0.05),
                            .clear
                        ]),
                        startPoint: CGPoint(x: 0, y: baseY - amp),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // Crisp luminous surface line on top of front wave
                let crest = smoothFluidCrest(size: size, baseline: baseY, amp: amp, hours: hours, phaseShift: 0)
                ctx.stroke(
                    crest,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color.white.opacity(0.04),
                            isDark ? Color.white.opacity(0.55) : Palette.accent.opacity(0.55),
                            Color.white.opacity(0.04)
                        ]),
                        startPoint: CGPoint(x: 0, y: baseY),
                        endPoint: CGPoint(x: size.width, y: baseY)
                    ),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                )
            }
            .clipShape(shape)
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topHeader(rightPillTitle: persona.title, rightPillSymbol: persona.symbol)

                Spacer(minLength: 10)

                // Sculpted centered iOS 26 Liquid Glass Island (clean direct label + bold total duration)
                VStack(spacing: 6) {
                    Text("累计聆听")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    heroDurationText(size: 42)
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 24)
                .glassEffect(.regular, in: .capsule)
                .contentShape(Capsule())
                .onTapGesture {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                Spacer(minLength: 10)

                // Direct factual single-line footer (zero cryptic poetry)
                HStack(spacing: 8) {
                    if devices.count > 0 {
                        Text("\(devices.count) 副耳机")
                    }
                    if let dbText = m.decibelsText {
                        if devices.count > 0 { Text("·").foregroundStyle(.tertiary) }
                        Text("等效 \(dbText)")
                    }
                    if m.hasVolume {
                        Text("·").foregroundStyle(.tertiary)
                        Text("<80 dB 占 \(L10n.sharePercent(m.gentle, maxFractionDigits: 0))")
                    }
                }
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            }
            .padding(20)
            .frame(minHeight: 378)
        }
        .modifier(HeroCardChrome(isDark: isDark))
    }

    // MARK: - Philosophy 2: 健康三环 (Authentic Apple Fitness / Health Editorial Split)

    private var appleFitnessRingsCard: some View {
        let m = rings

        return VStack(spacing: 0) {
            // Top bar: All Headphones left, clean total duration right
            HStack(alignment: .firstTextBaseline, spacing: 8) {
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
                        Text(duration(report.seconds))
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

            // Main Apple Fitness 55% / 45% architectural composition
            HStack(alignment: .center, spacing: 22) {
                AppleFitnessRingsCanvas(
                    outer: m.companion,
                    middle: m.gentle,
                    inner: m.primary,
                    thickness: 16.5,
                    gap: 4.5,
                    isDark: isDark
                )
                .frame(width: 186, height: 186)

                VStack(alignment: .leading, spacing: 14) {
                    fitnessRingStatRow(
                        label: "陪伴",
                        value: L10n.sharePercent(m.companion, maxFractionDigits: 0),
                        color: Palette.accent
                    )
                    fitnessRingStatRow(
                        label: "温和",
                        value: m.hasVolume ? L10n.sharePercent(m.gentle, maxFractionDigits: 0) : "—",
                        color: Palette.teal
                    )
                    fitnessRingStatRow(
                        label: "主力",
                        value: devices.isEmpty ? "—" : L10n.sharePercent(m.primary, maxFractionDigits: 0),
                        color: Palette.amber
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                TactileEngine.shared.faderDetent()
                onOpenHourly()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
            .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

            Spacer(minLength: 14)

            // Direct self-explanatory caption
            Text("活跃天数占比 · <80 dB 占比 · 主力耳机占比")
                .font(.caption2.weight(.medium))
                .foregroundStyle(Palette.subtleInk)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .frame(minHeight: 378)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    private func fitnessRingStatRow(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
            Text(value)
                .font(.system(size: 23, weight: .bold, design: .rounded))
                .tracking(-0.5)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    // MARK: - Philosophy 3: 流光三环岛 (Bold 3 Rings Above + Full-Width Floating Liquid Glass Dock Below)

    private var ringsAndGlassDeckCard: some View {
        let m = rings

        return VStack(spacing: 0) {
            topHeader(rightPillTitle: persona.title, rightPillSymbol: persona.symbol)

            Spacer(minLength: 10)

            // Clean centered Apple 3 rings with pure unobstructed center void
            ZStack {
                AppleFitnessRingsCanvas(
                    outer: m.companion,
                    middle: m.gentle,
                    inner: m.primary,
                    thickness: 15,
                    gap: 4.5,
                    isDark: isDark
                )
                .frame(width: 174, height: 174)

                Image(systemName: "waveform")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Palette.subtleInk.opacity(0.65))
            }
            .contentShape(Circle())
            .onTapGesture {
                TactileEngine.shared.faderDetent()
                onOpenHourly()
            }

            Spacer(minLength: 14)

            // Sleek full-width iOS 26 Liquid Glass floating dock anchored cleanly below the rings
            HStack(alignment: .center, spacing: 12) {
                heroDurationText(size: 24)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.fmt("hero.a11y_total_fmt", duration(report.seconds)))
                    .accessibilityIdentifier(isActiveSlide ? "overview-total-duration" : "overview-total-duration-all")

                Spacer(minLength: 6)

                HStack(spacing: 12) {
                    dockRingPill(color: Palette.accent, label: "陪伴", value: L10n.sharePercent(m.companion, maxFractionDigits: 0))
                    dockRingPill(color: Palette.teal, label: "温和", value: m.hasVolume ? L10n.sharePercent(m.gentle, maxFractionDigits: 0) : "—")
                    dockRingPill(color: Palette.amber, label: "主力", value: devices.isEmpty ? "—" : L10n.sharePercent(m.primary, maxFractionDigits: 0))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .glassEffect(.regular, in: .capsule)
        }
        .padding(20)
        .frame(minHeight: 378)
        .modifier(HeroCardChrome(isDark: isDark))
    }

    private func dockRingPill(color: Color, label: String, value: String) -> some View {
        VStack(alignment: .center, spacing: 2) {
            HStack(spacing: 3.5) {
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

    // MARK: - Shared Header, Typography & Smooth Wave Helpers

    private func topHeader(rightPillTitle: String, rightPillSymbol: String) -> some View {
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
                    Image(systemName: rightPillSymbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                    Text(rightPillTitle)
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
    private func heroDurationText(size: CGFloat) -> some View {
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
                    .font(.system(size: max(12, size * 0.42), weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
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

    private func smoothFluidPoints(size: CGSize, baseline: CGFloat, amp: CGFloat, hours: [Double], phaseShift: Double) -> [CGPoint] {
        let steps = 48
        var pts: [CGPoint] = []
        pts.reserveCapacity(steps + 1)
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let x = CGFloat(u) * size.width
            let edge = 0.28 + 0.72 * sin(u * .pi)
            let hPos = ((u + phaseShift).truncatingRemainder(dividingBy: 1.0)) * 23.0
            let h0 = Int(floor(hPos)) % 24
            let h1 = (h0 + 1) % 24
            let blend = hPos - floor(hPos)
            let v = hours[h0] * (1.0 - blend) + hours[h1] * blend
            let y = baseline - CGFloat(v * edge) * amp
            pts.append(CGPoint(x: x, y: y))
        }
        return pts
    }

    private func smoothFluidCrest(size: CGSize, baseline: CGFloat, amp: CGFloat, hours: [Double], phaseShift: Double) -> Path {
        let pts = smoothFluidPoints(size: size, baseline: baseline, amp: amp, hours: hours, phaseShift: phaseShift)
        var path = Path()
        guard let first = pts.first else { return path }
        path.move(to: first)
        for i in 1..<pts.count {
            let prev = pts[i - 1], cur = pts[i]
            path.addQuadCurve(to: CGPoint(x: (prev.x + cur.x) / 2, y: (prev.y + cur.y) / 2), control: prev)
        }
        if let last = pts.last { path.addLine(to: last) }
        return path
    }

    private func smoothFluidArea(size: CGSize, baseline: CGFloat, amp: CGFloat, hours: [Double], phaseShift: Double) -> Path {
        var path = smoothFluidCrest(size: size, baseline: baseline, amp: amp, hours: hours, phaseShift: phaseShift)
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }
}

private struct HeroCardChrome: ViewModifier {
    let isDark: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = Palette.stageSpotlight(for: nil, scheme: isDark ? .dark : .light)

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.45) },
                center: UnitPoint(x: 0.5, y: 0.20),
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

                // Recessed translucent ring track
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

                // Apple Fitness leading-cap overlap depth shadow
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

    private var selected: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: selectedRaw) ?? .glassIslandStage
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
            }
            .padding(.bottom, 30)
        }
        .background(Palette.canvas)
        .navigationTitle("总览主卡样式")
        .navigationBarTitleDisplayMode(.inline)
    }
}
