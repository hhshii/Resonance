import SwiftUI

// MARK: - Static Flat & Liquid-Glass-Harmonized Vinyl Record Hero Card ("All Headphones")
// Clean, zero-motion geometric vinyl emblem whose grooves and center ring quietly encode
// your 24-hour listening rhythm and multi-headphone mix without duplicating any numbers below.

struct AllHeadphonesVinylHeroCard: View {
    let report: ListeningReport
    let signature: ListeningSignature
    let persona: AcousticPersona
    let devices: [DeviceListeningTotal]
    let totalDevicesSeconds: Double
    let isActiveSlide: Bool
    let duration: (Double) -> String
    let onOpenHourly: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var normalized24h: [Double] {
        let ceiling = max(signature.hours.max() ?? 0, 1)
        if signature.total <= 0 {
            return (0..<24).map { i in 0.25 + 0.15 * sin(Double(i) * .pi / 6.0) }
        }
        return signature.hours.map { max(0.08, $0 / ceiling) }
    }

    private var deviceShares: [(share: Double, color: Color)] {
        let top = Array(devices.prefix(4))
        guard !top.isEmpty else {
            return [(1.0, Palette.accent)]
        }
        let denom = max(top.reduce(0) { $0 + $1.seconds }, 1)
        return top.enumerated().map { idx, item in
            (max(0.04, item.seconds / denom), stageAccent(for: idx))
        }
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
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let spotlight = Palette.stageSpotlight(for: nil, scheme: scheme)
        let isDark = scheme == .dark

        ZStack(alignment: .top) {
            RadialGradient(
                colors: spotlight.map { $0.opacity(0.55) },
                center: UnitPoint(x: 0.5, y: 0.28),
                startRadius: 12,
                endRadius: 235
            )
            .clipShape(shape)

            VStack(spacing: 0) {
                // Header: All Headphones + Liquid Glass interactive persona capsule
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

                Spacer(minLength: 8)

                // Flat Liquid-Glass Static Vinyl Centerpiece (tap opens 24h breakdown)
                FlatGlassVinylEmblem(
                    hours: normalized24h,
                    deviceShares: deviceShares,
                    peakHour: signature.peakHour,
                    isDark: isDark
                )
                .frame(maxWidth: .infinity)
                .frame(height: 238)
                .contentShape(Rectangle())
                .onTapGesture {
                    TactileEngine.shared.faderDetent()
                    onOpenHourly()
                }

                Spacer(minLength: 8)

                // Zero-number calm footer: acoustic tone tag + minimal headphone color dots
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
            .padding(20)
            .frame(minHeight: 378)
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

// MARK: - Flat Minimalist Liquid-Glass Vinyl Emblem (Zero Motion, Crisp Vector Geometry)

private struct FlatGlassVinylEmblem: View {
    let hours: [Double]
    let deviceShares: [(share: Double, color: Color)]
    let peakHour: Int
    let isDark: Bool

    var body: some View {
        ZStack {
            // Subtle flat frosted glass platter halo + crisp flat vinyl disc + minimal geometric tonearm
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2 - 14, y: size.height / 2)
                let outerGlassR = min(size.width, size.height) * 0.455
                let discR = outerGlassR * 0.905
                let outerRect = CGRect(x: center.x - outerGlassR, y: center.y - outerGlassR, width: outerGlassR * 2, height: outerGlassR * 2)
                let discRect = CGRect(x: center.x - discR, y: center.y - discR, width: discR * 2, height: discR * 2)

                // 1. Flat frosted-glass translucent platter ring (Liquid Glass aesthetic, zero heavy drop shadows)
                ctx.fill(
                    Path(ellipseIn: outerRect),
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color.white.opacity(0.09), Color.white.opacity(0.03)]
                            : [Palette.accent.opacity(0.07), Color.black.opacity(0.03)]
                        ),
                        startPoint: CGPoint(x: center.x - outerGlassR, y: center.y - outerGlassR),
                        endPoint: CGPoint(x: center.x + outerGlassR, y: center.y + outerGlassR)
                    )
                )
                ctx.stroke(
                    Path(ellipseIn: outerRect.insetBy(dx: 0.6, dy: 0.6)),
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color.white.opacity(0.28), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.08)]
                        ),
                        startPoint: CGPoint(x: center.x - outerGlassR, y: center.y - outerGlassR),
                        endPoint: CGPoint(x: center.x + outerGlassR, y: center.y + outerGlassR)
                    ),
                    lineWidth: 1.0
                )

                // 2. Crisp flat matte-glass vinyl body (restrained obsidian-slate, harmonized with Light & Dark modes)
                ctx.fill(
                    Path(ellipseIn: discRect),
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color(red: 0.135, green: 0.155, blue: 0.210), Color(red: 0.085, green: 0.098, blue: 0.135)]
                            : [Color(red: 0.145, green: 0.165, blue: 0.220), Color(red: 0.095, green: 0.110, blue: 0.155)]
                        ),
                        startPoint: CGPoint(x: center.x - discR, y: center.y - discR),
                        endPoint: CGPoint(x: center.x + discR, y: center.y + discR)
                    )
                )

                // Subtle flat diagonal glass light-sweep across the disc
                ctx.fill(
                    Path(ellipseIn: discRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(0.11), location: 0.0),
                            .init(color: Color.white.opacity(0.02), location: 0.42),
                            .init(color: Color.clear, location: 0.55),
                            .init(color: Palette.accentBright.opacity(0.08), location: 1.0)
                        ]),
                        startPoint: CGPoint(x: center.x - discR, y: center.y - discR),
                        endPoint: CGPoint(x: center.x + discR, y: center.y + discR)
                    )
                )

                // 3. Minimal flat concentric grooves quietly modulated by your 24h rhythm
                let grooveCount = 8
                let innerR = discR * 0.45
                let outerR = discR * 0.90
                let step = (outerR - innerR) / CGFloat(grooveCount - 1)

                for i in 0..<grooveCount {
                    let r = innerR + CGFloat(i) * step
                    let hIdx = Int((Double(i) / Double(grooveCount)) * 24.0) % 24
                    let strength = hours.indices.contains(hIdx) ? hours[hIdx] : 0.35

                    let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(
                        Path(ellipseIn: rect),
                        with: .color(Color.white.opacity(0.065 + strength * 0.06)),
                        lineWidth: 0.85
                    )

                    // Quiet luminous accent arc reflecting peak listening intensity
                    if strength > 0.42 {
                        let startA = -Double.pi * 0.72 + Double(i) * 0.24
                        let span = 0.42 + strength * 0.65
                        var arc = Path()
                        arc.addArc(
                            center: center,
                            radius: r,
                            startAngle: .radians(startA),
                            endAngle: .radians(startA + span),
                            clockwise: false
                        )
                        ctx.stroke(
                            arc,
                            with: .color((i % 3 == 0 ? Palette.accentBright : Color.white).opacity(0.18 + strength * 0.22)),
                            style: StrokeStyle(lineWidth: 1.15, lineCap: .round)
                        )
                    }
                }

                // Crisp specular glass border on the vinyl edge
                ctx.stroke(
                    Path(ellipseIn: discRect.insetBy(dx: 0.5, dy: 0.5)),
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.05), Palette.accentBright.opacity(0.22)]),
                        startPoint: CGPoint(x: center.x - discR, y: center.y - discR),
                        endPoint: CGPoint(x: center.x + discR, y: center.y + discR)
                    ),
                    lineWidth: 1.0
                )

                // 4. Flat frosted center hub with segmented headphone proportion ring
                let labelR = discR * 0.35
                let labelRect = CGRect(x: center.x - labelR, y: center.y - labelR, width: labelR * 2, height: labelR * 2)
                ctx.fill(
                    Path(ellipseIn: labelRect),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.07)
                        ]),
                        startPoint: CGPoint(x: center.x - labelR, y: center.y - labelR),
                        endPoint: CGPoint(x: center.x + labelR, y: center.y + labelR)
                    )
                )
                ctx.stroke(
                    Path(ellipseIn: labelRect),
                    with: .color(Color.white.opacity(0.24)),
                    lineWidth: 0.8
                )

                var arcCursor = -Double.pi / 2.0
                let ringR = labelR * 0.72
                for item in deviceShares {
                    let gap = deviceShares.count > 1 ? 0.16 : 0.0
                    let span = max(0.26, item.share * (.pi * 2.0) - gap)
                    var seg = Path()
                    seg.addArc(
                        center: center,
                        radius: ringR,
                        startAngle: .radians(arcCursor),
                        endAngle: .radians(arcCursor + span),
                        clockwise: false
                    )
                    ctx.stroke(
                        seg,
                        with: .color(item.color),
                        style: StrokeStyle(lineWidth: 3.8, lineCap: .round)
                    )
                    arcCursor += span + gap
                }

                // Minimalist flat center spindle hole
                let spindleR: CGFloat = 5.8
                ctx.fill(
                    Path(ellipseIn: CGRect(x: center.x - spindleR, y: center.y - spindleR, width: spindleR * 2, height: spindleR * 2)),
                    with: .color(isDark ? Palette.surface : Color.white.opacity(0.92))
                )

                // 5. Minimal flat geometric Liquid-Glass tonearm resting cleanly on the vinyl
                let pivot = CGPoint(x: center.x + outerGlassR + 18, y: center.y - outerGlassR * 0.62)
                let pivotOuterR: CGFloat = 15
                let pivotInnerR: CGFloat = 6

                // Translucent glass pivot base
                let pivotRect = CGRect(x: pivot.x - pivotOuterR, y: pivot.y - pivotOuterR, width: pivotOuterR * 2, height: pivotOuterR * 2)
                ctx.fill(
                    Path(ellipseIn: pivotRect),
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color.white.opacity(0.16), Color.white.opacity(0.06)]
                            : [Color.white.opacity(0.95), Color(red: 0.88, green: 0.90, blue: 0.95)]
                        ),
                        startPoint: CGPoint(x: pivotRect.minX, y: pivotRect.minY),
                        endPoint: CGPoint(x: pivotRect.maxX, y: pivotRect.maxY)
                    )
                )
                ctx.stroke(
                    Path(ellipseIn: pivotRect),
                    with: .color(isDark ? Color.white.opacity(0.24) : Color.black.opacity(0.08)),
                    lineWidth: 0.9
                )

                // Sleek flat single-stroke geometric tonearm
                let elbow = CGPoint(x: pivot.x - 16, y: pivot.y + 68)
                let control = CGPoint(x: pivot.x - 26, y: pivot.y + 104)
                let tip = CGPoint(x: center.x + discR * 0.56, y: center.y + discR * 0.56)

                var arm = Path()
                arm.move(to: pivot)
                arm.addLine(to: elbow)
                arm.addQuadCurve(to: tip, control: control)

                ctx.stroke(
                    arm,
                    with: .linearGradient(
                        Gradient(colors: isDark
                            ? [Color.white.opacity(0.78), Color.white.opacity(0.46)]
                            : [Color(red: 0.42, green: 0.46, blue: 0.54), Color(red: 0.62, green: 0.66, blue: 0.74)]
                        ),
                        startPoint: pivot,
                        endPoint: tip
                    ),
                    style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round)
                )

                // Clean pivot center jewel dot
                ctx.fill(
                    Path(ellipseIn: CGRect(x: pivot.x - pivotInnerR, y: pivot.y - pivotInnerR, width: pivotInnerR * 2, height: pivotInnerR * 2)),
                    with: .color(isDark ? Color.white.opacity(0.85) : Palette.accent)
                )

                // Crisp minimalist flat stylus pill aligned tangentially with the arm tip
                let stylusAngle = atan2(control.x - tip.x, tip.y - control.y)
                var stylusCtx = ctx
                stylusCtx.translateBy(x: tip.x, y: tip.y)
                stylusCtx.rotate(by: .radians(stylusAngle))
                let stylusRect = CGRect(x: -4.5, y: -8, width: 9, height: 16)
                stylusCtx.fill(
                    Path(roundedRect: stylusRect, cornerRadius: 3.5),
                    with: .color(Palette.accent)
                )
                stylusCtx.stroke(
                    Path(roundedRect: stylusRect, cornerRadius: 3.5),
                    with: .color(Color.white.opacity(0.45)),
                    lineWidth: 0.7
                )
            }
            .drawingGroup()
        }
        .accessibilityHidden(true)
    }
}
