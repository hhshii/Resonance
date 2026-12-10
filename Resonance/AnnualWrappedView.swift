import Photos
import SwiftUI
import UIKit

// MARK: - Seasonal Entry Banner (OverviewStage)

struct AnnualWrappedBannerCard: View {
    let year: Int
    let totalSeconds: Double
    let activeDays: Int
    let onOpen: () -> Void
    var onDismiss: (() -> Void)? = nil

    @Environment(\.appThemeColor) private var themeColor
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showDismissConfirm = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button {
                TactileEngine.shared.faderDetent(accent: true)
                onOpen()
            } label: {
                ZStack(alignment: .trailing) {
                    LinearGradient(colors: [themeColor.wrappedCanvasColors[0], themeColor.accentDeep.opacity(0.86)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(colors: [themeColor.accentBright.opacity(0.42), .clear],
                                   center: .topLeading, startRadius: 6, endRadius: 220)
                    WrappedWatermarkCrest().foregroundStyle(themeColor.accentBright.opacity(0.20))
                        .frame(width: 118, height: 118).offset(x: 24, y: 18).accessibilityHidden(true)

                    HStack(alignment: .bottom, spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles").font(.caption2.weight(.bold)).foregroundStyle(themeColor.accentBright)
                                Text(L10n.fmt("wrapped.banner.badge_fmt", String(year)))
                                    .font(.caption2.weight(.bold)).tracking(0.6).foregroundStyle(themeColor.accentBright)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .padding(.trailing, onDismiss == nil ? 0 : 28)
                            Text(L10n.fmt("wrapped.banner.title_fmt", String(year)))
                                .font(.title3.weight(.bold)).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.74)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.trailing, onDismiss == nil ? 0 : 28)
                            Text(L10n.fmt("wrapped.banner.sub_fmt", L10n.compactCenterDuration(totalSeconds), L10n.days(activeDays)))
                                .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(.white.opacity(0.74))
                                .lineLimit(2).minimumScaleFactor(0.72)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        HStack(spacing: 5) {
                            Text(L10n.tr("wrapped.banner.cta")).font(.caption.weight(.bold)).lineLimit(1)
                            Image(systemName: "arrow.up.right").font(.caption2.weight(.bold)).flipsForRightToLeftLayoutDirection(true)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(themeColor.onAccentInk(scheme: .dark))
                        .padding(.horizontal, 13).padding(.vertical, 8)
                        .background(Capsule(style: .continuous).fill(themeColor.accentBright))
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                }
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(themeColor.accentBright.opacity(scheme == .dark ? 0.34 : 0.42), lineWidth: 1))
                .shadow(color: themeColor.accentDeep.opacity(scheme == .dark ? 0.32 : 0.22), radius: 14, y: 6)
            }
            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.98))
            .accessibilityIdentifier("annual-wrapped-2026-banner")

            if onDismiss != nil {
                Button {
                    TactileEngine.shared.faderDetent()
                    showDismissConfirm = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.76))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
                .padding(.trailing, 4)
                .accessibilityLabel(L10n.tr("wrapped.banner.dismiss_a11y"))
                .accessibilityIdentifier("annual-wrapped-2026-dismiss")
            }
        }
        .alert(L10n.tr("wrapped.banner.dismiss_title"), isPresented: $showDismissConfirm) {
            Button(L10n.tr("wrapped.banner.dismiss_confirm"), role: .destructive) {
                TactileEngine.shared.faderDetent()
                onDismiss?()
            }
            Button(L10n.tr("common.cancel"), role: .cancel) {}
        } message: {
            Text(L10n.fmt("wrapped.banner.dismiss_msg_fmt", String(year)))
        }
    }
}

// MARK: - Full-Screen 10-Chapter Wrapped Experience

private struct WrappedPalette {
    let theme: AppThemeColor
    let scheme: ColorScheme = .dark
    var bright: Color { theme.accentBright }
    var mid: Color { theme.accent }
    var deep: Color { theme.accentDeep }
    var onAccent: Color { theme.onAccentInk(scheme: scheme) }
    var primary: Color { Color(red: 0.969, green: 0.973, blue: 0.988) }
    var secondary: Color { primary.opacity(0.66) }
    var fill: Color { Color.white.opacity(0.082) }
    var border: Color { bright.opacity(0.20) }
}

