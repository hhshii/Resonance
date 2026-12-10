import SwiftUI
import UIKit

enum AppAppearancePreference: Int, CaseIterable, Identifiable {
    case system = 0, light = 1, dark = 2

    var id: Int { rawValue }
    var colorScheme: ColorScheme? { self == .system ? nil : (self == .light ? .light : .dark) }
    var uiInterfaceStyle: UIUserInterfaceStyle { self == .system ? .unspecified : (self == .light ? .light : .dark) }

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
        for window in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap(\.windows) {
            window.overrideUserInterfaceStyle = style
            var controller = window.rootViewController
            while let presented = controller?.presentedViewController {
                presented.overrideUserInterfaceStyle = .unspecified
                controller = presented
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
    var alternateIconName: String? { self == .sapphireWave ? nil : rawValue }
    var previewAssetName: String { String(format: "IconPreview_%02d", (Self.allCases.firstIndex(of: self) ?? 0) + 1) }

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
        alternateIconName.flatMap(AppIconOption.init(rawValue:)) ?? .sapphireWave
    }
}

private enum SettingsDestination: Hashable { case health, notifications, headphones, themeColor, appIcon, methodology }
private func badgeRGB(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

struct SettingsSheet: View {
    let store: ListeningStore
    let hasActiveFilter: Bool
    var annualWrapped: AnnualWrappedReport? = nil
    var onOpenAnnualWrapped: (() -> Void)? = nil
    let onResetFilters: () -> Void
    let onApplyDefaultRange: (ListeningRange) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("appThemeColor") private var themeColorRaw: String = AppThemeColor.sapphire.rawValue
    @AppStorage("defaultListeningRange") private var defaultRangeRaw: Int = ListeningRange.all.rawValue
    @State private var activeAppIcon: AppIconOption = .from(alternateIconName: UIApplication.shared.alternateIconName)
    @State private var briefingCenter = ListeningBriefingCenter.shared
    @State private var selectedDestination: SettingsDestination?

    private static let selectableDefaultRanges: [ListeningRange] = [.all, .year, .quarter, .month, .week]
    private static let appStoreURL = URL(string: "https://apps.apple.com/app/id6839256369")!
    private static let appStoreReviewURL = URL(string: "https://apps.apple.com/app/id6839256369?action=write-review")!

    private var activeThemeColor: AppThemeColor { AppThemeColor.resolved(rawValue: themeColorRaw) }
    private var compactPath: Binding<[SettingsDestination]> {
        Binding(get: { selectedDestination.map { [$0] } ?? [] }, set: { selectedDestination = $0.last })
    }

    private var appVersion: String {
        let parts = ["CFBundleShortVersionString", "CFBundleVersion"]
            .compactMap { Bundle.main.infoDictionary?[$0] as? String }
            .filter { !$0.isEmpty }
        return parts.count == 2 ? "\(parts[0]) (\(parts[1]))" : (parts.first ?? "—")
    }

    private var manageHeadphonesSummary: String {
        if !store.excludedHeadphones.isEmpty { return L10n.fmt("settings.manage_headphones.excluded_summary_fmt", store.excludedHeadphones.count) }
        if !store.managedHeadphones.isEmpty { return L10n.fmt("settings.manage_headphones.all_count_fmt", store.managedHeadphones.count) }
        return L10n.tr("settings.manage_headphones.none")
    }

    private var healthRowSummary: String {
        if !store.healthAvailable { return L10n.tr("settings.health.unavailable") }
        if store.totalSampleCount > 0 { return L10n.fmt("settings.health.records_count_fmt", store.totalSampleCount.formatted()) }
        if store.cachedLaunch != nil { return L10n.tr("settings.health.cached") }
        if store.didRequest { return L10n.tr("settings.health.no_records") }
        return L10n.tr("settings.health.not_connected")
    }

    @ViewBuilder
    private func destinationView(_ dest: SettingsDestination) -> some View {
        switch dest {
        case .health: AppleHealthDetailView(store: store, activeIcon: activeAppIcon, onDone: { dismiss() })
        case .notifications: NotificationSettingsView(store: store, onDone: { dismiss() })
        case .headphones: ManageHeadphonesView(store: store, onDone: { dismiss() })
        case .themeColor: ThemeColorGalleryView(selectedRaw: $themeColorRaw, onDone: { dismiss() })
        case .appIcon: AppIconGalleryView(activeIcon: $activeAppIcon, onDone: { dismiss() })
        case .methodology:
            ScrollView {
                MethodologyContent().settingsScrollColumn(maxWidth: 640, top: 16, bottom: 16)
            }
            .background(Palette.canvas)
            .settingsSubpageChrome(title: L10n.tr("menu.methodology"), onDone: { dismiss() })
        }
    }

    private func rowLabel(_ title: String, badge: SettingsRowIconBadge, primaryText: Bool = false) -> some View {
        Label { if primaryText { Text(title).foregroundStyle(.primary) } else { Text(title) } } icon: { badge }
    }

    private func summaryLink(
        _ dest: SettingsDestination, title: String, value: String, badge: SettingsRowIconBadge, isCompact: Bool, id: String
    ) -> some View {
        NavigationLink(value: dest) {
            LabeledContent {
                Text(value).monospacedDigit().lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .padding(.trailing, isCompact && !typeSize.isAccessibilitySize ? -6 : 0)
            } label: { rowLabel(title, badge: badge) }
        }
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private func settingsSections(isCompact: Bool) -> some View {
        let activeTheme = activeThemeColor
        let singleLine = typeSize.isAccessibilitySize ? nil : 1
        let valuePad: CGFloat = isCompact && !typeSize.isAccessibilitySize ? -6 : 0

        if let wrapped = annualWrapped, wrapped.hasData, AnnualWrappedConfig.isSeasonalBannerVisible(), let onOpenAnnualWrapped {
            Section {
                Button {
                    TactileEngine.shared.faderDetent(accent: true)
                    dismiss()
                    onOpenAnnualWrapped()
                } label: {
                    LabeledContent {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(activeTheme.accent.opacity(0.68))
                            .flipsForRightToLeftLayoutDirection(true)
                    } label: {
                        SettingsWrappedRowLabel(
                            title: L10n.fmt("wrapped.banner.title_fmt", String(wrapped.year)),
                            theme: activeTheme
                        )
                    }
                }
                .tint(.primary)
                .accessibilityIdentifier("settings-annual-wrapped-2026")
            }
        }

        Section(L10n.tr("settings.section.health")) {
            NavigationLink(value: SettingsDestination.health) {
                LabeledContent {
                    if store.isLoading && store.totalSampleCount == 0 {
                        ProgressView()
                    } else {
                        Text(healthRowSummary).monospacedDigit().lineLimit(singleLine).padding(.trailing, valuePad)
                    }
                } label: {
                    Label { Text(L10n.tr("settings.health.nav_title")) } icon: { AppleHealthIconBadge(size: 29) }
                }
            }
            .accessibilityIdentifier("settings-health-status")

            if hasActiveFilter {
                Button {
                    TactileEngine.shared.lockConfirm()
                    onResetFilters()
                    dismiss()
                } label: {
                    rowLabel(L10n.tr("menu.reset_filters"), badge: .init(symbol: "arrow.uturn.backward", colors: [badgeRGB(1.00, 0.64, 0.14), badgeRGB(0.96, 0.42, 0.08)]))
                }
            }
        }

        Section(L10n.tr("settings.section.preferences")) {
            Picker(selection: $defaultRangeRaw) {
                ForEach(Self.selectableDefaultRanges) { item in
                    Text(item == .all ? L10n.tr("common.all") : item.label).tag(item.rawValue)
                }
            } label: {
                rowLabel(L10n.tr("settings.default_range"), badge: .init(symbol: "calendar", colors: [badgeRGB(1.00, 0.39, 0.36), badgeRGB(0.90, 0.18, 0.25)]))
            }
            .accessibilityIdentifier("settings-default-range-picker")

            summaryLink(.notifications, title: L10n.tr("settings.notifications.title"), value: briefingCenter.settingsRowSummary, badge: .notifications, isCompact: isCompact, id: "settings-notifications-link")
            summaryLink(.headphones, title: L10n.tr("settings.manage_headphones.title"), value: manageHeadphonesSummary, badge: .init(symbol: "headphones", colors: [badgeRGB(0.24, 0.62, 1.00), badgeRGB(0.03, 0.40, 0.96)]), isCompact: isCompact, id: "settings-manage-headphones-link")

            Picker(selection: $appearanceRaw) {
                ForEach(AppAppearancePreference.allCases) { mode in Text(mode.title).tag(mode.rawValue) }
            } label: {
                rowLabel(L10n.tr("settings.appearance"), badge: .init(symbol: "circle.lefthalf.filled", colors: [badgeRGB(0.49, 0.42, 0.99), badgeRGB(0.32, 0.25, 0.88)]))
            }
            .onChange(of: appearanceRaw) { _, newVal in
                AppAppearancePreference.applyToWindows(AppAppearancePreference.resolved(rawValue: newVal))
                TactileEngine.shared.faderDetent()
            }
            .accessibilityIdentifier("settings-appearance-picker")

            NavigationLink(value: SettingsDestination.themeColor) {
                LabeledContent {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(LinearGradient(colors: [activeTheme.accentBright, activeTheme.accent], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 14, height: 14)
                            .overlay { Circle().strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.6) }
                        Text(activeTheme.localizedTitle).lineLimit(singleLine)
                    }
                    .padding(.trailing, valuePad)
                } label: {
                    rowLabel(L10n.tr("settings.theme_color"), badge: .init(
                        symbol: "paintpalette.fill",
                        colors: [badgeRGB(1.00, 0.34, 0.56), badgeRGB(1.00, 0.62, 0.18), badgeRGB(0.18, 0.78, 0.56), badgeRGB(0.18, 0.54, 0.99)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                }
            }
            .accessibilityIdentifier("settings-theme-color-link")

            NavigationLink(value: SettingsDestination.appIcon) {
                LabeledContent {
                    Text(activeAppIcon.localizedTitle).lineLimit(singleLine).padding(.trailing, valuePad)
                } label: {
                    Label { Text(L10n.tr("settings.app_icon")) } icon: { AppIconSquircle(assetName: activeAppIcon.previewAssetName, size: 29) }
                }
            }
            .accessibilityIdentifier("settings-app-icon-link")
        }

        Section(L10n.tr("settings.section.about")) {
            NavigationLink(value: SettingsDestination.methodology) {
                rowLabel(L10n.tr("menu.methodology"), badge: .init(symbol: "info.circle.fill", colors: [badgeRGB(0.22, 0.84, 0.52), badgeRGB(0.06, 0.64, 0.38)]))
            }
            .accessibilityIdentifier("settings-methodology-link")

            ShareLink(item: Self.appStoreURL, subject: Text(L10n.tr("app.title")), message: Text(L10n.tr("poster.brand.slogan"))) {
                rowLabel(L10n.tr("settings.share_app"), badge: .init(symbol: "square.and.arrow.up", colors: [badgeRGB(0.22, 0.62, 1.00), badgeRGB(0.04, 0.42, 0.96)], symbolScale: 0.43, symbolOffsetY: -1.5), primaryText: true)
            }
            .tint(.primary)
            .accessibilityIdentifier("settings-share-app-link")

            Button {
                TactileEngine.shared.faderDetent()
                openURL(Self.appStoreReviewURL)
            } label: {
                rowLabel(L10n.tr("settings.rate_app"), badge: .init(symbol: "star.fill", colors: [badgeRGB(1.00, 0.72, 0.16), badgeRGB(0.96, 0.48, 0.08)]), primaryText: true)
            }
            .tint(.primary)
            .accessibilityIdentifier("settings-rate-app-button")

            LabeledContent { Text(appVersion).monospacedDigit() } label: {
                rowLabel(L10n.tr("settings.version"), badge: .init(symbol: "app.badge.checkmark.fill", colors: [badgeRGB(0.58, 0.62, 0.70), badgeRGB(0.38, 0.42, 0.50)]))
            }
        }
    }

    var body: some View {
        let activeTheme = activeThemeColor
        Group {
            if horizontalSizeClass == .regular && !typeSize.isAccessibilitySize {
                NavigationSplitView(columnVisibility: .constant(.all)) {
                    List(selection: $selectedDestination) { settingsSections(isCompact: false) }
                        .listStyle(.insetGrouped)
                        .navigationTitle(L10n.tr("settings.title"))
                        .navigationBarTitleDisplayMode(.inline)
                        .navigationSplitViewColumnWidth(min: 290, ideal: 340)
                        .toolbar(removing: .sidebarToggle)
                } detail: {
                    NavigationStack { destinationView(selectedDestination ?? .health) }.id(selectedDestination ?? .health)
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                NavigationStack(path: compactPath) {
                    Form { settingsSections(isCompact: true) }
                        .navigationDestination(for: SettingsDestination.self) { destinationView($0) }
                        .settingsSubpageChrome(title: L10n.tr("settings.title"), onDone: { dismiss() })
                }
            }
        }
        .onChange(of: defaultRangeRaw) { _, newValue in
            TactileEngine.shared.faderDetent()
            if let range = ListeningRange(rawValue: newValue), range != .custom { onApplyDefaultRange(range) }
        }
        .presentationSizing(.page)
        .tint(activeTheme.accent)
        .environment(\.appThemeColor, activeTheme)
        .presentationCornerRadius(32)
        .onAppear { AppAppearancePreference.applyToWindows(AppAppearancePreference.resolved(rawValue: appearanceRaw)) }
        .task {
            activeAppIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
            await store.checkAuthorizationRequestStatus()
            await briefingCenter.refreshAuthorizationStatus()
        }
    }
}

// MARK: - Shared Settings Badges & Chrome Helpers

private struct SettingsWrappedRowLabel: View {
    let title: String
    let theme: AppThemeColor

    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shimmerSweep = false
    @State private var sparkleTrigger = 0

    private var isDark: Bool { scheme == .dark }

    private var baseTitleGradient: LinearGradient {
        if contrast == .increased {
            return LinearGradient(colors: [Color.primary, Color.primary], startPoint: .leading, endPoint: .trailing)
        }
        let colors: [Color] = isDark
            ? [theme.accentBright, theme.accent, theme.accentBright]
            : [theme.accentDeep, theme.accent, theme.accentDeep]
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    var body: some View {
        Label {
            let text = Text(title).fontWeight(.semibold)
            text
                .foregroundStyle(baseTitleGradient)
                .overlay {
                    if !reduceMotion && contrast != .increased {
                        GeometryReader { geo in
                            let w = max(1, geo.size.width)
                            let bandW = max(36, w * 0.42)
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: (isDark ? Color.white : theme.accentBright).opacity(isDark ? 0.58 : 0.72), location: 0.50),
                                    .init(color: .clear, location: 1.0),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: bandW)
                            .offset(x: shimmerSweep ? w + bandW : -bandW)
                        }
                        .mask(text)
                        .allowsHitTesting(false)
                    }
                }
        } icon: {
            let shape = RoundedRectangle(cornerRadius: 29 * 0.26, style: .continuous)
            ZStack {
                shape.fill(LinearGradient(colors: [theme.accentBright, theme.accent, theme.accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay {
                        shape.strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom),
                            lineWidth: 0.6
                        )
                    }
                Image(systemName: "sparkles")
                    .font(.system(size: 29 * 0.50, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
                    .symbolEffect(.pulse.byLayer, options: .speed(1.1), value: sparkleTrigger)
            }
            .frame(width: 29, height: 29)
            .accessibilityHidden(true)
        }
        .task(id: reduceMotion) {
            shimmerSweep = false
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                sparkleTrigger += 1
                try? await Task.sleep(for: .milliseconds(120))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.25)) { shimmerSweep = true }
                try? await Task.sleep(for: .milliseconds(3300))
                guard !Task.isCancelled else { return }
                var tx = Transaction(); tx.disablesAnimations = true
                withTransaction(tx) { shimmerSweep = false }
            }
        }
    }
}

struct SettingsRowIconBadge: View {
    static let notifications = SettingsRowIconBadge(symbol: "bell.badge.fill", colors: [badgeRGB(1.00, 0.36, 0.32), badgeRGB(0.90, 0.16, 0.24)])

    let symbol: String
    let colors: [Color]
    var startPoint: UnitPoint = .top
    var endPoint: UnitPoint = .bottom
    var size: CGFloat = 29
    var symbolScale: CGFloat = 0.50
    var symbolOffsetY: CGFloat = 0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        ZStack {
            shape.fill(LinearGradient(colors: colors, startPoint: startPoint, endPoint: endPoint))
                .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 0.6) }
            Image(systemName: symbol)
                .font(.system(size: size * symbolScale, weight: .semibold)).foregroundStyle(.white)
                .offset(y: symbolOffsetY).shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

struct AppIconSquircle: View {
    let assetName: String
    let size: CGFloat
    var cornerRadius: CGFloat? = nil
    var showBorder: Bool = true
    var shadowRadius: CGFloat = 0
    var shadowY: CGFloat = 0
    var darkShadowOpacity: Double = 0.35
    var lightShadowOpacity: Double = 0.10
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius ?? (size > 40 ? size * 0.24 : size * 0.26), style: .continuous)
        Image(assetName).resizable().interpolation(.high).scaledToFill()
            .frame(width: size, height: size).clipShape(shape)
            .overlay { if showBorder { shape.strokeBorder(Color.primary.opacity(scheme == .dark ? 0.16 : 0.09), lineWidth: size > 40 ? 0.7 : 0.6) } }
            .shadow(color: shadowRadius > 0 ? Color.black.opacity(scheme == .dark ? darkShadowOpacity : lightShadowOpacity) : .clear, radius: shadowRadius, y: shadowY)
            .accessibilityHidden(true)
    }
}

private struct AppleHealthIconBadge: View {
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size > 40 ? size * 0.24 : size * 0.26, style: .continuous)
        ZStack(alignment: .topTrailing) {
            shape.fill(Color.white)
                .overlay { shape.strokeBorder(Color.black.opacity(scheme == .dark ? 0.14 : 0.07), lineWidth: 0.7) }
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.35 : (size > 40 ? 0.10 : 0.05)), radius: size > 40 ? 10 : 2, y: size > 40 ? 4 : 1)
            Image(systemName: "heart.fill").resizable().scaledToFit()
                .frame(width: size * 0.40, height: size * 0.38)
                .foregroundStyle(LinearGradient(colors: [badgeRGB(1.0, 0.36, 0.49), badgeRGB(0.98, 0.14, 0.33)], startPoint: .top, endPoint: .bottom))
                .padding(.top, size * 0.13).padding(.trailing, size * 0.12)
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

private struct CurrentSelectionHeader: View {
    let eyebrow: String
    let eyebrowColor: Color
    let title: String
    let isDefault: Bool
    let titleID: String
    var spacing: CGFloat = 4

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            HStack(spacing: 6) {
                Text(eyebrow).font(.caption2.weight(.semibold)).foregroundStyle(eyebrowColor)
                Text(L10n.tr("settings.app_icon.default_badge"))
                    .font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, 6).padding(.vertical, 1.5)
                    .background(Palette.innerWell, in: Capsule())
                    .opacity(isDefault ? 1 : 0).accessibilityHidden(!isDefault)
            }
            Text(title).font(.title3.weight(.bold)).foregroundStyle(.primary).accessibilityIdentifier(titleID)
        }
    }
}

