import SwiftUI

// MARK: - 20 Minimalist Liquid & iOS 26 Liquid Glass Hero Card Styles ("All Headphones")
// Zero vinyl turntables, zero cluttered stat tables, zero heavy skeuomorphism.
// Every design is quiet, airy, data-driven (24h rhythm, multi-headphone mix, volume tone, persona),
// and harmonized with Apple iOS 26 Liquid Glass in both Light and Dark appearances.

enum LiquidHeroFamily: String, CaseIterable, Identifiable {
    case fluidWave
    case glassLens
    case geometricMinimal
    case glassAtmosphere

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fluidWave: "液态光波 · 01–05"
        case .glassLens: "玻璃透镜 · 06–10"
        case .geometricMinimal: "极简几何 · 11–15"
        case .glassAtmosphere: "液态光影 · 16–20"
        }
    }
}

enum LiquidHeroStyle: String, CaseIterable, Identifiable {
    // Family 1: 液态光波 (01-05)
    case liquidDroplet
    case glassRipples
    case liquidRibbon
    case glassPrismBars
    case dualFluidWave
    // Family 2: 玻璃透镜 (06-10)
    case opticalLens
    case minimalHalo
    case liquidEclipse
    case stackedGlassSlabs
    case glassBubbles
    // Family 3: 极简几何 (11-15)
    case capsuleMatrix
    case tidalHorizon
    case glassQuadrants
    case tuningArcs
    case glassLadder
    // Family 4: 液态光影 (16-20)
    case auroraGlassMist
    case floatingGlassIsland
    case crystalCompass
    case liquidSpectrumBar
    case pureGlassMonolith

    var id: String { rawValue }

    var indexNumber: Int {
        (Self.allCases.firstIndex(of: self) ?? 0) + 1
    }

    var code: String {
        String(format: "%02d", indexNumber)
    }

    var family: LiquidHeroFamily {
        switch indexNumber {
        case 1...5: .fluidWave
        case 6...10: .glassLens
        case 11...15: .geometricMinimal
        default: .glassAtmosphere
        }
    }

    var title: String {
        switch self {
        case .liquidDroplet: "液态水滴"
        case .glassRipples: "涟漪玻璃"
        case .liquidRibbon: "液态声浪"
        case .glassPrismBars: "声波棱镜"
        case .dualFluidWave: "双波交融"
        case .opticalLens: "光学透镜"
        case .minimalHalo: "极简光环"
        case .liquidEclipse: "液态月蚀"
        case .stackedGlassSlabs: "叠层玻璃片"
        case .glassBubbles: "气泡生态"
        case .capsuleMatrix: "液态胶囊阵"
        case .tidalHorizon: "潮汐地平线"
        case .glassQuadrants: "声场象限"
        case .tuningArcs: "极细音叉"
        case .glassLadder: "玻璃音阶"
        case .auroraGlassMist: "极光玻璃雾"
        case .floatingGlassIsland: "悬浮玻璃岛"
        case .crystalCompass: "水晶罗盘"
        case .liquidSpectrumBar: "液态渐变带"
        case .pureGlassMonolith: "纯净玻璃印记"
        }
    }

    var subtitle: String {
        switch self {
        case .liquidDroplet: "有机水滴轮廓 · 24h 节律成形"
        case .glassRipples: "同心磨砂玻璃波纹 · 无数字"
        case .liquidRibbon: "通栏半透液态丝带 · 极简流线"
        case .glassPrismBars: "12 根半透液态玻璃声柱"
        case .dualFluidWave: "双层半透液膜交叠"
        case .opticalLens: "同心光学玻璃镜片 · 耳机折射环"
        case .minimalHalo: "粗细随节律渐变的单玻璃光环"
        case .liquidEclipse: "日夜双透玻璃圆盘月蚀"
        case .stackedGlassSlabs: "悬浮叠层液态玻璃薄片"
        case .glassBubbles: "按耳机占比漂浮的液态气泡"
        case .capsuleMatrix: "4×6 极简 24 小时玻璃卵石阵"
        case .tidalHorizon: "静谧半透液态潮汐地平线"
        case .glassQuadrants: "四时段无数字液态玻璃方格"
        case .tuningArcs: "对称空间声波弧 · 扁平玻璃线"
        case .glassLadder: "5 阶音量结构磨砂玻璃阶梯"
        case .auroraGlassMist: "柔光液态弥散 + 内悬浮玻璃牌"
        case .floatingGlassIsland: "iOS 26 居中悬浮液态玻璃岛（仅总时长）"
        case .crystalCompass: "极简 24h 水晶罗盘指针"
        case .liquidSpectrumBar: "大留白单条多耳机液态玻璃光谱"
        case .pureGlassMonolith: "居中圆角方形液态玻璃徽章"
        }
    }

    var numberedTitle: String {
        "\(code) · \(title)"
    }
}