struct AnnualWrappedView: View {
    let wrapped: AnnualWrappedReport

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appThemeColor) private var selectedTheme
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var hasStarted = false
    @State private var currentIndex = 0
    @State private var isAutoPlaying = false
    @State private var segmentProgress: Double = 0
    @State private var chapterRevealToken = 0
    @State private var chapterRevealLeadDelay: Double = 0.06
    @State private var activeWipe: WrappedActiveWipe?
    @State private var wipeSequenceID = 0
    @State private var isTransitioning = false
    @State private var wipeTask: Task<Void, Never>?
    @State private var exportImage: UIImage?
    @State private var exportKey = ""
    @State private var saveFeedback: SaveState = .idle
    @State private var showPhotoPermissionAlert = false

    private enum SaveState: Equatable { case idle, saving, saved }

    private var pal: WrappedPalette { WrappedPalette(theme: selectedTheme) }
    private var chapters: [AnnualWrappedChapter] {
        let story = wrapped.chapters.filter { $0 != .intro }
        return story.isEmpty ? [.total] : story
    }
    private var currentChapter: AnnualWrappedChapter {
        guard hasStarted else { return .intro }
        return chapters.indices.contains(currentIndex) ? chapters[currentIndex] : (chapters.first ?? .total)
    }
    private var stageMotionIndex: Int { hasStarted ? currentIndex + 1 : 0 }
    private var currentExportKey: String { "\(selectedTheme.rawValue)-\(locale.identifier)-\(wrapped.year)" }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                WrappedBackdrop(theme: selectedTheme, stageSize: geo.size, motionIndex: stageMotionIndex, reduceMotion: reduceMotion)

                if wrapped.hasData {
                    let stage = Group { if hasStarted { chapterContent(for: currentChapter) } else { introChapter } }
                        .id("\(hasStarted ? currentChapter.id : "cover")-\(chapterRevealToken)")
                        .frame(maxWidth: 480)
                        .padding(.horizontal, 24).padding(.top, hasStarted ? 92 : 76).padding(.bottom, 36)
                    ViewThatFits(in: .vertical) {
                        stage.frame(maxHeight: .infinity)
                        ScrollView(showsIndicators: false) { stage.frame(maxWidth: .infinity) }
                    }
                } else {
                    emptyFallbackStage
                }

                if let wipe = activeWipe {
                    WrappedTimelineWipeOverlay(wipe: wipe, cDeep: pal.deep, cMid: pal.mid, cBright: pal.bright)
                        .id(wipe.id).ignoresSafeArea().allowsHitTesting(false)
                }

                VStack(spacing: 0) { topChrome.padding(.horizontal, 16).padding(.top, 10); Spacer(minLength: 0) }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 36).onEnded { value in
                    guard wrapped.hasData, hasStarted else { return }
                    let dx = value.translation.width, dy = value.translation.height
                    if abs(dy) > abs(dx) {
                        if dy < -36 { handleManualStep(1) } else if dy > 36 { handleManualStep(-1) }
                    } else {
                        let signedDX = layoutDirection == .rightToLeft ? -dx : dx
                        if signedDX < -36 { handleManualStep(1) } else if signedDX > 36 { handleManualStep(-1) }
                    }
                }
            )
        }
        .environment(\.colorScheme, pal.scheme).preferredColorScheme(pal.scheme)
        .onAppear { TactileEngine.shared.prepare(); syncExportIfNeeded() }
        .onDisappear { wipeTask?.cancel() }
        .onChange(of: hasStarted) { _, _ in syncExportIfNeeded() }
        .onChange(of: currentIndex) { _, _ in syncExportIfNeeded() }
        .task(id: "\(hasStarted)-\(currentIndex)-\(isAutoPlaying)-\(isTransitioning)") { await runAutoPlayLoop() }
        .alert(L10n.tr("poster.photo_denied_title"), isPresented: $showPhotoPermissionAlert) {
            Button(L10n.tr("poster.photo_open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button(L10n.tr("common.done"), role: .cancel) {}
        } message: { Text(L10n.tr("poster.photo_denied_msg")) }
    }

    private func syncExportIfNeeded() { if hasStarted && currentChapter == .persona { renderExportImageIfNeeded() } }

    private var emptyFallbackStage: some View {
        VStack(spacing: 16) {
            Image(systemName: "headphones").font(.system(size: 40, weight: .semibold)).foregroundStyle(pal.bright)
            Text(L10n.tr("empty.title")).font(.title3.weight(.bold)).foregroundStyle(pal.primary).multilineTextAlignment(.center)
            Button(L10n.tr("common.done")) { dismiss() }
                .font(.subheadline.weight(.bold)).foregroundStyle(pal.onAccent)
                .padding(.horizontal, 24).frame(height: 44).background(Capsule(style: .continuous).fill(pal.bright))
        }
        .padding(28).wrappedCard(cornerRadius: 24, pal: pal).padding(.horizontal, 28)
    }

    // MARK: - Top Chrome & Playback Engine

    private var topChrome: some View {
        VStack(spacing: 12) {
            if wrapped.hasData && hasStarted {
                HStack(spacing: 4) {
                    ForEach(Array(chapters.enumerated()), id: \.element.id) { idx, _ in
                        Button { stopAutoPlayForManualAction(); jumpTo(idx, animated: true) } label: {
                            GeometryReader { segGeo in
                                let fillRatio = idx < currentIndex ? 1.0 : (idx == currentIndex ? segmentProgress : 0.0)
                                Capsule(style: .continuous).fill(pal.primary.opacity(0.22))
                                    .overlay(alignment: .leading) {
                                        Capsule(style: .continuous).fill(pal.primary).frame(width: max(0, segGeo.size.width * fillRatio))
                                    }
                            }
                            .frame(height: 3.5).padding(.vertical, 6).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(pal.bright)
                    Image(systemName: "waveform").font(.caption2.weight(.bold)).foregroundStyle(pal.onAccent)
                }.frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.tr("app.title")).font(.caption.weight(.bold)).foregroundStyle(pal.primary).lineLimit(1)
                    Text(L10n.fmt("wrapped.header.sub_fmt", String(wrapped.year))).font(.caption2.weight(.medium)).foregroundStyle(pal.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)

                if wrapped.hasData && hasStarted {
                    chromeCircleButton(icon: isAutoPlaying ? "pause.fill" : "play.fill",
                                       label: L10n.tr(isAutoPlaying ? "wrapped.control.pause" : "wrapped.control.play")) {
                        if isAutoPlaying { isAutoPlaying = false }
                        else { if currentIndex >= chapters.count - 1 { jumpTo(0, animated: true) }; isAutoPlaying = true }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.84)))
                }
                chromeCircleButton(icon: "xmark", label: L10n.tr("common.done")) { dismiss() }
            }
        }
        .animation(reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.46), value: hasStarted)
    }

    private func chromeCircleButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button { TactileEngine.shared.faderDetent(); action() } label: {
            Image(systemName: icon).font(.caption.weight(.bold)).foregroundStyle(pal.primary)
                .frame(width: 32, height: 32).background(Circle().fill(pal.fill)).overlay(Circle().strokeBorder(pal.border, lineWidth: 1))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    private func triggerWipe(kind: WrappedWipeKind, accentHaptic: Bool, onMidpoint: @escaping @MainActor () -> Void) {
        wipeTask?.cancel()
        TactileEngine.shared.faderDetent(accent: accentHaptic)
        if reduceMotion {
            activeWipe = nil; isTransitioning = false; chapterRevealLeadDelay = 0; onMidpoint(); chapterRevealToken += 1
            return
        }
        wipeSequenceID += 1; isTransitioning = true
        activeWipe = WrappedActiveWipe(id: wipeSequenceID, kind: kind, startDate: Date(), duration: 0.74)
        wipeTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(340))
            guard !Task.isCancelled else { return }
            chapterRevealLeadDelay = 0.14; onMidpoint(); chapterRevealToken += 1
            try? await Task.sleep(for: .milliseconds(440))
            guard !Task.isCancelled else { return }
            activeWipe = nil; isTransitioning = false
        }
    }

    private func startWrappedJourney() {
        guard wrapped.hasData, !hasStarted, !isTransitioning else { return }
        triggerWipe(kind: .dualArcWave, accentHaptic: true) {
            withAnimation(reduceMotion ? nil : .timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.46)) {
                hasStarted = true
            }
            currentIndex = 0; isAutoPlaying = true; segmentProgress = 0
        }
    }

    private func stopAutoPlayForManualAction() { if isAutoPlaying { isAutoPlaying = false; segmentProgress = 1.0 } }

    private func handleManualStep(_ delta: Int) {
        guard hasStarted else { return }
        stopAutoPlayForManualAction()
        let next = currentIndex + delta
        if chapters.indices.contains(next) { jumpTo(next, animated: true) }
    }

    private func runAutoPlayLoop() async {
        guard wrapped.hasData, hasStarted, isAutoPlaying, !isTransitioning else { return }
        let startP = segmentProgress >= 0.99 ? 0.0 : segmentProgress
        segmentProgress = startP
        let remaining = max(0.2, currentChapter.autoPlayDuration * (1.0 - startP))
        let t0 = ContinuousClock.now
        while !Task.isCancelled && hasStarted && isAutoPlaying && !isTransitioning {
            let e = t0.duration(to: .now)
            let secs = Double(e.components.seconds) + Double(e.components.attoseconds) / 1e18
            segmentProgress = min(1.0, startP + (secs / remaining) * (1.0 - startP))
            if segmentProgress >= 1.0 {
                if currentIndex < chapters.count - 1 { jumpTo(currentIndex + 1, animated: true) } else { isAutoPlaying = false }
                return
            }
            try? await Task.sleep(for: .seconds(1.0 / 30.0))
        }
    }

    private func jumpTo(_ targetIndex: Int, animated: Bool) {
        guard chapters.indices.contains(targetIndex) else { return }
        if targetIndex == currentIndex && animated {
            chapterRevealLeadDelay = 0.04; chapterRevealToken += 1; segmentProgress = isAutoPlaying ? 0 : 1; return
        }
        if !animated {
            wipeTask?.cancel(); activeWipe = nil; isTransitioning = false; chapterRevealLeadDelay = 0
            currentIndex = targetIndex; segmentProgress = isAutoPlaying ? 0 : 1; chapterRevealToken += 1; return
        }
        let wipeIdx = (targetIndex > currentIndex ? currentIndex : targetIndex) + 1
        let kind = WrappedWipeKind.allCases[wipeIdx % WrappedWipeKind.allCases.count]
        triggerWipe(kind: kind, accentHaptic: targetIndex == chapters.count - 1) {
            currentIndex = targetIndex; segmentProgress = isAutoPlaying ? 0 : 1
        }
    }

    // MARK: - Opening Cover + 9 Story Chapters

    @ViewBuilder
    private func chapterContent(for chapter: AnnualWrappedChapter) -> some View {
        switch chapter {
        case .intro: introChapter
        case .total: totalChapter
        case .monthly: monthlyChapter
        case .weeklyRhythm: weeklyRhythmChapter
        case .peakDay: peakDayChapter
        case .streak: streakChapter
        case .circadian: circadianChapter
        case .volumeTexture: volumeTextureChapter
        case .headphones: headphonesChapter
        case .persona: personaFinaleChapter
        }
    }

    private func eyebrowText(_ text: String, rotY: Double = -8) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(pal.secondary)
            .wrapped3DCamera(delay: chapterRevealLeadDelay, duration: 0.72, rotX: 16, rotY: rotY, scale: 0.94, offsetY: 14, reduceMotion: reduceMotion)
    }

    private var introChapter: some View {
        let lead = chapterRevealLeadDelay
        return VStack(spacing: 24) {
            WrappedHeatmapMatrix(levels: Array(wrapped.heatmapLevels.prefix(104)), columns: 26,
                                 theme: selectedTheme, scheme: pal.scheme, animated: !reduceMotion, revealDelay: lead + 0.14)
                .padding(12).wrappedCard(cornerRadius: 18, pal: pal)
                .wrapped3DCamera(delay: lead, duration: 1.02, rotX: 30, rotY: -14, scale: 0.84, offsetY: 28, perspective: 0.52, reduceMotion: reduceMotion)

            VStack(spacing: 10) {
                Text(L10n.fmt("wrapped.intro.kicker_fmt", String(wrapped.year)))
                    .font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(pal.bright).lineLimit(1).minimumScaleFactor(0.75)
                    .wrapped3DCamera(delay: lead + 0.12, duration: 0.78, rotX: 18, rotY: 6, scale: 0.92, offsetY: 16, reduceMotion: reduceMotion)

                Text(L10n.fmt("wrapped.intro.title_fmt", String(wrapped.year)))
                    .font(.system(size: 46, weight: .black, design: .rounded)).tracking(-1.2)
                    .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.62)
                    .foregroundStyle(LinearGradient(colors: [pal.primary, pal.bright], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .wrapped3DCamera(delay: lead + 0.20, duration: 0.96, rotX: 22, rotY: -8, scale: 0.80, offsetY: 22, perspective: 0.48, reduceMotion: reduceMotion)
            }

            Text(L10n.intervalYMAbbrD(wrapped.startDate, wrapped.endDate))
                .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(pal.primary.opacity(0.84))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule(style: .continuous).fill(pal.fill)).overlay(Capsule(style: .continuous).strokeBorder(pal.border, lineWidth: 1))
                .wrapped3DCamera(delay: lead + 0.30, duration: 0.76, rotX: 20, rotY: 0, scale: 0.90, offsetY: 16, reduceMotion: reduceMotion)

            Button { startWrappedJourney() } label: {
                HStack(spacing: 10) {
                    Text(L10n.tr("wrapped.intro.start_cta")).font(.headline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
                    Image(systemName: "play.fill").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(pal.onAccent).padding(.horizontal, 30).frame(height: 54)
                .background(Capsule(style: .continuous).fill(pal.bright).shadow(color: pal.bright.opacity(0.46), radius: 22, y: 8))
            }
            .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.96)).padding(.top, 8)
            .wrapped3DCamera(delay: lead + 0.38, duration: 0.86, rotX: 26, rotY: 0, scale: 0.82, offsetY: 22, perspective: 0.50, reduceMotion: reduceMotion)
            .accessibilityIdentifier("annual-wrapped-start-button")
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func durationHero(
        seconds: Double, heroSize: CGFloat, subSize: CGFloat, fallbackSize: CGFloat,
        rotX: Double, rotY: Double, startScale: CGFloat, subScale: CGFloat, countDur: Double
    ) -> some View {
        let lead = chapterRevealLeadDelay
        let totalMinutes = L10n.ceilingMinutes(for: seconds)
        let hours = totalMinutes / 60, mins = totalMinutes % 60
        VStack(alignment: .leading, spacing: 2) {
            if hours >= 2 && mins > 0 {
                WrappedCountUpText(mode: .int(hours), delay: lead + 0.14, duration: countDur, reduceMotion: reduceMotion)
                    .font(.system(size: heroSize, weight: .black, design: .rounded)).tracking(-2.0)
                    .lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(pal.bright)
                    .wrapped3DCamera(delay: lead + 0.08, duration: 0.95, rotX: rotX, rotY: rotY, scale: startScale, offsetY: 20, perspective: 0.46, reduceMotion: reduceMotion)
                Text(L10n.fmt("wrapped.total.hours_mins_fmt", mins))
                    .font(.system(size: subSize, weight: .heavy, design: .rounded)).tracking(-0.6).monospacedDigit()
                    .foregroundStyle(pal.primary).lineLimit(2).minimumScaleFactor(0.72)
                    .wrapped3DCamera(delay: lead + 0.18, duration: 0.85, rotX: rotX - 4, rotY: rotY * 0.65, scale: subScale, offsetY: 16, perspective: 0.50, reduceMotion: reduceMotion)
            } else {
                Text(L10n.duration(seconds))
                    .font(.system(size: fallbackSize, weight: .black, design: .rounded)).tracking(-1.2).monospacedDigit()
                    .lineLimit(2).minimumScaleFactor(0.55).foregroundStyle(pal.bright)
                    .wrapped3DCamera(delay: lead + 0.08, duration: 0.95, rotX: rotX, rotY: rotY, scale: startScale, offsetY: 20, perspective: 0.46, reduceMotion: reduceMotion)
            }
        }
    }

    private var totalChapter: some View {
        let lead = chapterRevealLeadDelay
        return VStack(alignment: .leading, spacing: 14) {
            eyebrowText(L10n.tr("wrapped.total.eyebrow"), rotY: -6)
            durationHero(seconds: wrapped.totalSeconds, heroSize: 68, subSize: 30, fallbackSize: 48,
                         rotX: 24, rotY: -12, startScale: 0.80, subScale: 0.90, countDur: 0.72)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ForEach([1, 3, 5, 7, 9, 11, 12], id: \.self) { m in
                        Text(L10n.monthNumber(m, year: wrapped.year, calendar: calendar)).font(.system(size: 9, weight: .semibold)).foregroundStyle(pal.secondary)
                        if m != 12 { Spacer(minLength: 0) }
                    }
                }
                WrappedHeatmapMatrix(levels: wrapped.heatmapLevels, columns: 26, theme: selectedTheme, scheme: pal.scheme, animated: !reduceMotion, revealDelay: lead + 0.24)
            }
            .padding(14).wrappedCard(cornerRadius: 18, pal: pal)
            .wrapped3DCamera(delay: lead + 0.22, duration: 1.12, rotX: 40, rotY: -14, scale: 0.84, offsetY: 32, perspective: 0.48, reduceMotion: reduceMotion)

            Text(L10n.fmt("wrapped.total.footnote_fmt", L10n.days(wrapped.activeDays),
                          L10n.sharePercent(wrapped.activeDayRatio, maxFractionDigits: 0), wrapped.equivalentAlbums.formatted()))
                .font(.subheadline.weight(.medium)).foregroundStyle(pal.secondary).fixedSize(horizontal: false, vertical: true)
                .wrapped3DCamera(delay: lead + 0.36, duration: 0.78, rotX: 16, rotY: 0, scale: 0.94, offsetY: 16, reduceMotion: reduceMotion)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rhythmBarChapter<Badge: View>(
        eyebrow: String, title: String, detail: String, ratios: [Double], labels: [String], highlightIndex: Int,
        rotSign: Double, barHeight: CGFloat, @ViewBuilder badge: () -> Badge
    ) -> some View {
        let lead = chapterRevealLeadDelay
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                eyebrowText(eyebrow, rotY: 10 * rotSign)
                Text(title).font(.system(size: 38, weight: .black, design: .rounded)).tracking(-0.9).foregroundStyle(pal.primary)
                    .lineLimit(3).minimumScaleFactor(0.70).fixedSize(horizontal: false, vertical: true)
                    .wrapped3DCamera(delay: lead + 0.08, duration: 0.88, rotX: 20, rotY: 12 * rotSign, scale: 0.88, offsetY: 20, perspective: 0.50, reduceMotion: reduceMotion)
                Text(detail).font(.system(size: 22, weight: .heavy, design: .rounded)).tracking(-0.4).monospacedDigit()
                    .foregroundStyle(pal.bright).lineLimit(3).minimumScaleFactor(0.76).fixedSize(horizontal: false, vertical: true)
                    .wrapped3DCamera(delay: lead + 0.18, duration: 0.82, rotX: 18, rotY: 8 * rotSign, scale: 0.90, offsetY: 16, reduceMotion: reduceMotion)
                badge()
            }
            Wrapped2DBarStage(
                ratios: ratios, highlightIndex: highlightIndex, axis: .perBar(labels),
                theme: selectedTheme, pal: pal, animated: !reduceMotion, revealDelay: lead + 0.18
            )
            .frame(height: barHeight)
            .padding(.horizontal, 16).padding(.vertical, 18)
            .wrappedCard(cornerRadius: 22, pal: pal)
            .wrapped3DCamera(delay: lead + 0.16, duration: 0.90, rotX: 22, rotY: 10 * rotSign, scale: 0.90, offsetY: 20, perspective: 0.52, reduceMotion: reduceMotion)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var monthlyChapter: some View {
        let idx = wrapped.monthlySeconds.indices.contains(wrapped.peakMonthIndex) ? wrapped.peakMonthIndex : 0
        let maxSec = max(1, wrapped.monthlySeconds.max() ?? 1)
        let name = L10n.monthNumber(idx + 1, year: wrapped.year, calendar: calendar)
        let hours = L10n.compactDecimalHours((wrapped.monthlySeconds.indices.contains(idx) ? wrapped.monthlySeconds[idx] : 0) / 3600.0)
        return rhythmBarChapter(
            eyebrow: L10n.tr("wrapped.monthly.eyebrow"), title: L10n.fmt("wrapped.monthly.title_fmt", name),
            detail: L10n.fmt("wrapped.monthly.detail_fmt", name, hours),
            ratios: (0..<12).map { max(0.06, (wrapped.monthlySeconds.indices.contains($0) ? wrapped.monthlySeconds[$0] : 0) / maxSec) },
            labels: (1...12).map { "\($0)" }, highlightIndex: idx, rotSign: -1, barHeight: 196
        ) { EmptyView() }
    }

    private var weeklyRhythmChapter: some View {
        let lead = chapterRevealLeadDelay
        let idx = wrapped.weekdaySeconds.indices.contains(wrapped.favoriteWeekdayIndex) ? wrapped.favoriteWeekdayIndex : 0
        let maxSec = max(1, wrapped.weekdaySeconds.max() ?? 1)
        let name = L10n.weekdayFull(idx, calendar: calendar)
        let sec = wrapped.weekdaySeconds.indices.contains(idx) ? wrapped.weekdaySeconds[idx] : 0
        let habitKey = wrapped.rhythmStyle == .weekendMore ? "highlights.fact.weekend_more"
            : (wrapped.rhythmStyle == .weekdayMore ? "highlights.fact.weekday_more" : "highlights.fact.balanced")
        return rhythmBarChapter(
            eyebrow: L10n.tr("wrapped.weekly.eyebrow"), title: L10n.fmt("wrapped.weekly.title_fmt", name),
            detail: L10n.fmt("wrapped.weekly.detail_fmt", name, L10n.duration(sec)),
            ratios: (0..<7).map { max(0.08, (wrapped.weekdaySeconds.indices.contains($0) ? wrapped.weekdaySeconds[$0] : 0) / maxSec) },
            labels: (0..<7).map { L10n.weekdayNarrow($0, calendar: calendar) }, highlightIndex: idx, rotSign: 1, barHeight: 188
        ) {
            let habitPill = Text(L10n.tr(habitKey)).font(.caption.weight(.bold)).foregroundStyle(pal.onAccent).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 11).padding(.vertical, 6).background(Capsule(style: .continuous).fill(pal.bright))
                .wrappedPopScale(3, lead: lead, reduceMotion: reduceMotion)
            let weekendLabel = Text(L10n.fmt("wrapped.weekly.weekend_fmt", L10n.sharePercent(wrapped.weekendShare, maxFractionDigits: 0)))
                .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(pal.secondary).lineLimit(1).minimumScaleFactor(0.75)
                .wrappedPopUp(3, lead: lead, reduceMotion: reduceMotion)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    habitPill.fixedSize(horizontal: true, vertical: false)
                    weekendLabel.fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 6) {
                    habitPill
                    weekendLabel
                }
            }
            .padding(.top, 2)
        }
    }

    private var peakDayChapter: some View {
        let lead = chapterRevealLeadDelay
        let peak = wrapped.peakDay
        return ZStack(alignment: .leading) {
            Wrapped3DPeakFloorStage(theme: selectedTheme, animated: !reduceMotion, revealDelay: lead + 0.04)
                .padding(.horizontal, -24).frame(height: 360).offset(y: 28).allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 16) {
                eyebrowText(L10n.tr("wrapped.peak.eyebrow"))
                durationHero(seconds: peak?.seconds ?? 0, heroSize: 76, subSize: 32, fallbackSize: 54,
                             rotX: 26, rotY: -16, startScale: 1.18, subScale: 1.08, countDur: 0.68)
                if let date = peak?.date {
                    HStack(spacing: 8) {
                        Circle().fill(pal.bright).frame(width: 7, height: 7)
                        Text(L10n.dateMDWeekday(date)).font(.title3.weight(.bold)).foregroundStyle(pal.primary.opacity(0.84)).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 8)
                    .wrapped3DCamera(delay: lead + 0.28, duration: 0.82, rotX: 18, rotY: -8, scale: 0.94, offsetY: 16, reduceMotion: reduceMotion)
                }
                if wrapped.longestSessionSeconds > 0, let sessionDate = wrapped.longestSessionDate {
                    Text(L10n.fmt("wrapped.peak.longest_session_fmt", L10n.duration(wrapped.longestSessionSeconds), L10n.dateMAbbrD(sessionDate)))
                        .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(pal.secondary).fixedSize(horizontal: false, vertical: true)
                        .wrapped3DCamera(delay: lead + 0.36, duration: 0.78, rotX: 14, rotY: 0, scale: 0.95, offsetY: 14, reduceMotion: reduceMotion)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var streakChapter: some View {
        let lead = chapterRevealLeadDelay
        let n = min(max(wrapped.longestStreak, 2), 366)
        let chainSpan = min(2.55, max(1.05, Double(n) * 0.09))
        let numDelay = reduceMotion ? 0 : (lead + chainSpan + 0.34)
        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("wrapped.streak.eyebrow")).font(.subheadline.weight(.semibold)).foregroundStyle(pal.secondary)
                .wrappedPopUp(0, lead: lead, reduceMotion: reduceMotion)

            WrappedDominoStreakStage(count: n, theme: selectedTheme, scheme: pal.scheme,
                                     animated: !reduceMotion, revealDelay: lead + 0.08)
                .padding(.horizontal, -24).frame(height: 276)

            VStack(alignment: .leading, spacing: 2) {
                WrappedCountUpText(mode: .int(wrapped.longestStreak), delay: numDelay + 0.04, duration: 0.62, reduceMotion: reduceMotion)
                    .font(.system(size: 68, weight: .black, design: .rounded)).tracking(-2.0).lineLimit(1).minimumScaleFactor(0.6)
                    .foregroundStyle(pal.bright).wrappedPopScale(delay: numDelay, reduceMotion: reduceMotion)
                Text(L10n.tr("wrapped.streak.unit_line")).font(.system(size: 28, weight: .heavy, design: .rounded)).tracking(-0.6)
                    .foregroundStyle(pal.primary).lineLimit(2).minimumScaleFactor(0.70).fixedSize(horizontal: false, vertical: true)
                    .wrappedPopUp(delay: numDelay + 0.18, reduceMotion: reduceMotion)
                if let start = wrapped.longestStreakStart, let end = wrapped.longestStreakEnd {
                    Text(L10n.fmt("wrapped.streak.range_fmt", L10n.intervalMAbbrD(start, end)))
                        .font(.subheadline.weight(.medium)).foregroundStyle(pal.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                        .wrappedPopUp(delay: numDelay + 0.32, reduceMotion: reduceMotion)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circadianChapter: some View {
        let lead = chapterRevealLeadDelay
        let goldenRange = String(format: "%02d:00–%02d:00", wrapped.goldenHour, (wrapped.goldenHour + 1) % 24)
        let goldenSec = wrapped.hourlySeconds.indices.contains(wrapped.goldenHour) ? wrapped.hourlySeconds[wrapped.goldenHour] : 0
        let maxSec = max(1.0, wrapped.hourlySeconds.max() ?? 1.0)
        return VStack(alignment: .leading, spacing: 14) {
            eyebrowText(L10n.tr("wrapped.circadian.eyebrow"), rotY: -10)
            Text(goldenRange).font(.system(size: 48, weight: .black, design: .rounded)).tracking(-1.4).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(pal.bright).environment(\.layoutDirection, .leftToRight)
                .wrapped3DCamera(delay: lead + 0.08, duration: 0.92, rotX: 24, rotY: -14, scale: 0.82, offsetY: 20, perspective: 0.48, reduceMotion: reduceMotion)
            Text(L10n.tr("wrapped.circadian.golden_title")).font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(pal.primary)
                .lineLimit(3).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                .wrapped3DCamera(delay: lead + 0.16, duration: 0.84, rotX: 18, rotY: -8, scale: 0.90, offsetY: 16, reduceMotion: reduceMotion)

            Wrapped2DBarStage(
                ratios: (0..<24).map { max(0.06, (wrapped.hourlySeconds.indices.contains($0) ? wrapped.hourlySeconds[$0] : 0) / maxSec) },
                highlightIndex: wrapped.goldenHour, axis: .ticks(["00", "06", "12", "18", "24"]),
                theme: selectedTheme, pal: pal, animated: !reduceMotion, revealDelay: lead + 0.18
            )
            .frame(height: 162)
            .padding(.horizontal, 16).padding(.vertical, 18)
            .wrappedCard(cornerRadius: 22, pal: pal)
            .wrapped3DCamera(delay: lead + 0.18, duration: 0.90, rotX: 22, rotY: -8, scale: 0.90, offsetY: 20, perspective: 0.52, reduceMotion: reduceMotion)

            Text(L10n.fmt("wrapped.circadian.golden_total_fmt", L10n.compactDecimalHours(goldenSec / 3600.0)))
                .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(pal.secondary).fixedSize(horizontal: false, vertical: true)
                .wrapped3DCamera(delay: lead + 0.34, duration: 0.78, rotX: 14, rotY: 0, scale: 0.94, offsetY: 14, reduceMotion: reduceMotion)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var volumeTextureChapter: some View {
        let lead = chapterRevealLeadDelay
        let segments: [(String, Double, Color)] = [
            (L10n.tr("wrapped.volume.gentle"), wrapped.gentleShare, selectedTheme.heatmapColor(level: 1, scheme: pal.scheme)),
            (L10n.tr("wrapped.volume.balanced"), wrapped.balancedShare, selectedTheme.heatmapColor(level: 3, scheme: pal.scheme)),
            (L10n.tr("wrapped.volume.vivid"), wrapped.vividShare, pal.bright),
        ]
        return VStack(alignment: .leading, spacing: 16) {
            eyebrowText(L10n.tr("wrapped.volume.eyebrow"), rotY: 8)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                WrappedCountUpText(mode: .decimal(wrapped.equivalentDecibels ?? 65.0, digits: 1), delay: lead + 0.14, duration: 0.70, reduceMotion: reduceMotion)
                    .font(.system(size: 64, weight: .black, design: .rounded)).tracking(-2.0).monospacedDigit().foregroundStyle(pal.bright)
                Text("dB").font(.title2.weight(.heavy)).foregroundStyle(pal.primary)
            }
            .wrapped3DCamera(delay: lead + 0.08, duration: 0.94, rotX: 24, rotY: 14, scale: 0.80, offsetY: 22, perspective: 0.48, reduceMotion: reduceMotion)

            Text(wrapped.persona.levelTag).font(.system(size: 28, weight: .heavy, design: .rounded)).foregroundStyle(pal.primary)
                .lineLimit(2).minimumScaleFactor(0.75)
                .wrapped3DCamera(delay: lead + 0.18, duration: 0.82, rotX: 18, rotY: 8, scale: 0.90, offsetY: 16, reduceMotion: reduceMotion)

            WrappedSegmentRibbon(items: segments.filter { $0.1 > 0.01 }.map { ($0.1, $0.2) }, height: 24, cornerRadius: 7,
                                 leadDelay: lead + 0.24, reduceMotion: reduceMotion)
                .wrapped3DCamera(delay: lead + 0.20, duration: 0.98, rotX: 38, rotY: -18, scale: 0.88, offsetY: 24, perspective: 0.48, reduceMotion: reduceMotion)

            VStack(spacing: 10) {
                ForEach(Array(segments.enumerated()), id: \.offset) { idx, seg in
                    VStack(spacing: 5) {
                        HStack {
                            Circle().fill(seg.2).frame(width: 9, height: 9)
                            Text(seg.0).font(.subheadline.weight(.semibold)).foregroundStyle(pal.primary).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            Text(L10n.sharePercent(seg.1, maxFractionDigits: 0)).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(pal.secondary)
                        }
                        WrappedRankTrack(ratio: seg.1, trackColor: pal.primary.opacity(0.10), fillColor: seg.2,
                                         delay: lead + 0.36 + Double(idx) * 0.09, reduceMotion: reduceMotion)
                    }
                    .wrapped3DCamera(delay: lead + 0.28 + Double(idx) * 0.09, duration: 0.82, rotX: 28, rotY: -8, scale: 0.92, offsetY: 18, perspective: 0.52, reduceMotion: reduceMotion)
                }
            }
            .padding(14).wrappedCard(cornerRadius: 18, pal: pal)
            .wrapped3DCamera(delay: lead + 0.26, duration: 0.96, rotX: 30, rotY: 10, scale: 0.88, offsetY: 26, perspective: 0.50, reduceMotion: reduceMotion)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headphonesChapter: some View {
        let lead = chapterRevealLeadDelay
        let topThree = Array(wrapped.topDevices.prefix(3))
        return VStack(alignment: .leading, spacing: 14) {
            eyebrowText(L10n.tr("wrapped.gear.eyebrow"))
            if let hero = topThree.first {
                Text(L10n.fmt(topThree.count == 1 ? "wrapped.gear.single_title_fmt" : "wrapped.gear.top_title_fmt", hero.displayName))
                    .font(.system(size: 30, weight: .black, design: .rounded)).tracking(-0.7).foregroundStyle(pal.primary)
                    .lineLimit(3).minimumScaleFactor(0.65).fixedSize(horizontal: false, vertical: true)
                    .wrapped3DCamera(delay: lead + 0.08, duration: 0.88, rotX: 20, rotY: -12, scale: 0.88, offsetY: 18, perspective: 0.50, reduceMotion: reduceMotion)

                if topThree.count == 1 {
                    VStack(spacing: 16) {
                        ZStack {
                            Ellipse().fill(pal.bright.opacity(0.24)).frame(width: 210, height: 64).blur(radius: 26).offset(y: 74)
                            Circle().fill(pal.bright.opacity(0.22)).frame(width: 210, height: 210).blur(radius: 34)
                            HardwareProductView(kind: hero.headphone.visualKind, assetName: hero.headphone.customAssetName, size: 192)
                        }
                        .wrapped3DCamera(delay: lead + 0.16, duration: 1.06, rotX: 22, rotY: -30, scale: 0.76, offsetY: 28, perspective: 0.45, reduceMotion: reduceMotion)

                        Text(L10n.fmt("wrapped.gear.stats_fmt", L10n.days(hero.activeDays), L10n.duration(hero.seconds)))
                            .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(pal.secondary)
                            .wrapped3DCamera(delay: lead + 0.34, duration: 0.78, rotX: 16, rotY: 0, scale: 0.94, offsetY: 16, reduceMotion: reduceMotion)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                } else {
                    let barColors = topThree.indices.map { $0 == 0 ? pal.bright : selectedTheme.heatmapColor(level: max(1, 3 - $0), scheme: pal.scheme) }
                    WrappedSegmentRibbon(items: zip(topThree, barColors).map { ($0.0.share, $0.1) }, height: 22, cornerRadius: 6,
                                         leadDelay: lead + 0.22, reduceMotion: reduceMotion)
                        .wrapped3DCamera(delay: lead + 0.18, duration: 0.94, rotX: 34, rotY: -14, scale: 0.88, offsetY: 20, perspective: 0.48, reduceMotion: reduceMotion)

                    VStack(spacing: 10) {
                        ForEach(Array(topThree.enumerated()), id: \.element.id) { idx, item in
                            let color = barColors[idx]
                            HStack(spacing: 12) {
                                HardwareProductView(kind: item.headphone.visualKind, assetName: item.headphone.customAssetName, size: 46)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text(item.displayName).font(.subheadline.weight(.bold)).foregroundStyle(pal.primary).lineLimit(1)
                                        Spacer(minLength: 6)
                                        Text(L10n.sharePercent(item.share, maxFractionDigits: 1)).font(.caption.weight(.heavy)).monospacedDigit().foregroundStyle(color)
                                            .fixedSize(horizontal: true, vertical: false).layoutPriority(1)
                                    }
                                    Text(L10n.fmt("wrapped.gear.stats_fmt", L10n.days(item.activeDays), L10n.duration(item.seconds)))
                                        .font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(pal.secondary).lineLimit(1).minimumScaleFactor(0.8)
                                    WrappedRankTrack(ratio: min(1, item.share / max(0.01, hero.share)), trackColor: pal.primary.opacity(0.10),
                                                     fillColor: color, delay: lead + 0.38 + Double(idx) * 0.11, reduceMotion: reduceMotion)
                                }
                            }
                            .padding(.horizontal, 13).padding(.vertical, 11).wrappedCard(cornerRadius: 16, pal: pal)
                            .wrapped3DCamera(delay: lead + 0.24 + Double(idx) * 0.11, duration: 0.92,
                                             rotX: 18, rotY: idx.isMultiple(of: 2) ? -24 : 20, scale: 0.86, offsetY: 24, perspective: 0.48, reduceMotion: reduceMotion)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var personaFinaleChapter: some View {
        let lead = chapterRevealLeadDelay
        let tiles: [(String, String)] = [
            (L10n.tr("wrapped.summary.total"), L10n.compactCenterDuration(wrapped.totalSeconds)),
            (L10n.tr("wrapped.summary.active_days"), L10n.days(wrapped.activeDays)),
            (L10n.tr("wrapped.summary.top_gear"), wrapped.topDevices.first?.displayName ?? "—"),
            (L10n.tr("wrapped.summary.peak_month"), L10n.monthNumber(wrapped.peakMonthIndex + 1, year: wrapped.year, calendar: calendar)),
        ]
        return VStack(alignment: .leading, spacing: 14) {
            eyebrowText(L10n.fmt("wrapped.persona.eyebrow_fmt", String(wrapped.year)), rotY: 8)
            Text(wrapped.persona.title).font(.system(size: 40, weight: .black, design: .rounded)).tracking(-1.0)
                .foregroundStyle(pal.bright).lineLimit(2).minimumScaleFactor(0.64).fixedSize(horizontal: false, vertical: true)
                .wrapped3DCamera(delay: lead + 0.08, duration: 0.98, rotX: 24, rotY: 14, scale: 1.12, offsetY: 20, perspective: 0.46, reduceMotion: reduceMotion)
            Text(wrapped.persona.motto).font(.subheadline.weight(.medium)).foregroundStyle(pal.primary.opacity(0.88)).fixedSize(horizontal: false, vertical: true)
                .wrapped3DCamera(delay: lead + 0.18, duration: 0.84, rotX: 18, rotY: 8, scale: 0.92, offsetY: 16, reduceMotion: reduceMotion)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(tiles.enumerated()), id: \.offset) { idx, tile in
                    WrappedStatTile(label: tile.0, value: tile.1, font: .headline, pal: pal)
                        .wrapped3DCamera(delay: lead + 0.24 + Double(idx) * 0.08, duration: 0.88,
                                         rotX: 34, rotY: idx.isMultiple(of: 2) ? -14 : 14, scale: 0.86, offsetY: 22, perspective: 0.50, reduceMotion: reduceMotion)
                }
            }

            HStack(spacing: 10) {
                Button {
                    stopAutoPlayForManualAction()
                    renderExportImageIfNeeded()
                    if let img = exportImage { savePosterToPhotos(img) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: saveFeedback == .saved ? "checkmark" : "square.and.arrow.down").font(.subheadline.weight(.bold))
                        Text(L10n.tr(saveFeedback == .saved ? "poster.saved_btn" : "wrapped.action.save_poster"))
                            .font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(pal.onAccent).frame(maxWidth: .infinity).frame(height: 46)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(pal.bright))
                }
                .buttonStyle(.plain).disabled(saveFeedback == .saving)

                if let ready = exportImage, exportKey == currentExportKey {
                    let preview = L10n.fmt("wrapped.intro.title_fmt", String(wrapped.year))
                    ShareLink(item: Image(uiImage: ready), preview: SharePreview(preview, image: Image(uiImage: ready))) {
                        Image(systemName: "square.and.arrow.up").font(.subheadline.weight(.bold)).foregroundStyle(pal.primary)
                            .frame(width: 46, height: 46).wrappedCard(cornerRadius: 14, pal: pal)
                    }
                    .simultaneousGesture(TapGesture().onEnded { stopAutoPlayForManualAction() })
                }

                Button { stopAutoPlayForManualAction(); jumpTo(0, animated: true); isAutoPlaying = true } label: {
                    Image(systemName: "arrow.counterclockwise").font(.subheadline.weight(.bold)).foregroundStyle(pal.primary)
                        .frame(width: 46, height: 46).wrappedCard(cornerRadius: 14, pal: pal)
                }
                .buttonStyle(.plain).accessibilityLabel(L10n.tr("wrapped.action.replay"))
            }
            .padding(.top, 4)
            .wrapped3DCamera(delay: lead + 0.50, duration: 0.84, rotX: 24, rotY: 0, scale: 0.90, offsetY: 20, perspective: 0.52, reduceMotion: reduceMotion)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - High-Res Static Poster Export (3x ImageRenderer)

    @MainActor
    private func renderExportImageIfNeeded() {
        let key = currentExportKey
        guard exportKey != key || exportImage == nil else { return }
        let poster = AnnualWrappedExportPoster(wrapped: wrapped, pal: pal, calendar: calendar)
            .environment(\.colorScheme, pal.scheme).environment(\.calendar, calendar)
            .environment(\.locale, locale).environment(\.layoutDirection, layoutDirection).environment(\.dynamicTypeSize, .large)
            .frame(width: 390).fixedSize(horizontal: false, vertical: true)
        let renderer = ImageRenderer(content: poster)
        renderer.scale = 3.0; renderer.isOpaque = true
        if let image = renderer.cgImage.map({ UIImage(cgImage: $0, scale: 3.0, orientation: .up) }) ?? renderer.uiImage {
            exportImage = image; exportKey = key
        }
    }

    private func savePosterToPhotos(_ image: UIImage) {
        guard saveFeedback != .saving else { return }
        TactileEngine.shared.faderDetent(); saveFeedback = .saving
        Task { @MainActor in
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            do {
                guard status == .authorized || status == .limited else { throw CancellationError() }
                try await PHPhotoLibrary.shared().performChanges { PHAssetChangeRequest.creationRequestForAsset(from: image) }
                TactileEngine.shared.lockConfirm()
                withAnimation(reduceMotion ? nil : Motion.snappy) { saveFeedback = .saved }
                try? await Task.sleep(for: .seconds(2.4))
                if !Task.isCancelled && saveFeedback == .saved { withAnimation(reduceMotion ? nil : Motion.fluid) { saveFeedback = .idle } }
            } catch {
                saveFeedback = .idle; showPhotoPermissionAlert = true
            }
        }
    }
}

// MARK: - Shared Backdrop, Tiles & Static Export Poster

private struct WrappedBackdrop: View {
    let theme: AppThemeColor
    var stageSize: CGSize? = nil
    var motionIndex: Int = 0
    var reduceMotion: Bool = false

    private static let pAnchors: [UnitPoint] = [
        .init(x: 0.14, y: 0.10), .init(x: 0.22, y: 0.14), .init(x: 0.84, y: 0.16), .init(x: 0.18, y: 0.22), .init(x: 0.42, y: 0.34),
        .init(x: 0.78, y: 0.18), .init(x: 0.16, y: 0.18), .init(x: 0.80, y: 0.20), .init(x: 0.20, y: 0.14), .init(x: 0.16, y: 0.12),
    ]
    private static let sAnchors: [UnitPoint] = [
        .init(x: 0.88, y: 0.88), .init(x: 0.84, y: 0.82), .init(x: 0.18, y: 0.86), .init(x: 0.86, y: 0.84), .init(x: 0.82, y: 0.88),
        .init(x: 0.16, y: 0.84), .init(x: 0.86, y: 0.82), .init(x: 0.18, y: 0.84), .init(x: 0.84, y: 0.86), .init(x: 0.88, y: 0.86),
    ]

    var body: some View {
        let pA = Self.pAnchors[motionIndex % Self.pAnchors.count], sA = Self.sAnchors[motionIndex % Self.sAnchors.count]
        let maxSide = stageSize.map { max($0.width, $0.height) } ?? 520
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(colors: theme.wrappedCanvasColors, startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            ZStack {
                RadialGradient(colors: theme.stageSpotlight(scheme: .dark), center: pA, startRadius: 12, endRadius: maxSide * 0.70)
                RadialGradient(colors: [theme.accent.opacity(0.36), theme.accentDeep.opacity(0.14), .clear], center: pA, startRadius: 8, endRadius: maxSide * 0.56)
                RadialGradient(colors: [theme.accentBright.opacity(0.26), theme.accentDeep.opacity(0.16), .clear], center: sA, startRadius: 10, endRadius: maxSide * 0.58)
            }
            .ignoresSafeArea().animation(stageSize == nil ? nil : .easeOut(duration: 0.55), value: motionIndex)

            if let size = stageSize {
                WrappedWatermarkCrest().foregroundStyle(theme.accentBright.opacity(0.13)).frame(width: 244, height: 244)
                    .rotationEffect(.degrees(reduceMotion ? 0 : Double(motionIndex) * 7.5 - 14))
                    .scaleEffect(reduceMotion ? 1 : (1.0 + Double(motionIndex % 2) * 0.045))
                    .position(x: size.width - 34 + (reduceMotion ? 0 : CGFloat((motionIndex % 3) - 1) * 8),
                              y: size.height - 44 + (reduceMotion ? 0 : CGFloat(((motionIndex + 1) % 3) - 1) * 6))
                    .animation(reduceMotion ? nil : .timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.64), value: motionIndex)
                    .allowsHitTesting(false).accessibilityHidden(true)
            } else {
                WrappedWatermarkCrest().foregroundStyle(theme.accentBright.opacity(0.13)).frame(width: 210, height: 210).offset(x: 42, y: 42)
            }
        }
    }
}

private struct WrappedStatTile: View {
    let label, value: String
    let font: Font
    let pal: WrappedPalette
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption2.weight(.semibold)).foregroundStyle(pal.secondary).lineLimit(1).minimumScaleFactor(0.72)
            Text(value).font(font.weight(.bold)).monospacedDigit().foregroundStyle(pal.primary).lineLimit(1).minimumScaleFactor(0.58)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 13).padding(.vertical, 11)
        .wrappedCard(cornerRadius: 15, pal: pal)
    }
}

private struct AnnualWrappedExportPoster: View {
    let wrapped: AnnualWrappedReport
    let pal: WrappedPalette
    let calendar: Calendar

    var body: some View {
        ZStack {
            WrappedBackdrop(theme: pal.theme)
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(L10n.fmt("wrapped.intro.kicker_fmt", String(wrapped.year))).font(.caption2.weight(.bold)).tracking(1.0).foregroundStyle(pal.bright).lineLimit(1).minimumScaleFactor(0.68)
                    Spacer(minLength: 8)
                    Text(L10n.intervalYMAbbrD(wrapped.startDate, wrapped.endDate)).font(.caption2.weight(.medium)).monospacedDigit().foregroundStyle(pal.secondary).lineLimit(1).minimumScaleFactor(0.68)
                }
                HStack(alignment: .center, spacing: 14) {
                    if let top = wrapped.topDevices.first {
                        HardwareProductView(kind: top.headphone.visualKind, assetName: top.headphone.customAssetName, size: 92, synchronous: true)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(wrapped.persona.title).font(.system(size: 30, weight: .black, design: .rounded)).tracking(-0.8).foregroundStyle(pal.bright).lineLimit(2).minimumScaleFactor(0.70)
                        Text(wrapped.persona.motto).font(.caption.weight(.medium)).foregroundStyle(pal.primary.opacity(0.86)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("wrapped.total.eyebrow")).font(.caption.weight(.semibold)).foregroundStyle(pal.secondary)
                    Text(L10n.duration(wrapped.totalSeconds)).font(.system(size: 38, weight: .black, design: .rounded)).tracking(-1.0)
                        .monospacedDigit().foregroundStyle(pal.primary).lineLimit(1).minimumScaleFactor(0.60)
                }
                WrappedHeatmapMatrix(levels: wrapped.heatmapLevels, columns: 26, theme: pal.theme, scheme: pal.scheme, animated: false)
                    .padding(12).wrappedCard(cornerRadius: 16, pal: pal)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    WrappedStatTile(label: L10n.tr("wrapped.summary.active_days"), value: L10n.days(wrapped.activeDays), font: .subheadline, pal: pal)
                    WrappedStatTile(label: L10n.tr("wrapped.summary.peak_month"), value: L10n.monthNumber(wrapped.peakMonthIndex + 1, year: wrapped.year, calendar: calendar), font: .subheadline, pal: pal)
                    WrappedStatTile(label: L10n.tr("wrapped.summary.top_gear"), value: wrapped.topDevices.first?.displayName ?? "—", font: .subheadline, pal: pal)
                    WrappedStatTile(label: L10n.tr("wrapped.summary.streak"), value: wrapped.longestStreak >= 2 ? L10n.days(wrapped.longestStreak) : L10n.sessions(wrapped.sessions), font: .subheadline, pal: pal)
                }
                HStack(spacing: 6) {
                    ForEach(wrapped.persona.tags.prefix(3), id: \.self) { tag in
                        Text(tag).font(.caption2.weight(.semibold)).foregroundStyle(pal.primary.opacity(0.86)).lineLimit(1).minimumScaleFactor(0.65)
                            .padding(.horizontal, 8).padding(.vertical, 5).background(Capsule(style: .continuous).fill(pal.fill))
                    }
                }
                HStack {
                    Image(systemName: "waveform").font(.caption.weight(.bold)).foregroundStyle(pal.bright)
                    Text(L10n.tr("app.title")).font(.caption.weight(.bold)).foregroundStyle(pal.primary).lineLimit(1)
                    Spacer(minLength: 8)
                    Text(L10n.fmt("wrapped.header.sub_fmt", String(wrapped.year))).font(.caption2.weight(.medium)).foregroundStyle(pal.secondary).lineLimit(1).minimumScaleFactor(0.75)
                }.padding(.top, 4)
            }
            .padding(24)
        }
    }
}

// MARK: - Unified 120Hz Clock, Count-Up, Heatmap & 3D Camera Engine

private struct WrappedClock<Content: View>: View {
    let span: Double
    let animated: Bool
    @ViewBuilder let content: (_ elapsed: Double, _ isStatic: Bool) -> Content
    @State private var startDate = Date()
    @State private var finished = false

    var body: some View {
        if animated {
            TimelineView(.animation(paused: finished)) { ctx in
                content(finished ? span : max(0, ctx.date.timeIntervalSince(startDate)), false)
            }
            .onAppear { startDate = Date(); finished = false }
            .task { try? await Task.sleep(for: .seconds(span + 0.08)); finished = true }
        } else {
            content(span, true)
        }
    }
}

private struct WrappedHeatmapMatrix: View {
    let levels: [Int]
    let columns: Int
    let theme: AppThemeColor
    let scheme: ColorScheme
    var animated: Bool = false
    var revealDelay: Double = 0

    var body: some View {
        let rows = max(1, Int(ceil(Double(levels.count) / Double(columns))))
        WrappedClock(span: revealDelay + Double(max(1, columns)) * 0.014 + 0.44, animated: animated) { elapsed, isStatic in
            Canvas { ctx, size in
                let gap: CGFloat = 2.5
                let side = max(2, min((size.width - gap * CGFloat(columns - 1)) / CGFloat(columns),
                                      (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows)))
                let ox = (size.width - (side * CGFloat(columns) + gap * CGFloat(columns - 1))) / 2
                let oy = (size.height - (side * CGFloat(rows) + gap * CGFloat(rows - 1))) / 2
                let glow = scheme == .dark ? theme.accentBright : theme.accent

                for (idx, level) in levels.enumerated() {
                    let col = idx % columns, row = idx / columns
                    let cx = ox + CGFloat(col) * (side + gap) + side / 2, cy = oy + CGFloat(row) * (side + gap) + side / 2
                    let raw = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - (revealDelay + Double(col) * 0.014)) / 0.42))
                    if raw <= 0.001 { continue }
                    let scale = isStatic ? 1.0 : (0.28 + 0.72 * wrappedSpringOvershoot(CGFloat(raw)))
                    let alpha = isStatic ? 1.0 : min(1.0, raw * 1.9)
                    let ds = side * scale, rect = CGRect(x: cx - ds / 2, y: cy - ds / 2, width: ds, height: ds), rad = max(1.5, ds * 0.28)
                    if level >= 4 {
                        ctx.fill(Path(roundedRect: rect.insetBy(dx: -1.6, dy: -1.6), cornerRadius: rad + 1.2),
                                 with: .color(glow.opacity((scheme == .dark ? 0.34 : 0.20) * alpha)))
                    }
                    ctx.fill(Path(roundedRect: rect, cornerRadius: rad), with: .color(theme.heatmapColor(level: level, scheme: scheme).opacity(alpha)))
                }
            }
        }
        .frame(height: CGFloat(rows) * 11.5)
    }
}

private struct WrappedCountUpText: View {
    enum Mode { case int(Int), decimal(Double, digits: Int) }
    let mode: Mode
    let delay, duration: Double
    let reduceMotion: Bool

    private func format(_ p: Double) -> String {
        switch mode {
        case .int(let n): Int((Double(n) * p).rounded()).formatted()
        case .decimal(let d, let digits): (d * p).formatted(.number.precision(.fractionLength(digits)))
        }
    }

    var body: some View {
        Text(format(1)).opacity(0).overlay(alignment: .leading) {
            WrappedClock(span: delay + duration, animated: !reduceMotion) { elapsed, isStatic in
                let p = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - delay) / max(0.05, duration)))
                Text(format(1.0 - pow(1.0 - p, 3.0)))
            }
        }
    }
}