private extension View {
    func settingsSurfaceActionChrome() -> some View {
        frame(maxWidth: .infinity).padding(.vertical, 15)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 0.6) }
    }

    func settingsSubpageChrome(title: String, onDone: (() -> Void)?) -> some View {
        navigationTitle(title).navigationBarTitleDisplayMode(.inline).settingsDoneToolbar(onDone)
    }

    func settingsScrollColumn(maxWidth: CGFloat = 620, top: CGFloat = 12, bottom: CGFloat = 34) -> some View {
        padding(.horizontal, 18).padding(.top, top).padding(.bottom, bottom).frame(maxWidth: maxWidth).frame(maxWidth: .infinity)
    }
}

// MARK: - Apple Health Data & Sync Detail View

private struct AppleHealthDetailView: View {
    let store: ListeningStore
    let activeIcon: AppIconOption
    var onDone: (() -> Void)? = nil
    @Environment(\.locale) private var locale

    private var needsConnect: Bool { store.needsHealthAuthPrompt && store.healthAvailable }

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                VStack(spacing: 18) {
                    HStack(spacing: 18) {
                        AppleHealthIconBadge(size: 64)
                        Image(systemName: "arrow.forward").font(.title3.weight(.semibold)).foregroundStyle(Palette.subtleInk).accessibilityHidden(true)
                        AppIconSquircle(assetName: activeIcon.previewAssetName, size: 64, cornerRadius: 15.5, shadowRadius: 10, shadowY: 4)
                    }
                    .padding(.top, 10)
                    Text(L10n.tr("settings.health.detail_desc"))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8)
                }

                VStack(spacing: 10) {
                    if store.healthAvailable {
                        Button {
                            TactileEngine.shared.lockConfirm()
                            Task { if store.needsHealthAuthPrompt { await store.request() } else { await store.refresh() } }
                        } label: {
                            actionRowLabel(
                                icon: needsConnect ? "heart.text.square" : "arrow.clockwise",
                                title: needsConnect ? L10n.tr("menu.connect") : L10n.tr("settings.health.reauthorize"),
                                loading: store.isLoading
                            )
                        }
                        .buttonStyle(.plain).disabled(store.isLoading)
                        .accessibilityIdentifier(store.needsHealthAuthPrompt ? "settings-connect-health" : "settings-refresh-health")
                    }

                    NavigationLink { HealthAuthGuideView(activeIcon: activeIcon, onDone: onDone) } label: {
                        actionRowLabel(icon: "book.pages", title: L10n.tr("settings.health.view_guide"))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("settings-health-guide")
                }

                if let error = store.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote.weight(.medium)).foregroundStyle(Palette.volume).fixedSize(horizontal: false, vertical: true)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Palette.volume.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("settings.health.data_section")).font(.footnote.weight(.medium)).foregroundStyle(Palette.muted).padding(.horizontal, 6)

                    SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: "waveform")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
                                .frame(width: 36, height: 36).background(Palette.accent.opacity(0.12), in: Circle()).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2.5) {
                                Text(L10n.tr("settings.health.metric_exposure")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                if !store.managedHeadphones.isEmpty {
                                    Text(L10n.fmt("gear.count_hint_fmt", store.managedHeadphones.count)).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                                }
                            }
                            Spacer(minLength: 8)
                            Text(L10n.fmt("settings.health.records_count_fmt", store.totalSampleCount.formatted()))
                                .font(.subheadline.weight(.bold)).monospacedDigit()
                                .foregroundStyle(store.totalSampleCount > 0 ? .primary : Palette.muted).fixedSize()
                        }
                        .accessibilityElement(children: .combine)

                        if let earliest = store.earliestSampleDate, let latest = store.latestSampleDate {
                            EditorialRule()
                            HStack(alignment: .top, spacing: 0) {
                                recordDateColumn(title: L10n.tr("settings.health.earliest_record"), value: L10n.dateYMD(earliest)).padding(.trailing, 10)
                                Rectangle().fill(Palette.hairline).frame(width: 0.6).padding(.vertical, 2)
                                recordDateColumn(title: L10n.tr("settings.health.latest_record"), value: "\(L10n.dateYMD(latest)) \(L10n.timeHM(latest))", clampSingleLine: true).padding(.leading, 12)
                            }
                        }
                    }

                    if let lastRead = store.lastRead {
                        Text(L10n.fmt("menu.last_sync_fmt", L10n.timeHM(lastRead)))
                            .font(.caption2).monospacedDigit().foregroundStyle(Palette.subtleInk)
                            .frame(maxWidth: .infinity, alignment: .center).padding(.top, 2)
                    }
                }
            }
            .settingsScrollColumn(maxWidth: 600, top: 10, bottom: 34)
        }
        .background(Palette.canvas)
        .settingsSubpageChrome(title: L10n.tr("settings.health.nav_title"), onDone: onDone)
        .task { await store.checkAuthorizationRequestStatus() }
    }

    private func actionRowLabel(icon: String, title: String, loading: Bool = false) -> some View {
        HStack(spacing: 8) {
            if loading { ProgressView().controlSize(.small) } else { Image(systemName: icon).font(.subheadline.weight(.semibold)) }
            Text(title).font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(Palette.accent).settingsSurfaceActionChrome()
    }

    private func recordDateColumn(title: String, value: String, clampSingleLine: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2.weight(.medium)).foregroundStyle(Palette.subtleInk)
            Text(value).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.primary)
                .lineLimit(clampSingleLine ? 1 : nil).minimumScaleFactor(clampSingleLine ? 0.84 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}