// MARK: - Unified Overview Hero Card Entry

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

    private var normalized24h: [Double] {
        let ceiling = max(signature.hours.max() ?? 0, 1)
        if signature.total <= 0 {
            return (0..<24).map { i in 0.28 + 0.22 * sin(Double(i) * .pi / 6.0) }
        }
        return signature.hours.map { max(0.08, $0 / ceiling) }
    }

    private var blocks4: [Double] {
        let mx = max(signature.blockSeconds.max() ?? 0, 1)
        if signature.total <= 0 { return [0.35, 0.65, 0.50, 0.85] }
        return signature.blockSeconds.map { max(0.12, $0 / mx) }
    }

    private var deviceShares: [(share: Double, color: Color)] {
        let top = Array(devices.prefix(4))
        guard !top.isEmpty else {
            return [(1.0, Palette.accent)]
        }
        let denom = max(top.reduce(0) { $0 + $1.seconds }, 1)
        return top.enumerated().map { idx, item in
            (max(0.05, item.seconds / denom), stageAccent(for: idx))
        }
    }

    private var volumeShares: [Double] {
        let bands = report.byVolume.count >= 5 ? Array(report.byVolume.prefix(5)) : [0.18, 0.32, 0.28, 0.16, 0.06]
        let total = bands.reduce(0, +)
        if total <= 0 { return [0.18, 0.32, 0.28, 0.16, 0.06] }
        return bands.map { max(0.06, $0 / total) }
    }

    private func stageAccent(for rank: Int) -> Color {
        switch rank {
        case 0: Palette.accent
        case 1: Palette.amber
        case 2: Palette.teal
        default: Palette.accentBright
        }
    }

    private var isDark: Bool { scheme == .dark }

    var body: some View {
        cardShell {
            VStack(spacing: 0) {
                headerBar
                    .padding(.horizontal, 20)
                    .padding(.top, 20)

                Spacer(minLength: 6)

                heroCenterpiece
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

    // MARK: - Dispatch 20 Distinct Minimalist Liquid Glass Visuals

    @ViewBuilder
    private var heroCenterpiece: some View {
        switch style {
        case .liquidDroplet:       style01LiquidDroplet
        case .glassRipples:        style02GlassRipples
        case .liquidRibbon:        style03LiquidRibbon
        case .glassPrismBars:      style04GlassPrismBars
        case .dualFluidWave:       style05DualFluidWave
        case .opticalLens:         style06OpticalLens
        case .minimalHalo:         style07MinimalHalo
        case .liquidEclipse:       style08LiquidEclipse
        case .stackedGlassSlabs:   style09StackedGlassSlabs
        case .glassBubbles:        style10GlassBubbles
        case .capsuleMatrix:       style11CapsuleMatrix
        case .tidalHorizon:        style12TidalHorizon
        case .glassQuadrants:      style13GlassQuadrants
        case .tuningArcs:          style14TuningArcs
        case .glassLadder:         style15GlassLadder
        case .auroraGlassMist:     style16AuroraGlassMist
        case .floatingGlassIsland: style17FloatingGlassIsland
        case .crystalCompass:      style18CrystalCompass
        case .liquidSpectrumBar:   style19LiquidSpectrumBar
        case .pureGlassMonolith:   style20PureGlassMonolith
        }
    }

    // MARK: 01 · 液态水滴
    private var style01LiquidDroplet: some View {
        let hours = normalized24h
        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseR = min(size.width, size.height) * 0.34

            // Soft liquid bloom
            let haloR = baseR * 1.38
            ctx.fill(
                Path(ellipseIn: CGRect(x: c.x - haloR, y: c.y - haloR, width: haloR * 2, height: haloR * 2)),
                with: .radialGradient(
                    Gradient(colors: [Palette.accent.opacity(isDark ? 0.24 : 0.14), .clear]),
                    center: c, startRadius: 6, endRadius: haloR
                )
            )

            // Organic fluid contour sculpted smoothly from 24h rhythm
            let outer = smoothBlobPath(center: c, baseR: baseR, amp: baseR * 0.18, hours: hours, phase: 0)
            let inner = smoothBlobPath(center: CGPoint(x: c.x - 4, y: c.y - 4), baseR: baseR * 0.72, amp: baseR * 0.11, hours: hours, phase: 1.4)

            ctx.fill(
                outer,
                with: .linearGradient(
                    Gradient(colors: isDark
                        ? [Palette.accentBright.opacity(0.32), Palette.accent.opacity(0.14), Color.white.opacity(0.05)]
                        : [Palette.accentBright.opacity(0.28), Palette.accent.opacity(0.10), Color.white.opacity(0.70)]
                    ),
                    startPoint: CGPoint(x: c.x - baseR, y: c.y - baseR),
                    endPoint: CGPoint(x: c.x + baseR, y: c.y + baseR)
                )
            )
            ctx.stroke(
                outer,
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.65 : 0.95), Palette.accent.opacity(0.32)]),
                    startPoint: CGPoint(x: c.x - baseR, y: c.y - baseR),
                    endPoint: CGPoint(x: c.x + baseR, y: c.y + baseR)
                ),
                lineWidth: 1.4
            )

            ctx.fill(
                inner,
                with: .radialGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.24 : 0.68), Palette.accent.opacity(0.16), .clear]),
                    center: CGPoint(x: c.x - baseR * 0.25, y: c.y - baseR * 0.25),
                    startRadius: 2, endRadius: baseR * 0.85
                )
            )
            ctx.stroke(inner, with: .color(Color.white.opacity(isDark ? 0.25 : 0.65)), lineWidth: 0.9)

            // Specular refraction crescent inside top-left of droplet
            var glint = Path()
            glint.addArc(center: c, radius: baseR * 0.72, startAngle: .degrees(205), endAngle: .degrees(260), clockwise: false)
            ctx.stroke(glint, with: .color(Color.white.opacity(isDark ? 0.65 : 0.92)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
        }
        .drawingGroup()
    }

    // MARK: 02 · 涟漪玻璃
    private var style02GlassRipples: some View {
        let blocks = blocks4
        let shares = deviceShares
        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxR = min(size.width, size.height) * 0.45

            for i in (0..<5).reversed() {
                let frac = Double(i + 1) / 5.0
                let r = maxR * frac
                let weight = blocks[i % blocks.count]
                let tint = shares[i % shares.count].color
                let rect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)

                ctx.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [tint.opacity((isDark ? 0.14 : 0.08) * (1.15 - frac * 0.65)), .clear]),
                        center: c, startRadius: r * 0.65, endRadius: r
                    )
                )
                ctx.stroke(
                    Path(ellipseIn: rect),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color.white.opacity(isDark ? (0.42 - frac * 0.22) : (0.95 - frac * 0.35)),
                            tint.opacity(0.20 + weight * 0.32)
                        ]),
                        startPoint: CGPoint(x: c.x - r, y: c.y - r),
                        endPoint: CGPoint(x: c.x + r, y: c.y + r)
                    ),
                    lineWidth: i == 0 ? 1.8 : (1.2 + CGFloat(weight) * 0.6)
                )
            }

            // Liquid glass core bead
            let coreR: CGFloat = 12
            let coreRect = CGRect(x: c.x - coreR, y: c.y - coreR, width: coreR * 2, height: coreR * 2)
            ctx.fill(
                Path(ellipseIn: coreRect),
                with: .radialGradient(
                    Gradient(colors: [Color.white.opacity(0.92), Palette.accentBright, Palette.accent]),
                    center: CGPoint(x: c.x - 4, y: c.y - 4), startRadius: 1, endRadius: coreR * 1.4
                )
            )
        }
        .drawingGroup()
    }

    // MARK: 03 · 液态声浪
    private var style03LiquidRibbon: some View {
        let hours = normalized24h
        return Canvas { ctx, size in
            let midY = size.height * 0.52
            let amp = size.height * 0.30
            let pts = ribbonPoints(width: size.width, midY: midY, amp: amp, hours: hours, invert: false)
            let bottomPts = ribbonPoints(width: size.width, midY: midY, amp: amp * 0.42, hours: hours, invert: true)

            var ribbon = smoothOpenPath(pts)
            for p in bottomPts.reversed() { ribbon.addLine(to: p) }
            ribbon.closeSubpath()

            ctx.fill(
                ribbon,
                with: .linearGradient(
                    Gradient(colors: [
                        Palette.accentBright.opacity(isDark ? 0.36 : 0.28),
                        Palette.accent.opacity(isDark ? 0.16 : 0.10),
                        Palette.teal.opacity(isDark ? 0.18 : 0.12)
                    ]),
                    startPoint: CGPoint(x: 0, y: midY - amp),
                    endPoint: CGPoint(x: size.width, y: midY + amp)
                )
            )

            let topEdge = smoothOpenPath(pts)
            ctx.stroke(
                topEdge,
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(0.05),
                        isDark ? Color.white.opacity(0.88) : Palette.accent,
                        Palette.accentBright.opacity(0.85),
                        Color.white.opacity(0.05)
                    ]),
                    startPoint: CGPoint(x: 0, y: midY),
                    endPoint: CGPoint(x: size.width, y: midY)
                ),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
            )

            let lowerEdge = smoothOpenPath(bottomPts)
            ctx.stroke(
                lowerEdge,
                with: .color(Color.white.opacity(isDark ? 0.20 : 0.65)),
                lineWidth: 1.0
            )
        }
        .drawingGroup()
    }

    // MARK: 04 · 声波棱镜 (12 Sculpted Vertical Frosted Glass Pillars)
    private var style04GlassPrismBars: some View {
        let hours = normalized24h
        let bars: [Double] = (0..<12).map { i in
            (hours[i * 2] + hours[i * 2 + 1]) / 2.0
        }
        let peakIdx = bars.indices.max { bars[$0] < bars[$1] } ?? 0

        return HStack(alignment: .center, spacing: 9) {
            ForEach(0..<12, id: \.self) { idx in
                let v = bars[idx]
                let isPeak = idx == peakIdx
                let barH = max(32, CGFloat(v) * 168)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isPeak
                                ? [Palette.accentBright.opacity(isDark ? 0.85 : 0.78), Palette.accent.opacity(isDark ? 0.55 : 0.45)]
                                : [
                                    (isDark ? Color.white : Palette.accent).opacity(0.14 + v * 0.20),
                                    (isDark ? Palette.accent : Color.white).opacity(0.06 + v * 0.14)
                                ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 14, height: barH)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isPeak ? 0.85 : (isDark ? 0.34 : 0.90)),
                                        Color.white.opacity(0.05)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .shadow(color: isPeak ? Palette.accent.opacity(0.28) : .clear, radius: 10, y: 4)
            }
        }
        .padding(.horizontal, 18)
    }

    // MARK: 05 · 双波交融
    private var style05DualFluidWave: some View {
        let hours = normalized24h
        let c1 = deviceShares[0].color
        let c2 = deviceShares.count > 1 ? deviceShares[1].color : Palette.teal

        return Canvas { ctx, size in
            let midY = size.height * 0.56
            let amp = size.height * 0.32

            let p1 = fluidHillPath(size: size, baseline: midY + 26, amp: amp, hours: hours, shift: 0)
            let p2 = fluidHillPath(size: size, baseline: midY + 26, amp: amp * 0.82, hours: hours.reversed(), shift: 0.18)

            ctx.fill(
                p2,
                with: .linearGradient(
                    Gradient(colors: [c2.opacity(isDark ? 0.34 : 0.24), c2.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: midY - amp),
                    endPoint: CGPoint(x: 0, y: midY + 30)
                )
            )
            ctx.fill(
                p1,
                with: .linearGradient(
                    Gradient(colors: [c1.opacity(isDark ? 0.42 : 0.30), c1.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: midY - amp),
                    endPoint: CGPoint(x: 0, y: midY + 30)
                )
            )

            ctx.stroke(p2, with: .color(c2.opacity(isDark ? 0.65 : 0.50)), lineWidth: 1.4)
            ctx.stroke(p1, with: .color(isDark ? Color.white.opacity(0.75) : c1.opacity(0.85)), lineWidth: 1.8)
        }
        .drawingGroup()
    }

    // MARK: 06 · 光学透镜
    private var style06OpticalLens: some View {
        let shares = deviceShares
        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let rOuter = min(size.width, size.height) * 0.43
            let rMid = rOuter * 0.76
            let rInner = rOuter * 0.48

            // Outer translucent lens barrel
            let outerRect = CGRect(x: c.x - rOuter, y: c.y - rOuter, width: rOuter * 2, height: rOuter * 2)
            ctx.fill(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: isDark
                        ? [Color.white.opacity(0.11), Color.white.opacity(0.03)]
                        : [Palette.accent.opacity(0.06), Color.black.opacity(0.02)]
                    ),
                    startPoint: CGPoint(x: c.x - rOuter, y: c.y - rOuter),
                    endPoint: CGPoint(x: c.x + rOuter, y: c.y + rOuter)
                )
            )
            ctx.stroke(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.45 : 0.96), Color.black.opacity(0.08)]),
                    startPoint: CGPoint(x: c.x - rOuter, y: c.y - rOuter),
                    endPoint: CGPoint(x: c.x + rOuter, y: c.y + rOuter)
                ),
                lineWidth: 1.2
            )

            // Segmented headphone color refraction arcs inside the lens ring
            var cursor = -Double.pi / 2.0
            for item in shares {
                let gap = shares.count > 1 ? 0.16 : 0.0
                let span = max(0.28, item.share * (.pi * 2.0) - gap)
                var arc = Path()
                arc.addArc(center: c, radius: (rOuter + rMid) * 0.5, startAngle: .radians(cursor), endAngle: .radians(cursor + span), clockwise: false)
                ctx.stroke(arc, with: .color(item.color.opacity(isDark ? 0.85 : 0.78)), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                cursor += span + gap
            }

            // Inner frosted sapphire optical glass element
            let midRect = CGRect(x: c.x - rMid, y: c.y - rMid, width: rMid * 2, height: rMid * 2)
            ctx.fill(
                Path(ellipseIn: midRect),
                with: .radialGradient(
                    Gradient(colors: isDark
                        ? [Palette.accentBright.opacity(0.24), Palette.accentDeep.opacity(0.18), Color.black.opacity(0.25)]
                        : [Color.white.opacity(0.90), Palette.accentBright.opacity(0.14), Palette.accent.opacity(0.08)]
                    ),
                    center: CGPoint(x: c.x - rMid * 0.25, y: c.y - rMid * 0.25),
                    startRadius: 2, endRadius: rMid * 1.15
                )
            )
            ctx.stroke(Path(ellipseIn: midRect), with: .color(Color.white.opacity(isDark ? 0.30 : 0.88)), lineWidth: 1.0)

            let innerRect = CGRect(x: c.x - rInner, y: c.y - rInner, width: rInner * 2, height: rInner * 2)
            ctx.stroke(Path(ellipseIn: innerRect), with: .color(Palette.accentBright.opacity(0.42)), lineWidth: 1.0)

            // Crisp lens flare specular crescent
            var flare = Path()
            flare.addArc(center: c, radius: rMid * 0.74, startAngle: .degrees(200), endAngle: .degrees(248), clockwise: false)
            ctx.stroke(flare, with: .color(Color.white.opacity(isDark ? 0.75 : 0.96)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
        }
        .drawingGroup()
    }

    // MARK: 07 · 极简光环 (Variable-Thickness Static Frosted Halo)
    private var style07MinimalHalo: some View {
        let hours = normalized24h
        let secondary = deviceShares.count > 1 ? deviceShares[1].color : Palette.teal

        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.39
            let segments = 96

            for i in 0..<segments {
                let u0 = Double(i) / Double(segments)
                let u1 = Double(i + 1) / Double(segments)
                let a0 = u0 * (.pi * 2.0) - .pi / 2.0
                let a1 = u1 * (.pi * 2.0) - .pi / 2.0

                let hPos = u0 * 24.0
                let h0 = Int(floor(hPos)) % 24
                let h1 = (h0 + 1) % 24
                let blend = hPos - floor(hPos)
                let val = hours[h0] * (1.0 - blend) + hours[h1] * blend

                let width: CGFloat = 2.5 + CGFloat(val) * 9.5
                var seg = Path()
                seg.addArc(center: c, radius: r, startAngle: .radians(a0), endAngle: .radians(a1 + 0.018), clockwise: false)

                if val > 0.35 {
                    ctx.stroke(
                        seg,
                        with: .color(Palette.accent.opacity((isDark ? 0.22 : 0.12) * val)),
                        style: StrokeStyle(lineWidth: width + 8, lineCap: .round)
                    )
                }

                let tint: Color = u0 > 0.66 ? secondary : Palette.accent
                ctx.stroke(
                    seg,
                    with: .color(tint.opacity(0.35 + val * 0.60)),
                    style: StrokeStyle(lineWidth: width, lineCap: .round)
                )
            }

            // Inner specular hairline
            let innerR = r - 12
            ctx.stroke(
                Path(ellipseIn: CGRect(x: c.x - innerR, y: c.y - innerR, width: innerR * 2, height: innerR * 2)),
                with: .color(Color.white.opacity(isDark ? 0.16 : 0.72)),
                lineWidth: 0.9
            )
        }
        .drawingGroup()
    }

    // MARK: 08 · 液态月蚀
    private var style08LiquidEclipse: some View {
        let nightShare = (blocks4[0] + blocks4[3]) / max(blocks4.reduce(0, +), 0.01)
        let offset = CGFloat(14 + nightShare * 26)

        return ZStack {
            // Back sapphire liquid orb
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Palette.accentBright, Palette.accent, Palette.accentDeep],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 146, height: 146)
                .offset(x: -offset * 0.72, y: -6)
                .shadow(color: Palette.accent.opacity(isDark ? 0.36 : 0.22), radius: 22, y: 8)

            // Front frosted Liquid Glass eclipsing disc
            Circle()
                .fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color.white.opacity(0.18), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.84), Color.white.opacity(0.54)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 146, height: 146)
                .glassEffect(.regular, in: .circle)
                .overlay {
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(isDark ? 0.55 : 0.96), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.1
                        )
                }
                .offset(x: offset * 0.72, y: 6)
        }
    }

    // MARK: 09 · 叠层玻璃片
    private var style09StackedGlassSlabs: some View {
        let shares = deviceShares
        let count = max(min(shares.count, 4), 2)

        return ZStack {
            ForEach((0..<count).reversed(), id: \.self) { idx in
                let item = shares[idx % shares.count]
                let step = CGFloat(idx)
                let w: CGFloat = 178 - step * 16
                let h: CGFloat = 114 - step * 10

                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                item.color.opacity(idx == 0 ? (isDark ? 0.34 : 0.22) : (isDark ? 0.20 : 0.14)),
                                (isDark ? Color.white : Color.white).opacity(isDark ? 0.06 : 0.58)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: w, height: h)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDark ? 0.45 : 0.95), item.color.opacity(0.28)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .rotationEffect(.degrees(Double(idx - 1) * 5.5))
                    .offset(x: CGFloat(idx - 1) * 16, y: CGFloat(idx) * -14 + 10)
            }
        }
    }

    // MARK: 10 · 气泡生态
    private var style10GlassBubbles: some View {
        let shares = deviceShares
        let layouts: [(CGFloat, CGFloat)] = [(-26, -6), (52, -26), (44, 44), (-58, 48)]

        return ZStack {
            ForEach(Array(shares.prefix(4).enumerated()), id: \.offset) { idx, item in
                let d: CGFloat = max(46, min(128, 46 + CGFloat(sqrt(item.share)) * 88))
                let pos = layouts[idx % layouts.count]

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.32 : 0.82),
                                item.color.opacity(isDark ? 0.45 : 0.32),
                                item.color.opacity(isDark ? 0.14 : 0.10)
                            ],
                            center: UnitPoint(x: 0.32, y: 0.28),
                            startRadius: 2,
                            endRadius: d * 0.65
                        )
                    )
                    .frame(width: d, height: d)
                    .glassEffect(.regular, in: .circle)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDark ? 0.55 : 0.96), item.color.opacity(0.25)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .offset(x: pos.0, y: pos.1)
            }
        }
    }

    // MARK: 11 · 液态胶囊阵 (4×6 24-Hour Frosted Glass Pebble Matrix)
    private var style11CapsuleMatrix: some View {
        let hours = normalized24h
        return VStack(spacing: 12) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(0..<6, id: \.self) { col in
                        let idx = row * 6 + col
                        let v = hours[idx]
                        let isPeak = idx == signature.peakHour

                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(
                                isPeak
                                    ? Palette.accent
                                    : Palette.accent.opacity(isDark ? (0.08 + v * 0.62) : (0.06 + v * 0.52))
                            )
                            .frame(width: 34, height: 34)
                            .overlay {
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .strokeBorder(
                                        Color.white.opacity(isPeak ? 0.72 : (isDark ? 0.14 + v * 0.18 : 0.80)),
                                        lineWidth: 0.9
                                    )
                            }
                            .shadow(color: isPeak ? Palette.accent.opacity(0.38) : .clear, radius: 8, y: 3)
                    }
                }
            }
        }
    }

    // MARK: 12 · 潮汐地平线
    private var style12TidalHorizon: some View {
        let hours = normalized24h
        return ZStack {
            Canvas { ctx, size in
                let midY = size.height * 0.56
                let amp = size.height * 0.28
                let tide = fluidHillPath(size: size, baseline: size.height, amp: amp, hours: hours, shift: 0)

                ctx.fill(
                    tide,
                    with: .linearGradient(
                        Gradient(colors: [
                            Palette.accentBright.opacity(isDark ? 0.36 : 0.24),
                            Palette.accent.opacity(isDark ? 0.18 : 0.10),
                            Palette.accentDeep.opacity(isDark ? 0.06 : 0.02)
                        ]),
                        startPoint: CGPoint(x: 0, y: midY - amp),
                        endPoint: CGPoint(x: 0, y: size.height)
                    )
                )

                // Clean liquid surface crest
                let pts = ribbonPoints(width: size.width, midY: midY, amp: amp * 0.55, hours: hours, invert: false)
                let crest = smoothOpenPath(pts)
                ctx.stroke(
                    crest,
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.10), isDark ? Color.white.opacity(0.82) : Palette.accent, Color.white.opacity(0.10)]),
                        startPoint: CGPoint(x: 0, y: midY),
                        endPoint: CGPoint(x: size.width, y: midY)
                    ),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                )
            }
            .drawingGroup()

            // Quiet floating glass horizon emblem in the open sky above the tide
            HStack(spacing: 6) {
                Image(systemName: persona.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                Text(persona.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .glassEffect(.regular, in: .capsule)
            .offset(y: -48)
        }
    }

    // MARK: 13 · 声场象限 (4 Zero-Number Frosted Glass Daypart Tiles)
    private var style13GlassQuadrants: some View {
        let blocks = blocks4
        let icons = ["moon.stars", "sunrise", "sun.max", "sparkles"]
        let peakIdx = signature.peakBlock

        return LazyVGrid(columns: [GridItem(.fixed(118), spacing: 14), GridItem(.fixed(118), spacing: 14)], spacing: 14) {
            ForEach(0..<4, id: \.self) { idx in
                let v = blocks[idx]
                let isPeak = idx == peakIdx

                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: isPeak
                                    ? [Palette.accentBright.opacity(isDark ? 0.42 : 0.28), Palette.accent.opacity(isDark ? 0.20 : 0.12)]
                                    : [
                                        Palette.accent.opacity(isDark ? (0.07 + v * 0.14) : (0.04 + v * 0.10)),
                                        Color.white.opacity(isDark ? 0.03 : 0.50)
                                    ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .glassEffect(.regular, in: .rect(cornerRadius: 22))
                        .overlay {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(
                                    Color.white.opacity(isPeak ? 0.65 : (isDark ? 0.16 : 0.88)),
                                    lineWidth: 1.0
                                )
                        }

                    Image(systemName: icons[idx])
                        .font(.system(size: 24, weight: isPeak ? .semibold : .regular))
                        .foregroundStyle(isPeak ? Palette.accent : Palette.muted.opacity(0.75))
                }
                .frame(height: 92)
            }
        }
    }

    // MARK: 14 · 极细音叉 (Symmetric Spatial Frosted Arcs)
    private var style14TuningArcs: some View {
        let blocks = blocks4
        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)

            // Center luminous vertical liquid spine
            var spine = Path()
            spine.move(to: CGPoint(x: c.x, y: c.y - 54))
            spine.addLine(to: CGPoint(x: c.x, y: c.y + 54))
            ctx.stroke(
                spine,
                with: .linearGradient(
                    Gradient(colors: [.clear, Palette.accentBright, Palette.accent, .clear]),
                    startPoint: CGPoint(x: c.x, y: c.y - 54),
                    endPoint: CGPoint(x: c.x, y: c.y + 54)
                ),
                style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
            )

            // 4 symmetric pairs of clean flat spatial soundwave arcs
            for i in 0..<4 {
                let r = CGFloat(34 + i * 24)
                let v = blocks[i]
                let span = 28.0 + v * 28.0
                let alpha = (isDark ? 0.34 : 0.26) + v * 0.56
                let lineW: CGFloat = 1.6 + CGFloat(v) * 2.2

                for dir in [-1.0, 1.0] {
                    let centerDeg = dir > 0 ? 0.0 : 180.0
                    var arc = Path()
                    arc.addArc(
                        center: c,
                        radius: r,
                        startAngle: .degrees(centerDeg - span),
                        endAngle: .degrees(centerDeg + span),
                        clockwise: false
                    )
                    ctx.stroke(
                        arc,
                        with: .color((i == 0 ? Palette.accentBright : Palette.accent).opacity(alpha)),
                        style: StrokeStyle(lineWidth: lineW, lineCap: .round)
                    )
                }
            }
        }
        .drawingGroup()
    }

    // MARK: 15 · 玻璃音阶 (5 Horizontal Volume-Profile Glass Bars, Zero dB Numbers)
    private var style15GlassLadder: some View {
        let vols = volumeShares
        let mx = max(vols.max() ?? 1, 0.01)
        let tints: [Color] = [Palette.teal, Palette.accentBright, Palette.accent, Palette.amber, Palette.volume]

        return VStack(spacing: 13) {
            ForEach((0..<5).reversed(), id: \.self) { idx in
                let norm = vols[idx] / mx
                let barW = max(56, CGFloat(norm) * 236)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                tints[idx].opacity(isDark ? (0.30 + norm * 0.45) : (0.22 + norm * 0.42)),
                                tints[idx].opacity(isDark ? 0.10 : 0.08)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: barW, height: 22)
                    .glassEffect(.regular, in: .capsule)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                Color.white.opacity(isDark ? 0.30 : 0.88),
                                lineWidth: 0.9
                            )
                    }
            }
        }
    }

    // MARK: 16 · 极光玻璃雾
    private var style16AuroraGlassMist: some View {
        let c1 = deviceShares[0].color
        let c2 = deviceShares.count > 1 ? deviceShares[1].color : Palette.teal

        return ZStack {
            // Soft calibrated dual-tone ambient mist
            Circle()
                .fill(c1.opacity(isDark ? 0.34 : 0.22))
                .frame(width: 160, height: 160)
                .blur(radius: 36)
                .offset(x: -44, y: -18)

            Circle()
                .fill(c2.opacity(isDark ? 0.28 : 0.18))
                .frame(width: 150, height: 150)
                .blur(radius: 36)
                .offset(x: 48, y: 22)

            // Centered pure Liquid Glass floating plaque
            VStack(spacing: 10) {
                Image(systemName: persona.symbol)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(Palette.accent)
                Text(persona.title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .tracking(-0.3)
                    .foregroundStyle(.primary)
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 26)
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
        }
    }

    // MARK: 17 · 悬浮玻璃岛 (Centered iOS 26 Liquid Glass Pill · Total Duration Only)
    private var style17FloatingGlassIsland: some View {
        let hours = normalized24h
        return ZStack {
            // Whisper-quiet 24h background ticks
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let rx = min(size.width * 0.43, 144)
                let ry: CGFloat = 86
                for i in 0..<24 {
                    let a = (Double(i) / 24.0) * (.pi * 2.0) - .pi / 2.0
                    let v = hours[i]
                    let p0 = CGPoint(x: c.x + cos(a) * rx, y: c.y + sin(a) * ry)
                    let p1 = CGPoint(x: c.x + cos(a) * (rx + 6 + v * 10), y: c.y + sin(a) * (ry + 6 + v * 10))
                    var seg = Path()
                    seg.move(to: p0)
                    seg.addLine(to: p1)
                    ctx.stroke(
                        seg,
                        with: .color(Palette.accent.opacity(0.14 + v * 0.45)),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                    )
                }
            }
            .drawingGroup()

            // Sculpted Liquid Glass floating island holding ONLY total duration
            VStack(spacing: 4) {
                compactHeroDuration()
                Text(persona.levelTag)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 20)
            .glassEffect(.regular, in: .capsule)
        }
    }

    // MARK: 18 · 水晶罗盘
    private var style18CrystalCompass: some View {
        let peakAngle = (Double(signature.peakHour) / 24.0) * (.pi * 2.0) - .pi / 2.0

        return Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.42
            let outerRect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)

            // Frosted crystal compass disc
            ctx.fill(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: isDark
                        ? [Color.white.opacity(0.08), Color.white.opacity(0.02)]
                        : [Palette.accent.opacity(0.05), Color.white.opacity(0.65)]
                    ),
                    startPoint: CGPoint(x: c.x - r, y: c.y - r),
                    endPoint: CGPoint(x: c.x + r, y: c.y + r)
                )
            )
            ctx.stroke(
                Path(ellipseIn: outerRect),
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(isDark ? 0.40 : 0.96), Color.black.opacity(0.08)]),
                    startPoint: CGPoint(x: c.x - r, y: c.y - r),
                    endPoint: CGPoint(x: c.x + r, y: c.y + r)
                ),
                lineWidth: 1.1
            )

            // 12 minimal crystal markers
            for i in 0..<12 {
                let a = (Double(i) / 12.0) * (.pi * 2.0) - .pi / 2.0
                let dotR: CGFloat = i % 3 == 0 ? 2.6 : 1.4
                let pt = CGPoint(x: c.x + cos(a) * (r - 14), y: c.y + sin(a) * (r - 14))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pt.x - dotR, y: pt.y - dotR, width: dotR * 2, height: dotR * 2)),
                    with: .color(isDark ? Color.white.opacity(i % 3 == 0 ? 0.55 : 0.22) : Color.black.opacity(i % 3 == 0 ? 0.35 : 0.14))
                )
            }

            // Sleek sapphire glass pointer aimed at peak hour
            let tip = CGPoint(x: c.x + cos(peakAngle) * (r * 0.70), y: c.y + sin(peakAngle) * (r * 0.70))
            let tail = CGPoint(x: c.x - cos(peakAngle) * (r * 0.24), y: c.y - sin(peakAngle) * (r * 0.24))
            var needle = Path()
            needle.move(to: tail)
            needle.addLine(to: tip)
            ctx.stroke(
                needle,
                with: .linearGradient(
                    Gradient(colors: [Palette.accent.opacity(0.25), Palette.accentBright]),
                    startPoint: tail, endPoint: tip
                ),
                style: StrokeStyle(lineWidth: 3.6, lineCap: .round)
            )

            // Luminous tip jewel + glass center hub
            ctx.fill(Path(ellipseIn: CGRect(x: tip.x - 4.5, y: tip.y - 4.5, width: 9, height: 9)), with: .color(Palette.accent))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(isDark ? Color.white : Palette.surface))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(Palette.accent), lineWidth: 2.0)
        }
        .drawingGroup()
    }

    // MARK: 19 · 液态渐变带 (Single Architectural Liquid Glass Spectrum Capsule)
    private var style19LiquidSpectrumBar: some View {
        let shares = deviceShares
        let stops: [Gradient.Stop] = {
            var acc = 0.0
            var result: [Gradient.Stop] = []
            for item in shares {
                result.append(.init(color: item.color.opacity(isDark ? 0.82 : 0.75), location: acc))
                acc = min(1.0, acc + item.share)
                result.append(.init(color: item.color.opacity(isDark ? 0.65 : 0.58), location: acc))
            }
            return result.isEmpty ? [.init(color: Palette.accent, location: 0), .init(color: Palette.accentBright, location: 1)] : result
        }()

        return VStack(spacing: 18) {
            ZStack {
                Capsule(style: .continuous)
                    .fill(LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 54)
                    .blur(radius: 16)
                    .opacity(isDark ? 0.42 : 0.28)
                    .padding(.horizontal, 26)

                Capsule(style: .continuous)
                    .fill(LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 50)
                    .glassEffect(.regular, in: .capsule)
                    .overlay(alignment: .top) {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.60), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 20)
                            .padding(.horizontal, 6)
                            .padding(.top, 2)
                    }
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDark ? 0.55 : 0.95), Color.white.opacity(0.10)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.1
                            )
                    }
                    .padding(.horizontal, 24)
            }

            Text(persona.title)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: 20 · 纯净玻璃印记 (Centered Minimal Liquid Glass Monolith)
    private var style20PureGlassMonolith: some View {
        let blocks = blocks4
        return VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [Palette.accent.opacity(0.24), Palette.accentDeep.opacity(0.08)]
                                : [Palette.accentBright.opacity(0.18), Color.white.opacity(0.75)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 132, height: 132)
                    .glassEffect(.regular, in: .rect(cornerRadius: 34))
                    .overlay {
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(isDark ? 0.52 : 0.98), Palette.accent.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    }
                    .shadow(color: Palette.accent.opacity(isDark ? 0.26 : 0.14), radius: 22, y: 10)

                // Razor-clean 4-bar Resonance liquid acoustic mark driven by your 4 dayparts
                HStack(alignment: .center, spacing: 8) {
                    ForEach(0..<4, id: \.self) { i in
                        let h = max(20, CGFloat(blocks[i]) * 64)
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Palette.accentBright, Palette.accent],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 8, height: h)
                    }
                }
            }

            Text(persona.title)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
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

    private var footerBar: some View {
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
    private func compactHeroDuration() -> some View {
        let seconds = report.seconds
        let totalMinutes = Int(seconds / 60)
        if seconds >= 3600 && !typeSize.isAccessibilitySize {
            let h = totalMinutes / 60
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(h.formatted())
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Text(L10n.tr("unit.hour"))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Palette.muted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        } else {
            Text(duration(seconds))
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }

    // MARK: - Smooth Vector Geometry Helpers

    private func smoothBlobPath(center: CGPoint, baseR: Double, amp: Double, hours: [Double], phase: Double) -> Path {
        let samples = 48
        var pts: [CGPoint] = []
        pts.reserveCapacity(samples)
        for i in 0..<samples {
            let u = Double(i) / Double(samples)
            let a = u * (.pi * 2.0) - .pi / 2.0
            let hPos = u * 24.0
            let h0 = Int(floor(hPos)) % 24
            let h1 = (h0 + 1) % 24
            let blend = hPos - floor(hPos)
            let v = hours[h0] * (1.0 - blend) + hours[h1] * blend
            let r = baseR + amp * (v * 0.72 + sin(a * 3.0 + phase) * 0.22)
            pts.append(CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r))
        }
        var p = Path()
        let last = pts[pts.count - 1], first = pts[0]
        p.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
        for i in 0..<pts.count {
            let cur = pts[i], nxt = pts[(i + 1) % pts.count]
            p.addQuadCurve(to: CGPoint(x: (cur.x + nxt.x) / 2, y: (cur.y + nxt.y) / 2), control: cur)
        }
        p.closeSubpath()
        return p
    }

    private func ribbonPoints(width: CGFloat, midY: CGFloat, amp: CGFloat, hours: [Double], invert: Bool) -> [CGPoint] {
        let steps = 48
        var pts: [CGPoint] = []
        pts.reserveCapacity(steps + 1)
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let x = CGFloat(u) * width
            let env = pow(sin(u * .pi), 1.25)
            let hPos = u * 23.0
            let h0 = Int(floor(hPos))
            let h1 = min(23, h0 + 1)
            let blend = hPos - floor(hPos)
            let v = 0.25 + 0.75 * (hours[h0] * (1.0 - blend) + hours[h1] * blend)
            let wave = sin(u * .pi * 3.0 + (invert ? 0.8 : 0.0)) * 0.45 + 0.55
            let dy = CGFloat(v * wave * env) * amp * (invert ? 1.0 : -1.0)
            pts.append(CGPoint(x: x, y: midY + dy))
        }
        return pts
    }

    private func smoothOpenPath(_ pts: [CGPoint]) -> Path {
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

    private func fluidHillPath(size: CGSize, baseline: CGFloat, amp: CGFloat, hours: [Double], shift: Double) -> Path {
        let steps = 48
        var pts: [CGPoint] = []
        for i in 0...steps {
            let u = Double(i) / Double(steps)
            let x = CGFloat(u) * size.width
            let env = pow(sin(u * .pi), 0.9)
            let hPos = ((u + shift).truncatingRemainder(dividingBy: 1.0)) * 23.0
            let h0 = Int(floor(hPos)) % 24
            let h1 = (h0 + 1) % 24
            let blend = hPos - floor(hPos)
            let v = hours[h0] * (1.0 - blend) + hours[h1] * blend
            let y = baseline - CGFloat(v * env) * amp
            pts.append(CGPoint(x: x, y: y))
        }
        var p = smoothOpenPath(pts)
        p.addLine(to: CGPoint(x: size.width, y: size.height))
        p.addLine(to: CGPoint(x: 0, y: size.height))
        p.closeSubpath()
        return p
    }
}