private struct WrappedVec3 {
    var x, y, z: Double
    static func + (a: Self, b: Self) -> Self { Self(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z) }
    static func - (a: Self, b: Self) -> Self { Self(x: a.x - b.x, y: a.y - b.y, z: a.z - b.z) }
    static func * (a: Self, s: Double) -> Self { Self(x: a.x * s, y: a.y * s, z: a.z * s) }
    var normalized: Self { let l = max(1e-6, sqrt(x * x + y * y + z * z)); return Self(x: x / l, y: y / l, z: z / l) }
    static func dot(_ a: Self, _ b: Self) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
    static func cross(_ a: Self, _ b: Self) -> Self { Self(x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x) }
}

private struct WrappedCamera3D {
    let pos, forward, right, up: WrappedVec3
    let focal, centerX, centerY: Double

    init(target: WrappedVec3, dist: Double, elevRad: Double, yawRad: Double, focal: Double, centerX: Double, centerY: Double) {
        pos = target + WrappedVec3(x: dist * cos(elevRad) * sin(yawRad), y: -dist * cos(elevRad) * cos(yawRad), z: dist * sin(elevRad))
        forward = (target - pos).normalized
        right = WrappedVec3.cross(forward, WrappedVec3(x: 0, y: 0, z: 1)).normalized
        up = WrappedVec3.cross(right, forward)
        self.focal = focal; self.centerX = centerX; self.centerY = centerY
    }