// MARK: - Visual Apple Health Authorization Guide

struct HealthAuthGuideModalSheet: View {
    let activeIcon: AppIconOption
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HealthAuthGuideView(activeIcon: activeIcon)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.tr("common.done")) { dismiss() }.accessibilityIdentifier("health-guide-done-button")
                    }
                }
        }
        .presentationCornerRadius(32)
    }
}

struct HealthAuthGuideView: View {
    let activeIcon: AppIconOption
    var onDone: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor

    private var isDark: Bool { scheme == .dark }
    private var skeletonFill: Color { isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06) }

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                stepCard(1, title: L10n.tr("settings.health.visual_step1")) { step1HealthAppHomeMock }
                stepCard(2, title: L10n.tr("settings.health.visual_step2")) { step2HealthAvatarMock }
                stepCard(3, title: L10n.tr("settings.health.visual_step3")) { step3PrivacyAppsMock }
                stepCard(4, title: L10n.tr("settings.health.visual_step4")) { step4AppRowMock }
                stepCard(5, title: L10n.tr("settings.health.visual_step5")) { step5FullAccessMock }

                Button {
                    if let url = URL(string: "x-apple-health://") { openURL(url) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill").font(.subheadline.weight(.semibold)).foregroundStyle(badgeRGB(1.0, 0.22, 0.37))
                        Text(L10n.tr("onboarding.open_health")).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                        Image(systemName: "arrow.up.right").font(.caption2.weight(.bold)).foregroundStyle(Palette.subtleInk)
                    }
                    .settingsSurfaceActionChrome()
                }
                .buttonStyle(.plain).padding(.top, 4).accessibilityIdentifier("settings-open-health-app")
            }
            .settingsScrollColumn(maxWidth: 560, top: 10, bottom: 30)
        }
        .background(Palette.canvas)
        .settingsSubpageChrome(title: L10n.tr("settings.health.guide_nav_title"), onDone: onDone)
    }

    private func stepCard<Content: View>(_ step: Int, title: String, @ViewBuilder screen: () -> Content) -> some View {
        let phoneShape = UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30)
        return SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
            HStack(alignment: .center, spacing: 9) {
                Text("\(step)")
                    .font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(themeColor.onAccentInk(scheme: scheme))
                    .frame(width: 22, height: 22).background(Palette.accent, in: Circle())
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                Capsule().fill(isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.22)).frame(width: 44, height: 11).padding(.top, 10)
                screen().padding(.horizontal, 14).padding(.bottom, 16)
            }
            .frame(width: 214)
            .background(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
            .clipShape(phoneShape)
            .overlay { phoneShape.strokeBorder(isDark ? Color.white.opacity(0.20) : Color.black.opacity(0.16), lineWidth: 3.5) }
            .mask { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.78), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .frame(maxWidth: .infinity).accessibilityHidden(true)
        }
    }

    private var step1HealthAppHomeMock: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            AppleHealthIconBadge(size: 34).padding(3)
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.accent, lineWidth: 2) }
            ForEach(0..<7, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(skeletonFill).frame(width: 34, height: 34)
            }
        }
        .padding(.vertical, 6)
    }

    private var step2HealthAvatarMock: some View {
        VStack(spacing: 10) {
            HStack {
                Text(L10n.tr("settings.health.mock_summary")).font(.system(size: 15, weight: .bold)).foregroundStyle(.primary)
                Spacer()
                ZStack {
                    Circle().fill(Palette.accent.opacity(isDark ? 0.25 : 0.14)).frame(width: 24, height: 24)
                    Image(systemName: "person.crop.circle.fill").font(.system(size: 18)).foregroundStyle(Palette.accent)
                }
                .padding(3).overlay { Circle().strokeBorder(Palette.accent, lineWidth: 1.8) }
            }
            .padding(.horizontal, 2)
            VStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(skeletonFill).frame(height: 36)
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(skeletonFill.opacity(0.7)).frame(height: 26)
            }
        }
    }

    private var step3PrivacyAppsMock: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(L10n.tr("settings.health.mock_privacy_section")).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Palette.muted).padding(.horizontal, 4)
            mockHighlightedRow(label: L10n.tr("settings.health.mock_apps")) {
                Image(systemName: "square.grid.2x2.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.accent).frame(width: 18, height: 18)
            }
            mockSkeletonRow
            mockSkeletonRow
        }
    }

    private var step4AppRowMock: some View {
        VStack(spacing: 8) {
            mockBackHeader(backTitle: L10n.tr("settings.health.mock_apps"))
            mockSkeletonRow
            mockHighlightedRow(label: L10n.tr("app.title")) {
                AppIconSquircle(assetName: activeIcon.previewAssetName, size: 18, cornerRadius: 4.5, showBorder: false)
            }
            mockSkeletonRow
        }
    }

    private var step5FullAccessMock: some View {
        VStack(alignment: .leading, spacing: 8) {
            mockBackHeader(centerTitle: L10n.tr("app.title"))
            Text(L10n.tr("settings.health.mock_hearing")).font(.system(size: 9, weight: .semibold)).foregroundStyle(Palette.subtleInk).padding(.top, 4).padding(.horizontal, 4)
            mockHighlightedRow(label: L10n.tr("settings.health.metric_exposure"), trailingValue: L10n.tr("settings.health.mock_full_access")) {
                Image(systemName: "ear").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.blue)
            }
            .padding(.bottom, 10)
        }
    }

    private func mockBackHeader(backTitle: String? = nil, centerTitle: String? = nil) -> some View {
        ZStack {
            HStack(spacing: 3) {
                Image(systemName: "chevron.backward").font(.system(size: 8, weight: .bold))
                if let backTitle { Text(backTitle).font(.system(size: 9, weight: .medium)) }
                Spacer()
            }
            if let centerTitle { Text(centerTitle).font(.system(size: 9.5, weight: .semibold)) }
        }
        .foregroundStyle(Palette.muted)
    }

    private var mockSkeletonRow: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(skeletonFill).frame(width: 14, height: 14)
            Capsule().fill(skeletonFill).frame(width: 72, height: 7)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(skeletonFill.opacity(0.65), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func mockHighlightedRow<Icon: View>(label: String, trailingValue: String? = nil, @ViewBuilder icon: () -> Icon) -> some View {
        let compact = trailingValue != nil
        return HStack(spacing: compact ? 6 : 8) {
            icon()
            Text(label).font(.system(size: compact ? 10.5 : 11, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
            Spacer(minLength: 4)
            if let trailingValue { Text(trailingValue).font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Palette.accent).lineLimit(1) }
            Image(systemName: "chevron.forward").font(.system(size: compact ? 8 : 8.5, weight: .bold)).foregroundStyle(Palette.subtleInk)
        }
        .padding(.horizontal, 10).padding(.vertical, compact ? 9 : 8)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Palette.accent, lineWidth: 1.6) }
    }
}