// MARK: - Settings Live Preview Gallery (Tap Through All 20 Liquid Glass Styles Instantly)

struct HeroStyleGalleryView: View {
    @Binding var selectedRaw: String
    let previewReport: ListeningReport
    let previewSignature: ListeningSignature
    let previewPersona: AcousticPersona
    let previewDevices: [DeviceListeningTotal]
    let duration: (Double) -> String

    private var selected: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: selectedRaw) ?? .liquidDroplet
    }

    private var totalDevicesSeconds: Double {
        max(previewDevices.reduce(0) { $0 + $1.seconds }, 1)
    }

    private func stepStyle(_ delta: Int) {
        let all = LiquidHeroStyle.allCases
        guard let idx = all.firstIndex(of: selected) else { return }
        let next = all[(idx + delta + all.count) % all.count]
        TactileEngine.shared.faderDetent()
        withAnimation(.snappy(duration: 0.25)) {
            selectedRaw = next.rawValue
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                // Live Full-Size Preview Card right at the top
                VStack(spacing: 12) {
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

                    // Quick 1-thumb prev / next stepper bar
                    HStack(spacing: 12) {
                        Button { stepStyle(-1) } label: {
                            Image(systemName: "chevron.left")
                                .font(.subheadline.weight(.bold))
                                .frame(width: 40, height: 34)
                                .glassEffect(.regular.interactive(), in: .capsule)
                        }
                        .buttonStyle(.plain)

                        VStack(spacing: 2) {
                            Text(selected.numberedTitle)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                            Text(selected.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)

                        Button { stepStyle(1) } label: {
                            Image(systemName: "chevron.right")
                                .font(.subheadline.weight(.bold))
                                .frame(width: 40, height: 34)
                                .glassEffect(.regular.interactive(), in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)

                // All 20 Styles Grouped into 4 Families
                ForEach(LiquidHeroFamily.allCases) { family in
                    let items = LiquidHeroStyle.allCases.filter { $0.family == family }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(family.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 22)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(items) { item in
                                let isChosen = item == selected
                                Button {
                                    TactileEngine.shared.faderDetent(accent: true)
                                    withAnimation(.snappy(duration: 0.22)) {
                                        selectedRaw = item.rawValue
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(item.code)
                                                .font(.caption2.weight(.bold))
                                                .monospacedDigit()
                                                .foregroundStyle(isChosen ? Palette.accent : Palette.subtleInk)
                                            Spacer()
                                            if isChosen {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.caption.weight(.bold))
                                                    .foregroundStyle(Palette.accent)
                                            }
                                        }
                                        Text(item.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(item.subtitle)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(
                                                isChosen ? Palette.accent : Palette.hairline,
                                                lineWidth: isChosen ? 1.5 : 0.75
                                            )
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("hero-style-option-\(item.code)")
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .background(Palette.canvas)
        .navigationTitle("总览主卡样式")
        .navigationBarTitleDisplayMode(.inline)
    }
}