    func depth(_ p: WrappedVec3) -> Double { WrappedVec3.dot(p - pos, forward) }

    func project(_ p: WrappedVec3, near: Double = 0.2) -> CGPoint? {
        let rel = p - pos, cz = WrappedVec3.dot(rel, forward)
        guard cz > near else { return nil }
        return CGPoint(x: centerX + (WrappedVec3.dot(rel, right) / cz) * focal,
                       y: centerY - (WrappedVec3.dot(rel, up) / cz) * focal)
    }
}

private func wrappedPolyPath(_ pts: [CGPoint]) -> Path {
    var p = Path()
    guard let first = pts.first, pts.count >= 3 else { return p }
    p.move(to: first)
    for pt in pts.dropFirst() { p.addLine(to: pt) }
    p.closeSubpath()
    return p
}

// MARK: - 3D Stages: Domino Streak, Unified Extruded Bar/Arc Skyline & Peak Floor Rings

private struct WrappedDominoStreakStage: View {
    let count: Int
    let theme: AppThemeColor
    let scheme: ColorScheme
    var animated: Bool = true
    var revealDelay: Double = 0

    private struct Tile { let wx, wy, dx, dy, fallStart: Double; let tone: Int; let isMilestone: Bool }

    private var clampedCount: Int { min(max(count, 2), 366) }
    private var gridCols: Int { max(4, Int(ceil(sqrt(Double(clampedCount) * 2.5)))) }
    private var gridRows: Int { max(1, Int(ceil(Double(clampedCount) / Double(gridCols)))) }
    private var chainSpan: Double { min(2.55, max(1.05, Double(clampedCount) * 0.09)) }
    /// Coupling fall duration to inter-domino dt keeps a tight, continuous 6-8 tile rolling wave front for any streak count.
    private var fallDur: Double {
        let dt = chainSpan / Double(max(1, clampedCount - 1))
        return min(0.28, max(0.125, dt * 6.2))
    }