// MARK: - 15-Icon Native App Icon Studio Gallery

struct AppIconGalleryView: View {
    @Binding var activeIcon: AppIconOption
    var onDone: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale
    @Environment(\.appThemeColor) private var themeColor
    @State private var switchingIcon: AppIconOption?
    @State private var errorNotice: String?

    private let columns = [GridItem(.adaptive(minimum: 100, maximum: 144), spacing: 14)]

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 0) {
                    HStack(spacing: 16) {
                        AppIconSquircle(assetName: activeIcon.previewAssetName, size: 72, cornerRadius: 17, shadowRadius: 12, shadowY: 6, darkShadowOpacity: 0.42, lightShadowOpacity: 0.14)
                        CurrentSelectionHeader(eyebrow: L10n.tr("settings.app_icon.current"), eyebrowColor: Palette.accent, title: activeIcon.localizedTitle, isDefault: activeIcon == .sapphireWave, titleID: "app-icon-active-title")
                        Spacer(minLength: 0)
                    }
                }

                if let errorNotice {
                    Text(errorNotice).font(.caption).foregroundStyle(Palette.volume).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                }

                SculptedBentoCard(padding: 18, cornerRadius: 28, spacing: 0) {
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(Array(AppIconOption.allCases.enumerated()), id: \.element.id) { idx, option in
                            iconTile(option, index: idx + 1)
                        }
                    }
                }
            }
            .settingsScrollColumn()
        }
        .background(Palette.canvas)
        .settingsSubpageChrome(title: L10n.tr("settings.app_icon"), onDone: onDone)
        .onAppear { activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName) }
    }

    private func iconTile(_ option: AppIconOption, index: Int) -> some View {
        let isSelected = activeIcon == option
        return Button { selectIcon(option) } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    AppIconSquircle(assetName: option.previewAssetName, size: 74, cornerRadius: 17.5).padding(3.5)
                        .overlay { if isSelected { RoundedRectangle(cornerRadius: 20.5, style: .continuous).strokeBorder(Palette.accent, lineWidth: 2.2) } }
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.34 : 0.11), radius: isSelected ? 10 : 6, y: isSelected ? 5 : 3)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(themeColor.onAccentInk(scheme: scheme), Palette.accent)
                            .offset(x: 3, y: 3)
                    } else if switchingIcon == option {
                        ProgressView().scaleEffect(0.75).padding(4).background(.ultraThinMaterial, in: Circle())
                    }
                }
                Text(option.localizedTitle)
                    .font(.caption.weight(isSelected ? .bold : .medium)).foregroundStyle(isSelected ? Palette.accent : .primary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.94))
        .disabled(switchingIcon != nil)
        .accessibilityLabel(option.localizedTitle).accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("app-icon-option-\(index)")
    }

    private func selectIcon(_ option: AppIconOption) {
        guard option != activeIcon, switchingIcon == nil, UIApplication.shared.supportsAlternateIcons else { return }
        errorNotice = nil
        switchingIcon = option
        TactileEngine.shared.faderDetent()
        Task { @MainActor in
            defer { switchingIcon = nil }
            do {
                try await UIApplication.shared.setAlternateIconName(option.alternateIconName)
                TactileEngine.shared.lockConfirm()
                withAnimation(reduceMotion ? nil : Motion.fluid) { activeIcon = option }
            } catch {
                activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
                errorNotice = error.localizedDescription
            }
        }
    }
}

