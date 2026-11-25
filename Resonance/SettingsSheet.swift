import SwiftUI
import UIKit

enum AppAppearancePreference: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var uiInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    var title: String {
        switch self {
        case .system: L10n.tr("settings.appearance.system")
        case .light: L10n.tr("settings.appearance.light")
        case .dark: L10n.tr("settings.appearance.dark")
        }
    }

    static func resolved(rawValue: Int) -> AppAppearancePreference {
        #if targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-ResonanceForceDark") { return .dark }
        if args.contains("-ResonanceForceLight") { return .light }
        #endif
        return AppAppearancePreference(rawValue: rawValue) ?? .system
    }

    @MainActor static func applyToWindows(_ preference: AppAppearancePreference) {
        let style = preference.uiInterfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
                var controller = window.rootViewController
                while let presented = controller?.presentedViewController {
                    presented.overrideUserInterfaceStyle = .unspecified
                    controller = presented
                }
            }
        }
    }
}

enum AppIconOption: String, CaseIterable, Identifiable {
    case sapphireWave = "default"
    case sunsetWave = "AppIconSunset"
    case auroraWave = "AppIconAurora"
    case obsidianWave = "AppIconObsidian"
    case roseQuartz = "AppIconRoseQuartz"
    case swissMono = "AppIconSwissMono"
    case liquidRipple = "AppIconLiquidRipple"
    case violetOrb = "AppIconVioletOrb"
    case amberSun = "AppIconAmberSun"
    case copperCoil = "AppIconCopperCoil"
    case prismSpectrum = "AppIconPrismSpectrum"
    case emeraldPulse = "AppIconEmeraldPulse"
    case vinylCraft = "AppIconVinyl"
    case crystalFork = "AppIconCrystalFork"
    case titaniumDial = "AppIconTitaniumDial"

    var id: String { rawValue }

    var alternateIconName: String? {
        self == .sapphireWave ? nil : rawValue
    }

    var previewAssetName: String {
        switch self {
        case .sapphireWave: "IconPreview_01"
        case .sunsetWave: "IconPreview_02"
        case .auroraWave: "IconPreview_03"
        case .obsidianWave: "IconPreview_04"
        case .roseQuartz: "IconPreview_05"
        case .swissMono: "IconPreview_06"
        case .liquidRipple: "IconPreview_07"
        case .violetOrb: "IconPreview_08"
        case .amberSun: "IconPreview_09"
        case .copperCoil: "IconPreview_10"
        case .prismSpectrum: "IconPreview_11"
        case .emeraldPulse: "IconPreview_12"
        case .vinylCraft: "IconPreview_13"
        case .crystalFork: "IconPreview_14"
        case .titaniumDial: "IconPreview_15"
        }
    }

    var localizedTitle: String {
        switch self {
        case .sapphireWave: L10n.tr("icon.name.01")
        case .sunsetWave: L10n.tr("icon.name.02")
        case .auroraWave: L10n.tr("icon.name.03")
        case .obsidianWave: L10n.tr("icon.name.04")
        case .roseQuartz: L10n.tr("icon.name.05")
        case .swissMono: L10n.tr("icon.name.06")
        case .liquidRipple: L10n.tr("icon.name.07")
        case .violetOrb: L10n.tr("icon.name.08")
        case .amberSun: L10n.tr("icon.name.09")
        case .copperCoil: L10n.tr("icon.name.10")
        case .prismSpectrum: L10n.tr("icon.name.11")
        case .emeraldPulse: L10n.tr("icon.name.12")
        case .vinylCraft: L10n.tr("icon.name.13")
        case .crystalFork: L10n.tr("icon.name.14")
        case .titaniumDial: L10n.tr("icon.name.15")
        }
    }

    static func from(alternateIconName: String?) -> AppIconOption {
        guard let name = alternateIconName else { return .sapphireWave }
        return AppIconOption(rawValue: name) ?? .sapphireWave
    }
}