    private var tiles: [Tile] {
        let n = clampedCount, cols = gridCols, rows = gridRows
        let halfC = Double(cols - 1) * 0.5, halfR = Double(rows - 1) * 0.5
        let milestoneStart = max(0, n - min(max(4, n / 12), 14))
        let coords: [(Double, Double, Int, Int)] = (0..<n).map { idx in
            let row = idx / cols, colInRow = idx % cols
            let col = row.isMultiple(of: 2) ? colInRow : (cols - 1 - colInRow)
            return (Double(col) - halfC, Double(row) - halfR, col, row)
        }
        let span = chainSpan
        return (0..<n).map { idx in
            let (wx, wy, col, row) = coords[idx]
            let (dx, dy): (Double, Double) = idx + 1 < n
                ? (coords[idx + 1].0 - wx, coords[idx + 1].1 - wy)
                : (wx - coords[idx - 1].0, wy - coords[idx - 1].1)
            let u = Double(idx) / Double(max(1, n - 1))
            // Subtle, continuous momentum build (1.18x gentler at start -> 0.85x at finish, never collapsing rows)
            let paced = 1.0 - pow(1.0 - u, 1.18)
            let start = revealDelay + 0.08 + paced * span
            return Tile(wx: wx, wy: wy, dx: dx, dy: dy, fallStart: start,
                        tone: (row + col * 2) % 3 == 0 ? 3 : ((row + col) % 2 == 0 ? 2 : 1), isMilestone: idx >= milestoneStart)
        }
    }