// MARK: - Curated 8-Theme Acoustic Accent Studio Gallery

struct ThemeColorGalleryView: View {
    @Binding var selectedRaw: String
    var onDone: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var activeTheme: AppThemeColor { AppThemeColor.resolved(rawValue: selectedRaw) }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)
    private let previewWave: [Double] = [0.14, 0.22, 0.68, 0.96, 0.52, 0.78, 0.64, 0.34, 0.72, 0.84, 0.42]
    private let previewBars: [Double] = [0.48, 0.72, 0.56, 0.94, 0.68, 0.84, 0.62]
    private let previewHeatLevels: [Int] = [0, 1, 2, 1, 3, 4, 2, 1, 3, 2, 4, 3]

    private func themeGradient(_ theme: AppThemeColor) -> LinearGradient {
        LinearGradient(colors: [theme.accentBright, theme.accent, theme.accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        let _ = locale
        let theme = activeTheme
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                livePreviewCard(theme: theme)
                SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 16) {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(AppThemeColor.allCases) { option in swatchTile(option, isSelected: option == theme) }
                    }
                }
                Text(L10n.tr("settings.theme_color.preview_hint"))
                    .font(.caption).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
            }
            .settingsScrollColumn()
        }
        .background {
            ZStack(alignment: .top) {
                Palette.canvas
                RadialGradient(colors: theme.stageSpotlight(scheme: scheme), center: UnitPoint(x: 0.5, y: 0.08), startRadius: 10, endRadius: 340)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: theme)
            }
            .ignoresSafeArea()
        }
        .settingsSubpageChrome(title: L10n.tr("settings.theme_color"), onDone: onDone)
    }

    private func livePreviewCard(theme: AppThemeColor) -> some View {
        ZStack(alignment: .top) {
            RadialGradient(colors: theme.stageSpotlight(scheme: scheme).map { $0.opacity(0.55) }, center: UnitPoint(x: 0.5, y: 0.12), startRadius: 8, endRadius: 220)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 10) {
                    Circle().fill(themeGradient(theme)).frame(width: 34, height: 34)
                        .overlay { Image(systemName: "waveform").font(.system(size: 14, weight: .bold)).foregroundStyle(theme.onAccentInk(scheme: scheme)) }
                        .shadow(color: theme.accent.opacity(0.32), radius: 8, y: 3)
                    CurrentSelectionHeader(eyebrow: L10n.tr("settings.theme_color.current"), eyebrowColor: theme.accent, title: theme.localizedTitle, isDefault: theme == .sapphire, titleID: "theme-color-active-title", spacing: 2)
                    Spacer(minLength: 4)
                    Text("24h").font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(theme.onAccentInk(scheme: scheme))
                        .padding(.horizontal, 11).padding(.vertical, 5).background(theme.accent, in: Capsule())
                }

                HStack(spacing: 12) {
                    SmoothAreaWaveCanvas(values: previewWave, strokeColors: [theme.accentBright, theme.accent], fillTopOpacity: 0.32, lineWidth: 2.4)
                        .frame(height: 62).padding(10)
                        .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(alignment: .bottom, spacing: 5) {
                        ForEach(Array(previewBars.enumerated()), id: \.offset) { idx, frac in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(LinearGradient(colors: idx == 3 ? [theme.accentBright, theme.accent] : [theme.accent.opacity(0.65), theme.accentDeep.opacity(0.40)], startPoint: .top, endPoint: .bottom))
                                .frame(maxWidth: .infinity).frame(height: max(10, 56 * frac))
                        }
                    }
                    .frame(height: 62, alignment: .bottom).padding(10)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                HStack(spacing: 4.5) {
                    ForEach(Array(previewHeatLevels.enumerated()), id: \.offset) { _, lvl in
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(theme.heatmapColor(level: lvl, scheme: scheme))
                            .frame(maxWidth: .infinity).frame(height: 14)
                    }
                }
            }
            .padding(20)
        }
        .sculptedCardChrome(cornerRadius: 28, scheme: scheme)
        .animation(reduceMotion ? nil : Motion.fluid, value: theme)
    }

    private func swatchTile(_ option: AppThemeColor, isSelected: Bool) -> some View {
        Button {
            guard option.rawValue != selectedRaw else { return }
            TactileEngine.shared.faderDetent()
            Palette.setTheme(option)
            withAnimation(reduceMotion ? nil : Motion.fluid) { selectedRaw = option.rawValue }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(themeGradient(option)).frame(width: 48, height: 48)
                        .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.0) }
                        .shadow(color: option.accent.opacity(isSelected ? 0.38 : 0.16), radius: isSelected ? 10 : 5, y: isSelected ? 4 : 2)
                    if isSelected {
                        Image(systemName: "checkmark").font(.system(size: 16, weight: .bold))
                            .foregroundStyle(option.onAccentInk(scheme: scheme))
                            .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
                .padding(4)
                .overlay { if isSelected { Circle().strokeBorder(option.accent, lineWidth: 2.2) } }

                Text(option.localizedTitle)
                    .font(.caption.weight(isSelected ? .bold : .medium)).foregroundStyle(isSelected ? option.accent : .primary)
                    .lineLimit(1).minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
        .accessibilityLabel(option.localizedTitle).accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("theme-color-option-\(option.rawValue)")
    }
}

