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

private enum SettingsSplitDestination: Hashable {
    case health
    case notifications
    case headphones
    case themeColor
    case appIcon
    case methodology
}

struct SettingsSheet: View {
    let store: ListeningStore
    let hasActiveFilter: Bool
    let onResetFilters: () -> Void
    let onApplyDefaultRange: (ListeningRange) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("appColorScheme") private var appearanceRaw: Int = AppAppearancePreference.system.rawValue
    @AppStorage("appThemeColor") private var themeColorRaw: String = AppThemeColor.sapphire.rawValue
    @AppStorage("defaultListeningRange") private var defaultRangeRaw: Int = ListeningRange.all.rawValue
    @State private var activeAppIcon: AppIconOption = .from(alternateIconName: UIApplication.shared.alternateIconName)
    @State private var briefingCenter = ListeningBriefingCenter.shared
    @State private var splitSelection: SettingsSplitDestination? = .health

    private var activeThemeColor: AppThemeColor {
        AppThemeColor.resolved(rawValue: themeColorRaw)
    }

    private let selectableDefaultRanges: [ListeningRange] = [.all, .year, .quarter, .month, .week]
    private static let appStoreURL = URL(string: "https://apps.apple.com/app/id6839256369")!
    private static let appStoreReviewURL = URL(string: "https://apps.apple.com/app/id6839256369?action=write-review")!

    @ViewBuilder
    private var shareAndRateRows: some View {
        ShareLink(
            item: Self.appStoreURL,
            subject: Text(L10n.tr("app.title")),
            message: Text(L10n.tr("poster.brand.slogan"))
        ) {
            Label {
                Text(L10n.tr("settings.share_app"))
                    .foregroundStyle(.primary)
            } icon: {
                SettingsRowIconBadge(
                    symbol: "square.and.arrow.up",
                    colors: [
                        Color(red: 0.22, green: 0.62, blue: 1.00),
                        Color(red: 0.04, green: 0.42, blue: 0.96)
                    ],
                    symbolScale: 0.43,
                    symbolOffsetY: -1.5
                )
            }
        }
        .tint(.primary)
        .accessibilityIdentifier("settings-share-app-link")

        Button {
            TactileEngine.shared.faderDetent()
            openURL(Self.appStoreReviewURL)
        } label: {
            Label {
                Text(L10n.tr("settings.rate_app"))
                    .foregroundStyle(.primary)
            } icon: {
                SettingsRowIconBadge(
                    symbol: "star.fill",
                    colors: [
                        Color(red: 1.00, green: 0.72, blue: 0.16),
                        Color(red: 0.96, green: 0.48, blue: 0.08)
                    ]
                )
            }
        }
        .tint(.primary)
        .accessibilityIdentifier("settings-rate-app-button")
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String
        let build = info?["CFBundleVersion"] as? String
        switch (version, build) {
        case let (v?, b?) where !v.isEmpty && !b.isEmpty:
            return "\(v) (\(b))"
        case let (v?, _) where !v.isEmpty:
            return v
        case let (_, b?) where !b.isEmpty:
            return b
        default:
            return "—"
        }
    }

    private var manageHeadphonesSummary: String {
        let excludedCount = store.excludedHeadphones.count
        if excludedCount > 0 {
            return L10n.fmt("settings.manage_headphones.excluded_summary_fmt", excludedCount)
        }
        let total = store.managedHeadphones.count
        if total > 0 {
            return L10n.fmt("settings.manage_headphones.all_count_fmt", total)
        }
        return L10n.tr("settings.manage_headphones.none")
    }

    private var healthRowSummary: String {
        if !store.healthAvailable { return L10n.tr("settings.health.unavailable") }
        if store.totalSampleCount > 0 {
            return L10n.fmt("settings.health.records_count_fmt", store.totalSampleCount.formatted())
        }
        if store.cachedLaunch != nil { return L10n.tr("settings.health.cached") }
        if store.didRequest { return L10n.tr("settings.health.no_records") }
        return L10n.tr("settings.health.not_connected")
    }