    private static func smootherstep(_ t: Double) -> Double {
        let x = min(1.0, max(0.0, t))
        return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
    }

    private func exactPanoramaCamera(cols: Double, rows: Double, focal: Double, w: Double, h: Double) -> (dist: Double, offsetY: Double) {
        let hw = cols * 0.5 + 0.35, hh = rows * 0.5 + 0.35
        let corners: [WrappedVec3] = [
            .init(x: -hw, y: -hh, z: 0), .init(x: hw, y: -hh, z: 0), .init(x: hw, y: hh, z: 0), .init(x: -hw, y: hh, z: 0),
            .init(x: -hw, y: -hh, z: 0.14), .init(x: hw, y: hh, z: 0.14),
        ]
        var dist = max(8.5, sqrt(cols * cols + rows * rows) * 1.55), offsetY = 0.0
        for _ in 0..<4 {
            let cam = WrappedCamera3D(target: .init(x: 0, y: 0, z: 0), dist: dist, elevRad: 89.2 * .pi / 180, yawRad: 0, focal: focal, centerX: 0, centerY: 0)
            let pts = corners.compactMap { cam.project($0, near: 0.5) }
            let xs = pts.map { Double($0.x) }, ys = pts.map { Double($0.y) }
            dist *= max(max(1, (xs.max() ?? 1) - (xs.min() ?? 0)) / (w * 0.80), max(1, (ys.max() ?? 1) - (ys.min() ?? 0)) / (h * 0.72))
            offsetY = -((ys.min() ?? 0) + (ys.max() ?? 0)) * 0.5
        }
        return (dist, offsetY)
    }

    var body: some View {
        let dominoes = tiles
        let tileFallDur = fallDur
        let totalSpan = revealDelay + 0.08 + chainSpan + tileFallDur + 0.18
        let lightDir = WrappedVec3(x: -0.32, y: -0.42, z: 0.85).normalized
        WrappedClock(span: totalSpan, animated: animated) { elapsed, isStatic in
            Canvas { ctx, size in
                let w = Double(size.width), h = Double(size.height), cols = Double(gridCols), rows = Double(gridRows)
                let focal = min(w, h) * 1.24
                let camDur = max(1.10, chainSpan + 0.18)
                let camT = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - (revealDelay + 0.06)) / camDur))

                // Decoupled C² Steadicam crane: intimate front-left 3/4 view -> graceful arc overhead -> vertical top-down GitHub wall
                let ePos = Self.smootherstep(camT)
                let eDist = Self.smootherstep(pow(camT, 0.90))
                let eElev = Self.smootherstep(pow(camT, 1.24))
                let yawDeg = -22.0 * (1.0 - ePos) + 12.0 * sin(ePos * .pi) * pow(ePos, 0.8)
                let elevDeg = 30.0 + 59.2 * eElev

                let fitted = exactPanoramaCamera(cols: cols, rows: rows, focal: focal, w: w, h: h)
                let closeDist = min(10.6, fitted.dist * 0.54)
                let cam = WrappedCamera3D(
                    target: .init(x: -cols * 0.14 * (1.0 - ePos), y: -rows * 0.24 * (1.0 - ePos), z: 0.20 * (1.0 - ePos)),
                    dist: closeDist + (fitted.dist - closeDist) * eDist,
                    elevRad: elevDeg * .pi / 180.0, yawRad: yawDeg * .pi / 180.0,
                    focal: focal, centerX: w * 0.5, centerY: h * 0.50 + fitted.offsetY * ePos
                )

                let fW = cols * 0.5 + 0.24, fH = rows * 0.5 + 0.24
                let floorPts = [(-fW, -fH), (fW, -fH), (fW, fH), (-fW, fH)].compactMap { cam.project(.init(x: $0.0, y: $0.1, z: -0.01)) }
                if floorPts.count == 4 {
                    let fp = wrappedPolyPath(floorPts), fa = 0.22 + 0.58 * ePos
                    ctx.fill(fp, with: .color(theme.accentDeep.opacity(0.14 * fa)))
                    ctx.stroke(fp, with: .color(theme.accentBright.opacity(0.20 * fa)), lineWidth: 1)
                }

                struct Face { let quad: [CGPoint]; let color: Color; let stroke: Color?; let lw: CGFloat; let spec: Double }
                struct DominoDraw { let depth: Double; let softShadow, coreShadow: [CGPoint]?; let faces: [Face] }