struct SettingsSheet: View {
    @ObservedObject var store: ListeningStore
    let hasActiveFilter: Bool
    var previewReport: ListeningReport = ListeningReport()
    var previewSignature: ListeningSignature = ListeningSignature(report: ListeningReport())
    var previewPersona: AcousticPersona = AcousticPersona(report: ListeningReport())
    var previewDevices: [DeviceListeningTotal] = []
    let onResetFilters: () -> Void
    let onApplyDefaultRange: (ListeningRange) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("defaultListeningRange") private var defaultRangeRaw: Int = ListeningRange.all.rawValue
    @AppStorage("appLanguage") private var appLanguageRaw: String = AppLanguagePreference.system.rawValue
    @AppStorage("allHeadphonesHeroStyle") private var heroStyleRaw: String = LiquidHeroStyle.cleanGlassIsland.rawValue
    @State private var activeAppIcon: AppIconOption = .from(alternateIconName: UIApplication.shared.alternateIconName)

    private var activeHeroStyle: LiquidHeroStyle {
        LiquidHeroStyle(rawValue: heroStyleRaw) ?? .cleanGlassIsland
    }

    private let selectableDefaultRanges: [ListeningRange] = [.all, .year, .quarter, .month, .week]

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private var isHealthConnectedWithData: Bool {
        store.healthAvailable && (!store.samples.isEmpty || store.cachedLaunch != nil)
    }

    private var healthStatusColor: Color {
        if !store.healthAvailable { return Palette.volume }
        if isHealthConnectedWithData { return Palette.teal }
        if store.didRequest { return Palette.amber }
        return Palette.subtleInk
    }

    private var healthStatusTitle: String {
        if !store.healthAvailable { return L10n.tr("settings.health.unavailable") }
        if !store.samples.isEmpty { return L10n.tr("settings.health.connected") }
        if store.cachedLaunch != nil { return L10n.tr("settings.health.cached") }
        if store.didRequest { return L10n.tr("settings.health.no_records") }
        return L10n.tr("settings.health.not_connected")
    }

    private var healthStatusDetail: String? {
        if !store.samples.isEmpty {
            return L10n.fmt("settings.health.summary_fmt", store.samples.count.formatted(), store.headphones.count)
        }
        if let cached = store.cachedLaunch {
            return L10n.fmt("settings.health.cached_fmt", cached.headphones.count)
        }
        return nil
    }

    var body: some View {
        let _ = appLanguageRaw // ensure SwiftUI refreshes labels live when language changes
        NavigationStack {
            Form {
                // Section 1: Apple Health Connection Status & Direct Authorization Guidance
                Section(L10n.tr("settings.section.health")) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(healthStatusColor)
                            .frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(healthStatusTitle)
                                .font(.subheadline.weight(.semibold))
                                .accessibilityIdentifier("settings-health-status")
                            if let detail = healthStatusDetail {
                                Text(detail)
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.muted)
                            }
                            if let lastRead = store.lastRead, isHealthConnectedWithData {
                                Text(L10n.fmt("menu.last_sync_fmt", L10n.timeHM(lastRead)))
                                    .font(.caption2)
                                    .monospacedDigit()
                                    .foregroundStyle(Palette.subtleInk)
                            }
                        }
                        Spacer()
                        if store.isLoading {
                            ProgressView()
                        }
                    }
                    .padding(.vertical, 2)

                    if isHealthConnectedWithData {
                        Button {
                            TactileEngine.shared.faderDetent()
                            Task { await store.refresh() }
                        } label: {
                            Label(L10n.tr("menu.refresh"), systemImage: "arrow.clockwise")
                        }
                        .disabled(store.isLoading)
                        .accessibilityIdentifier("settings-refresh-health")

                        Button {
                            if let url = URL(string: "x-apple-health://") { openURL(url) }
                        } label: {
                            HStack {
                                Label(L10n.tr("onboarding.open_health"), systemImage: "heart.fill")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Palette.subtleInk)
                            }
                        }
                        .accessibilityIdentifier("settings-open-health-app")