    @ViewBuilder
    private func splitDestinationView(_ dest: SettingsSplitDestination) -> some View {
        switch dest {
        case .health:
            AppleHealthDetailView(store: store, activeIcon: activeAppIcon, onDone: { dismiss() })
        case .notifications:
            NotificationSettingsView(store: store, onDone: { dismiss() })
        case .headphones:
            ManageHeadphonesView(store: store, onDone: { dismiss() })
        case .themeColor:
            ThemeColorGalleryView(selectedRaw: $themeColorRaw, onDone: { dismiss() })
        case .appIcon:
            AppIconGalleryView(activeIcon: $activeAppIcon, onDone: { dismiss() })
        case .methodology:
            ScrollView {
                MethodologyContent()
                    .padding(.horizontal, 18)
                    .padding(.vertical, 16)
                    .frame(maxWidth: 640)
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
        }
    }

    var body: some View {
        let activeTheme = activeThemeColor
        Group {
            if horizontalSizeClass == .regular {
                // Native iPadOS & iPhone Duo Two-Column Settings Split View
                NavigationSplitView(columnVisibility: .constant(.all)) {
                    List(selection: $splitSelection) {
                        Section(L10n.tr("settings.section.health")) {
                            NavigationLink(value: SettingsSplitDestination.health) {
                                LabeledContent {
                                    if store.isLoading && store.totalSampleCount == 0 {
                                        ProgressView()
                                    } else {
                                        Text(healthRowSummary)
                                            .monospacedDigit()
                                            .lineLimit(1)
                                    }
                                } label: {
                                    Label {
                                        Text(L10n.tr("settings.health.nav_title"))
                                    } icon: {
                                        AppleHealthIconBadge(size: 29)
                                    }
                                }
                            }
                            .accessibilityIdentifier("settings-health-status")

                            if hasActiveFilter {
                                Button {
                                    TactileEngine.shared.lockConfirm()
                                    onResetFilters()
                                    dismiss()
                                } label: {
                                    Label {
                                        Text(L10n.tr("menu.reset_filters"))
                                    } icon: {
                                        SettingsRowIconBadge(
                                            symbol: "arrow.uturn.backward",
                                            colors: [
                                                Color(red: 1.00, green: 0.64, blue: 0.14),
                                                Color(red: 0.96, green: 0.42, blue: 0.08)
                                            ]
                                        )
                                    }
                                }
                            }
                        }

                        Section(L10n.tr("settings.section.preferences")) {
                            Picker(selection: $defaultRangeRaw) {
                                ForEach(selectableDefaultRanges) { item in
                                    Text(item.label).tag(item.rawValue)
                                }
                            } label: {
                                Label {
                                    Text(L10n.tr("settings.default_range"))
                                } icon: {
                                    SettingsRowIconBadge(
                                        symbol: "calendar",
                                        colors: [
                                            Color(red: 1.00, green: 0.39, blue: 0.36),
                                            Color(red: 0.90, green: 0.18, blue: 0.25)
                                        ]
                                    )
                                }
                            }
                            .onChange(of: defaultRangeRaw) { _, newVal in
                                TactileEngine.shared.faderDetent()
                                if let parsed = ListeningRange(rawValue: newVal), parsed != .custom {
                                    onApplyDefaultRange(parsed)
                                }
                            }

                            NavigationLink(value: SettingsSplitDestination.notifications) {
                                LabeledContent {
                                    Text(briefingCenter.settingsRowSummary)
                                        .monospacedDigit()
                                        .lineLimit(1)
                                } label: {
                                    Label {
                                        Text(L10n.tr("settings.notifications.title"))
                                    } icon: {
                                        SettingsRowIconBadge(
                                            symbol: "bell.badge.fill",
                                            colors: [
                                                Color(red: 1.00, green: 0.36, blue: 0.32),
                                                Color(red: 0.90, green: 0.16, blue: 0.24)
                                            ]
                                        )
                                    }
                                }
                            }
                            .accessibilityIdentifier("settings-notifications-link")

                            NavigationLink(value: SettingsSplitDestination.headphones) {
                                LabeledContent {
                                    Text(manageHeadphonesSummary).monospacedDigit().lineLimit(1)
                                } label: {
                                    Label {
                                        Text(L10n.tr("settings.manage_headphones.title"))
                                    } icon: {
                                        SettingsRowIconBadge(
                                            symbol: "headphones",
                                            colors: [
                                                Color(red: 0.24, green: 0.62, blue: 1.00),
                                                Color(red: 0.03, green: 0.40, blue: 0.96)
                                            ]
                                        )
                                    }
                                }
                            }
                            .accessibilityIdentifier("settings-manage-headphones-link")

                            Picker(selection: $appearanceRaw) {
                                ForEach(AppAppearancePreference.allCases) { mode in
                                    Text(mode.title).tag(mode.rawValue)
                                }
                            } label: {
                                Label {
                                    Text(L10n.tr("settings.appearance"))
                                } icon: {
                                    SettingsRowIconBadge(
                                        symbol: "circle.lefthalf.filled",
                                        colors: [
                                            Color(red: 0.49, green: 0.42, blue: 0.99),
                                            Color(red: 0.32, green: 0.25, blue: 0.88)
                                        ]
                                    )
                                }
                            }
                            .onChange(of: appearanceRaw) { _, newVal in
                                let pref = AppAppearancePreference.resolved(rawValue: newVal)
                                AppAppearancePreference.applyToWindows(pref)
                                TactileEngine.shared.faderDetent()
                            }
                            .accessibilityIdentifier("settings-appearance-picker")

                            NavigationLink(value: SettingsSplitDestination.themeColor) {
                                LabeledContent {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [activeTheme.accentBright, activeTheme.accent],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 14, height: 14)
                                        Text(activeTheme.localizedTitle).lineLimit(1)
                                    }
                                } label: {
                                    Label {
                                        Text(L10n.tr("settings.theme_color"))
                                    } icon: {
                                        SettingsRowIconBadge(
                                            symbol: "paintpalette.fill",
                                            colors: [
                                                Color(red: 1.00, green: 0.34, blue: 0.56),
                                                Color(red: 1.00, green: 0.62, blue: 0.18),
                                                Color(red: 0.18, green: 0.78, blue: 0.56),
                                                Color(red: 0.18, green: 0.54, blue: 0.99)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    }
                                }
                            }
                            .accessibilityIdentifier("settings-theme-color-link")

                            NavigationLink(value: SettingsSplitDestination.appIcon) {
                                LabeledContent {
                                    Text(activeAppIcon.localizedTitle).lineLimit(1)
                                } label: {
                                    Label {
                                        Text(L10n.tr("settings.app_icon"))
                                    } icon: {
                                        SettingsActiveAppIconBadge(assetName: activeAppIcon.previewAssetName)
                                    }
                                }
                            }
                            .accessibilityIdentifier("settings-app-icon-link")
                        }

                        Section(L10n.tr("settings.section.about")) {
                            NavigationLink(value: SettingsSplitDestination.methodology) {
                                Label {
                                    Text(L10n.tr("menu.methodology"))
                                } icon: {
                                    SettingsRowIconBadge(
                                        symbol: "info.circle.fill",
                                        colors: [
                                            Color(red: 0.22, green: 0.84, blue: 0.52),
                                            Color(red: 0.06, green: 0.64, blue: 0.38)
                                        ]
                                    )
                                }
                            }
                            .accessibilityIdentifier("settings-methodology-link")

                            shareAndRateRows

                            LabeledContent {
                                Text(appVersion).monospacedDigit()
                            } label: {
                                Label {
                                    Text(L10n.tr("settings.version"))
                                } icon: {
                                    SettingsRowIconBadge(
                                        symbol: "app.badge.checkmark.fill",
                                        colors: [
                                            Color(red: 0.58, green: 0.62, blue: 0.70),
                                            Color(red: 0.38, green: 0.42, blue: 0.50)
                                        ]
                                    )
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .navigationTitle(L10n.tr("settings.title"))
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationSplitViewColumnWidth(min: 290, ideal: 340)
                    .toolbar(removing: .sidebarToggle)
                } detail: {
                    NavigationStack {
                        splitDestinationView(splitSelection ?? .health)
                    }
                    .id(splitSelection ?? .health)
                }
                .navigationSplitViewStyle(.balanced)
                .onAppear {
                    if splitSelection == nil { splitSelection = .health }
                }
            } else {
                NavigationStack {
                    Form {
                // Section 1: Apple Health Data & Detail Drill-down
                Section(L10n.tr("settings.section.health")) {
                    NavigationLink {
                        AppleHealthDetailView(
                            store: store,
                            activeIcon: activeAppIcon,
                            onDone: { dismiss() }
                        )
                    } label: {
                        LabeledContent {
                            if store.isLoading && store.totalSampleCount == 0 {
                                ProgressView()
                            } else {
                                Text(healthRowSummary)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .padding(.trailing, -6)
                            }
                        } label: {
                            Label {
                                Text(L10n.tr("settings.health.nav_title"))
                            } icon: {
                                AppleHealthIconBadge(size: 29)
                            }
                        }
                    }
                    .accessibilityIdentifier("settings-health-status")

                    if hasActiveFilter {
                        Button {
                            TactileEngine.shared.lockConfirm()
                            onResetFilters()
                            dismiss()
                        } label: {
                            Label {
                                Text(L10n.tr("menu.reset_filters"))
                            } icon: {
                                SettingsRowIconBadge(
                                    symbol: "arrow.uturn.backward",
                                    colors: [
                                        Color(red: 1.00, green: 0.64, blue: 0.14),
                                        Color(red: 0.96, green: 0.42, blue: 0.08)
                                    ]
                                )
                            }
                        }
                    }
                }

                // Section 2: Working Display, Haptics & Top-10 Language Preferences
                Section(L10n.tr("settings.section.preferences")) {
                    Picker(selection: $defaultRangeRaw) {
                        ForEach(selectableDefaultRanges) { item in
                            Text(item.label).tag(item.rawValue)
                        }
                    } label: {
                        Label {
                            Text(L10n.tr("settings.default_range"))
                        } icon: {
                            SettingsRowIconBadge(
                                symbol: "calendar",
                                colors: [
                                    Color(red: 1.00, green: 0.39, blue: 0.36),
                                    Color(red: 0.90, green: 0.18, blue: 0.25)
                                ]
                            )
                        }
                    }
                    .onChange(of: defaultRangeRaw) { _, newVal in
                        TactileEngine.shared.faderDetent()
                        if let parsed = ListeningRange(rawValue: newVal), parsed != .custom {
                            onApplyDefaultRange(parsed)
                        }
                    }

                    NavigationLink {
                        NotificationSettingsView(store: store, onDone: { dismiss() })
                    } label: {
                        LabeledContent {
                            Text(briefingCenter.settingsRowSummary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .padding(.trailing, -6)
                        } label: {
                            Label {
                                Text(L10n.tr("settings.notifications.title"))
                            } icon: {
                                SettingsRowIconBadge(
                                    symbol: "bell.badge.fill",
                                    colors: [
                                        Color(red: 1.00, green: 0.36, blue: 0.32),
                                        Color(red: 0.90, green: 0.16, blue: 0.24)
                                    ]
                                )
                            }
                        }
                    }
                    .accessibilityIdentifier("settings-notifications-link")

                    NavigationLink {
                        ManageHeadphonesView(store: store, onDone: { dismiss() })
                    } label: {
                        LabeledContent {
                            Text(manageHeadphonesSummary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .padding(.trailing, -6)
                        } label: {
                            Label {
                                Text(L10n.tr("settings.manage_headphones.title"))
                            } icon: {
                                SettingsRowIconBadge(
                                    symbol: "headphones",
                                    colors: [
                                        Color(red: 0.24, green: 0.62, blue: 1.00),
                                        Color(red: 0.03, green: 0.40, blue: 0.96)
                                    ]
                                )
                            }
                        }
                    }
                    .accessibilityIdentifier("settings-manage-headphones-link")

                    Picker(selection: $appearanceRaw) {
                        ForEach(AppAppearancePreference.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    } label: {
                        Label {
                            Text(L10n.tr("settings.appearance"))
                        } icon: {
                            SettingsRowIconBadge(
                                symbol: "circle.lefthalf.filled",
                                colors: [
                                    Color(red: 0.49, green: 0.42, blue: 0.99),
                                    Color(red: 0.32, green: 0.25, blue: 0.88)
                                ]
                            )
                        }
                    }
                    .onChange(of: appearanceRaw) { _, newVal in
                        let pref = AppAppearancePreference.resolved(rawValue: newVal)
                        AppAppearancePreference.applyToWindows(pref)
                        TactileEngine.shared.faderDetent()
                    }
                    .accessibilityIdentifier("settings-appearance-picker")

                    NavigationLink {
                        ThemeColorGalleryView(selectedRaw: $themeColorRaw, onDone: { dismiss() })
                    } label: {
                        LabeledContent {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [activeTheme.accentBright, activeTheme.accent],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 14, height: 14)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.6)
                                    }
                                Text(activeTheme.localizedTitle)
                                    .lineLimit(1)
                            }
                            .padding(.trailing, -6)
                        } label: {
                            Label {
                                Text(L10n.tr("settings.theme_color"))
                            } icon: {
                                SettingsRowIconBadge(
                                    symbol: "paintpalette.fill",
                                    colors: [
                                        Color(red: 1.00, green: 0.34, blue: 0.56),
                                        Color(red: 1.00, green: 0.62, blue: 0.18),
                                        Color(red: 0.18, green: 0.78, blue: 0.56),
                                        Color(red: 0.18, green: 0.54, blue: 0.99)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            }
                        }
                    }
                    .accessibilityIdentifier("settings-theme-color-link")

                    NavigationLink {
                        AppIconGalleryView(activeIcon: $activeAppIcon, onDone: { dismiss() })
                    } label: {
                        LabeledContent {
                            Text(activeAppIcon.localizedTitle)
                                .lineLimit(1)
                                .padding(.trailing, -6)
                        } label: {
                            Label {
                                Text(L10n.tr("settings.app_icon"))
                            } icon: {
                                SettingsActiveAppIconBadge(assetName: activeAppIcon.previewAssetName)
                            }
                        }
                    }
                    .accessibilityIdentifier("settings-app-icon-link")
                }

                // Section 3: Methodology & About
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
                        Label {
                            Text(L10n.tr("menu.methodology"))
                        } icon: {
                            SettingsRowIconBadge(
                                symbol: "info.circle.fill",
                                colors: [
                                    Color(red: 0.22, green: 0.84, blue: 0.52),
                                    Color(red: 0.06, green: 0.64, blue: 0.38)
                                ]
                            )
                        }
                    }
                    .accessibilityIdentifier("settings-methodology-link")

                    shareAndRateRows

                    LabeledContent {
                        Text(appVersion)
                            .monospacedDigit()
                    } label: {
                        Label {
                            Text(L10n.tr("settings.version"))
                        } icon: {
                            SettingsRowIconBadge(
                                symbol: "app.badge.checkmark.fill",
                                colors: [
                                    Color(red: 0.58, green: 0.62, blue: 0.70),
                                    Color(red: 0.38, green: 0.42, blue: 0.50)
                                ]
                            )
                        }
                    }
                } header: {
                    Text(L10n.tr("settings.section.about"))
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
            }
        }
        .presentationSizing(.page)
        .tint(activeTheme.accent)
        .environment(\.appThemeColor, activeTheme)
        .presentationCornerRadius(32)
        .onAppear {
            AppAppearancePreference.applyToWindows(AppAppearancePreference.resolved(rawValue: appearanceRaw))
        }
        .task {
            activeAppIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
            await store.checkAuthorizationRequestStatus()
            await briefingCenter.refreshAuthorizationStatus()
        }
    }
}

// MARK: - Dedicated Apple Health Data & Sync Detail View

private struct AppleHealthDetailView: View {
    let store: ListeningStore
    let activeIcon: AppIconOption
    var onDone: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale

    private var actionTitle: String {
        store.needsHealthAuthPrompt && store.healthAvailable
            ? L10n.tr("menu.connect")
            : L10n.tr("settings.health.reauthorize")
    }

    private var actionIcon: String {
        store.needsHealthAuthPrompt && store.healthAvailable
            ? "heart.text.square"
            : "arrow.clockwise"
    }

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                // Header Lockup: Apple Health Icon → Resonance Active App Icon
                VStack(spacing: 18) {
                    HStack(spacing: 18) {
                        AppleHealthIconBadge(size: 64)

                        Image(systemName: "arrow.right")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Palette.subtleInk)
                            .accessibilityHidden(true)

                        Image(activeIcon.previewAssetName)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(width: 64, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 15.5, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 15.5, style: .continuous)
                                    .strokeBorder(
                                        Color.primary.opacity(scheme == .dark ? 0.16 : 0.08),
                                        lineWidth: 0.7
                                    )
                            }
                            .shadow(
                                color: Color.black.opacity(scheme == .dark ? 0.35 : 0.10),
                                radius: 10,
                                y: 4
                            )
                    }
                    .padding(.top, 10)

                    Text(L10n.tr("settings.health.detail_desc"))
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)
                }

                // Two Full-Width Action Buttons (Sync / Authorize + Visual Guide)
                VStack(spacing: 10) {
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
                            HStack(spacing: 8) {
                                if store.isLoading {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: actionIcon)
                                        .font(.subheadline.weight(.semibold))
                                }
                                Text(actionTitle)
                                    .font(.subheadline.weight(.semibold))
                            }
                            .foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Palette.hairline, lineWidth: 0.6)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isLoading)
                        .accessibilityIdentifier(store.needsHealthAuthPrompt ? "settings-connect-health" : "settings-refresh-health")
                    }

                    NavigationLink {
                        HealthAuthGuideView(activeIcon: activeIcon, onDone: onDone)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "book.pages")
                                .font(.subheadline.weight(.semibold))
                            Text(L10n.tr("settings.health.view_guide"))
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(Palette.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Palette.hairline, lineWidth: 0.6)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings-health-guide")
                }