                let tones = [theme.heatmapColor(level: 1, scheme: scheme), theme.heatmapColor(level: 2, scheme: scheme), theme.heatmapColor(level: 3, scheme: scheme), theme.accent]
                let reveal = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - revealDelay) / 0.16))
                var list: [DominoDraw] = []; list.reserveCapacity(dominoes.count)

                let tileSize = 0.86, halfTile = 0.43, thick = 0.13
                for tile in dominoes {
                    let fallRaw = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - tile.fallStart) / tileFallDur))
                    // Immediate crisp contact transfer (no dead hesitation!) -> gravity acceleration -> subtle 1.8° settle
                    let deg: Double
                    if fallRaw <= 0 {
                        deg = 0
                    } else if fallRaw < 0.86 {
                        let u = fallRaw / 0.86
                        deg = 90.0 * (0.28 * u + 0.72 * u * u)
                    } else {
                        let b = (fallRaw - 0.86) / 0.14
                        deg = 90.0 - sin(b * .pi) * 1.8 * (1.0 - b * 0.4)
                    }
                    let sinT = sin(deg * .pi / 180), cosT = cos(deg * .pi / 180)
                    let dir = WrappedVec3(x: tile.dx, y: tile.dy, z: 0)
                    let uA = WrappedVec3(x: -tile.dy, y: tile.dx, z: 0)
                    let vA = WrappedVec3(x: tile.dx * sinT, y: tile.dy * sinT, z: cosT)
                    let nA = WrappedVec3(x: -tile.dx * cosT, y: -tile.dy * cosT, z: sinT)
                    // Balanced tipping pivot: stands centered at (wx, wy) with uniform spacing at rows & corners,
                    // physically bridges into next tile mid-fall, then seats 100% flush onto its exact GitHub grid cell!
                    let pivotBack = 0.10 + (halfTile - 0.10) * sinT
                    let hinge = WrappedVec3(x: tile.wx - tile.dx * pivotBack, y: tile.wy - tile.dy * pivotBack, z: 0)
                    let bBL = hinge - uA * halfTile, bBR = hinge + uA * halfTile
                    let bTR = bBR + vA * tileSize, bTL = bBL + vA * tileSize
                    let fBL = bBL + nA * thick, fBR = bBR + nA * thick, fTR = bTR + nA * thick, fTL = bTL + nA * thick

                    guard let pBBL = cam.project(bBL, near: 0.22), let pBBR = cam.project(bBR, near: 0.22),
                          let pBTR = cam.project(bTR, near: 0.22), let pBTL = cam.project(bTL, near: 0.22),
                          let pFBL = cam.project(fBL, near: 0.22), let pFBR = cam.project(fBR, near: 0.22),
                          let pFTR = cam.project(fTR, near: 0.22), let pFTL = cam.project(fTL, near: 0.22) else { continue }

                    let reach = tileSize * max(0.24, sinT) + 0.10 * cosT
                    let shBack = hinge - dir * 0.03, shFront = hinge + dir * reach
                    let coreSh = [shBack - uA * halfTile, shBack + uA * halfTile, shFront + uA * halfTile, shFront - uA * halfTile].compactMap { cam.project($0, near: 0.22) }
                    let softFront = hinge + dir * (reach + 0.10 * cosT + 0.04)
                    let softSh = [shBack - uA * (halfTile + 0.05), shBack + uA * (halfTile + 0.05), softFront + uA * (halfTile + 0.05), softFront - uA * (halfTile + 0.05)].compactMap { cam.project($0, near: 0.22) }

                    let baseFill = tile.isMilestone ? theme.accentBright : tones[tile.tone]
                    // Smooth luminous wave glow traveling along the active falling ripple
                    let waveGlow = (!isStatic && fallRaw > 0.01 && fallRaw < 0.99) ? sin(fallRaw * .pi) * 0.24 : 0
                    var faces: [Face] = []; faces.reserveCapacity(5)
                    func add(_ n: WrappedVec3, _ c: WrappedVec3, _ q: [CGPoint], _ col: Color, _ st: Color? = nil, _ lw: CGFloat = 0, glossy: Double = 0, extra: Double = 0) {
                        let toCam = cam.pos - c
                        guard WrappedVec3.dot(n, toCam) > 0 else { return }
                        let ndotl = max(0.0, WrappedVec3.dot(n, lightDir))
                        let shade = 0.56 + 0.44 * ndotl
                        let spec: Double
                        if glossy > 0 {
                            let halfV = (lightDir + toCam.normalized).normalized
                            spec = pow(max(0.0, WrappedVec3.dot(n, halfV)), 14.0) * glossy + extra
                        } else {
                            spec = extra
                        }
                        faces.append(Face(quad: q, color: col.opacity(shade * reveal), stroke: st, lw: lw, spec: spec * reveal))
                    }
                    add(uA * -1, (bBL + bTL + fTL + fBL) * 0.25, [pBBL, pFBL, pFTL, pBTL], theme.accentDeep)
                    add(uA, (bBR + bTR + fTR + fBR) * 0.25, [pFBR, pBBR, pBTR, pFTR], theme.accentDeep, .white.opacity(0.09 * reveal), 0.45)
                    add(vA * -1, (bBL + bBR + fBR + fBL) * 0.25, [pBBL, pBBR, pFBR, pFBL], theme.accent, .white.opacity(0.11 * reveal), 0.45)
                    add(vA, (bTL + bTR + fTR + fTL) * 0.25, [pFTL, pFTR, pBTR, pBTL], theme.accentBright, .white.opacity(0.24 * reveal), 0.5, glossy: 0.22, extra: waveGlow * 0.5)
                    add(nA * -1, (bBL + bBR + bTR + bTL) * 0.25, [pBBL, pBTL, pBTR, pBBR], baseFill, .white.opacity(0.14 * reveal), 0.45, glossy: 0.24, extra: waveGlow * 0.6)
                    add(nA, (fBL + fBR + fTR + fTL) * 0.25, [pFBL, pFBR, pFTR, pFTL], baseFill,
                        .white.opacity((tile.isMilestone ? 0.44 : 0.18) * reveal), 0.55,
                        glossy: tile.isMilestone ? 0.36 : 0.28, extra: waveGlow)
                    list.append(DominoDraw(depth: cam.depth(hinge + vA * halfTile + nA * (thick * 0.5)),
                                           softShadow: softSh.count == 4 ? softSh : nil,
                                           coreShadow: coreSh.count == 4 ? coreSh : nil, faces: faces))
                }

                for item in list.sorted(by: { $0.depth > $1.depth }) {
                    if let sq = item.softShadow { ctx.fill(wrappedPolyPath(sq), with: .color(.black.opacity(0.14 * reveal))) }
                    if let cq = item.coreShadow { ctx.fill(wrappedPolyPath(cq), with: .color(.black.opacity(0.24 * reveal))) }
                    for f in item.faces {
                        let p = wrappedPolyPath(f.quad)
                        ctx.fill(p, with: .color(f.color))
                        if f.spec > 0.015 { ctx.fill(p, with: .color(.white.opacity(min(0.45, f.spec)))) }
                        if let st = f.stroke { ctx.stroke(p, with: .color(st), lineWidth: f.lw) }
                    }
                }
            }
        }
    }
}

/// Clean original 2D rounded-bar chart with 120Hz staggered spring rise & soft peak glow (no clutter tracks or badges).
private struct Wrapped2DBarStage: View {
    enum Axis { case perBar([String]), ticks([String]) }

    let ratios: [Double]
    let highlightIndex: Int
    let axis: Axis
    let theme: AppThemeColor
    let pal: WrappedPalette
    var animated: Bool = true
    var revealDelay: Double = 0

    var body: some View {
        let n = max(1, ratios.count)
        let stagger = n <= 7 ? 0.048 : (n <= 12 ? 0.032 : 0.016)
        let growDur = n <= 12 ? 0.56 : 0.48
        let gap: CGFloat = n <= 7 ? 10 : (n <= 12 ? 6 : 3.5)
        let normalFill = theme.heatmapColor(level: 2, scheme: pal.scheme)
        VStack(spacing: 10) {
            WrappedClock(span: revealDelay + Double(n) * stagger + growDur + 0.08, animated: animated) { elapsed, isStatic in
                Canvas { ctx, size in
                    let barW = max(4, (size.width - gap * CGFloat(n - 1)) / CGFloat(n))
                    let corner: CGFloat = n > 12 ? barW * 0.5 : min(barW * 0.42, n <= 7 ? 9 : 6)
                    let maxH = max(12, size.height - 4)

                    for idx in 0..<n {
                        let raw = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - (revealDelay + Double(idx) * stagger)) / growDur))
                        if raw <= 0.001 { continue }
                        let grow = isStatic ? 1.0 : max(0.001, Double(wrappedSpringOvershoot(CGFloat(raw))))
                        let alpha = isStatic ? 1.0 : min(1.0, raw * 2.5)
                        let minH: CGFloat = n > 12 ? barW : 10
                        let h = min(maxH, max(minH, maxH * CGFloat(max(0.06, ratios[idx])) * CGFloat(grow)))
                        let x = CGFloat(idx) * (barW + gap)
                        let rect = CGRect(x: x, y: size.height - h, width: barW, height: h)
                        let path = Path(roundedRect: rect, cornerRadius: corner)
                        let isPeak = idx == highlightIndex

                        if isPeak {
                            ctx.drawLayer { layer in
                                layer.addFilter(.shadow(color: pal.bright.opacity(0.65 * alpha), radius: 10, x: 0, y: 0))
                                layer.fill(path, with: .color(pal.bright.opacity(alpha)))
                            }
                        } else {
                            ctx.fill(path, with: .color(normalFill.opacity(0.88 * alpha)))
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)

            switch axis {
            case .perBar(let labels):
                HStack(spacing: gap) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { idx, label in
                        Text(label)
                            .font(.system(size: n <= 7 ? 11 : 9.5, weight: idx == highlightIndex ? .bold : .medium))
                            .monospacedDigit()
                            .foregroundStyle(idx == highlightIndex ? pal.bright : pal.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            case .ticks(let ticks):
                HStack {
                    ForEach(Array(ticks.enumerated()), id: \.offset) { idx, tick in
                        Text(tick).font(.system(size: 10, weight: .medium)).monospacedDigit().foregroundStyle(pal.secondary)
                        if idx < ticks.count - 1 { Spacer(minLength: 0) }
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
    }
}

private struct Wrapped3DPeakFloorStage: View {
    let theme: AppThemeColor
    var animated: Bool = true
    var revealDelay: Double = 0

    var body: some View {
        WrappedClock(span: revealDelay + 1.40, animated: animated) { elapsed, isStatic in
            Canvas { ctx, size in
                let w = Double(size.width), h = Double(size.height)
                let camT = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - revealDelay) / 1.25))
                let camEase = 1.0 - pow(1.0 - camT, 3.0)
                let maxR = 3.15, focal = min(w, h) * 1.28, finalElev = 42.0 * .pi / 180.0
                let finalDist = max((maxR * focal) / max(1.0, w * 0.42) + maxR * 0.45,
                                    (maxR * sin(finalElev) * focal) / max(1.0, h * 0.36) + maxR * cos(finalElev), 9.6)
                let cam = WrappedCamera3D(target: .init(x: 0, y: 0, z: 0), dist: finalDist * (0.88 + 0.12 * camEase),
                                          elevRad: (20.0 + 22.0 * camEase) * .pi / 180, yawRad: (-22.0 + 22.0 * camEase) * .pi / 180,
                                          focal: focal, centerX: w * 0.5, centerY: h * 0.48)
                for (idx, targetR) in [0.90, 1.65, 2.40, maxR].enumerated() {
                    let localT = isStatic ? 1.0 : min(1.0, max(0.0, (elapsed - (revealDelay + Double(idx) * 0.09)) / 0.72))
                    if localT <= 0.01 { continue }
                    let r = targetR * (1.0 - pow(1.0 - localT, 3.0))
                    let pts = (0...56).compactMap { s in cam.project(.init(x: r * cos(Double(s) / 56.0 * .pi * 2), y: r * sin(Double(s) / 56.0 * .pi * 2), z: 0)) }
                    ctx.stroke(wrappedPolyPath(pts), with: .color(theme.accentBright.opacity((0.34 - Double(idx) * 0.065) * localT)), lineWidth: idx == 0 ? 1.8 : 1.1)
                }
            }
        }
    }
}

// MARK: - Kinetic Bars, Crest & Unified Entrance Modifiers

private struct WrappedSegmentRibbon: View {
    let items: [(Double, Color)]
    let height, cornerRadius: CGFloat
    let leadDelay: Double
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { geo in
            let total = max(0.01, items.reduce(0) { $0 + $1.0 })
            let usable = max(1, geo.size.width - CGFloat(max(0, items.count - 1)) * 4)
            HStack(spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(item.1)
                        .frame(width: max(8, usable * (item.0 / total)), height: height)
                        .wrappedSweepX(delay: leadDelay + Double(idx) * 0.08, duration: 0.68, reduceMotion: reduceMotion)
                }
            }
        }
        .frame(height: height)
    }
}

private struct WrappedRankTrack: View {
    let ratio: Double
    let trackColor, fillColor: Color
    let delay: Double
    let reduceMotion: Bool