                        if hasActiveFilter {
                            Button {
                                TactileEngine.shared.lockConfirm()
                                onResetFilters()
                                dismiss()
                            } label: {
                                Label(L10n.tr("menu.reset_filters"), systemImage: "arrow.uturn.backward")
                            }
                        }
                    } else {
                        // Not authorized or 0 readable samples -> Clear guided steps + 1-tap connect / open Apple Health
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("settings.health.guide_title"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                            authStepRow("1", L10n.tr("settings.health.guide_step1"))
                            authStepRow("2", L10n.tr("settings.health.guide_step2"))
                            authStepRow("3", L10n.tr("settings.health.guide_step3"))
                        }
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("settings-health-guide")

                        if store.healthAvailable {
                            Button {
                                TactileEngine.shared.lockConfirm()
                                Task {
                                    if store.needsHealthAuthPrompt {
                                        await store.request()
                                    } else {
                                        await store.refresh()
                                    }
                                }
                            } label: {
                                Label(
                                    store.needsHealthAuthPrompt ? L10n.tr("menu.connect") : L10n.tr("onboarding.retry_read"),
                                    systemImage: store.needsHealthAuthPrompt ? "heart.text.square" : "arrow.clockwise"
                                )
                            }
                            .disabled(store.isLoading)
                            .accessibilityIdentifier("settings-connect-health")
                        }

                        Button {
                            if let url = URL(string: "x-apple-health://") { openURL(url) }
                        } label: {
                            HStack {
                                Label(L10n.tr("settings.health.open_to_enable"), systemImage: "heart.fill")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Palette.subtleInk)
                            }
                        }
                        .accessibilityIdentifier("settings-open-health-app")
                    }
                }

                // Section 2: Working Display, Haptics & Top-10 Language Preferences
                Section(L10n.tr("settings.section.preferences")) {
                    Picker(selection: $defaultRangeRaw) {
                        ForEach(selectableDefaultRanges) { item in
                            Text(item.label).tag(item.rawValue)
                        }
                    } label: {
                        Label(L10n.tr("settings.default_range"), systemImage: "calendar")
                    }
                    .onChange(of: defaultRangeRaw) { _, newVal in
                        TactileEngine.shared.faderDetent()
                        if let parsed = ListeningRange(rawValue: newVal), parsed != .custom {
                            onApplyDefaultRange(parsed)
                        }
                    }

                    Picker(selection: $appearanceRaw) {
                        ForEach(AppAppearancePreference.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    } label: {
                        Label(L10n.tr("settings.appearance"), systemImage: "circle.lefthalf.filled")
                    }
                    .onChange(of: appearanceRaw) { _, newVal in
                        let pref = AppAppearancePreference.resolved(rawValue: newVal)
                        AppAppearancePreference.applyToWindows(pref)
                        TactileEngine.shared.faderDetent()
                    }
                    .accessibilityIdentifier("settings-appearance-picker")

                    NavigationLink {
                        HeroStyleGalleryView(
                            selectedRaw: $heroStyleRaw,
                            previewReport: previewReport,
                            previewSignature: previewSignature,
                            previewPersona: previewPersona,
                            previewDevices: previewDevices,
                            duration: L10n.duration
                        )
                    } label: {
                        LabeledContent {
                            Text(activeHeroStyle.title)
                                .lineLimit(1)
                                .padding(.trailing, -6)
                        } label: {
                            Label(L10n.tr("settings.hero_style"), systemImage: "sparkles.rectangle.stack")
                        }
                    }
                    .accessibilityIdentifier("settings-hero-style-link")

                    NavigationLink {
                        AppIconGalleryView(activeIcon: $activeAppIcon)
                    } label: {
                        LabeledContent {
                            Text(activeAppIcon.localizedTitle)
                                .lineLimit(1)
                                .padding(.trailing, -6)
                        } label: {
                            Label(L10n.tr("settings.app_icon"), systemImage: "app.grid")
                        }
                    }
                    .accessibilityIdentifier("settings-app-icon-link")

                    Picker(selection: $appLanguageRaw) {
                        ForEach(AppLanguagePreference.allCases) { lang in
                            Text(lang.nativeTitle).tag(lang.rawValue)
                        }
                    } label: {
                        Label(L10n.tr("settings.language"), systemImage: "globe")
                    }
                    .onChange(of: appLanguageRaw) { _, _ in
                        TactileEngine.shared.faderDetent()
                    }
                    .accessibilityIdentifier("settings-language-picker")
                }

                // Section 3: Methodology & About (Single concise offline note!)
                Section {
                    NavigationLink {
                        ScrollView {
                            MethodologyContent()
                                .padding(.horizontal, 18)
                                .padding(.vertical, 16)
                                .frame(maxWidth: 600)
                                .frame(maxWidth: .infinity)
                        }
                        .background(Palette.canvas)
                        .navigationTitle(L10n.tr("menu.methodology"))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button(L10n.tr("common.done")) { dismiss() }
                                    .accessibilityIdentifier("settings-done-button")
                            }
                        }
                    } label: {
                        Label(L10n.tr("menu.methodology"), systemImage: "info.circle")
                    }
                    .accessibilityIdentifier("settings-methodology-link")

                    LabeledContent {
                        Text(appVersion)
                            .monospacedDigit()
                    } label: {
                        Label(L10n.tr("settings.version"), systemImage: "app.badge.checkmark")
                    }
                } header: {
                    Text(L10n.tr("settings.section.about"))
                } footer: {
                    Text(L10n.tr("settings.offline_footer"))
                }
            }
            .navigationTitle(L10n.tr("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { dismiss() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .onAppear {
            AppAppearancePreference.applyToWindows(AppAppearancePreference.resolved(rawValue: appearanceRaw))
        }
        .task {
            activeAppIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
            await store.checkAuthorizationRequestStatus()
        }
    }

    private func authStepRow(_ step: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(step)
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Palette.accent)
                .frame(width: 18, height: 18)
                .background(Palette.accent.opacity(0.13), in: Circle())
            Text(text)
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - 15-Icon Native App Icon Studio Gallery