                if let error = store.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.volume)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Palette.volume.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Single-Type Authorized Data Card (Tailored to Resonance's sole read-only HealthKit type)
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.tr("settings.health.data_section"))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.muted)
                        .padding(.horizontal, 6)

                    SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: "waveform")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Palette.accent)
                                .frame(width: 36, height: 36)
                                .background(Palette.accent.opacity(0.12), in: Circle())
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 2.5) {
                                Text(L10n.tr("settings.health.metric_exposure"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(
                                    store.managedHeadphones.isEmpty
                                        ? L10n.tr("settings.health.local_readonly_sub")
                                        : "\(L10n.fmt("gear.count_hint_fmt", store.managedHeadphones.count)) · \(L10n.tr("settings.health.local_readonly_sub"))"
                                )
                                .font(.caption)
                                .foregroundStyle(Palette.muted)
                                .lineLimit(2)
                            }

                            Spacer(minLength: 8)

                            Text(L10n.fmt("settings.health.records_count_fmt", store.totalSampleCount.formatted()))
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(store.totalSampleCount > 0 ? .primary : Palette.muted)
                                .fixedSize()
                        }
                        .accessibilityElement(children: .combine)

                        if let earliest = store.earliestSampleDate, let latest = store.latestSampleDate {
                            EditorialRule()

                            HStack(alignment: .top, spacing: 0) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(L10n.tr("settings.health.earliest_record"))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(Palette.subtleInk)
                                    Text(L10n.dateYMD(earliest))
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.trailing, 10)
                                .accessibilityElement(children: .combine)

                                Rectangle()
                                    .fill(Palette.hairline)
                                    .frame(width: 0.6)
                                    .padding(.vertical, 2)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(L10n.tr("settings.health.latest_record"))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(Palette.subtleInk)
                                    Text("\(L10n.dateYMD(latest)) \(L10n.timeHM(latest))")
                                        .font(.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.84)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 12)
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }

                    if let lastRead = store.lastRead {
                        Text(L10n.fmt("menu.last_sync_fmt", L10n.timeHM(lastRead)))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(Palette.subtleInk)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 34)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.canvas)
        .navigationTitle(L10n.tr("settings.health.nav_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
        .task {
            await store.checkAuthorizationRequestStatus()
        }
    }
}