    var body: some View {
        GeometryReader { g in
            Capsule(style: .continuous).fill(trackColor).overlay(alignment: .leading) {
                Capsule(style: .continuous).fill(fillColor).frame(width: max(6, g.size.width * min(1, max(0, ratio))))
                    .wrappedSweepX(delay: delay, duration: 0.72, reduceMotion: reduceMotion)
            }
        }
        .frame(height: 4.5)
    }
}

private struct WrappedWatermarkCrest: View {
    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) * 0.44, c = CGPoint(x: size.width / 2, y: size.height / 2)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .foreground, style: StrokeStyle(lineWidth: size.width * 0.09))
            var arch = Path()
            arch.move(to: CGPoint(x: c.x - r * 0.56, y: c.y + r * 0.08))
            arch.addCurve(to: CGPoint(x: c.x + r * 0.56, y: c.y + r * 0.08),
                          control1: CGPoint(x: c.x - r * 0.56, y: c.y - r * 0.60), control2: CGPoint(x: c.x + r * 0.56, y: c.y - r * 0.60))
            ctx.stroke(arch, with: .foreground, style: StrokeStyle(lineWidth: size.width * 0.07, lineCap: .round))
            let cw = r * 0.27, ch = r * 0.52
            ctx.fill(Path(roundedRect: CGRect(x: c.x - r * 0.68, y: c.y - r * 0.04, width: cw, height: ch), cornerRadius: cw / 2), with: .foreground)
            ctx.fill(Path(roundedRect: CGRect(x: c.x + r * 0.68 - cw, y: c.y - r * 0.04, width: cw, height: ch), cornerRadius: cw / 2), with: .foreground)
        }
    }
}

private struct WrappedSweepXModifier: ViewModifier {
    let delay, duration: Double
    let reduceMotion: Bool
    @State private var active = false
    func body(content: Content) -> some View {
        let on = reduceMotion || active
        content.scaleEffect(x: on ? 1 : 0.001, y: 1, anchor: .leading).opacity(on ? 1 : 0.01)
            .task {
                guard !reduceMotion else { active = true; return }
                try? await Task.sleep(for: .seconds(max(0.02, delay)))
                guard !Task.isCancelled else { return }
                withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: duration)) { active = true }
            }
    }
}

private struct WrappedEnterModifier: ViewModifier {
    let delay: Double
    let animation: Animation
    let rotX, rotY: Double
    let scale, offsetY, perspective: CGFloat
    let reduceMotion: Bool
    @State private var settled = false

    func body(content: Content) -> some View {
        let on = reduceMotion || settled
        content.opacity(on ? 1 : 0).scaleEffect(on ? 1 : scale)
            .rotation3DEffect(.degrees(on ? 0 : rotX), axis: (x: 1, y: 0, z: 0), perspective: perspective)
            .rotation3DEffect(.degrees(on ? 0 : rotY), axis: (x: 0, y: 1, z: 0), perspective: perspective)
            .offset(y: on ? 0 : offsetY)
            .task {
                guard !reduceMotion else { settled = true; return }
                try? await Task.sleep(for: .seconds(max(0.02, delay)))
                guard !Task.isCancelled else { return }
                withAnimation(animation) { settled = true }
            }
    }
}

private extension View {
    func wrappedCard(cornerRadius: CGFloat, pal: WrappedPalette) -> some View {
        background(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(pal.fill))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(pal.border, lineWidth: 1))
    }
    func wrappedSweepX(delay: Double, duration: Double, reduceMotion: Bool) -> some View {
        modifier(WrappedSweepXModifier(delay: delay, duration: duration, reduceMotion: reduceMotion))
    }
    func wrappedPopUp(_ index: Int, lead: Double, reduceMotion: Bool) -> some View {
        wrappedPopUp(delay: lead + Double(index) * 0.085, reduceMotion: reduceMotion)
    }
    func wrappedPopUp(delay: Double, reduceMotion: Bool) -> some View {
        modifier(WrappedEnterModifier(delay: delay, animation: .timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.56),
                                      rotX: 0, rotY: 0, scale: 1, offsetY: 22, perspective: 0.55, reduceMotion: reduceMotion))
    }
    func wrappedPopScale(_ index: Int, lead: Double, reduceMotion: Bool) -> some View {
        wrappedPopScale(delay: lead + Double(index) * 0.085, reduceMotion: reduceMotion)
    }
    func wrappedPopScale(delay: Double, reduceMotion: Bool) -> some View {
        modifier(WrappedEnterModifier(delay: delay, animation: .spring(duration: 0.62, bounce: 0.34),
                                      rotX: 0, rotY: 0, scale: 0.74, offsetY: 14, perspective: 0.55, reduceMotion: reduceMotion))
    }
    func wrapped3DCamera(delay: Double, duration: Double = 0.92, rotX: Double = 24, rotY: Double = 0,
                         scale: CGFloat = 0.88, offsetY: CGFloat = 24, perspective: CGFloat = 0.55, reduceMotion: Bool) -> some View {
        modifier(WrappedEnterModifier(delay: delay, animation: .timingCurve(0.16, 1.0, 0.3, 1.0, duration: duration),
                                      rotX: rotX, rotY: rotY, scale: scale, offsetY: offsetY, perspective: perspective, reduceMotion: reduceMotion))
    }
}

// MARK: - Easing Curves & 9 Distinct Full-Bleed 120Hz Graphic Wipes

private func wrappedSpringOvershoot(_ t: CGFloat) -> CGFloat {
    let u = min(1, max(0, t)) - 1.0
    return 1.0 + 2.70158 * u * u * u + 1.70158 * u * u
}

private func wipeEaseInOut(_ t: CGFloat) -> CGFloat {
    let x = min(1, max(0, t))
    return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
}

private func wipeSweepWithHold(_ p: CGFloat) -> CGFloat {
    let x = min(1, max(0, p))
    return x < 0.45 ? 0.5 * wipeEaseInOut(x / 0.45) : (x <= 0.55 ? 0.5 : 0.5 + 0.5 * wipeEaseInOut((x - 0.55) / 0.45))
}

private func wipeBellWithHold(_ p: CGFloat) -> CGFloat {
    let x = min(1, max(0, p))
    return x < 0.45 ? wipeEaseInOut(x / 0.45) : (x <= 0.55 ? 1.0 : 1.0 - wipeEaseInOut((x - 0.55) / 0.45))
}

private struct WrappedActiveWipe: Equatable {
    let id: Int
    let kind: WrappedWipeKind
    let startDate: Date
    let duration: TimeInterval
}

private enum WrappedWipeKind: Int, CaseIterable {
    case dualArcWave, staggeredBands, liquidCurtain, squircleIris, equalizerShutters, diagonalBlade, acousticRings, splitAperture, horizonRibbon
}

private struct WrappedTimelineWipeOverlay: View {
    let wipe: WrappedActiveWipe
    let cDeep, cMid, cBright: Color

    var body: some View {
        TimelineView(.animation) { ctx in
            let progress = CGFloat(min(1.0, max(0.0, ctx.date.timeIntervalSince(wipe.startDate) / max(0.1, wipe.duration))))
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                switch wipe.kind {
                case .dualArcWave:
                    let oy = (1.06 - wipeSweepWithHold(progress) * 2.52) * h
                    ZStack {
                        CurvedArcWaveShape(arch: 95).fill(cMid).frame(width: w, height: h * 1.42).offset(y: oy)
                        CurvedArcWaveShape(arch: 120).fill(cBright).frame(width: w, height: h * 1.32).offset(y: oy + h * 0.12)
                    }
                case .staggeredBands:
                    VStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { i in
                            let l = min(1, max(0, (progress - CGFloat(i) * 0.075) / 0.85))
                            Rectangle().fill([cDeep, cMid, cBright][i]).offset(x: (-1.06 + wipeSweepWithHold(l) * 2.12) * w)
                        }
                    }
                case .liquidCurtain:
                    let oy = (1.06 - wipeSweepWithHold(progress) * 2.54) * h
                    ZStack {
                        LiquidWaveCurtainShape(phase: 0).fill(cDeep).frame(width: w, height: h * 1.44).offset(y: oy)
                        LiquidWaveCurtainShape(phase: 1.8).fill(cBright).frame(width: w, height: h * 1.32).offset(y: oy + h * 0.12)
                    }
                case .squircleIris:
                    let full = hypot(w, h) / 110.0 + 1.4
                    let sc: CGFloat = progress < 0.46 ? 0.01 + wipeEaseInOut(progress / 0.46) * full
                        : (progress <= 0.56 ? full : full + wipeEaseInOut((progress - 0.56) / 0.44) * 2.6)
                    let rot = progress < 0.46 ? Double(wipeEaseInOut(progress / 0.46)) * 12.0
                        : (progress <= 0.56 ? 12.0 : 12.0 + Double(wipeEaseInOut((progress - 0.56) / 0.44)) * 8.0)
                    RoundedRectangle(cornerRadius: 34, style: .continuous).fill(cBright).frame(width: 120, height: 120)
                        .scaleEffect(sc).rotationEffect(.degrees(rot))
                        .opacity(progress <= 0.56 ? 1.0 : Double(1.0 - wipeEaseInOut((progress - 0.56) / 0.44)))
                        .position(x: w * 0.5, y: h * 0.46)
                case .equalizerShutters:
                    HStack(spacing: 0) {
                        ForEach(0..<5, id: \.self) { i in
                            let l = min(1, max(0, (progress - CGFloat(i) * 0.05) / 0.80))
                            Rectangle().fill(i == 2 ? cBright : ((i == 1 || i == 3) ? cMid : cDeep))
                                .scaleEffect(x: 1, y: max(0.001, wipeBellWithHold(l)), anchor: l < 0.5 ? .bottom : .top)
                        }
                    }
                case .diagonalBlade:
                    LinearGradient(colors: [cDeep, cBright, cMid], startPoint: .leading, endPoint: .trailing)
                        .frame(width: w * 1.65, height: h * 1.75).rotationEffect(.degrees(-18))
                        .offset(x: (-1.65 + wipeSweepWithHold(progress) * 3.30) * w).position(x: w * 0.5, y: h * 0.5)
                case .acousticRings:
                    let full = hypot(w, h) / 88.0 + 1.5
                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            let l = min(1, max(0, (progress - CGFloat(i) * 0.075) / 0.85))
                            let sc = l < 0.5 ? 0.01 + wipeEaseInOut(l / 0.5) * full : full + wipeEaseInOut((l - 0.5) / 0.5) * 2.4
                            Circle().fill([cDeep, cMid, cBright][i]).frame(width: 96, height: 96).scaleEffect(sc)
                                .opacity(l <= 0.52 ? 1.0 : Double(1.0 - wipeEaseInOut((l - 0.52) / 0.48)))
                        }
                    }.position(x: w * 0.5, y: h * 0.5)
                case .splitAperture:
                    let cover = wipeBellWithHold(progress)
                    VStack(spacing: 0) {
                        Rectangle().fill(cMid).frame(height: max(0, h * 0.52 * cover))
                        Spacer(minLength: 0)
                        Rectangle().fill(cBright).frame(height: max(0, h * 0.52 * cover))
                    }
                case .horizonRibbon:
                    VStack(spacing: -24) {
                        CurvedArcWaveShape(arch: 64).fill(cBright).frame(height: h * 0.48)
                        Rectangle().fill(cMid).frame(height: h * 0.46)
                        Rectangle().fill(cDeep).frame(height: h * 0.48)
                    }.offset(y: (1.06 - wipeSweepWithHold(progress) * 2.44) * h)
                }
            }
        }
    }
}

private struct CurvedArcWaveShape: Shape {
    let arch: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: arch))
        p.addQuadCurve(to: CGPoint(x: rect.width, y: arch * 1.15), control: CGPoint(x: rect.width * 0.52, y: -arch * 0.35))
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}

private struct LiquidWaveCurtainShape: Shape {
    let phase: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 68 + sin(phase) * 42))
        for step in 1...24 {
            let u = CGFloat(step) / 24.0
            p.addLine(to: CGPoint(x: u * rect.width, y: 68 + sin(u * .pi * 2.4 + phase) * 42))
        }
        p.addLine(to: CGPoint(x: rect.width, y: rect.height))
        p.addLine(to: CGPoint(x: 0, y: rect.height))
        p.closeSubpath()
        return p
    }
}