// MARK: - Manage Headphones Studio

struct ManageHeadphonesView: View {
    let store: ListeningStore
    var onDone: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        let _ = locale
        let allDevices = store.managedHeadphones

        Group {
            if allDevices.isEmpty {
                ScrollView(showsIndicators: false) {
                    SculptedBentoCard(padding: 24, cornerRadius: 28) {
                        ContentUnavailableView { Label(L10n.tr("settings.manage_headphones.empty_title"), systemImage: "headphones") } description: {
                            Text(L10n.tr("settings.manage_headphones.empty_desc"))
                        }
                    }
                    .settingsScrollColumn(top: 20, bottom: 20)
                }
                .background(Palette.canvas)
            } else {
                List {
                    Section {
                        ForEach(Array(allDevices.enumerated()), id: \.element.id) { idx, headphone in
                            headphoneRow(headphone, index: idx, among: allDevices)
                        }
                    } footer: {
                        Text(L10n.tr("settings.manage_headphones.footer")).font(.caption).foregroundStyle(Palette.muted)
                    }

                    if !store.excludedDeviceIDs.isEmpty {
                        Section {
                            Button {
                                TactileEngine.shared.lockConfirm()
                                withAnimation(reduceMotion ? nil : Motion.fluid) { store.restoreAllExcludedHeadphones() }
                            } label: {
                                Text(L10n.tr("settings.manage_headphones.enable_all"))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent).frame(maxWidth: .infinity)
                            }
                            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                            .listRowBackground(Palette.surface)
                            .accessibilityIdentifier("manage-headphones-enable-all")
                        }
                    }
                }
                .listStyle(.insetGrouped).scrollContentBackground(.hidden)
                .background(Palette.canvas).contentMargins(.top, 10, for: .scrollContent)
            }
        }
        .settingsSubpageChrome(title: L10n.tr("settings.manage_headphones.title"), onDone: onDone)
    }

    private func headphoneRow(_ headphone: Headphones, index: Int, among allDevices: [Headphones]) -> some View {
        let isIncluded = !store.isHeadphoneExcluded(headphone.id)
        let seconds = store.managedDeviceSeconds[headphone.id] ?? 0
        let metaParts = [headphone.displaySubtitle, seconds > 0 ? L10n.duration(seconds) : nil].compactMap { $0 }
        let name = headphone.disambiguatedName(among: allDevices)

        return HStack(spacing: 11) {
            HardwareProductView(kind: headphone.visualKind, assetName: headphone.productAssetName, size: 34)
                .frame(width: 36, height: 36).opacity(isIncluded ? 1.0 : 0.38)
            VStack(alignment: .leading, spacing: 1.5) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(isIncluded ? .primary : Palette.muted).lineLimit(1)
                if !metaParts.isEmpty {
                    Text(metaParts.joined(separator: " · ")).font(.caption).monospacedDigit()
                        .foregroundStyle(isIncluded ? Palette.muted : Palette.subtleInk).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Toggle(name, isOn: Binding(get: { !store.isHeadphoneExcluded(headphone.id) }, set: { newValue in
                withAnimation(reduceMotion ? nil : Motion.fluid) { store.setHeadphoneIncluded(headphone, included: newValue) }
            }))
            .labelsHidden().tint(Palette.accent).accessibilityIdentifier("manage-headphone-toggle-\(index)")
        }
        .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
        .listRowBackground(Palette.surface).listRowSeparatorTint(Palette.hairline)
    }
}