// MARK: - Native iOS Settings Colorful Squircle Icon Badges

private struct SettingsRowIconBadge: View {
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
            shape
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: startPoint,
                        endPoint: endPoint
                    )
                )
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.32), .white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.6
                    )
                }

            Image(systemName: symbol)
                .font(.system(size: size * symbolScale, weight: .semibold))
                .foregroundStyle(.white)
                .offset(y: symbolOffsetY)
                .shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct SettingsActiveAppIconBadge: View {
    let assetName: String
    var size: CGFloat = 29
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        Image(assetName)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    Color.primary.opacity(scheme == .dark ? 0.18 : 0.08),
                    lineWidth: 0.6
                )
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Authentic Apple Health Squircle Icon Tile

private struct AppleHealthIconBadge: View {
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let r = size > 40 ? size * 0.24 : size * 0.26
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .fill(Color.white)
                .overlay {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(Color.black.opacity(scheme == .dark ? 0.14 : 0.07), lineWidth: 0.7)
                }
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.35 : (size > 40 ? 0.10 : 0.05)),
                    radius: size > 40 ? 10 : 2,
                    y: size > 40 ? 4 : 1
                )

            Image(systemName: "heart.fill")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.40, height: size * 0.38)
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.36, blue: 0.49),
                            Color(red: 0.98, green: 0.14, blue: 0.33)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .padding(.top, size * 0.13)
                .padding(.trailing, size * 0.12)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Visual Step-by-Step Apple Health Authorization Guide View (Shared by Settings Push & Onboarding Sheet)