struct AppIconGalleryView: View {
    @Binding var activeIcon: AppIconOption
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale
    @State private var switchingIcon: AppIconOption?
    @State private var errorNotice: String?

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                // Active Icon Live Spotlight Card
                SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 0) {
                    HStack(spacing: 16) {
                        Image(activeIcon.previewAssetName)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 17, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(scheme == .dark ? 0.16 : 0.10), lineWidth: 0.7)
                            }
                            .shadow(color: Color.black.opacity(scheme == .dark ? 0.42 : 0.14), radius: 12, y: 6)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(L10n.tr("settings.app_icon.current"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                                if activeIcon == .sapphireWave {
                                    Text(L10n.tr("settings.app_icon.default_badge"))
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Palette.muted)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(Palette.innerWell, in: Capsule())
                                }
                            }
                            Text(activeIcon.localizedTitle)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.primary)
                                .accessibilityIdentifier("app-icon-active-title")
                        }
                        Spacer(minLength: 0)
                    }
                }

                if let errorNotice {
                    Text(errorNotice)
                        .font(.caption)
                        .foregroundStyle(Palette.volume)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }

                // Balanced 3 × 5 Icon Collection Grid (15 curated designs)
                SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 0) {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(Array(AppIconOption.allCases.enumerated()), id: \.element.id) { idx, option in
                            iconTile(option, index: idx + 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 34)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.canvas)
        .navigationTitle(L10n.tr("settings.app_icon"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
        }
    }

    private func iconTile(_ option: AppIconOption, index: Int) -> some View {
        let isSelected = activeIcon == option
        let isBusy = switchingIcon == option
        return Button {
            selectIcon(option)
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    Image(option.previewAssetName)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: 74, height: 74)
                        .clipShape(RoundedRectangle(cornerRadius: 17.5, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 17.5, style: .continuous)
                                .strokeBorder(
                                    Color.primary.opacity(scheme == .dark ? 0.16 : 0.09),
                                    lineWidth: 0.7
                                )
                        }
                        .padding(3.5)
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 20.5, style: .continuous)
                                    .strokeBorder(Palette.accent, lineWidth: 2.2)
                            }
                        }
                        .shadow(
                            color: Color.black.opacity(scheme == .dark ? 0.34 : 0.11),
                            radius: isSelected ? 10 : 6,
                            y: isSelected ? 5 : 3
                        )

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white, Palette.accent)
                            .offset(x: 3, y: 3)
                    } else if isBusy {
                        ProgressView()
                            .scaleEffect(0.75)
                            .padding(4)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                }

                Text(option.localizedTitle)
                    .font(.caption.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? Palette.accent : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
        .disabled(switchingIcon != nil)
        .accessibilityLabel(option.localizedTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("app-icon-option-\(index)")
    }

    private func selectIcon(_ option: AppIconOption) {
        guard option != activeIcon, switchingIcon == nil else { return }
        guard UIApplication.shared.supportsAlternateIcons else { return }
        errorNotice = nil
        switchingIcon = option
        TactileEngine.shared.faderDetent()
        Task { @MainActor in
            defer { switchingIcon = nil }
            do {
                try await UIApplication.shared.setAlternateIconName(option.alternateIconName)
                TactileEngine.shared.lockConfirm()
                withAnimation(reduceMotion ? nil : Motion.fluid) {
                    activeIcon = option
                }
            } catch {
                // Keep UI synchronized with system state if user cancelled or OS rejected
                activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
                errorNotice = error.localizedDescription
            }
        }
    }
}