struct HealthAuthGuideModalSheet: View {
    let activeIcon: AppIconOption
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            HealthAuthGuideView(activeIcon: activeIcon)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L10n.tr("common.done")) { dismiss() }
                            .accessibilityIdentifier("health-guide-done-button")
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

    var body: some View {
        let _ = locale
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                guideCard(step: 1, title: L10n.tr("settings.health.visual_step1")) {
                    mockPhoneFrame {
                        step1HealthAppHomeMock
                    }
                }

                guideCard(step: 2, title: L10n.tr("settings.health.visual_step2")) {
                    mockPhoneFrame {
                        step2HealthAvatarMock
                    }
                }

                guideCard(step: 3, title: L10n.tr("settings.health.visual_step3")) {
                    mockPhoneFrame {
                        step3PrivacyAppsMock
                    }
                }

                guideCard(step: 4, title: L10n.tr("settings.health.visual_step4")) {
                    mockPhoneFrame {
                        step4AppRowMock
                    }
                }

                guideCard(step: 5, title: L10n.tr("settings.health.visual_step5")) {
                    mockPhoneFrame {
                        step5FullAccessMock
                    }
                }

                Button {
                    if let url = URL(string: "x-apple-health://") {
                        openURL(url)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(red: 1.0, green: 0.22, blue: 0.37))
                        Text(L10n.tr("onboarding.open_health"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Image(systemName: "arrow.up.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Palette.subtleInk)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Palette.hairline, lineWidth: 0.6)
                    }
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
                .accessibilityIdentifier("settings-open-health-app")
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 30)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Palette.canvas)
        .navigationTitle(L10n.tr("settings.health.guide_nav_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
    }

    private func guideCard<Content: View>(
        step: Int,
        title: String,
        @ViewBuilder illustration: () -> Content
    ) -> some View {
        SculptedBentoCard(padding: 18, cornerRadius: 24, spacing: 14) {
            HStack(alignment: .center, spacing: 9) {
                Text("\(step)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(themeColor.onAccentInk(scheme: scheme))
                    .frame(width: 22, height: 22)
                    .background(Palette.accent, in: Circle())
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            illustration()
                .frame(maxWidth: .infinity)
        }
    }

    // Miniature iPhone Bezel Container (adapts cleanly to Light & Dark Mode)
    private func mockPhoneFrame<Content: View>(@ViewBuilder screen: () -> Content) -> some View {
        let bezelFill = isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.045)
        let bezelStroke = isDark ? Color.white.opacity(0.20) : Color.black.opacity(0.16)
        let islandFill = isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.22)

        return ZStack(alignment: .top) {
            VStack(spacing: 12) {
                Capsule()
                    .fill(islandFill)
                    .frame(width: 44, height: 11)
                    .padding(.top, 10)

                screen()
                    .padding(.horizontal, 14)
                    .padding(.bottom, 16)
            }
            .frame(width: 214)
            .background(bezelFill)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
            .overlay {
                UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30)
                    .strokeBorder(bezelStroke, lineWidth: 3.5)
            }
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.78),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .accessibilityHidden(true)
    }

    private var skeletonFill: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
    }

    private var step1HealthAppHomeMock: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
        return LazyVGrid(columns: cols, spacing: 10) {
            // Highlighted Apple Health App Icon on Home Screen
            AppleHealthIconBadge(size: 34)
                .padding(3)
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Palette.accent, lineWidth: 2)
                }

            ForEach(0..<7, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(skeletonFill)
                    .frame(width: 34, height: 34)
            }
        }
        .padding(.vertical, 6)
    }

    private var step2HealthAvatarMock: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                Text(L10n.tr("settings.health.mock_summary"))
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)
                Spacer()
                // Highlighted top-right profile avatar button in Apple Health
                ZStack {
                    Circle()
                        .fill(Palette.accent.opacity(isDark ? 0.25 : 0.14))
                        .frame(width: 24, height: 24)
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Palette.accent)
                }
                .padding(3)
                .overlay {
                    Circle()
                        .strokeBorder(Palette.accent, lineWidth: 1.8)
                }
            }
            .padding(.horizontal, 2)

            // Subtle Health summary card placeholders below
            VStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(skeletonFill)
                    .frame(height: 36)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(skeletonFill.opacity(0.7))
                    .frame(height: 26)
            }
        }
    }

    private var step3PrivacyAppsMock: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(L10n.tr("settings.health.mock_privacy_section"))
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(Palette.muted)
                .padding(.horizontal, 4)

            mockHighlightedRow(
                icon: {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 18, height: 18)
                },
                label: L10n.tr("settings.health.mock_apps")
            )
            mockSkeletonRow
            mockSkeletonRow
        }
    }

    private var step4AppRowMock: some View {
        VStack(spacing: 8) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 8, weight: .bold))
                Text(L10n.tr("settings.health.mock_apps"))
                    .font(.system(size: 9, weight: .medium))
                Spacer()
            }
            .foregroundStyle(Palette.muted)

            mockSkeletonRow
            mockHighlightedRow(
                icon: {
                    Image(activeIcon.previewAssetName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                },
                label: L10n.tr("app.title")
            )
            mockSkeletonRow
        }
    }

    private var step5FullAccessMock: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 8, weight: .bold))
                    Spacer()
                }
                Text(L10n.tr("app.title"))
                    .font(.system(size: 9.5, weight: .semibold))
            }
            .foregroundStyle(Palette.muted)

            Text(L10n.tr("settings.health.mock_hearing"))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Palette.subtleInk)
                .padding(.top, 4)
                .padding(.horizontal, 4)

            HStack(spacing: 6) {
                Image(systemName: "ear")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.blue)
                Text(L10n.tr("settings.health.metric_exposure"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(L10n.tr("settings.health.mock_full_access"))
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Palette.subtleInk)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Palette.accent, lineWidth: 1.6)
            }
            .padding(.bottom, 10)
        }
    }

    private var mockSkeletonRow: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(skeletonFill)
                .frame(width: 14, height: 14)
            Capsule()
                .fill(skeletonFill)
                .frame(width: 72, height: 7)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(skeletonFill.opacity(0.65), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func mockHighlightedRow<Icon: View>(
        @ViewBuilder icon: () -> Icon,
        label: String
    ) -> some View {
        HStack(spacing: 8) {
            icon()
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(Palette.subtleInk)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Palette.accent, lineWidth: 1.6)
        }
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

    private let columns = [
        GridItem(.adaptive(minimum: 100, maximum: 144), spacing: 14)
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
                                let isDefaultIcon = activeIcon == .sapphireWave
                                Text(L10n.tr("settings.app_icon.default_badge"))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Palette.muted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Palette.innerWell, in: Capsule())
                                    .opacity(isDefaultIcon ? 1 : 0)
                                    .accessibilityHidden(!isDefaultIcon)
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
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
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
                            .foregroundStyle(themeColor.onAccentInk(scheme: scheme), Palette.accent)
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

// MARK: - Curated 8-Theme Acoustic Accent Studio Gallery

struct ThemeColorGalleryView: View {
    @Binding var selectedRaw: String
    var onDone: (() -> Void)? = nil
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private var activeTheme: AppThemeColor {
        AppThemeColor.resolved(rawValue: selectedRaw)
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private let previewWave: [Double] = [0.14, 0.22, 0.68, 0.96, 0.52, 0.78, 0.64, 0.34, 0.72, 0.84, 0.42]
    private let previewBars: [Double] = [0.48, 0.72, 0.56, 0.94, 0.68, 0.84, 0.62]
    private let previewHeatLevels: [Int] = [0, 1, 2, 1, 3, 4, 2, 1, 3, 2, 4, 3]

    var body: some View {
        let _ = locale
        let theme = activeTheme
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                // Live Acoustic Theme Spotlight Preview Card
                livePreviewCard(theme: theme)

                // Curated 2 × 4 Tactile Color Swatch Palette
                SculptedBentoCard(padding: 20, cornerRadius: 28, spacing: 16) {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(AppThemeColor.allCases) { option in
                            swatchTile(option, isSelected: option == theme)
                        }
                    }
                }

                Text(L10n.tr("settings.theme_color.preview_hint"))
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 34)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background {
            ZStack(alignment: .top) {
                Palette.canvas
                RadialGradient(
                    colors: theme.stageSpotlight(scheme: scheme),
                    center: UnitPoint(x: 0.5, y: 0.08),
                    startRadius: 10,
                    endRadius: 340
                )
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: theme)
            }
            .ignoresSafeArea()
        }
        .navigationTitle(L10n.tr("settings.theme_color"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
    }

    private func livePreviewCard(theme: AppThemeColor) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        return ZStack(alignment: .top) {
            RadialGradient(
                colors: theme.stageSpotlight(scheme: scheme).map { $0.opacity(0.55) },
                center: UnitPoint(x: 0.5, y: 0.12),
                startRadius: 8,
                endRadius: 220
            )
            .clipShape(shape)

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 10) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [theme.accentBright, theme.accent, theme.accentDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 34, height: 34)
                        .overlay {
                            Image(systemName: "waveform")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(theme.onAccentInk(scheme: scheme))
                        }
                        .shadow(color: theme.accent.opacity(0.32), radius: 8, y: 3)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(L10n.tr("settings.theme_color.current"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.accent)
                            let isDefaultTheme = theme == .sapphire
                            Text(L10n.tr("settings.app_icon.default_badge"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Palette.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Palette.innerWell, in: Capsule())
                                .opacity(isDefaultTheme ? 1 : 0)
                                .accessibilityHidden(!isDefaultTheme)
                        }
                        Text(theme.localizedTitle)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("theme-color-active-title")
                    }

                    Spacer(minLength: 4)

                    Text("24h")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(theme.onAccentInk(scheme: scheme))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(theme.accent, in: Capsule())
                }

                // Miniature synchronized charts preview: 24h wave (left) + trend bars (right)
                HStack(spacing: 12) {
                    Canvas { ctx, size in
                        let padY: CGFloat = 6
                        let usableH = max(1, size.height - padY * 2)
                        let stepX = size.width / CGFloat(max(1, previewWave.count - 1))
                        let pts = previewWave.enumerated().map { idx, v in
                            CGPoint(x: CGFloat(idx) * stepX, y: size.height - padY - CGFloat(v) * usableH)
                        }
                        guard pts.count >= 2 else { return }
                        var line = Path()
                        line.move(to: pts[0])
                        for i in 1..<pts.count {
                            let prev = pts[i - 1], curr = pts[i]
                            let midX = (prev.x + curr.x) / 2
                            line.addCurve(to: curr, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: curr.y))
                        }
                        var fill = line
                        fill.addLine(to: CGPoint(x: pts.last!.x, y: size.height))
                        fill.addLine(to: CGPoint(x: pts[0].x, y: size.height))
                        fill.closeSubpath()
                        ctx.fill(
                            fill,
                            with: .linearGradient(
                                Gradient(colors: [theme.accent.opacity(0.32), .clear]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: 0, y: size.height)
                            )
                        )
                        ctx.stroke(
                            line,
                            with: .linearGradient(
                                Gradient(colors: [theme.accentBright, theme.accent]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: size.width, y: 0)
                            ),
                            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                        )
                    }
                    .frame(height: 62)
                    .padding(10)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(alignment: .bottom, spacing: 5) {
                        ForEach(Array(previewBars.enumerated()), id: \.offset) { idx, frac in
                            let highlight = idx == 3
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: highlight
                                            ? [theme.accentBright, theme.accent]
                                            : [theme.accent.opacity(0.65), theme.accentDeep.opacity(0.40)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: max(10, 56 * frac))
                        }
                    }
                    .frame(height: 62, alignment: .bottom)
                    .padding(10)
                    .background(Palette.innerWell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                // Miniature 5-level heatmap intensity strip
                HStack(spacing: 4.5) {
                    ForEach(Array(previewHeatLevels.enumerated()), id: \.offset) { _, lvl in
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(theme.heatmapColor(level: lvl, scheme: scheme))
                            .frame(maxWidth: .infinity)
                            .frame(height: 14)
                    }
                }
            }
            .padding(20)
        }
        .background {
            shape
                .fill(Palette.surface)
                .shadow(
                    color: Color.black.opacity(scheme == .dark ? 0.30 : 0.055),
                    radius: 16,
                    x: 0,
                    y: 6
                )
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color.white.opacity(0.15), Color.white.opacity(0.04)]
                        : [Color.white.opacity(0.95), Color.black.opacity(0.055)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.75
            )
        }
        .animation(reduceMotion ? nil : Motion.fluid, value: theme)
    }

    private func swatchTile(_ option: AppThemeColor, isSelected: Bool) -> some View {
        Button {
            guard option.rawValue != selectedRaw else { return }
            TactileEngine.shared.faderDetent()
            Palette.setTheme(option)
            withAnimation(reduceMotion ? nil : Motion.fluid) {
                selectedRaw = option.rawValue
            }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [option.accentBright, option.accent, option.accentDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.45), .clear],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.0
                                )
                        }
                        .shadow(
                            color: option.accent.opacity(isSelected ? 0.38 : 0.16),
                            radius: isSelected ? 10 : 5,
                            y: isSelected ? 4 : 2
                        )

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(option.onAccentInk(scheme: scheme))
                            .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
                .padding(4)
                .overlay {
                    if isSelected {
                        Circle()
                            .strokeBorder(option.accent, lineWidth: 2.2)
                    }
                }

                Text(option.localizedTitle)
                    .font(.caption.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? option.accent : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactileCardPressStyle(reduceMotion: reduceMotion, scale: 0.93))
        .accessibilityLabel(option.localizedTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("theme-color-option-\(option.rawValue)")
    }
}

// MARK: - Manage Headphones Studio (All Devices Toggle & Batch Control)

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
                        ContentUnavailableView {
                            Label(L10n.tr("settings.manage_headphones.empty_title"), systemImage: "headphones")
                        } description: {
                            Text(L10n.tr("settings.manage_headphones.empty_desc"))
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 20)
                    .frame(maxWidth: 620)
                    .frame(maxWidth: .infinity)
                }
                .background(Palette.canvas)
            } else {
                List {
                    Section {
                        ForEach(Array(allDevices.enumerated()), id: \.element.id) { idx, headphone in
                            let isIncluded = !store.isHeadphoneExcluded(headphone.id)
                            let seconds = store.managedDeviceSeconds[headphone.id] ?? 0
                            let metaParts = [
                                headphone.displaySubtitle,
                                seconds > 0 ? L10n.duration(seconds) : nil
                            ].compactMap { $0 }

                            HStack(spacing: 11) {
                                HardwareProductView(kind: headphone.visualKind, assetName: headphone.productAssetName, size: 34)
                                    .frame(width: 36, height: 36)
                                    .opacity(isIncluded ? 1.0 : 0.38)

                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(headphone.disambiguatedName(among: allDevices))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(isIncluded ? .primary : Palette.muted)
                                        .lineLimit(1)

                                    if !metaParts.isEmpty {
                                        Text(metaParts.joined(separator: " · "))
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(isIncluded ? Palette.muted : Palette.subtleInk)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer(minLength: 8)

                                Toggle(
                                    headphone.disambiguatedName(among: allDevices),
                                    isOn: Binding(
                                        get: { !store.isHeadphoneExcluded(headphone.id) },
                                        set: { newValue in
                                            withAnimation(reduceMotion ? nil : Motion.fluid) {
                                                store.setHeadphoneIncluded(headphone, included: newValue)
                                            }
                                        }
                                    )
                                )
                                .labelsHidden()
                                .tint(Palette.accent)
                                .accessibilityIdentifier("manage-headphone-toggle-\(idx)")
                            }
                            .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
                            .listRowBackground(Palette.surface)
                            .listRowSeparatorTint(Palette.hairline)
                        }
                    } footer: {
                        Text(L10n.tr("settings.manage_headphones.footer"))
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                    }

                    if !store.excludedDeviceIDs.isEmpty {
                        Section {
                            Button {
                                TactileEngine.shared.lockConfirm()
                                withAnimation(reduceMotion ? nil : Motion.fluid) {
                                    store.restoreAllExcludedHeadphones()
                                }
                            } label: {
                                Text(L10n.tr("settings.manage_headphones.enable_all"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Palette.accent)
                                    .frame(maxWidth: .infinity)
                            }
                            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
                            .listRowBackground(Palette.surface)
                            .accessibilityIdentifier("manage-headphones-enable-all")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(Palette.canvas)
                .contentMargins(.top, 10, for: .scrollContent)
            }
        }
        .navigationTitle(L10n.tr("settings.manage_headphones.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
    }
}

