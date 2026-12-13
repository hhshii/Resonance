import Foundation
import os

/// Thread-safe, lock-cached localization state shared by `HeadphoneCatalog` and `ListeningReport`.
enum ReportLocalizationCache {
    private struct State {
        var resolved = false, isCJK = true, observerInstalled = false
        var locale: Locale = .autoupdatingCurrent
    }

    private static let lock = OSAllocatedUnfairLock<State>(initialState: State())
    static func invalidate() { lock.withLock { $0.resolved = false } }

    private static func resolved() -> (locale: Locale, isCJK: Bool) {
        let shouldInstall = lock.withLock { s -> Bool in
            guard !s.observerInstalled else { return false }
            s.observerInstalled = true
            return true
        }
        if shouldInstall {
            NotificationCenter.default.addObserver(forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: nil) { _ in invalidate() }
        }
        if let cached = lock.withLock({ $0.resolved ? ($0.locale, $0.isCJK) : nil }) { return cached }
        let locale = Locale.autoupdatingCurrent
        let lang = (Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first ?? "zh").lowercased()
        let isCJK = lang.hasPrefix("zh") || lang.hasPrefix("ja")
        lock.withLock {
            $0.resolved = true
            $0.locale = locale
            $0.isCJK = isCJK
        }
        return (locale, isCJK)
    }

    static func localized(_ key: String, value: String) -> String { NSLocalizedString(key, value: value, comment: "") }
    static var activeLocale: Locale { resolved().locale }
    static var usesCJKPunctuation: Bool { resolved().isCJK }
}

enum HeadphoneVisualKind: String, Sendable, Hashable, CaseIterable, Codable {
    case airPodsProCase, airPodsPro, airPodsMax, airPodsOpen, airPodsClassic
    case studioOverEar, genericInEar, genericOpenEar, genericEarClip, unknown

    var assetName: String {
        switch self {
        case .airPodsProCase: "HardwareAirPodsPro2"
        case .airPodsPro: "HardwareAirPodsPro"
        case .airPodsMax: "HardwareAirPodsMax"
        case .airPodsOpen: "HardwareAirPodsOpen"
        case .airPodsClassic: "HardwareAirPodsClassic"
        case .studioOverEar, .unknown: "HardwareGenericOverEar"
        case .genericInEar: "HardwareGenericInEar"
        case .genericOpenEar: "HardwareGenericOpenEar"
        case .genericEarClip: "HardwareGenericEarClip"
        }
    }

    var fallbackSymbol: String {
        switch self {
        case .airPodsPro, .airPodsProCase: "airpodspro"
        case .airPodsMax: "airpodsmax"
        case .airPodsOpen: "airpods.gen3"
        case .airPodsClassic: "airpods"
        case .genericInEar, .genericOpenEar, .genericEarClip: "earbuds"
        case .studioOverEar, .unknown: "headphones"
        }
    }
}

extension Headphones {
    /// Generation- and brand-specific no-case studio hardware asset name (falls back cleanly to `visualKind.assetName`).
    var productAssetName: String {
        if let customAssetName, !customAssetName.isEmpty { return customAssetName }
        let canonicalKey = id.split(separator: "|").last.map(String.init) ?? id
        if let apple = HeadphoneCatalog.appleCanonicalAssetName(for: canonicalKey) { return apple }
        if canonicalKey == "beats-powerbeats-3" { return "HardwareBeatsInEar" }
        if let mapped = HeadphoneCatalog.assetName(forCanonicalKey: canonicalKey) { return mapped }
        if visualKind == .genericEarClip { return visualKind.assetName }
        return HeadphoneCatalog.inferBrandAssetName(
            name: name, manufacturer: manufacturer, modelCode: modelCode, modelLabel: modelLabel
        ) ?? visualKind.assetName
    }
}

struct HeadphoneCatalog {
    enum Family: String, Sendable, Hashable {
        case airPods = "AirPods", beats = "Beats", appleWired = "Apple Wired"
        case huawei = "HUAWEI", xiaomi = "Xiaomi", redmi = "Redmi", oppo = "OPPO", onePlus = "OnePlus"
        case vivo = "vivo", iqoo = "iQOO", honor = "HONOR", realme = "realme", meizu = "MEIZU"
        case sony = "Sony", bose = "Bose", samsung = "Samsung", sennheiser = "Sennheiser", shokz = "Shokz"
        case marshall = "Marshall", jbl = "JBL", nothing = "Nothing", soundcore = "Soundcore", edifier = "Edifier"
        case bowersWilkins = "Bowers & Wilkins", bangOlufsen = "Bang & Olufsen"
        case google = "Google", jabra = "Jabra", technics = "Technics", sonos = "Sonos", audioTechnica = "Audio-Technica"
        case beyerdynamic = "Beyerdynamic", shure = "Shure", focal = "Focal", dyson = "Dyson", skullcandy = "Skullcandy"
        case qcy = "QCY", baseus = "Baseus", moondrop = "Moondrop", oneMore = "1MORE", fiil = "FIIL"
        case roseTechnics = "Rose Technics", nank = "NANK", fiio = "FiiO", ugreen = "UGREEN"
        case soundpeats = "SoundPEATS", sanag = "SANAG", cleer = "Cleer", oladance = "Oladance", hifiman = "HiFiMAN"
    }

    struct Spec: Identifiable, Sendable, Hashable {
        var id: String { canonicalKey }
        let canonicalKey, brandKey, productName, fallbackGeneration: String
        let family: Family
        let generationKey: String?
        let releaseYear: Int
        let modelCodes, internalIDs: [String]
        let bluetoothPIDs: [UInt16]
        let visualKind: HeadphoneVisualKind
        var assetName: String?
        var matchAliases: [String]

        init(
            canonicalKey: String, family: Family, brandKey: String, productName: String,
            generationKey: String? = nil, fallbackGeneration: String = "", releaseYear: Int,
            modelCodes: [String] = [], bluetoothPIDs: [UInt16] = [], internalIDs: [String] = [],
            visualKind: HeadphoneVisualKind, assetName: String? = nil, matchAliases: [String] = []
        ) {
            self.canonicalKey = canonicalKey
            self.family = family
            self.brandKey = brandKey
            self.productName = productName
            self.generationKey = generationKey
            self.fallbackGeneration = fallbackGeneration
            self.releaseYear = releaseYear
            self.modelCodes = modelCodes
            self.bluetoothPIDs = bluetoothPIDs
            self.internalIDs = internalIDs
            self.visualKind = visualKind
            self.assetName = assetName
            self.matchAliases = matchAliases
        }

        var generationLabel: String { generationKey.map { ReportLocalizationCache.localized($0, value: fallbackGeneration) } ?? fallbackGeneration }
        var canonicalCode: String? { modelCodes.first }
        var primaryPID: String? { bluetoothPIDs.first.map { String(format: "0x%04X", $0) } }
    }

    // MARK: - AirPods Catalog (2016–2026)
    static let allAirPods: [Spec] = [
        Spec(canonicalKey: "airpods-5-wireless", family: .airPods, brandKey: "apple", productName: "AirPods 5", generationKey: "catalog.gen5_wireless", fallbackGeneration: "第 5 代 · 无线充电版", releaseYear: 2026, modelCodes: ["A3439", "A3440", "A3441", "A3529"], bluetoothPIDs: [0x2030], internalIDs: ["airpods3,8"], visualKind: .airPodsOpen),
        Spec(canonicalKey: "airpods-5", family: .airPods, brandKey: "apple", productName: "AirPods 5", generationKey: "catalog.gen5", fallbackGeneration: "第 5 代 · 标准版", releaseYear: 2026, modelCodes: ["A3531", "A3532", "A3533", "A3530"], bluetoothPIDs: [0x2036], internalIDs: ["airpods3,7"], visualKind: .airPodsOpen),
        Spec(canonicalKey: "airpods-max-2", family: .airPods, brandKey: "apple", productName: "AirPods Max 2", generationKey: "catalog.gen2_h2", fallbackGeneration: "第 2 代 · H2", releaseYear: 2026, modelCodes: ["A3454"], bluetoothPIDs: [0x202D], internalIDs: ["airpodsmax1,2", "airpods3,6"], visualKind: .airPodsMax),
        Spec(canonicalKey: "airpods-pro-3", family: .airPods, brandKey: "apple", productName: "AirPods Pro 3", generationKey: "catalog.gen3", fallbackGeneration: "第 3 代", releaseYear: 2025, modelCodes: ["A3063", "A3064", "A3065", "A3122"], bluetoothPIDs: [0x2027, 0x2028], internalIDs: ["airpodspro1,3", "airpods3,4"], visualKind: .airPodsProCase),
        Spec(canonicalKey: "airpods-max-usbc", family: .airPods, brandKey: "apple", productName: "AirPods Max (USB-C)", fallbackGeneration: "USB-C", releaseYear: 2024, modelCodes: ["A3184"], bluetoothPIDs: [0x201F], visualKind: .airPodsMax),
        Spec(canonicalKey: "airpods-4-anc", family: .airPods, brandKey: "apple", productName: "AirPods 4 (ANC)", generationKey: "catalog.gen4_anc", fallbackGeneration: "第 4 代 · 主动降噪", releaseYear: 2024, modelCodes: ["A3056", "A3055", "A3057", "A3059"], bluetoothPIDs: [0x201B], internalIDs: ["airpods1,5", "airpods3,3"], visualKind: .airPodsOpen),
        Spec(canonicalKey: "airpods-4", family: .airPods, brandKey: "apple", productName: "AirPods 4", generationKey: "catalog.gen4", fallbackGeneration: "第 4 代 · 标准版", releaseYear: 2024, modelCodes: ["A3053", "A3050", "A3054", "A3058"], bluetoothPIDs: [0x2019], internalIDs: ["airpods1,4", "airpods3,2"], visualKind: .airPodsOpen),
        Spec(canonicalKey: "airpods-pro-2-usbc", family: .airPods, brandKey: "apple", productName: "AirPods Pro 2", generationKey: "catalog.usbc", fallbackGeneration: "USB-C 版", releaseYear: 2023, modelCodes: ["A3048", "A3047", "A3049", "A2968"], bluetoothPIDs: [0x2024], visualKind: .airPodsProCase),
        Spec(canonicalKey: "airpods-pro-2-rev1", family: .airPods, brandKey: "apple", productName: "AirPods Pro 2", generationKey: "catalog.gen2_lightning", fallbackGeneration: "第 2 代 · Lightning", releaseYear: 2022, modelCodes: ["A2698", "A2699", "A2700", "A2931"], bluetoothPIDs: [0x2014], internalIDs: ["airpodspro1,2", "airpods3,1"], visualKind: .airPodsPro),
        Spec(canonicalKey: "airpods-3", family: .airPods, brandKey: "apple", productName: "AirPods 3", generationKey: "catalog.gen3", fallbackGeneration: "第 3 代", releaseYear: 2021, modelCodes: ["A2565", "A2564", "A2566", "A2897"], bluetoothPIDs: [0x2013], internalIDs: ["airpods1,3", "audio2,1"], visualKind: .airPodsOpen),
        Spec(canonicalKey: "airpods-max-1", family: .airPods, brandKey: "apple", productName: "AirPods Max", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2020, modelCodes: ["A2096"], bluetoothPIDs: [0x200A], internalIDs: ["iprod8,6", "airpodsmax1,1"], visualKind: .airPodsMax),
        Spec(canonicalKey: "airpods-pro-1", family: .airPods, brandKey: "apple", productName: "AirPods Pro", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2019, modelCodes: ["A2084", "A2083", "A2190"], bluetoothPIDs: [0x200E], internalIDs: ["iprod8,1", "airpods2,2", "airpodspro1,1"], visualKind: .airPodsPro),
        Spec(canonicalKey: "airpods-2", family: .airPods, brandKey: "apple", productName: "AirPods 2", generationKey: "catalog.gen2", fallbackGeneration: "第 2 代", releaseYear: 2019, modelCodes: ["A2032", "A2031", "A1938"], bluetoothPIDs: [0x200F], internalIDs: ["airpods2,1"], visualKind: .airPodsClassic),
        Spec(canonicalKey: "airpods-1", family: .airPods, brandKey: "apple", productName: "AirPods", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2016, modelCodes: ["A1523", "A1722", "A1602"], bluetoothPIDs: [0x2002], internalIDs: ["airpods1,1"], visualKind: .airPodsClassic)
    ]

    // MARK: - Beats & EarPods Catalog (2016–2026)
    static let allBeatsAndWired: [Spec] = [
        Spec(canonicalKey: "powerbeats-fit", family: .beats, brandKey: "beats", productName: "Powerbeats Fit", fallbackGeneration: "Powerbeats Fit", releaseYear: 2025, modelCodes: ["A3476", "A3477", "A3479"], bluetoothPIDs: [0x202F], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["powerbeats fit"]),
        Spec(canonicalKey: "powerbeats-pro-2", family: .beats, brandKey: "beats", productName: "Powerbeats Pro 2", generationKey: "catalog.gen2_h2", fallbackGeneration: "第 2 代 · H2", releaseYear: 2025, modelCodes: ["A3157", "A3158", "A3159", "A3160"], bluetoothPIDs: [0x201D], internalIDs: ["powerb3,1"], visualKind: .airPodsPro, assetName: "HardwareBeatsPowerbeats", matchAliases: ["powerbeats pro 2", "powerbeats pro 第 2 代", "powerbeats pro 第二代"]),
        Spec(canonicalKey: "beats-solo-buds", family: .beats, brandKey: "beats", productName: "Beats Solo Buds", fallbackGeneration: "Solo Buds", releaseYear: 2024, modelCodes: ["A3150", "A3151", "A3152", "A3153"], bluetoothPIDs: [0x2026], internalIDs: ["beatssolobuds1,1"], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beats solo buds"]),
        Spec(canonicalKey: "beats-solo-4", family: .beats, brandKey: "beats", productName: "Beats Solo 4", fallbackGeneration: "Solo 4", releaseYear: 2024, modelCodes: ["A3140"], bluetoothPIDs: [0x2025], internalIDs: ["beatssolo4,1"], visualKind: .studioOverEar, assetName: "HardwareBeatsOverEar", matchAliases: ["beats solo 4", "beats solo4"]),
        Spec(canonicalKey: "beats-studio-pro", family: .beats, brandKey: "beats", productName: "Beats Studio Pro", fallbackGeneration: "Studio Pro", releaseYear: 2023, modelCodes: ["A2924"], bluetoothPIDs: [0x2017], internalIDs: ["beatsstudiopro1,1"], visualKind: .studioOverEar, assetName: "HardwareBeatsOverEar", matchAliases: ["beats studio pro"]),
        Spec(canonicalKey: "beats-studio-buds-plus", family: .beats, brandKey: "beats", productName: "Beats Studio Buds +", fallbackGeneration: "Studio Buds +", releaseYear: 2023, modelCodes: ["A2871", "A2872", "A2870"], bluetoothPIDs: [0x2016], internalIDs: ["beatsstudiobuds1,2"], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beats studio buds plus"]),
        Spec(canonicalKey: "beats-fit-pro", family: .beats, brandKey: "beats", productName: "Beats Fit Pro", fallbackGeneration: "Fit Pro", releaseYear: 2021, modelCodes: ["A2576", "A2577", "A2578"], bluetoothPIDs: [0x2012], internalIDs: ["beatsfitpro1,1", "audio2,2"], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beats fit pro"]),
        Spec(canonicalKey: "beats-studio-buds", family: .beats, brandKey: "beats", productName: "Beats Studio Buds", fallbackGeneration: "Studio Buds", releaseYear: 2021, modelCodes: ["A2512", "A2513", "A2514"], bluetoothPIDs: [0x2011], internalIDs: ["beatsstudiobuds1,1"], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beats studio buds"]),
        Spec(canonicalKey: "beats-flex", family: .beats, brandKey: "beats", productName: "Beats Flex", fallbackGeneration: "Flex", releaseYear: 2020, modelCodes: ["A2295"], bluetoothPIDs: [0x2010], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beats flex"]),
        Spec(canonicalKey: "powerbeats-4", family: .beats, brandKey: "beats", productName: "Powerbeats", generationKey: "catalog.gen4", fallbackGeneration: "第 4 代", releaseYear: 2020, modelCodes: ["A2015"], bluetoothPIDs: [0x200D], visualKind: .airPodsPro, assetName: "HardwareBeatsPowerbeats", matchAliases: ["powerbeats 4", "powerbeats4"]),
        Spec(canonicalKey: "beats-solo-pro", family: .beats, brandKey: "beats", productName: "Beats Solo Pro", fallbackGeneration: "Solo Pro", releaseYear: 2019, modelCodes: ["A1881"], bluetoothPIDs: [0x200C], visualKind: .studioOverEar, assetName: "HardwareBeatsOverEar", matchAliases: ["beats solo pro"]),
        Spec(canonicalKey: "powerbeats-pro", family: .beats, brandKey: "beats", productName: "Powerbeats Pro", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2019, modelCodes: ["A2047", "A2048"], bluetoothPIDs: [0x200B], visualKind: .airPodsPro, assetName: "HardwareBeatsPowerbeats", matchAliases: ["powerbeats pro"]),
        Spec(canonicalKey: "beats-studio3", family: .beats, brandKey: "beats", productName: "Beats Studio3 Wireless", fallbackGeneration: "Studio3 Wireless", releaseYear: 2017, modelCodes: ["A1914"], bluetoothPIDs: [0x2009, 0x2007], visualKind: .studioOverEar, assetName: "HardwareBeatsOverEar", matchAliases: ["beats studio3 wireless", "beats studio3", "beats studio 3"]),
        Spec(canonicalKey: "beats-solo3", family: .beats, brandKey: "beats", productName: "Beats Solo3 Wireless", fallbackGeneration: "Solo3 Wireless", releaseYear: 2016, modelCodes: ["A1796"], bluetoothPIDs: [0x2006], visualKind: .studioOverEar, assetName: "HardwareBeatsOverEar", matchAliases: ["beats solo3 wireless", "beats solo3", "beats solo 3"]),
        Spec(canonicalKey: "beats-x", family: .beats, brandKey: "beats", productName: "BeatsX", fallbackGeneration: "BeatsX", releaseYear: 2017, modelCodes: ["A1763"], bluetoothPIDs: [0x2005], visualKind: .airPodsPro, assetName: "HardwareBeatsInEar", matchAliases: ["beatsx", "beats x"]),
        Spec(canonicalKey: "powerbeats-3", family: .beats, brandKey: "beats", productName: "Powerbeats3 Wireless", fallbackGeneration: "Powerbeats3 Wireless", releaseYear: 2016, modelCodes: ["A1747"], bluetoothPIDs: [0x2003], visualKind: .airPodsPro, assetName: "HardwareBeatsPowerbeats", matchAliases: ["powerbeats3 wireless", "powerbeats3", "powerbeats 3"]),
        Spec(canonicalKey: "earpods-usbc", family: .appleWired, brandKey: "apple", productName: "EarPods (USB-C)", fallbackGeneration: "USB-C", releaseYear: 2023, modelCodes: ["A3046"], visualKind: .airPodsClassic, assetName: "HardwareEarPods", matchAliases: ["earpods usb c", "earpods usbc"]),
        Spec(canonicalKey: "earpods-wired", family: .appleWired, brandKey: "apple", productName: "EarPods", generationKey: "catalog.wired", fallbackGeneration: "有线版", releaseYear: 2016, modelCodes: ["A1748"], visualKind: .airPodsClassic, assetName: "HardwareEarPods", matchAliases: ["earpods lightning", "earpods 3 5", "earpods"])
    ]

    // MARK: - China Smartphone Brands Catalog
    static let allChinaPhoneBrandHeadphones: [Spec] = [
        Spec(canonicalKey: "huawei-freebuds-pro-5", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Pro 5", fallbackGeneration: "FreeBuds Pro 5", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro4", matchAliases: ["huawei freebuds pro 5", "freebuds pro 5", "华为 freebuds pro 5", "华为freebuds pro 5"]),
        Spec(canonicalKey: "huawei-freebuds-pro-4", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Pro 4", fallbackGeneration: "FreeBuds Pro 4", releaseYear: 2024, modelCodes: ["T0022", "T0022C"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro4", matchAliases: ["huawei freebuds pro 4", "freebuds pro 4", "华为 freebuds pro 4", "华为freebuds pro 4"]),
        Spec(canonicalKey: "huawei-freebuds-pro-3", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Pro 3", fallbackGeneration: "FreeBuds Pro 3", releaseYear: 2023, modelCodes: ["T0018", "T0018C"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro", matchAliases: ["huawei freebuds pro 3", "freebuds pro 3", "华为 freebuds pro 3", "华为freebuds pro 3"]),
        Spec(canonicalKey: "huawei-freebuds-pro-2", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Pro 2", fallbackGeneration: "FreeBuds Pro 2", releaseYear: 2022, modelCodes: ["T0006", "T0006C"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro", matchAliases: ["huawei freebuds pro 2", "freebuds pro 2", "华为 freebuds pro 2", "华为freebuds pro 2"]),
        Spec(canonicalKey: "huawei-freebuds-pro", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Pro", fallbackGeneration: "FreeBuds Pro", releaseYear: 2020, modelCodes: ["T0003", "T0003C"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro", matchAliases: ["huawei freebuds pro", "freebuds pro", "华为 freebuds pro", "华为freebuds pro"]),
        Spec(canonicalKey: "huawei-freebuds-7", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 7", fallbackGeneration: "FreeBuds 7", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen", matchAliases: ["huawei freebuds 7", "freebuds 7", "华为 freebuds 7", "华为freebuds 7"]),
        Spec(canonicalKey: "huawei-freebuds-6", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 6", fallbackGeneration: "FreeBuds 6", releaseYear: 2025, modelCodes: ["T0020", "T0020C"], visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen", matchAliases: ["huawei freebuds 6", "freebuds 6", "华为 freebuds 6", "华为freebuds 6"]),
        Spec(canonicalKey: "huawei-freebuds-5", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 5", fallbackGeneration: "FreeBuds 5", releaseYear: 2023, modelCodes: ["T0013", "T0013C", "T0013L"], visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen", matchAliases: ["huawei freebuds 5", "freebuds 5", "华为 freebuds 5", "华为freebuds 5"]),
        Spec(canonicalKey: "huawei-freebuds-4e", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 4E", fallbackGeneration: "FreeBuds 4E", releaseYear: 2022, visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4", matchAliases: ["huawei freebuds 4e", "freebuds 4e", "华为 freebuds 4e"]),
        Spec(canonicalKey: "huawei-freebuds-4", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 4", fallbackGeneration: "FreeBuds 4", releaseYear: 2021, modelCodes: ["T0004"], visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4", matchAliases: ["huawei freebuds 4", "freebuds 4", "华为 freebuds 4"]),
        Spec(canonicalKey: "huawei-freebuds-7i", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 7i", fallbackGeneration: "FreeBuds 7i", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds 7i", "freebuds 7i", "华为 freebuds 7i", "华为freebuds 7i"]),
        Spec(canonicalKey: "huawei-freebuds-6i", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 6i", fallbackGeneration: "FreeBuds 6i", releaseYear: 2024, modelCodes: ["T0019", "T0019C"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds 6i", "freebuds 6i", "华为 freebuds 6i", "华为freebuds 6i"]),
        Spec(canonicalKey: "huawei-freebuds-5i", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 5i", fallbackGeneration: "FreeBuds 5i", releaseYear: 2022, modelCodes: ["T0014", "T0014L"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds 5i", "freebuds 5i", "华为 freebuds 5i", "华为freebuds 5i"]),
        Spec(canonicalKey: "huawei-freebuds-4i", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds 4i", fallbackGeneration: "FreeBuds 4i", releaseYear: 2021, modelCodes: ["T0001I"], visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds 4i", "freebuds 4i", "华为 freebuds 4i", "华为freebuds 4i"]),
        Spec(canonicalKey: "huawei-freebuds-se-4-anc", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds SE 4 ANC", fallbackGeneration: "FreeBuds SE 4 ANC", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds se 4", "freebuds se 4 anc", "freebuds se 4"]),
        Spec(canonicalKey: "huawei-freebuds-se-3", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds SE 3", fallbackGeneration: "FreeBuds SE 3", releaseYear: 2024, visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4", matchAliases: ["huawei freebuds se 3", "freebuds se 3"]),
        Spec(canonicalKey: "huawei-freebuds-se-2", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds SE 2", fallbackGeneration: "FreeBuds SE 2", releaseYear: 2023, modelCodes: ["T0016", "T0016L"], visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4", matchAliases: ["huawei freebuds se 2", "freebuds se 2"]),
        Spec(canonicalKey: "huawei-freeclip-2", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeClip 2", fallbackGeneration: "FreeClip 2", releaseYear: 2025, modelCodes: ["T0027", "T0027C"], visualKind: .genericEarClip, assetName: "HardwareHuaweiFreeClip", matchAliases: ["huawei freeclip 2", "freeclip 2", "华为 freeclip 2", "华为freeclip 2"]),
        Spec(canonicalKey: "huawei-freeclip", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeClip", fallbackGeneration: "FreeClip", releaseYear: 2023, modelCodes: ["T0017", "T0017C"], visualKind: .genericEarClip, assetName: "HardwareHuaweiFreeClip", matchAliases: ["huawei freeclip", "freeclip", "华为 freeclip", "华为freeclip", "华为耳夹耳机"]),
        Spec(canonicalKey: "huawei-freearc", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeArc", fallbackGeneration: "FreeArc", releaseYear: 2025, modelCodes: ["T0025"], visualKind: .genericOpenEar, assetName: "HardwareHuaweiFreeArc", matchAliases: ["huawei freearc", "freearc", "华为 freearc", "华为freearc"]),
        Spec(canonicalKey: "huawei-freebuds-neo", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Neo", fallbackGeneration: "FreeBuds Neo", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI", matchAliases: ["huawei freebuds neo", "freebuds neo", "华为 freebuds neo", "华为freebuds neo"]),
        Spec(canonicalKey: "huawei-freelace-pro-2", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeLace Pro 2", fallbackGeneration: "FreeLace Pro 2", releaseYear: 2024, modelCodes: ["M0006"], visualKind: .genericInEar, assetName: "HardwareHuaweiFreeLace", matchAliases: ["huawei freelace pro 2", "freelace pro 2", "华为 freelace pro 2", "华为freelace pro 2"]),
        Spec(canonicalKey: "huawei-freelace", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeLace", fallbackGeneration: "FreeLace", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareHuaweiFreeLace", matchAliases: ["huawei freelace pro", "huawei freelace", "freelace pro", "freelace", "华为 freelace"]),
        Spec(canonicalKey: "huawei-freebuds-studio", family: .huawei, brandKey: "huawei", productName: "HUAWEI FreeBuds Studio", fallbackGeneration: "FreeBuds Studio", releaseYear: 2020, modelCodes: ["T0001"], visualKind: .studioOverEar, assetName: "HardwareHuaweiFreeBudsStudio", matchAliases: ["huawei freebuds studio", "freebuds studio", "华为 freebuds studio"]),
        Spec(canonicalKey: "xiaomi-buds-6", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 6", fallbackGeneration: "Buds 6", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds", matchAliases: ["xiaomi buds 6", "小米 buds 6", "小米buds 6"]),
        Spec(canonicalKey: "xiaomi-buds-5-pro", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 5 Pro", fallbackGeneration: "Buds 5 Pro", releaseYear: 2025, modelCodes: ["M2437E1", "M2438E1"], visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro", matchAliases: ["xiaomi buds 5 pro", "小米 buds 5 pro", "小米buds 5 pro"]),
        Spec(canonicalKey: "xiaomi-buds-5", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 5", fallbackGeneration: "Buds 5", releaseYear: 2024, modelCodes: ["M2341E1"], visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds", matchAliases: ["xiaomi buds 5", "小米 buds 5", "小米buds 5"]),
        Spec(canonicalKey: "xiaomi-buds-4-pro", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 4 Pro", fallbackGeneration: "Buds 4 Pro", releaseYear: 2022, modelCodes: ["M2126E1"], visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro", matchAliases: ["xiaomi buds 4 pro", "小米 buds 4 pro", "小米buds 4 pro"]),
        Spec(canonicalKey: "xiaomi-buds-4", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 4", fallbackGeneration: "Buds 4", releaseYear: 2022, modelCodes: ["M2137E1"], visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds", matchAliases: ["xiaomi buds 4", "小米 buds 4", "小米buds 4"]),
        Spec(canonicalKey: "xiaomi-buds-3-pro", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi Buds 3 Pro", fallbackGeneration: "Buds 3 Pro", releaseYear: 2021, modelCodes: ["M2103E1"], visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro", matchAliases: ["xiaomi buds 3 pro", "小米 buds 3 pro", "小米降噪耳机 pro", "xiaomi flipbuds pro"]),
        Spec(canonicalKey: "xiaomi-openwear-stereo-pro", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi OpenWear Stereo Pro", fallbackGeneration: "OpenWear Stereo Pro", releaseYear: 2025, modelCodes: ["M2503E1"], visualKind: .genericOpenEar, assetName: "HardwareXiaomiOpenWear", matchAliases: ["xiaomi openwear stereo pro", "openwear stereo pro", "小米开放式耳机 pro", "小米开放式耳机pro"]),
        Spec(canonicalKey: "xiaomi-openwear-stereo", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi OpenWear Stereo", fallbackGeneration: "OpenWear Stereo", releaseYear: 2024, modelCodes: ["M2319E1"], visualKind: .genericOpenEar, assetName: "HardwareXiaomiOpenWear", matchAliases: ["xiaomi openwear stereo", "openwear stereo", "小米开放式耳机"]),
        Spec(canonicalKey: "xiaomi-ear-clip", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi 耳夹式耳机", fallbackGeneration: "耳夹式耳机", releaseYear: 2025, visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["xiaomi 耳夹式耳机", "xiaomi ear clip", "小米耳夹式耳机", "小米耳夹耳机"]),
        Spec(canonicalKey: "xiaomi-bone-conduction-2", family: .xiaomi, brandKey: "xiaomi", productName: "Xiaomi 骨传导耳机 2", fallbackGeneration: "骨传导耳机 2", releaseYear: 2025, visualKind: .genericOpenEar, assetName: "HardwareGenericOpenEar", matchAliases: ["xiaomi 骨传导耳机 2", "xiaomi bone conduction 2", "小米骨传导耳机 2", "小米骨传导耳机2", "小米骨传导耳机"]),
        Spec(canonicalKey: "redmi-buds-8-pro", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 8 Pro", fallbackGeneration: "Buds 8 Pro", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 8 pro", "红米 buds 8 pro", "红米buds 8 pro"]),
        Spec(canonicalKey: "redmi-buds-8s", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 8S", fallbackGeneration: "Buds 8S", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen", matchAliases: ["redmi buds 8s", "红米 buds 8s", "红米buds 8s"]),
        Spec(canonicalKey: "redmi-buds-8-youth", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 8 青春版", fallbackGeneration: "Buds 8 青春版", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 8 青春版", "redmi buds 8 youth", "红米 buds 8 青春版"]),
        Spec(canonicalKey: "redmi-buds-8-active", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 8 活力版", fallbackGeneration: "Buds 8 Active", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen", matchAliases: ["redmi buds 8 活力版", "redmi buds 8 active", "红米 buds 8 活力版"]),
        Spec(canonicalKey: "redmi-buds-8", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 8", fallbackGeneration: "Buds 8", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 8", "红米 buds 8", "红米buds 8"]),
        Spec(canonicalKey: "redmi-buds-se", family: .redmi, brandKey: "redmi", productName: "Redmi Buds SE", fallbackGeneration: "Buds SE", releaseYear: 2026, visualKind: .genericInEar, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds se", "红米 buds se", "红米buds se"]),
        Spec(canonicalKey: "redmi-clip-neo", family: .redmi, brandKey: "redmi", productName: "Redmi Clip Neo", fallbackGeneration: "Clip Neo", releaseYear: 2026, visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["redmi clip neo", "红米 clip neo", "redmi 耳夹耳机"]),
        Spec(canonicalKey: "redmi-headphone-neo", family: .redmi, brandKey: "redmi", productName: "Redmi 耳罩式耳机 Neo", fallbackGeneration: "耳罩式耳机 Neo", releaseYear: 2026, visualKind: .studioOverEar, assetName: "HardwareRedmiOverEar", matchAliases: ["redmi 耳罩式耳机 neo", "redmi 头戴耳机 neo", "redmi headphones neo", "红米头戴式耳机"]),
        Spec(canonicalKey: "redmi-buds-7s", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 7S", fallbackGeneration: "Buds 7S", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen", matchAliases: ["redmi buds 7s", "红米 buds 7s", "红米buds 7s"]),
        Spec(canonicalKey: "redmi-buds-6-pro", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 6 Pro", fallbackGeneration: "Buds 6 Pro", releaseYear: 2024, modelCodes: ["M2430E1"], visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 6 pro", "红米 buds 6 pro", "红米buds 6 pro"]),
        Spec(canonicalKey: "redmi-buds-6s", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 6S", fallbackGeneration: "Buds 6S", releaseYear: 2024, modelCodes: ["M2407E1"], visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen", matchAliases: ["redmi buds 6s", "红米 buds 6s", "红米buds 6s"]),
        Spec(canonicalKey: "redmi-buds-6-active", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 6 活力版", fallbackGeneration: "Buds 6 Active", releaseYear: 2024, modelCodes: ["M2344E1"], visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen", matchAliases: ["redmi buds 6 active", "redmi buds 6 活力版", "红米 buds 6 活力版"]),
        Spec(canonicalKey: "redmi-buds-6", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 6", fallbackGeneration: "Buds 6", releaseYear: 2024, modelCodes: ["M2420E1"], visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 6", "红米 buds 6", "红米buds 6", "redmi buds 6 lite", "redmi buds 6 play"]),
        Spec(canonicalKey: "redmi-buds-5-pro", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 5 Pro", fallbackGeneration: "Buds 5 Pro", releaseYear: 2023, modelCodes: ["M2317E1"], visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 5 pro", "红米 buds 5 pro", "红米buds 5 pro"]),
        Spec(canonicalKey: "redmi-buds-5", family: .redmi, brandKey: "redmi", productName: "Redmi Buds 5", fallbackGeneration: "Buds 5", releaseYear: 2023, modelCodes: ["M2316E1"], visualKind: .airPodsPro, assetName: "HardwareRedmiBuds", matchAliases: ["redmi buds 5", "红米 buds 5", "红米buds 5"]),
        Spec(canonicalKey: "oppo-enco-x4", family: .oppo, brandKey: "oppo", productName: "OPPO Enco X4", fallbackGeneration: "Enco X4", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco x4", "enco x4"]),
        Spec(canonicalKey: "oppo-enco-x3i", family: .oppo, brandKey: "oppo", productName: "OPPO Enco X3i", fallbackGeneration: "Enco X3i", releaseYear: 2024, modelCodes: ["E509A"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco x3i", "enco x3i"]),
        Spec(canonicalKey: "oppo-enco-x3", family: .oppo, brandKey: "oppo", productName: "OPPO Enco X3", fallbackGeneration: "Enco X3", releaseYear: 2024, modelCodes: ["ETED1"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco x3", "enco x3"]),
        Spec(canonicalKey: "oppo-enco-x2", family: .oppo, brandKey: "oppo", productName: "OPPO Enco X2", fallbackGeneration: "Enco X2", releaseYear: 2022, modelCodes: ["ETE01"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco x2", "enco x2"]),
        Spec(canonicalKey: "oppo-enco-free4", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Free4", fallbackGeneration: "Enco Free4", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco free4", "oppo enco free 4", "enco free4", "enco free 4"]),
        Spec(canonicalKey: "oppo-enco-free3", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Free3", fallbackGeneration: "Enco Free3", releaseYear: 2023, modelCodes: ["ETE31"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco free3", "oppo enco free 3", "enco free3", "enco free 3"]),
        Spec(canonicalKey: "oppo-enco-clip-2", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Clip 2", fallbackGeneration: "Enco Clip 2", releaseYear: 2026, visualKind: .genericEarClip, assetName: "HardwareOppoEncoClip", matchAliases: ["oppo enco clip 2", "oppo enco clip2", "enco clip 2", "enco clip2"]),
        Spec(canonicalKey: "oppo-enco-clip", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Clip", fallbackGeneration: "Enco Clip", releaseYear: 2025, visualKind: .genericEarClip, assetName: "HardwareOppoEncoClip", matchAliases: ["oppo enco clip", "enco clip"]),
        Spec(canonicalKey: "oppo-enco-air5-pro", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air5 Pro", fallbackGeneration: "Enco Air5 Pro", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco air5 pro", "oppo enco air 5 pro", "enco air5 pro", "enco air 5 pro"]),
        Spec(canonicalKey: "oppo-enco-air5s", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air5s", fallbackGeneration: "Enco Air5s", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen", matchAliases: ["oppo enco air5s", "oppo enco air 5s", "enco air5s", "enco air 5s"]),
        Spec(canonicalKey: "oppo-enco-air4-pro", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air4 Pro", fallbackGeneration: "Enco Air4 Pro", releaseYear: 2024, modelCodes: ["ETE91"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco air4 pro", "oppo enco air 4 pro", "enco air4 pro", "enco air 4 pro"]),
        Spec(canonicalKey: "oppo-enco-air4", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air4", fallbackGeneration: "Enco Air4", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco air4", "oppo enco air 4", "enco air4", "enco air 4"]),
        Spec(canonicalKey: "oppo-enco-air3-pro", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air3 Pro", fallbackGeneration: "Enco Air3 Pro", releaseYear: 2023, modelCodes: ["ETE51"], visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco air3 pro", "oppo enco air 3 pro", "enco air3 pro", "enco air 3 pro"]),
        Spec(canonicalKey: "oppo-enco-air3", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Air3", fallbackGeneration: "Enco Air3", releaseYear: 2023, modelCodes: ["ETE31A"], visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen", matchAliases: ["oppo enco air3", "oppo enco air 3", "enco air3", "enco air 3"]),
        Spec(canonicalKey: "oppo-enco-r3", family: .oppo, brandKey: "oppo", productName: "OPPO Enco R3", fallbackGeneration: "Enco R3", releaseYear: 2024, visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen", matchAliases: ["oppo enco r3", "enco r3", "oppo enco r3 pro"]),
        Spec(canonicalKey: "oppo-enco-buds3", family: .oppo, brandKey: "oppo", productName: "OPPO Enco Buds3", fallbackGeneration: "Enco Buds3", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareOppoEnco", matchAliases: ["oppo enco buds3", "oppo enco buds 3", "enco buds3"]),
        Spec(canonicalKey: "oneplus-buds-4", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Buds 4", fallbackGeneration: "Buds 4", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus buds 4", "一加 buds 4", "一加buds 4"]),
        Spec(canonicalKey: "oneplus-buds-pro-3", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Buds Pro 3", fallbackGeneration: "Buds Pro 3", releaseYear: 2024, modelCodes: ["E512A"], visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus buds pro 3", "oneplus buds 3 pro", "一加 buds pro 3", "一加buds pro 3"]),
        Spec(canonicalKey: "oneplus-buds-pro-2", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Buds Pro 2", fallbackGeneration: "Buds Pro 2", releaseYear: 2023, modelCodes: ["E507A"], visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus buds pro 2", "一加 buds pro 2", "一加buds pro 2"]),
        Spec(canonicalKey: "oneplus-buds-3", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Buds 3", fallbackGeneration: "Buds 3", releaseYear: 2024, modelCodes: ["E509A-OP"], visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus buds 3", "一加 buds 3", "一加buds 3"]),
        Spec(canonicalKey: "oneplus-buds-ace-2", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Buds Ace 2", fallbackGeneration: "Buds Ace 2", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus buds ace 2", "一加 buds ace 2", "一加buds ace 2"]),
        Spec(canonicalKey: "oneplus-nord-buds-3-pro", family: .onePlus, brandKey: "oneplus", productName: "OnePlus Nord Buds 3 Pro", fallbackGeneration: "Nord Buds 3 Pro", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds", matchAliases: ["oneplus nord buds 3 pro", "nord buds 3 pro"]),
        Spec(canonicalKey: "vivo-tws-5-pro", family: .vivo, brandKey: "vivo", productName: "vivo TWS 5 Pro", fallbackGeneration: "TWS 5 Pro", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 5 pro", "vivo tws5 pro"]),
        Spec(canonicalKey: "vivo-tws-5-hifi", family: .vivo, brandKey: "vivo", productName: "vivo TWS 5 Hi-Fi", fallbackGeneration: "TWS 5 Hi-Fi", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 5 hi-fi", "vivo tws 5 hifi", "vivo tws5 hifi"]),
        Spec(canonicalKey: "vivo-tws-5", family: .vivo, brandKey: "vivo", productName: "vivo TWS 5", fallbackGeneration: "TWS 5", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 5", "vivo tws5"]),
        Spec(canonicalKey: "vivo-tws-4-hifi", family: .vivo, brandKey: "vivo", productName: "vivo TWS 4 Hi-Fi", fallbackGeneration: "TWS 4 Hi-Fi", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 4 hi-fi", "vivo tws 4 hifi", "vivo tws4 hi-fi", "vivo tws4 hifi"]),
        Spec(canonicalKey: "vivo-tws-4", family: .vivo, brandKey: "vivo", productName: "vivo TWS 4", fallbackGeneration: "TWS 4", releaseYear: 2024, modelCodes: ["XE320"], visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 4", "vivo tws4"]),
        Spec(canonicalKey: "vivo-tws-3-pro", family: .vivo, brandKey: "vivo", productName: "vivo TWS 3 Pro", fallbackGeneration: "TWS 3 Pro", releaseYear: 2022, modelCodes: ["XE27"], visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 3 pro", "vivo tws3 pro"]),
        Spec(canonicalKey: "vivo-tws-3e", family: .vivo, brandKey: "vivo", productName: "vivo TWS 3e", fallbackGeneration: "TWS 3e", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 3e", "vivo tws3e", "vivo tws 3i", "vivo tws3i"]),
        Spec(canonicalKey: "vivo-tws-3", family: .vivo, brandKey: "vivo", productName: "vivo TWS 3", fallbackGeneration: "TWS 3", releaseYear: 2022, modelCodes: ["XE25"], visualKind: .airPodsPro, assetName: "HardwareVivoTWS", matchAliases: ["vivo tws 3", "vivo tws3"]),
        Spec(canonicalKey: "vivo-tws-a4", family: .vivo, brandKey: "vivo", productName: "vivo TWS A4", fallbackGeneration: "TWS A4", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["vivo tws a4", "vivo twsa4"]),
        Spec(canonicalKey: "vivo-buds-clip", family: .vivo, brandKey: "vivo", productName: "vivo Buds Clip", fallbackGeneration: "Buds Clip", releaseYear: 2025, visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["vivo buds clip", "vivo 耳夹耳机"]),
        Spec(canonicalKey: "vivo-tws-air3-pro", family: .vivo, brandKey: "vivo", productName: "vivo TWS Air3 Pro", fallbackGeneration: "TWS Air3 Pro", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["vivo tws air3 pro", "vivo tws air 3 pro"]),
        Spec(canonicalKey: "vivo-tws-air3", family: .vivo, brandKey: "vivo", productName: "vivo TWS Air3", fallbackGeneration: "TWS Air3", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["vivo tws air3", "vivo tws air 3"]),
        Spec(canonicalKey: "vivo-tws-air2", family: .vivo, brandKey: "vivo", productName: "vivo TWS Air2", fallbackGeneration: "TWS Air2", releaseYear: 2023, modelCodes: ["XE29"], visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["vivo tws air2", "vivo tws air 2", "vivo tws air pro", "vivo tws air"]),
        Spec(canonicalKey: "vivo-buds", family: .vivo, brandKey: "vivo", productName: "vivo Buds", fallbackGeneration: "Buds", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["vivo buds"]),
        Spec(canonicalKey: "iqoo-tws-2", family: .iqoo, brandKey: "iqoo", productName: "iQOO TWS 2", fallbackGeneration: "TWS 2", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareIQOOTWS", matchAliases: ["iqoo tws 2", "iqoo tws2"]),
        Spec(canonicalKey: "iqoo-tws-1", family: .iqoo, brandKey: "iqoo", productName: "iQOO TWS 1", fallbackGeneration: "TWS 1", releaseYear: 2023, visualKind: .airPodsPro, assetName: "HardwareIQOOTWS", matchAliases: ["iqoo tws 1", "iqoo tws1", "iqoo tws 1i"]),
        Spec(canonicalKey: "iqoo-tws-air3", family: .iqoo, brandKey: "iqoo", productName: "iQOO TWS Air3", fallbackGeneration: "TWS Air3", releaseYear: 2025, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["iqoo tws air3", "iqoo tws air 3", "iqoo tws air3 pro"]),
        Spec(canonicalKey: "iqoo-tws-air2", family: .iqoo, brandKey: "iqoo", productName: "iQOO TWS Air2", fallbackGeneration: "TWS Air2", releaseYear: 2023, visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir", matchAliases: ["iqoo tws air2", "iqoo tws air 2", "iqoo tws air pro"]),
        Spec(canonicalKey: "honor-earbuds-open", family: .honor, brandKey: "honor", productName: "HONOR Earbuds Open", fallbackGeneration: "Earbuds Open", releaseYear: 2025, visualKind: .genericOpenEar, assetName: "HardwareHonorOpen", matchAliases: ["honor earbuds open", "荣耀 earbuds open", "荣耀开放式耳机"]),
        Spec(canonicalKey: "honor-flyclip", family: .honor, brandKey: "honor", productName: "HONOR FlyClip", fallbackGeneration: "FlyClip", releaseYear: 2025, visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["honor flyclip", "honor flyclip 3i", "荣耀 flyclip", "荣耀耳夹式耳机", "荣耀亲选耳夹", "honor earbuds clip"]),
        Spec(canonicalKey: "honor-earbuds-a-pro", family: .honor, brandKey: "honor", productName: "HONOR Earbuds A Pro", fallbackGeneration: "Earbuds A Pro", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds a pro", "荣耀 earbuds a pro", "荣耀earbuds a pro"]),
        Spec(canonicalKey: "honor-earbuds-5e", family: .honor, brandKey: "honor", productName: "HONOR Earbuds 5e", fallbackGeneration: "Earbuds 5e", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds 5e", "荣耀 earbuds 5e", "荣耀earbuds 5e"]),
        Spec(canonicalKey: "honor-earbuds-4i", family: .honor, brandKey: "honor", productName: "HONOR Earbuds 4i", fallbackGeneration: "Earbuds 4i", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds 4i", "荣耀 earbuds 4i"]),
        Spec(canonicalKey: "honor-earbuds-4", family: .honor, brandKey: "honor", productName: "HONOR Earbuds 4", fallbackGeneration: "Earbuds 4", releaseYear: 2025, visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds 4", "荣耀 earbuds 4", "荣耀earbuds 4"]),
        Spec(canonicalKey: "honor-earbuds-3-pro", family: .honor, brandKey: "honor", productName: "HONOR Earbuds 3 Pro", fallbackGeneration: "Earbuds 3 Pro", releaseYear: 2022, modelCodes: ["RET-NOX1"], visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds 3 pro", "荣耀 earbuds 3 pro", "荣耀earbuds 3 pro"]),
        Spec(canonicalKey: "honor-earbuds-3i", family: .honor, brandKey: "honor", productName: "HONOR Earbuds 3i", fallbackGeneration: "Earbuds 3i", releaseYear: 2022, visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds", matchAliases: ["honor earbuds 3i", "荣耀 earbuds 3i"]),
        Spec(canonicalKey: "honor-earbuds-x9", family: .honor, brandKey: "honor", productName: "HONOR Earbuds X9", fallbackGeneration: "Earbuds X9", releaseYear: 2026, visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit", matchAliases: ["honor earbuds x9", "honor earbuds x8", "荣耀亲选 earbuds x9", "荣耀 earbuds x9", "荣耀 earbuds x8"]),
        Spec(canonicalKey: "honor-earbuds-x7", family: .honor, brandKey: "honor", productName: "HONOR Earbuds X7", fallbackGeneration: "Earbuds X7", releaseYear: 2024, visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit", matchAliases: ["honor earbuds x7e", "honor earbuds x7", "荣耀亲选 earbuds x7", "荣耀 earbuds x7"]),
        Spec(canonicalKey: "honor-earbuds-x6", family: .honor, brandKey: "honor", productName: "HONOR Earbuds X6", fallbackGeneration: "Earbuds X6", releaseYear: 2023, visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit", matchAliases: ["honor earbuds x6", "荣耀亲选 earbuds x6", "荣耀 earbuds x6"]),
        Spec(canonicalKey: "honor-earbuds-x5", family: .honor, brandKey: "honor", productName: "HONOR Earbuds X5", fallbackGeneration: "Earbuds X5", releaseYear: 2023, visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit", matchAliases: ["honor earbuds x5", "荣耀亲选 earbuds x5", "荣耀 earbuds x5"]),
        Spec(canonicalKey: "realme-buds-air-8-pro", family: .realme, brandKey: "realme", productName: "realme Buds Air 8 Pro", fallbackGeneration: "Buds Air 8 Pro", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 8 pro", "realme buds air8 pro", "真我 buds air 8 pro"]),
        Spec(canonicalKey: "realme-buds-air-8", family: .realme, brandKey: "realme", productName: "realme Buds Air 8", fallbackGeneration: "Buds Air 8", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 8", "realme buds air8", "真我 buds air 8"]),
        Spec(canonicalKey: "realme-buds-air-7-pro", family: .realme, brandKey: "realme", productName: "realme Buds Air 7 Pro", fallbackGeneration: "Buds Air 7 Pro", releaseYear: 2025, modelCodes: ["RMA2407"], visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 7 pro", "realme buds air7 pro", "真我 buds air 7 pro"]),
        Spec(canonicalKey: "realme-buds-air-6-pro", family: .realme, brandKey: "realme", productName: "realme Buds Air 6 Pro", fallbackGeneration: "Buds Air 6 Pro", releaseYear: 2024, modelCodes: ["RMA2401"], visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 6 pro", "realme buds air6 pro", "真我 buds air 6 pro"]),
        Spec(canonicalKey: "realme-buds-air-6", family: .realme, brandKey: "realme", productName: "realme Buds Air 6", fallbackGeneration: "Buds Air 6", releaseYear: 2024, modelCodes: ["RMA2402"], visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 6", "realme buds air6", "真我 buds air 6"]),
        Spec(canonicalKey: "realme-buds-air-5-pro", family: .realme, brandKey: "realme", productName: "realme Buds Air 5 Pro", fallbackGeneration: "Buds Air 5 Pro", releaseYear: 2023, modelCodes: ["RMA2120"], visualKind: .airPodsPro, assetName: "HardwareRealmeBuds", matchAliases: ["realme buds air 5 pro", "realme buds air5 pro", "真我 buds air 5 pro"]),
        Spec(canonicalKey: "meizu-live-ai", family: .meizu, brandKey: "meizu", productName: "MEIZU LIVE AI", fallbackGeneration: "LIVE AI", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareMeizuBuds", matchAliases: ["meizu live ai", "魅族 live ai", "魅族live ai"]),
        Spec(canonicalKey: "meizu-pop-pro", family: .meizu, brandKey: "meizu", productName: "MEIZU POP Pro", fallbackGeneration: "POP Pro", releaseYear: 2021, visualKind: .airPodsPro, assetName: "HardwareMeizuBuds", matchAliases: ["meizu pop pro", "魅族 pop pro"]),
        Spec(canonicalKey: "meizu-blus-4", family: .meizu, brandKey: "meizu", productName: "MEIZU Blus 4", fallbackGeneration: "Blus 4", releaseYear: 2026, visualKind: .airPodsPro, assetName: "HardwareMeizuBuds", matchAliases: ["lifeme blus 4", "meizu blus 4", "魅族 blus 4", "魅蓝 blus 4", "blus 4"]),
        Spec(canonicalKey: "meizu-blus-3", family: .meizu, brandKey: "meizu", productName: "MEIZU Blus 3", fallbackGeneration: "Blus 3", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareMeizuBuds", matchAliases: ["lifeme blus 3", "meizu blus 3", "魅族 blus 3", "魅蓝 blus 3", "blus 3"]),
        Spec(canonicalKey: "meizu-pandaer-air-pro-3", family: .meizu, brandKey: "meizu", productName: "PANDAER Air Pro 3", fallbackGeneration: "Air Pro 3", releaseYear: 2024, visualKind: .airPodsPro, assetName: "HardwareMeizuBuds", matchAliases: ["pandaer air pro 3", "meizu pandaer air pro 3", "魅族 pandaer air pro 3"])
    ]

    // MARK: - Global Audio Brands Catalog
    static let allGlobalAudioHeadphones: [Spec] = [
        Spec(canonicalKey: "sony-wh-1000xm6", family: .sony, brandKey: "sony", productName: "Sony WH-1000XM6", fallbackGeneration: "WH-1000XM6", releaseYear: 2025, visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["wh 1000xm6", "wh1000xm6", "sony wh 1000xm6", "索尼 wh 1000xm6"]),
        Spec(canonicalKey: "sony-wh-1000xm5", family: .sony, brandKey: "sony", productName: "Sony WH-1000XM5", fallbackGeneration: "WH-1000XM5", releaseYear: 2022, modelCodes: ["YY2954"], visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["wh 1000xm5", "wh1000xm5", "sony wh 1000xm5", "索尼 wh 1000xm5"]),
        Spec(canonicalKey: "sony-wh-1000xm4", family: .sony, brandKey: "sony", productName: "Sony WH-1000XM4", fallbackGeneration: "WH-1000XM4", releaseYear: 2020, modelCodes: ["YY2948"], visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["wh 1000xm4", "wh1000xm4", "sony wh 1000xm4", "索尼 wh 1000xm4"]),
        Spec(canonicalKey: "sony-wh-1000xm3", family: .sony, brandKey: "sony", productName: "Sony WH-1000XM3", fallbackGeneration: "WH-1000XM3", releaseYear: 2018, visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["wh 1000xm3", "wh1000xm3", "sony wh 1000xm3"]),
        Spec(canonicalKey: "sony-ult-wear", family: .sony, brandKey: "sony", productName: "Sony ULT WEAR", fallbackGeneration: "ULT WEAR", releaseYear: 2024, modelCodes: ["WH-ULT900N"], visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["sony ult wear", "ult wear", "wh ult900n"]),
        Spec(canonicalKey: "sony-wh-ch720n", family: .sony, brandKey: "sony", productName: "Sony WH-CH720N", fallbackGeneration: "WH-CH720N", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareSonyWH", matchAliases: ["wh ch720n", "sony wh ch720n"]),
        Spec(canonicalKey: "sony-wf-1000xm6", family: .sony, brandKey: "sony", productName: "Sony WF-1000XM6", fallbackGeneration: "WF-1000XM6", releaseYear: 2026, visualKind: .genericInEar, assetName: "HardwareSonyWF", matchAliases: ["wf 1000xm6", "wf1000xm6", "sony wf 1000xm6", "索尼 wf 1000xm6"]),
        Spec(canonicalKey: "sony-wf-1000xm5", family: .sony, brandKey: "sony", productName: "Sony WF-1000XM5", fallbackGeneration: "WF-1000XM5", releaseYear: 2023, modelCodes: ["YY2963"], visualKind: .genericInEar, assetName: "HardwareSonyWF", matchAliases: ["wf 1000xm5", "wf1000xm5", "sony wf 1000xm5", "索尼 wf 1000xm5"]),
        Spec(canonicalKey: "sony-wf-1000xm4", family: .sony, brandKey: "sony", productName: "Sony WF-1000XM4", fallbackGeneration: "WF-1000XM4", releaseYear: 2021, modelCodes: ["YY2948E"], visualKind: .genericInEar, assetName: "HardwareSonyWF", matchAliases: ["wf 1000xm4", "wf1000xm4", "sony wf 1000xm4"]),
        Spec(canonicalKey: "sony-linkbuds-open", family: .sony, brandKey: "sony", productName: "Sony LinkBuds Open", fallbackGeneration: "LinkBuds Open", releaseYear: 2024, modelCodes: ["WF-L910"], visualKind: .genericOpenEar, assetName: "HardwareSonyLinkBudsOpen", matchAliases: ["linkbuds open", "sony linkbuds open", "wf l910"]),
        Spec(canonicalKey: "sony-linkbuds-s", family: .sony, brandKey: "sony", productName: "Sony LinkBuds S", fallbackGeneration: "LinkBuds S", releaseYear: 2022, modelCodes: ["WF-LS900N"], visualKind: .genericInEar, assetName: "HardwareSonyWF", matchAliases: ["linkbuds s", "sony linkbuds s", "wf ls900n", "linkbuds fit", "sony linkbuds fit"]),
        Spec(canonicalKey: "bose-qc-ultra-headphones", family: .bose, brandKey: "bose", productName: "Bose QuietComfort Ultra Headphones", fallbackGeneration: "QC Ultra", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBoseQC", matchAliases: ["bose quietcomfort ultra headphones", "bose qc ultra headphones", "quietcomfort ultra headphones"]),
        Spec(canonicalKey: "bose-qc-headphones", family: .bose, brandKey: "bose", productName: "Bose QuietComfort Headphones", fallbackGeneration: "QuietComfort", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBoseQC", matchAliases: ["bose quietcomfort headphones"]),
        Spec(canonicalKey: "bose-qc-45", family: .bose, brandKey: "bose", productName: "Bose QuietComfort 45", fallbackGeneration: "QC 45", releaseYear: 2021, visualKind: .studioOverEar, assetName: "HardwareBoseQC", matchAliases: ["bose quietcomfort 45", "bose qc45", "bose qc 45"]),
        Spec(canonicalKey: "bose-nc-700", family: .bose, brandKey: "bose", productName: "Bose Noise Cancelling Headphones 700", fallbackGeneration: "NC 700", releaseYear: 2019, visualKind: .studioOverEar, assetName: "HardwareBoseQC", matchAliases: ["bose nc 700", "bose noise cancelling headphones 700"]),
        Spec(canonicalKey: "bose-qc-ultra-earbuds", family: .bose, brandKey: "bose", productName: "Bose QuietComfort Ultra Earbuds", fallbackGeneration: "QC Ultra Earbuds", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareBoseEarbuds", matchAliases: ["bose quietcomfort ultra earbuds", "bose qc ultra earbuds", "quietcomfort ultra earbuds"]),
        Spec(canonicalKey: "bose-qc-earbuds-2", family: .bose, brandKey: "bose", productName: "Bose QuietComfort Earbuds II", fallbackGeneration: "QC Earbuds II", releaseYear: 2022, visualKind: .genericInEar, assetName: "HardwareBoseEarbuds", matchAliases: ["bose quietcomfort earbuds ii", "bose qc earbuds ii"]),
        Spec(canonicalKey: "bose-ultra-open-earbuds", family: .bose, brandKey: "bose", productName: "Bose Ultra Open Earbuds", fallbackGeneration: "Ultra Open", releaseYear: 2024, visualKind: .genericEarClip, assetName: "HardwareBoseOpen", matchAliases: ["bose ultra open earbuds", "bose ultra open", "ultra open earbuds"]),
        Spec(canonicalKey: "samsung-galaxy-buds4-pro", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds4 Pro", fallbackGeneration: "Galaxy Buds4 Pro", releaseYear: 2026, modelCodes: ["SM-R640"], visualKind: .genericInEar, assetName: "HardwareSamsungBudsStem", matchAliases: ["galaxy buds4 pro", "galaxy buds 4 pro", "samsung galaxy buds4 pro", "三星 galaxy buds4 pro"]),
        Spec(canonicalKey: "samsung-galaxy-buds4", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds4", fallbackGeneration: "Galaxy Buds4", releaseYear: 2026, modelCodes: ["SM-R540"], visualKind: .genericInEar, assetName: "HardwareSamsungBudsStem", matchAliases: ["galaxy buds4", "galaxy buds 4", "samsung galaxy buds4"]),
        Spec(canonicalKey: "samsung-galaxy-buds3-pro", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds3 Pro", fallbackGeneration: "Galaxy Buds3 Pro", releaseYear: 2024, modelCodes: ["SM-R630"], visualKind: .genericInEar, assetName: "HardwareSamsungBudsStem", matchAliases: ["galaxy buds3 pro", "galaxy buds 3 pro", "samsung galaxy buds3 pro", "三星 galaxy buds3 pro"]),
        Spec(canonicalKey: "samsung-galaxy-buds3-fe", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds3 FE", fallbackGeneration: "Galaxy Buds3 FE", releaseYear: 2025, modelCodes: ["SM-R420"], visualKind: .genericInEar, assetName: "HardwareSamsungBudsStem", matchAliases: ["galaxy buds3 fe", "galaxy buds 3 fe", "samsung galaxy buds3 fe", "samsung galaxy buds 3 fe"]),
        Spec(canonicalKey: "samsung-galaxy-buds3", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds3", fallbackGeneration: "Galaxy Buds3", releaseYear: 2024, modelCodes: ["SM-R530"], visualKind: .genericInEar, assetName: "HardwareSamsungBudsStem", matchAliases: ["galaxy buds3", "galaxy buds 3", "samsung galaxy buds3"]),
        Spec(canonicalKey: "samsung-galaxy-buds2-pro", family: .samsung, brandKey: "samsung", productName: "Samsung Galaxy Buds2 Pro", fallbackGeneration: "Galaxy Buds2 Pro", releaseYear: 2022, modelCodes: ["SM-R510"], visualKind: .genericInEar, assetName: "HardwareSamsungBuds", matchAliases: ["galaxy buds2 pro", "galaxy buds 2 pro", "samsung galaxy buds2 pro"]),
        Spec(canonicalKey: "sennheiser-momentum-4", family: .sennheiser, brandKey: "sennheiser", productName: "Sennheiser MOMENTUM 4 Wireless", fallbackGeneration: "MOMENTUM 4", releaseYear: 2022, modelCodes: ["M4AEBT"], visualKind: .studioOverEar, assetName: "HardwareSennheiserOverEar", matchAliases: ["momentum 4 wireless", "momentum 4", "sennheiser momentum 4", "森海塞尔 momentum 4"]),
        Spec(canonicalKey: "sennheiser-mtw-4", family: .sennheiser, brandKey: "sennheiser", productName: "Sennheiser MOMENTUM True Wireless 4", fallbackGeneration: "MTW 4", releaseYear: 2024, modelCodes: ["MTW4"], visualKind: .genericInEar, assetName: "HardwareSennheiserMTW", matchAliases: ["momentum true wireless 4", "momentum tw 4", "momentum tw4", "sennheiser mtw4"]),
        Spec(canonicalKey: "sennheiser-mtw-3", family: .sennheiser, brandKey: "sennheiser", productName: "Sennheiser MOMENTUM True Wireless 3", fallbackGeneration: "MTW 3", releaseYear: 2022, modelCodes: ["MTW3"], visualKind: .genericInEar, assetName: "HardwareSennheiserMTW", matchAliases: ["momentum true wireless 3", "momentum tw 3", "momentum tw3", "sennheiser mtw3"]),
        Spec(canonicalKey: "shokz-opendots-2", family: .shokz, brandKey: "shokz", productName: "Shokz OpenDots 2", fallbackGeneration: "OpenDots 2", releaseYear: 2026, modelCodes: ["E320"], visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["shokz opendots 2", "韶音 opendots 2", "opendots 2", "open dots 2"]),
        Spec(canonicalKey: "shokz-openrun-pro-2", family: .shokz, brandKey: "shokz", productName: "Shokz OpenRun Pro 2", fallbackGeneration: "OpenRun Pro 2", releaseYear: 2024, modelCodes: ["S820"], visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun", matchAliases: ["openrun pro 2", "shokz openrun pro 2", "韶音 openrun pro 2"]),
        Spec(canonicalKey: "shokz-openrun-pro", family: .shokz, brandKey: "shokz", productName: "Shokz OpenRun Pro", fallbackGeneration: "OpenRun Pro", releaseYear: 2022, modelCodes: ["S810"], visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun", matchAliases: ["openrun pro", "shokz openrun pro", "韶音 openrun pro"]),
        Spec(canonicalKey: "shokz-openrun", family: .shokz, brandKey: "shokz", productName: "Shokz OpenRun", fallbackGeneration: "OpenRun", releaseYear: 2022, modelCodes: ["S803"], visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun", matchAliases: ["openrun", "shokz openrun", "韶音 openrun"]),
        Spec(canonicalKey: "shokz-openfit-2", family: .shokz, brandKey: "shokz", productName: "Shokz OpenFit 2", fallbackGeneration: "OpenFit 2", releaseYear: 2025, visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit", matchAliases: ["openfit 2", "shokz openfit 2", "韶音 openfit 2"]),
        Spec(canonicalKey: "shokz-openfit-air", family: .shokz, brandKey: "shokz", productName: "Shokz OpenFit Air", fallbackGeneration: "OpenFit Air", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit", matchAliases: ["openfit air", "shokz openfit air", "韶音 openfit air"]),
        Spec(canonicalKey: "shokz-openfit", family: .shokz, brandKey: "shokz", productName: "Shokz OpenFit", fallbackGeneration: "OpenFit", releaseYear: 2023, modelCodes: ["T910"], visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit", matchAliases: ["openfit", "shokz openfit", "韶音 openfit"]),
        Spec(canonicalKey: "marshall-major-v", family: .marshall, brandKey: "marshall", productName: "Marshall Major V", fallbackGeneration: "Major V", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar", matchAliases: ["marshall major v", "major v", "marshall major 5"]),
        Spec(canonicalKey: "marshall-major-iv", family: .marshall, brandKey: "marshall", productName: "Marshall Major IV", fallbackGeneration: "Major IV", releaseYear: 2020, visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar", matchAliases: ["marshall major iv", "major iv", "marshall major 4"]),
        Spec(canonicalKey: "marshall-monitor-iii", family: .marshall, brandKey: "marshall", productName: "Marshall Monitor III A.N.C.", fallbackGeneration: "Monitor III A.N.C.", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar", matchAliases: ["marshall monitor iii", "monitor iii a n c", "monitor iii"]),
        Spec(canonicalKey: "marshall-motif-ii", family: .marshall, brandKey: "marshall", productName: "Marshall Motif II A.N.C.", fallbackGeneration: "Motif II A.N.C.", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareMarshallBuds", matchAliases: ["motif ii a n c", "motif ii", "marshall motif ii"]),
        Spec(canonicalKey: "marshall-minor-iv", family: .marshall, brandKey: "marshall", productName: "Marshall Minor IV", fallbackGeneration: "Minor IV", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareMarshallBuds", matchAliases: ["minor iv", "marshall minor iv"]),
        Spec(canonicalKey: "jbl-tour-one-m3", family: .jbl, brandKey: "jbl", productName: "JBL Tour One M3", fallbackGeneration: "Tour One M3", releaseYear: 2025, visualKind: .studioOverEar, assetName: "HardwareJBLOverEar", matchAliases: ["jbl tour one m3"]),
        Spec(canonicalKey: "jbl-tour-one-m2", family: .jbl, brandKey: "jbl", productName: "JBL Tour One M2", fallbackGeneration: "Tour One M2", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareJBLOverEar", matchAliases: ["jbl tour one m2"]),
        Spec(canonicalKey: "jbl-tour-pro-3", family: .jbl, brandKey: "jbl", productName: "JBL Tour Pro 3", fallbackGeneration: "Tour Pro 3", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareJBLBuds", matchAliases: ["jbl tour pro 3"]),
        Spec(canonicalKey: "jbl-tour-pro-2", family: .jbl, brandKey: "jbl", productName: "JBL Tour Pro 2", fallbackGeneration: "Tour Pro 2", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareJBLBuds", matchAliases: ["jbl tour pro 2"]),
        Spec(canonicalKey: "jbl-live-beam-3", family: .jbl, brandKey: "jbl", productName: "JBL Live Beam 3", fallbackGeneration: "Live Beam 3", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareJBLBuds", matchAliases: ["jbl live beam 3"]),
        Spec(canonicalKey: "nothing-ear-open", family: .nothing, brandKey: "nothing", productName: "Nothing Ear (open)", fallbackGeneration: "Ear (open)", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareNothingOpen", matchAliases: ["nothing ear open", "ear open"]),
        Spec(canonicalKey: "nothing-ear-3", family: .nothing, brandKey: "nothing", productName: "Nothing Ear (3)", fallbackGeneration: "Ear (3)", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareNothingEar", matchAliases: ["nothing ear 3"]),
        Spec(canonicalKey: "nothing-ear-a", family: .nothing, brandKey: "nothing", productName: "Nothing Ear (a)", fallbackGeneration: "Ear (a)", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareNothingEar", matchAliases: ["nothing ear a"]),
        Spec(canonicalKey: "nothing-ear-2", family: .nothing, brandKey: "nothing", productName: "Nothing Ear (2)", fallbackGeneration: "Ear (2)", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareNothingEar", matchAliases: ["nothing ear 2"]),
        Spec(canonicalKey: "nothing-ear", family: .nothing, brandKey: "nothing", productName: "Nothing Ear", fallbackGeneration: "Ear", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareNothingEar", matchAliases: ["nothing ear"]),
        Spec(canonicalKey: "soundcore-space-one-pro", family: .soundcore, brandKey: "soundcore", productName: "Soundcore Space One Pro", fallbackGeneration: "Space One Pro", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareSoundcoreOverEar", matchAliases: ["soundcore space one pro"]),
        Spec(canonicalKey: "soundcore-space-one", family: .soundcore, brandKey: "soundcore", productName: "Soundcore Space One", fallbackGeneration: "Space One", releaseYear: 2023, modelCodes: ["A3035"], visualKind: .studioOverEar, assetName: "HardwareSoundcoreOverEar", matchAliases: ["soundcore space one"]),
        Spec(canonicalKey: "soundcore-liberty-4-pro", family: .soundcore, brandKey: "soundcore", productName: "Soundcore Liberty 4 Pro", fallbackGeneration: "Liberty 4 Pro", releaseYear: 2024, modelCodes: ["A3954"], visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds", matchAliases: ["soundcore liberty 4 pro"]),
        Spec(canonicalKey: "soundcore-liberty-4-nc", family: .soundcore, brandKey: "soundcore", productName: "Soundcore Liberty 4 NC", fallbackGeneration: "Liberty 4 NC", releaseYear: 2023, modelCodes: ["A3947"], visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds", matchAliases: ["soundcore liberty 4 nc"]),
        Spec(canonicalKey: "soundcore-space-a40", family: .soundcore, brandKey: "soundcore", productName: "Soundcore Space A40", fallbackGeneration: "Space A40", releaseYear: 2022, modelCodes: ["A3936"], visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds", matchAliases: ["soundcore space a40"]),
        Spec(canonicalKey: "edifier-wh950nb", family: .edifier, brandKey: "edifier", productName: "Edifier WH950NB", fallbackGeneration: "WH950NB", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar", matchAliases: ["edifier wh950nb", "漫步者 wh950nb"]),
        Spec(canonicalKey: "edifier-w830nb", family: .edifier, brandKey: "edifier", productName: "Edifier W830NB", fallbackGeneration: "W830NB", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar", matchAliases: ["edifier w830nb", "漫步者 w830nb", "w830nb"]),
        Spec(canonicalKey: "edifier-w820nb-plus", family: .edifier, brandKey: "edifier", productName: "Edifier W820NB Plus", fallbackGeneration: "W820NB Plus", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar", matchAliases: ["edifier w820nb plus", "漫步者 w820nb plus", "w820nb plus", "w820nb"]),
        Spec(canonicalKey: "edifier-neobuds-pro-3", family: .edifier, brandKey: "edifier", productName: "Edifier NeoBuds Pro 3", fallbackGeneration: "NeoBuds Pro 3", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareEdifierBuds", matchAliases: ["edifier neobuds pro 3", "漫步者 neobuds pro 3", "neobuds pro 3"]),
        Spec(canonicalKey: "edifier-neobuds-pro-2", family: .edifier, brandKey: "edifier", productName: "Edifier NeoBuds Pro 2", fallbackGeneration: "NeoBuds Pro 2", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareEdifierBuds", matchAliases: ["edifier neobuds pro 2", "漫步者 neobuds pro 2", "neobuds pro 2"]),
        Spec(canonicalKey: "edifier-lolli-pro-3", family: .edifier, brandKey: "edifier", productName: "Edifier Lolli Pro 3", fallbackGeneration: "Lolli Pro 3", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareEdifierBuds", matchAliases: ["edifier lolli pro 3", "漫步者 lolli pro 3", "lolli pro 3", "lolli pro 3i"]),
        Spec(canonicalKey: "edifier-x3-air", family: .edifier, brandKey: "edifier", productName: "Edifier X3 Air", fallbackGeneration: "X3 Air", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareEdifierBuds", matchAliases: ["edifier x3 air", "漫步者 x3 air", "漫步者x3 air"]),
        Spec(canonicalKey: "edifier-lolli-clip", family: .edifier, brandKey: "edifier", productName: "Edifier LolliClip", fallbackGeneration: "LolliClip", releaseYear: 2024, visualKind: .genericEarClip, assetName: "HardwareGenericEarClip", matchAliases: ["edifier lolliclip", "漫步者 lolliclip", "lolliclip"]),
        Spec(canonicalKey: "edifier-comfo-solo", family: .edifier, brandKey: "edifier", productName: "Edifier Comfo Solo", fallbackGeneration: "Comfo Solo", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareGenericOpenEar", matchAliases: ["edifier comfo solo", "漫步者 comfo solo", "comfo solo"]),
        Spec(canonicalKey: "edifier-huazai-evo-pro", family: .edifier, brandKey: "edifier", productName: "Edifier 花再 Evo Pro", fallbackGeneration: "花再 Evo Pro", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareEdifierBuds", matchAliases: ["花再 evo pro", "漫步者花再 evo pro", "huazai evo pro", "花再 zero"]),
        Spec(canonicalKey: "bw-px8", family: .bowersWilkins, brandKey: "bowerswilkins", productName: "Bowers & Wilkins Px8", fallbackGeneration: "Px8", releaseYear: 2022, visualKind: .studioOverEar, assetName: "HardwareBWOverEar", matchAliases: ["bowers wilkins px8", "b w px8", "px8"]),
        Spec(canonicalKey: "bw-px7-s2e", family: .bowersWilkins, brandKey: "bowerswilkins", productName: "Bowers & Wilkins Px7 S2e", fallbackGeneration: "Px7 S2e", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBWOverEar", matchAliases: ["bowers wilkins px7 s2e", "b w px7 s2e", "px7 s2e"]),
        Spec(canonicalKey: "bw-pi8", family: .bowersWilkins, brandKey: "bowerswilkins", productName: "Bowers & Wilkins Pi8", fallbackGeneration: "Pi8", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareBWBuds", matchAliases: ["bowers wilkins pi8", "b w pi8", "pi8"]),
        Spec(canonicalKey: "bo-beoplay-h100", family: .bangOlufsen, brandKey: "bangolufsen", productName: "Bang & Olufsen Beoplay H100", fallbackGeneration: "Beoplay H100", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareBOOverEar", matchAliases: ["beoplay h100", "bang olufsen h100"]),
        Spec(canonicalKey: "bo-beoplay-h95", family: .bangOlufsen, brandKey: "bangolufsen", productName: "Bang & Olufsen Beoplay H95", fallbackGeneration: "Beoplay H95", releaseYear: 2020, visualKind: .studioOverEar, assetName: "HardwareBOOverEar", matchAliases: ["beoplay h95", "bang olufsen h95"]),
        Spec(canonicalKey: "bo-beoplay-hx", family: .bangOlufsen, brandKey: "bangolufsen", productName: "Bang & Olufsen Beoplay HX", fallbackGeneration: "Beoplay HX", releaseYear: 2021, visualKind: .studioOverEar, assetName: "HardwareBOOverEar", matchAliases: ["beoplay hx", "bang olufsen hx"]),
        Spec(canonicalKey: "bo-beoplay-ex", family: .bangOlufsen, brandKey: "bangolufsen", productName: "Bang & Olufsen Beoplay EX", fallbackGeneration: "Beoplay EX", releaseYear: 2022, visualKind: .genericInEar, assetName: "HardwareBOBuds", matchAliases: ["beoplay ex", "bang olufsen ex"]),
        Spec(canonicalKey: "google-pixel-buds-pro-2", family: .google, brandKey: "google", productName: "Google Pixel Buds Pro 2", fallbackGeneration: "Pixel Buds Pro 2", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareGooglePixelBuds", matchAliases: ["pixel buds pro 2", "google pixel buds pro 2"]),
        Spec(canonicalKey: "google-pixel-buds-pro", family: .google, brandKey: "google", productName: "Google Pixel Buds Pro", fallbackGeneration: "Pixel Buds Pro", releaseYear: 2022, visualKind: .genericInEar, assetName: "HardwareGooglePixelBuds", matchAliases: ["pixel buds pro", "google pixel buds pro"]),
        Spec(canonicalKey: "google-pixel-buds-a", family: .google, brandKey: "google", productName: "Google Pixel Buds A-Series", fallbackGeneration: "A-Series", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareGooglePixelBuds", matchAliases: ["pixel buds a series", "pixel buds a", "google pixel buds"]),
        Spec(canonicalKey: "jabra-elite-10-gen2", family: .jabra, brandKey: "jabra", productName: "Jabra Elite 10 Gen 2", fallbackGeneration: "Elite 10 Gen 2", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareJabraBuds", matchAliases: ["jabra elite 10 gen 2", "elite 10 gen 2"]),
        Spec(canonicalKey: "jabra-elite-10", family: .jabra, brandKey: "jabra", productName: "Jabra Elite 10", fallbackGeneration: "Elite 10", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareJabraBuds", matchAliases: ["jabra elite 10", "elite 10"]),
        Spec(canonicalKey: "jabra-elite-8-active", family: .jabra, brandKey: "jabra", productName: "Jabra Elite 8 Active", fallbackGeneration: "Elite 8 Active", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareJabraBuds", matchAliases: ["jabra elite 8 active", "jabra elite 8 active gen 2", "elite 8 active"]),
        Spec(canonicalKey: "jabra-elite-7-pro", family: .jabra, brandKey: "jabra", productName: "Jabra Elite 7 Pro", fallbackGeneration: "Elite 7 Pro", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareJabraBuds", matchAliases: ["jabra elite 7 pro", "jabra elite 7 active", "jabra elite 5", "jabra elite 4"]),
        Spec(canonicalKey: "technics-eah-az100", family: .technics, brandKey: "technics", productName: "Technics EAH-AZ100", fallbackGeneration: "EAH-AZ100", releaseYear: 2025, modelCodes: ["EAH-AZ100"], visualKind: .genericInEar, assetName: "HardwareTechnicsBuds", matchAliases: ["technics eah az100", "eah az100", "technics az100"]),
        Spec(canonicalKey: "technics-eah-az80", family: .technics, brandKey: "technics", productName: "Technics EAH-AZ80", fallbackGeneration: "EAH-AZ80", releaseYear: 2023, modelCodes: ["EAH-AZ80"], visualKind: .genericInEar, assetName: "HardwareTechnicsBuds", matchAliases: ["technics eah az80", "eah az80", "technics az80"]),
        Spec(canonicalKey: "technics-eah-az60m2", family: .technics, brandKey: "technics", productName: "Technics EAH-AZ60M2", fallbackGeneration: "EAH-AZ60M2", releaseYear: 2023, modelCodes: ["EAH-AZ60M2"], visualKind: .genericInEar, assetName: "HardwareTechnicsBuds", matchAliases: ["technics eah az60m2", "eah az60m2", "eah az60", "eah az40m2"]),
        Spec(canonicalKey: "sonos-ace", family: .sonos, brandKey: "sonos", productName: "Sonos Ace", fallbackGeneration: "Ace", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareSonosAce", matchAliases: ["sonos ace"]),
        Spec(canonicalKey: "audio-technica-m50xbt2", family: .audioTechnica, brandKey: "audiotechnica", productName: "Audio-Technica ATH-M50xBT2", fallbackGeneration: "ATH-M50xBT2", releaseYear: 2021, modelCodes: ["ATH-M50xBT2"], visualKind: .studioOverEar, assetName: "HardwareAudioTechnicaOverEar", matchAliases: ["ath m50xbt2", "ath m50xbt", "ath m50x", "audio technica m50x", "ath m20xbt"]),
        Spec(canonicalKey: "audio-technica-twx9", family: .audioTechnica, brandKey: "audiotechnica", productName: "Audio-Technica ATH-TWX9", fallbackGeneration: "ATH-TWX9", releaseYear: 2022, modelCodes: ["ATH-TWX9"], visualKind: .genericInEar, assetName: "HardwareAudioTechnicaBuds", matchAliases: ["ath twx9", "ath twx7", "ath cks50tw2", "ath cks50tw", "ath sq1tw"]),
        Spec(canonicalKey: "beyerdynamic-aventho-300", family: .beyerdynamic, brandKey: "beyerdynamic", productName: "Beyerdynamic Aventho 300", fallbackGeneration: "Aventho 300", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareBeyerdynamicOverEar", matchAliases: ["aventho 300", "beyerdynamic aventho 300", "aventho wireless"]),
        Spec(canonicalKey: "beyerdynamic-amiron-wireless", family: .beyerdynamic, brandKey: "beyerdynamic", productName: "Beyerdynamic Amiron Wireless", fallbackGeneration: "Amiron", releaseYear: 2018, visualKind: .studioOverEar, assetName: "HardwareBeyerdynamicOverEar", matchAliases: ["amiron wireless", "beyerdynamic amiron", "dt 770 pro", "dt 990 pro"]),
        Spec(canonicalKey: "shure-aonic-50-gen2", family: .shure, brandKey: "shure", productName: "Shure AONIC 50 Gen 2", fallbackGeneration: "AONIC 50 Gen 2", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareShureOverEar", matchAliases: ["aonic 50 gen 2", "shure aonic 50", "aonic 50", "shure aonic 40", "aonic 40"]),
        Spec(canonicalKey: "focal-bathys", family: .focal, brandKey: "focal", productName: "Focal Bathys", fallbackGeneration: "Bathys", releaseYear: 2022, visualKind: .studioOverEar, assetName: "HardwareFocalOverEar", matchAliases: ["focal bathys", "bathys", "focal bathys mg"]),
        Spec(canonicalKey: "dyson-ontrac", family: .dyson, brandKey: "dyson", productName: "Dyson OnTrac", fallbackGeneration: "OnTrac", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareDysonOverEar", matchAliases: ["dyson ontrac", "ontrac", "dyson zone"]),
        Spec(canonicalKey: "skullcandy-crusher-anc-2", family: .skullcandy, brandKey: "skullcandy", productName: "Skullcandy Crusher ANC 2", fallbackGeneration: "Crusher ANC 2", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareSkullcandyOverEar", matchAliases: ["crusher anc 2", "skullcandy crusher anc 2", "crusher evo", "skullcandy crusher", "hesh anc", "skullcandy hesh"])
    ]

    // MARK: - China Audio / Hi-Fi / Open-Ear Brands Catalog
    static let allChinaAudioHeadphones: [Spec] = [
        Spec(canonicalKey: "qcy-melobuds-n70", family: .qcy, brandKey: "qcy", productName: "QCY MeloBuds N70", fallbackGeneration: "MeloBuds N70", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy melobuds n70", "melobuds n70"]),
        Spec(canonicalKey: "qcy-melobuds-n60", family: .qcy, brandKey: "qcy", productName: "QCY MeloBuds N60", fallbackGeneration: "MeloBuds N60", releaseYear: 2025, modelCodes: ["HT19"], visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy melobuds n60", "melobuds n60"]),
        Spec(canonicalKey: "qcy-melobuds-n50", family: .qcy, brandKey: "qcy", productName: "QCY MeloBuds N50", fallbackGeneration: "MeloBuds N50", releaseYear: 2024, modelCodes: ["HT12"], visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy melobuds n50", "melobuds n50"]),
        Spec(canonicalKey: "qcy-melobuds-pro", family: .qcy, brandKey: "qcy", productName: "QCY MeloBuds Pro", fallbackGeneration: "MeloBuds Pro", releaseYear: 2024, modelCodes: ["HT08"], visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy melobuds pro", "melobuds pro", "qcy ht08"]),
        Spec(canonicalKey: "qcy-melobuds-anc", family: .qcy, brandKey: "qcy", productName: "QCY MeloBuds ANC", fallbackGeneration: "MeloBuds ANC", releaseYear: 2022, modelCodes: ["HT05"], visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy melobuds anc", "melobuds anc", "qcy ht05"]),
        Spec(canonicalKey: "qcy-ailybuds-pro-plus", family: .qcy, brandKey: "qcy", productName: "QCY AilyBuds Pro+", fallbackGeneration: "AilyBuds Pro+", releaseYear: 2024, modelCodes: ["HT10"], visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy ailybuds pro", "ailybuds pro", "qcy ht10"]),
        Spec(canonicalKey: "qcy-t13-anc", family: .qcy, brandKey: "qcy", productName: "QCY T13 ANC", fallbackGeneration: "T13 ANC", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy t13 anc", "qcy t13 anc2"]),
        Spec(canonicalKey: "qcy-t13", family: .qcy, brandKey: "qcy", productName: "QCY T13", fallbackGeneration: "T13", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareQCYBuds", matchAliases: ["qcy t13", "qcy t13x"]),
        Spec(canonicalKey: "qcy-h3-pro", family: .qcy, brandKey: "qcy", productName: "QCY H3 Pro", fallbackGeneration: "H3 Pro", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareQCYOverEar", matchAliases: ["qcy h3 pro"]),
        Spec(canonicalKey: "qcy-h3s", family: .qcy, brandKey: "qcy", productName: "QCY H3S", fallbackGeneration: "H3S", releaseYear: 2025, visualKind: .studioOverEar, assetName: "HardwareQCYOverEar", matchAliases: ["qcy h3s"]),
        Spec(canonicalKey: "qcy-h3", family: .qcy, brandKey: "qcy", productName: "QCY H3", fallbackGeneration: "H3", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareQCYOverEar", matchAliases: ["qcy h3", "qcy h3 lite"]),
        Spec(canonicalKey: "qcy-h4", family: .qcy, brandKey: "qcy", productName: "QCY H4", fallbackGeneration: "H4", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareQCYOverEar", matchAliases: ["qcy h4"]),
        Spec(canonicalKey: "baseus-bowie-m2s-pro", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie M2s Pro", fallbackGeneration: "Bowie M2s Pro", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareBaseusBuds", matchAliases: ["baseus bowie m2s pro", "倍思 bowie m2s pro", "倍思 m2s pro", "bowie m2s pro"]),
        Spec(canonicalKey: "baseus-bowie-m2s", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie M2s", fallbackGeneration: "Bowie M2s", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareBaseusBuds", matchAliases: ["baseus bowie m2s", "倍思 bowie m2s", "倍思 m2s", "bowie m2s"]),
        Spec(canonicalKey: "baseus-bowie-30", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie 30", fallbackGeneration: "Bowie 30", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareBaseusBuds", matchAliases: ["baseus bowie 30", "倍思 bowie 30", "bowie 30"]),
        Spec(canonicalKey: "baseus-bowie-ma10", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie MA10", fallbackGeneration: "Bowie MA10", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareBaseusBuds", matchAliases: ["baseus bowie ma10", "baseus bowie ma10 pro", "bowie ma10"]),
        Spec(canonicalKey: "baseus-bowie-30-max", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie 30 Max", fallbackGeneration: "Bowie 30 Max", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar", matchAliases: ["baseus bowie 30 max", "倍思 bowie 30 max", "bowie 30 max"]),
        Spec(canonicalKey: "baseus-bowie-h1-pro", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie H1 Pro", fallbackGeneration: "Bowie H1 Pro", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar", matchAliases: ["baseus bowie h1 pro", "倍思 bowie h1 pro", "倍思 h1 pro", "bowie h1 pro"]),
        Spec(canonicalKey: "baseus-bowie-h1i", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie H1i", fallbackGeneration: "Bowie H1i", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar", matchAliases: ["baseus bowie h1i", "倍思 h1i", "bowie h1i"]),
        Spec(canonicalKey: "baseus-bowie-d05", family: .baseus, brandKey: "baseus", productName: "Baseus Bowie D05", fallbackGeneration: "Bowie D05", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar", matchAliases: ["baseus bowie d05", "倍思 d05", "bowie d05"]),
        Spec(canonicalKey: "moondrop-space-travel-2", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Space Travel 2", fallbackGeneration: "太空漫游 2", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop space travel 2", "space travel 2", "水月雨太空漫游 2", "水月雨 太空漫游 2", "太空漫游 2", "太空漫游2"]),
        Spec(canonicalKey: "moondrop-space-travel", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Space Travel", fallbackGeneration: "太空漫游", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop space travel", "space travel", "水月雨太空漫游", "水月雨 太空漫游", "太空漫游"]),
        Spec(canonicalKey: "moondrop-golden-ages", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Golden Ages", fallbackGeneration: "梦回", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop golden ages", "golden ages", "水月雨梦回", "水月雨 梦回"]),
        Spec(canonicalKey: "moondrop-robin", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Robin", fallbackGeneration: "知更鸟", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop robin", "水月雨知更鸟", "水月雨 知更鸟", "robin s earphones"]),
        Spec(canonicalKey: "moondrop-moca", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Moca", fallbackGeneration: "Moca", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop moca", "水月雨 moca"]),
        Spec(canonicalKey: "moondrop-ultrasonic", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Ultrasonic", fallbackGeneration: "Ultrasonic", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareMoondropBuds", matchAliases: ["moondrop ultrasonic", "水月雨 ultrasonic"]),
        Spec(canonicalKey: "moondrop-edge-2", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Edge 2", fallbackGeneration: "羽翼 2", releaseYear: 2025, visualKind: .studioOverEar, assetName: "HardwareMoondropOverEar", matchAliases: ["moondrop edge 2", "moondrop edge2", "水月雨羽翼 2", "水月雨 羽翼 2"]),
        Spec(canonicalKey: "moondrop-edge", family: .moondrop, brandKey: "moondrop", productName: "Moondrop Edge", fallbackGeneration: "羽翼", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareMoondropOverEar", matchAliases: ["moondrop edge", "水月雨羽翼", "水月雨 羽翼", "moondrop singer"]),
        Spec(canonicalKey: "1more-evo", family: .oneMore, brandKey: "1more", productName: "1MORE EVO", fallbackGeneration: "EVO", releaseYear: 2022, modelCodes: ["EH902"], visualKind: .genericInEar, assetName: "Hardware1MoreBuds", matchAliases: ["1more evo", "万魔 evo"]),
        Spec(canonicalKey: "1more-comfobuds-pro", family: .oneMore, brandKey: "1more", productName: "1MORE ComfoBuds Pro", fallbackGeneration: "ComfoBuds Pro", releaseYear: 2021, modelCodes: ["ES901"], visualKind: .genericInEar, assetName: "Hardware1MoreBuds", matchAliases: ["1more comfobuds pro", "comfobuds pro", "万魔 舒适豆 pro"]),
        Spec(canonicalKey: "1more-comfobuds-mini", family: .oneMore, brandKey: "1more", productName: "1MORE ComfoBuds Mini", fallbackGeneration: "ComfoBuds Mini", releaseYear: 2022, modelCodes: ["ES603"], visualKind: .genericInEar, assetName: "Hardware1MoreBuds", matchAliases: ["1more comfobuds mini", "comfobuds mini", "万魔 迷你豆"]),
        Spec(canonicalKey: "1more-pistonbuds-pro-q30", family: .oneMore, brandKey: "1more", productName: "1MORE PistonBuds Pro Q30", fallbackGeneration: "PistonBuds Pro Q30", releaseYear: 2023, visualKind: .genericInEar, assetName: "Hardware1MoreBuds", matchAliases: ["1more pistonbuds pro q30", "pistonbuds pro q30", "1more pistonbuds pro", "1more q20", "1more q21"]),
        Spec(canonicalKey: "1more-sonoflow-pro", family: .oneMore, brandKey: "1more", productName: "1MORE SonoFlow Pro", fallbackGeneration: "SonoFlow Pro", releaseYear: 2024, modelCodes: ["HQ51"], visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar", matchAliases: ["1more sonoflow pro", "sonoflow pro", "1more hq51", "万魔 sonoflow pro"]),
        Spec(canonicalKey: "1more-sonoflow-hq60", family: .oneMore, brandKey: "1more", productName: "1MORE SonoFlow HQ60", fallbackGeneration: "SonoFlow HQ60", releaseYear: 2025, modelCodes: ["HQ60"], visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar", matchAliases: ["1more sonoflow hq60", "1more hq60", "sonoflow hq60"]),
        Spec(canonicalKey: "1more-sonoflow", family: .oneMore, brandKey: "1more", productName: "1MORE SonoFlow", fallbackGeneration: "SonoFlow", releaseYear: 2022, modelCodes: ["HC905"], visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar", matchAliases: ["1more sonoflow", "sonoflow", "sonoflow se", "万魔 sonoflow"]),
        Spec(canonicalKey: "fiil-cc-pro-2", family: .fiil, brandKey: "fiil", productName: "FIIL CC Pro2", fallbackGeneration: "CC Pro2", releaseYear: 2022, visualKind: .genericInEar, assetName: "HardwareFIILBuds", matchAliases: ["fiil cc pro2", "fiil cc pro 2"]),
        Spec(canonicalKey: "fiil-cc-pro", family: .fiil, brandKey: "fiil", productName: "FIIL CC Pro", fallbackGeneration: "CC Pro", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareFIILBuds", matchAliases: ["fiil cc pro"]),
        Spec(canonicalKey: "fiil-cc-nano", family: .fiil, brandKey: "fiil", productName: "FIIL CC Nano", fallbackGeneration: "CC Nano", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareFIILBuds", matchAliases: ["fiil cc nano", "fiil cc2"]),
        Spec(canonicalKey: "fiil-key-pro", family: .fiil, brandKey: "fiil", productName: "FIIL Key Pro", fallbackGeneration: "Key Pro", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareFIILBuds", matchAliases: ["fiil key pro", "fiil key"]),
        Spec(canonicalKey: "fiil-cg-pro", family: .fiil, brandKey: "fiil", productName: "FIIL CG Pro", fallbackGeneration: "CG Pro", releaseYear: 2021, visualKind: .genericInEar, assetName: "HardwareFIILBuds", matchAliases: ["fiil cg pro", "fiil t2 pro", "fiil t1 pro"]),
        Spec(canonicalKey: "rosetechnics-earfree-i5", family: .roseTechnics, brandKey: "rosetechnics", productName: "Rose Technics EarFree i5", fallbackGeneration: "EarFree i5", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds", matchAliases: ["roseselsa earfree i5", "rose technics earfree i5", "earfree i5", "弱水时砂 earfree i5", "弱水时砂 i5"]),
        Spec(canonicalKey: "rosetechnics-earfree-i3", family: .roseTechnics, brandKey: "rosetechnics", productName: "Rose Technics EarFree i3", fallbackGeneration: "EarFree i3", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds", matchAliases: ["roseselsa earfree i3", "rose technics earfree i3", "earfree i3", "弱水时砂 earfree i3", "弱水时砂 i3"]),
        Spec(canonicalKey: "rosetechnics-ceramics-x", family: .roseTechnics, brandKey: "rosetechnics", productName: "Rose Technics Ceramics X", fallbackGeneration: "琉璃 X", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds", matchAliases: ["roseselsa ceramics x", "ceramics x", "弱水时砂 琉璃 x", "弱水时砂琉璃x", "琉璃 x", "琉璃x"]),
        Spec(canonicalKey: "rosetechnics-ceramics-ultra", family: .roseTechnics, brandKey: "rosetechnics", productName: "Rose Technics Ceramics Ultra", fallbackGeneration: "琉璃 Ultra", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds", matchAliases: ["roseselsa ceramics ultra", "ceramics ultra", "弱水时砂 琉璃 ultra", "琉璃 ultra", "弱水时砂 寒武纪", "roseselsa cambrian"]),
        Spec(canonicalKey: "nank-runner-pro-5", family: .nank, brandKey: "nank", productName: "NANK Runner Pro 5", fallbackGeneration: "Runner Pro 5", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareNankBone", matchAliases: ["nank runner pro 5", "naenka runner pro 5", "南卡 runner pro 5", "runner pro 5"]),
        Spec(canonicalKey: "nank-runner-pro-4s", family: .nank, brandKey: "nank", productName: "NANK Runner Pro 4S", fallbackGeneration: "Runner Pro 4S", releaseYear: 2023, visualKind: .genericOpenEar, assetName: "HardwareNankBone", matchAliases: ["nank runner pro 4s", "nank runner pro 4", "南卡 runner pro 4s", "南卡 runner pro 4", "nank runner 3", "nank neo2", "南卡 neo2"]),
        Spec(canonicalKey: "nank-oe-pro-2", family: .nank, brandKey: "nank", productName: "NANK OE Pro 2", fallbackGeneration: "OE Pro 2", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareNankOpen", matchAliases: ["nank oe pro 2", "nank oe pro", "南卡 oe pro 2", "南卡 oe pro"]),
        Spec(canonicalKey: "nank-oe-mix", family: .nank, brandKey: "nank", productName: "NANK OE Mix", fallbackGeneration: "OE Mix", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareNankOpen", matchAliases: ["nank oe mix", "南卡 oe mix", "nank oe cc2", "南卡 oe cc2", "nank ultra", "南卡 ultra"]),
        Spec(canonicalKey: "fiio-fw5", family: .fiio, brandKey: "fiio", productName: "FiiO FW5", fallbackGeneration: "FW5", releaseYear: 2022, visualKind: .genericInEar, assetName: "HardwareFiiOBuds", matchAliases: ["fiio fw5", "飞傲 fw5"]),
        Spec(canonicalKey: "fiio-fw3", family: .fiio, brandKey: "fiio", productName: "FiiO FW3", fallbackGeneration: "FW3", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareFiiOBuds", matchAliases: ["fiio fw3", "飞傲 fw3", "fiio utws5", "飞傲 utws5"]),
        Spec(canonicalKey: "fiio-ft1", family: .fiio, brandKey: "fiio", productName: "FiiO FT1", fallbackGeneration: "FT1", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareFiiOOverEar", matchAliases: ["fiio ft1", "fiio ft1 pro", "飞傲 ft1", "fiio ft3", "fiio ft5", "fiio jt1", "fiio eh3 nc"]),
        Spec(canonicalKey: "ugreen-hitune-t6", family: .ugreen, brandKey: "ugreen", productName: "UGREEN HiTune T6", fallbackGeneration: "HiTune T6", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareUGREENBuds", matchAliases: ["ugreen hitune t6", "ugreen hitune t6s", "hitune t6", "绿联 hitune t6", "绿联 t6", "ugreen hitune x6", "ugreen hitune s3"]),
        Spec(canonicalKey: "ugreen-hitune-max5c", family: .ugreen, brandKey: "ugreen", productName: "UGREEN HiTune Max5c", fallbackGeneration: "HiTune Max5c", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareUGREENOverEar", matchAliases: ["ugreen hitune max5c", "hitune max5c", "绿联 hitune max5c", "绿联 max5c"]),
        Spec(canonicalKey: "ugreen-hitune-max5", family: .ugreen, brandKey: "ugreen", productName: "UGREEN HiTune Max5", fallbackGeneration: "HiTune Max5", releaseYear: 2023, visualKind: .studioOverEar, assetName: "HardwareUGREENOverEar", matchAliases: ["ugreen hitune max5", "hitune max5", "绿联 hitune max5", "绿联 max5", "ugreen studio pro"]),
        Spec(canonicalKey: "soundpeats-air6-pro", family: .soundpeats, brandKey: "soundpeats", productName: "SoundPEATS Air6 Pro", fallbackGeneration: "Air6 Pro", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds", matchAliases: ["soundpeats air6 pro", "泥炭 air6 pro"]),
        Spec(canonicalKey: "soundpeats-air5-pro", family: .soundpeats, brandKey: "soundpeats", productName: "SoundPEATS Air5 Pro", fallbackGeneration: "Air5 Pro", releaseYear: 2025, visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds", matchAliases: ["soundpeats air5 pro", "soundpeats air5", "泥炭 air5 pro", "泥炭 air5"]),
        Spec(canonicalKey: "soundpeats-air4-pro", family: .soundpeats, brandKey: "soundpeats", productName: "SoundPEATS Air4 Pro", fallbackGeneration: "Air4 Pro", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds", matchAliases: ["soundpeats air4 pro", "soundpeats air4", "泥炭 air4 pro"]),
        Spec(canonicalKey: "soundpeats-capsule3-pro-plus", family: .soundpeats, brandKey: "soundpeats", productName: "SoundPEATS Capsule3 Pro+", fallbackGeneration: "Capsule3 Pro+", releaseYear: 2024, visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds", matchAliases: ["soundpeats capsule3 pro", "capsule3 pro", "泥炭 capsule3 pro", "soundpeats engine4", "soundpeats opera05", "soundpeats h3"]),
        Spec(canonicalKey: "sanag-s6s", family: .sanag, brandKey: "sanag", productName: "SANAG S6S", fallbackGeneration: "S6S", releaseYear: 2024, visualKind: .genericEarClip, assetName: "HardwareSanagClip", matchAliases: ["sanag s6s", "sanag s6s pro", "sanag s6s ultra", "塞那 s6s", "sanag s7s", "塞那 s7s"]),
        Spec(canonicalKey: "sanag-z50s-pro", family: .sanag, brandKey: "sanag", productName: "SANAG Z50S Pro", fallbackGeneration: "Z50S Pro", releaseYear: 2023, visualKind: .genericEarClip, assetName: "HardwareSanagClip", matchAliases: ["sanag z50s pro", "sanag z50s", "sanag z50", "塞那 z50s", "sanag z51", "sanag g6s"]),
        Spec(canonicalKey: "cleer-arc-3", family: .cleer, brandKey: "cleer", productName: "Cleer ARC 3", fallbackGeneration: "ARC 3", releaseYear: 2024, visualKind: .genericOpenEar, assetName: "HardwareCleerOpen", matchAliases: ["cleer arc 3", "cleer arc3", "cleer arc 3 sport", "cleer arc 3 music", "cleer arc 5"]),
        Spec(canonicalKey: "cleer-arc-2", family: .cleer, brandKey: "cleer", productName: "Cleer ARC II", fallbackGeneration: "ARC II", releaseYear: 2023, visualKind: .genericOpenEar, assetName: "HardwareCleerOpen", matchAliases: ["cleer arc ii", "cleer arc 2", "cleer arc2", "cleer arc"]),
        Spec(canonicalKey: "oladance-ows-pro", family: .oladance, brandKey: "oladance", productName: "Oladance OWS Pro", fallbackGeneration: "OWS Pro", releaseYear: 2023, visualKind: .genericOpenEar, assetName: "HardwareOladanceOpen", matchAliases: ["oladance ows pro", "ows pro"]),
        Spec(canonicalKey: "oladance-ows-2", family: .oladance, brandKey: "oladance", productName: "Oladance OWS 2", fallbackGeneration: "OWS 2", releaseYear: 2023, visualKind: .genericOpenEar, assetName: "HardwareOladanceOpen", matchAliases: ["oladance ows 2", "oladance ows2", "oladance ows sports", "oladance wearable stereo"]),
        Spec(canonicalKey: "hifiman-ananda-bt", family: .hifiman, brandKey: "hifiman", productName: "HiFiMAN Ananda BT", fallbackGeneration: "Ananda BT", releaseYear: 2024, visualKind: .studioOverEar, assetName: "HardwareHiFiMANOverEar", matchAliases: ["hifiman ananda bt", "ananda bt", "ananda bt r2r"]),
        Spec(canonicalKey: "hifiman-deva-pro", family: .hifiman, brandKey: "hifiman", productName: "HiFiMAN Deva Pro", fallbackGeneration: "Deva Pro", releaseYear: 2021, visualKind: .studioOverEar, assetName: "HardwareHiFiMANOverEar", matchAliases: ["hifiman deva pro", "deva pro", "hifiman sundara", "hifiman edition xs", "hifiman arya"]),
        Spec(canonicalKey: "hifiman-svanar-wireless", family: .hifiman, brandKey: "hifiman", productName: "HiFiMAN Svanar Wireless", fallbackGeneration: "Svanar Wireless", releaseYear: 2023, visualKind: .genericInEar, assetName: "HardwareGenericInEar", matchAliases: ["hifiman svanar wireless", "hifiman svanar", "svanar wireless"])
    ]

    static let allSpecs: [Spec] = allAirPods + allBeatsAndWired + allChinaPhoneBrandHeadphones + allGlobalAudioHeadphones + allChinaAudioHeadphones

    private static let canonicalAssetTable: [String: String] = allSpecs.reduce(into: [:]) { m, s in if let a = s.assetName { m[s.canonicalKey] = a } }
    private static let normalizedAliasEntries: [(alias: String, spec: Spec)] = allSpecs
        .flatMap { s in
            s.matchAliases.compactMap { alias -> (String, Spec)? in
                let n = normalizeMatchText(alias)
                return n.isEmpty ? nil : (n, s)
            }
        }
        .sorted { $0.alias.count != $1.alias.count ? $0.alias.count > $1.alias.count : $0.spec.releaseYear > $1.spec.releaseYear }

    static func assetName(forCanonicalKey key: String) -> String? { canonicalAssetTable[key] }

    // MARK: - Brand + Form-Factor Asset Inference Table

    private struct BrandAssetRule: Sendable {
        struct Sub: Sendable {
            let any, excluding: [String]
            let asset: String
            init(_ any: [String], excluding: [String] = [], _ asset: String) {
                self.any = any
                self.excluding = excluding
                self.asset = asset
            }
        }
        let any: [String]
        let subrules: [Sub]
        let fallback: String?
        init(_ any: [String], _ subrules: [Sub] = [], fallback: String? = nil) {
            self.any = any
            self.subrules = subrules
            self.fallback = fallback
        }
    }

    private static let brandAssetRules: [BrandAssetRule] = [
        .init(["beats", "powerbeats"], [.init(["powerbeats"], "HardwareBeatsPowerbeats"), .init(["buds", "fit", "flex", "beatsx", "beats x"], "HardwareBeatsInEar")], fallback: "HardwareBeatsOverEar"),
        .init(["freelace"], fallback: "HardwareHuaweiFreeLace"), .init(["freeclip"], fallback: "HardwareHuaweiFreeClip"),
        .init(["huawei", "华为"], [.init(["耳夹"], "HardwareHuaweiFreeClip")]), .init(["freearc"], fallback: "HardwareHuaweiFreeArc"),
        .init(["freebuds", "huawei", "华为"], [
            .init(["studio", "头戴"], "HardwareHuaweiFreeBudsStudio"), .init(["open", "开放", "耳挂"], "HardwareHuaweiFreeArc"),
            .init(["pro 4", "pro 5", "pro4", "pro5"], "HardwareHuaweiFreeBudsPro4"), .init(["7i", "6i", "5i", "4i", "se 4", "neo"], "HardwareHuaweiFreeBudsI"),
            .init(["freebuds 4", "freebuds 3", "se 2", "se 3"], excluding: ["pro"], "HardwareHuaweiFreeBuds4"),
            .init(["freebuds 7", "freebuds 6", "freebuds 5", "半入耳"], excluding: ["pro"], "HardwareHuaweiFreeBudsOpen")
        ], fallback: "HardwareHuaweiFreeBudsPro"),
        .init(["redmi", "红米"], [.init(["头戴", "耳罩", "headphones"], "HardwareRedmiOverEar"), .init(["clip", "耳夹", "开放"], "HardwareGenericOpenEar"), .init(["8s", "7s", "6s", "活力", "active", "半入耳"], "HardwareRedmiBudsOpen")], fallback: "HardwareRedmiBuds"),
        .init(["openwear"], fallback: "HardwareXiaomiOpenWear"),
        .init(["xiaomi", "小米"], [.init(["开放", "open"], "HardwareXiaomiOpenWear"), .init(["clip", "耳夹", "骨传导", "bone"], "HardwareGenericOpenEar"), .init(["pro", "flipbuds", "降噪耳机"], "HardwareXiaomiBudsPro")], fallback: "HardwareXiaomiBuds"),
        .init(["oneplus", "一加"], fallback: "HardwareOnePlusBuds"),
        .init(["oppo", "enco"], [.init(["clip", "耳夹"], "HardwareOppoEncoClip"), .init(["air5s", "air 5s", "enco r", "半入耳"], "HardwareOppoEncoOpen"), .init(["air3", "air 3"], excluding: ["pro"], "HardwareOppoEncoOpen")], fallback: "HardwareOppoEnco"),
        .init(["iqoo"], [.init(["air", "半入耳"], "HardwareVivoTWSAir")], fallback: "HardwareIQOOTWS"),
        .init(["vivo"], [.init(["clip", "耳夹"], "HardwareGenericOpenEar"), .init(["air", "半入耳", "vivo buds"], "HardwareVivoTWSAir")], fallback: "HardwareVivoTWS"),
        .init(["honor", "荣耀"], [.init(["flyclip", "clip", "耳夹"], "HardwareGenericOpenEar"), .init(["open", "开放", "耳挂"], "HardwareHonorOpen"), .init([" x9", " x8", " x7", " x6", " x5", "半入耳"], "HardwareHonorOpenFit")], fallback: "HardwareHonorEarbuds"),
        .init(["realme", "真我"], fallback: "HardwareRealmeBuds"), .init(["meizu", "魅族", "pandaer", "魅蓝", "lifeme"], fallback: "HardwareMeizuBuds"),
        .init(["sony", "索尼", "wh-1000", "wf-1000", "linkbuds"], [.init(["linkbuds open", "wf-l910", "wf-l900"], "HardwareSonyLinkBudsOpen"), .init(["wf-", "wf1000", "linkbuds", "buds", "earbuds"], "HardwareSonyWF")], fallback: "HardwareSonyWH"),
        .init(["bose", "quietcomfort"], [.init(["ultra open", "open earbuds"], "HardwareBoseOpen"), .init(["earbuds", "buds"], "HardwareBoseEarbuds")], fallback: "HardwareBoseQC"),
        .init(["samsung", "galaxy buds", "三星"], [.init(["buds3", "buds 3", "buds4", "buds 4"], "HardwareSamsungBudsStem")], fallback: "HardwareSamsungBuds"),
        .init(["sennheiser", "森海塞尔", "momentum", "accentum"], [.init(["true wireless", "mtw", "tw ", "earbuds", "sport", "cx "], "HardwareSennheiserMTW")], fallback: "HardwareSennheiserOverEar"),
        .init(["shokz", "韶音", "aftershokz", "openrun", "openfit", "openswim", "opendots"], [.init(["openfit", "opendots"], "HardwareShokzOpenFit")], fallback: "HardwareShokzOpenRun"),
        .init(["marshall", "马歇尔"], [.init(["motif", "minor", "buds", "earbuds"], "HardwareMarshallBuds")], fallback: "HardwareMarshallOverEar"),
        .init(["jbl"], [.init(["tour pro", "beam", "buds", "flex", "free", "earbuds", "clips"], "HardwareJBLBuds")], fallback: "HardwareJBLOverEar"),
        .init(["nothing ear", "cmf buds", "nothing "], [.init(["open"], "HardwareNothingOpen")], fallback: "HardwareNothingEar"),
        .init(["pixel buds", "google"], fallback: "HardwareGooglePixelBuds"),
        .init(["jabra", "捷波朗"], fallback: "HardwareJabraBuds"),
        .init(["technics", "eah-az"], fallback: "HardwareTechnicsBuds"),
        .init(["sonos"], fallback: "HardwareSonosAce"),
        .init(["audio-technica", "audio technica", "铁三角", "ath-"], [.init(["twx", "cks", "sq1", "buds", "earbuds"], "HardwareAudioTechnicaBuds")], fallback: "HardwareAudioTechnicaOverEar"),
        .init(["beyerdynamic", "拜雅", "拜亚动力"], fallback: "HardwareBeyerdynamicOverEar"),
        .init(["shure", "舒尔", "aonic"], fallback: "HardwareShureOverEar"),
        .init(["focal", "bathys", "劲浪"], fallback: "HardwareFocalOverEar"),
        .init(["dyson", "ontrac", "戴森"], fallback: "HardwareDysonOverEar"),
        .init(["skullcandy", "crusher", "hesh"], fallback: "HardwareSkullcandyOverEar"),
        .init(["soundcore", "声阔"], [.init(["space one", "q45", "q35", "q30", "q20", "头戴"], "HardwareSoundcoreOverEar")], fallback: "HardwareSoundcoreBuds"),
        .init(["edifier", "漫步者", "花再", "huazai"], [.init(["clip", "comfo solo", "耳夹", "开放"], "HardwareGenericOpenEar"), .init(["wh", "w820", "w830", "stax", "头戴"], "HardwareEdifierOverEar")], fallback: "HardwareEdifierBuds"),
        .init(["bowers", "宝华韦健", "b&w"], [.init(["pi8", "pi7", "pi6", "pi5", "buds"], "HardwareBWBuds")], fallback: "HardwareBWOverEar"),
        .init(["bang & olufsen", "bang and olufsen", "beoplay"], [.init(["ex", "eq", "e8", "eleven", "buds"], "HardwareBOBuds")], fallback: "HardwareBOOverEar"),
        .init(["qcy", "melobuds", "ailybuds"], [.init(["crossky", "耳夹", "开放"], "HardwareGenericOpenEar"), .init(["h3", "h4", "h2", "头戴", "headphones"], "HardwareQCYOverEar")], fallback: "HardwareQCYBuds"),
        .init(["baseus", "倍思", "bowie"], [.init(["eli", "mc1", "耳夹", "开放"], "HardwareGenericOpenEar"), .init(["h1", "d05", "30 max", "头戴", "headphones"], "HardwareBaseusOverEar")], fallback: "HardwareBaseusBuds"),
        .init(["moondrop", "水月雨", "太空漫游", "space travel"], [.init(["edge", "羽翼", "singer", "para", "头戴", "headphones"], "HardwareMoondropOverEar")], fallback: "HardwareMoondropBuds"),
        .init(["1more", "万魔", "sonoflow", "comfobuds", "pistonbuds"], [.init(["sonoflow", "hq60", "hq51", "hq20", "hc905", "头戴", "over-ear"], "Hardware1MoreOverEar"), .init(["s30", "s50", "s70", "s20", "开放", "耳夹"], "HardwareGenericOpenEar")], fallback: "Hardware1MoreBuds"),
        .init(["fiil", "斐耳"], [.init(["key max", "diva", "头戴"], "HardwareGenericOverEar"), .init(["gs", "开放"], "HardwareGenericOpenEar")], fallback: "HardwareFIILBuds"),
        .init(["rosetechnics", "rose technics", "roseselsa", "弱水时砂", "earfree", "ceramics x", "琉璃"], [.init(["头戴", "over-ear"], "HardwareGenericOverEar")], fallback: "HardwareRoseTechnicsBuds"),
        .init(["nank", "naenka", "南卡"], [.init(["oe ", "oe-", "ultra", "clip", "耳夹", "耳挂"], "HardwareNankOpen")], fallback: "HardwareNankBone"),
        .init(["fiio", "飞傲"], [.init(["ft1", "ft3", "ft5", "jt1", "eh3", "头戴", "headphones"], "HardwareFiiOOverEar")], fallback: "HardwareFiiOBuds"),
        .init(["ugreen", "绿联", "hitune"], [.init(["max5", "studio pro", "头戴", "headphones"], "HardwareUGREENOverEar")], fallback: "HardwareUGREENBuds"),
        .init(["soundpeats", "泥炭"], [.init(["clip", "gofree", "uu2", "耳夹", "开放"], "HardwareGenericOpenEar"), .init(["cove", "space", "头戴", "over-ear"], "HardwareGenericOverEar")], fallback: "HardwareSoundPEATSBuds"),
        .init(["sanag", "塞那"], fallback: "HardwareSanagClip"),
        .init(["cleer"], [.init(["alpha", "enduro", "头戴"], "HardwareGenericOverEar")], fallback: "HardwareCleerOpen"),
        .init(["oladance", "ows pro", "ows 2"], fallback: "HardwareOladanceOpen"),
        .init(["hifiman"], [.init(["svanar", "tws", "buds"], "HardwareGenericInEar")], fallback: "HardwareHiFiMANOverEar"),
    ]

    /// Brand + form-factor hardware studio render fallback for unlisted or future models.
    static func inferBrandAssetName(name: String, manufacturer: String?, modelCode: String?, modelLabel: String?) -> String? {
        let joined = [name, manufacturer ?? "", modelCode ?? "", modelLabel ?? ""].joined(separator: " ").lowercased()
        for rule in brandAssetRules where rule.any.contains(where: joined.contains) {
            if let hit = rule.subrules.first(where: { $0.any.contains(where: joined.contains) && !$0.excluding.contains(where: joined.contains) }) {
                return hit.asset
            }
            if let fallback = rule.fallback { return fallback }
        }
        return nil
    }

    // MARK: - Local On-Device Identity Override

    struct IdentityOverride: Codable, Sendable, Hashable {
        var canonicalSpecKey: String? = nil, customName: String? = nil, customManufacturer: String? = nil
        var customVisualKind: HeadphoneVisualKind? = nil, customAssetName: String? = nil
        var isEmpty: Bool {
            canonicalSpecKey == nil && clean(customName).isEmpty && clean(customManufacturer).isEmpty
                && customVisualKind == nil && (customAssetName?.isEmpty ?? true)
        }
    }

    static func applying(_ override: IdentityOverride?, to headphone: Headphones) -> Headphones {
        guard let override, !override.isEmpty else { return headphone }
        if let specKey = override.canonicalSpecKey, let spec = spec(forCanonicalKey: specKey) {
            let genLabel = spec.generationKey != nil && !spec.productName.localizedCaseInsensitiveContains(spec.generationLabel) ? spec.generationLabel : nil
            return Headphones(
                id: headphone.id, name: spec.productName, modelLabel: genLabel,
                generationKey: genLabel != nil ? spec.generationKey : nil,
                modelCode: headphone.modelCode ?? spec.canonicalCode, bluetoothPID: headphone.bluetoothPID ?? spec.primaryPID,
                manufacturer: canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue,
                hardwareVersion: headphone.hardwareVersion, firmwareVersion: headphone.firmwareVersion, visualKind: spec.visualKind,
                customAssetName: assetName(forCanonicalKey: spec.canonicalKey) ?? appleCanonicalAssetName(for: spec.canonicalKey) ?? spec.visualKind.assetName
            )
        }
        let (trimmedName, trimmedMaker) = (clean(override.customName), clean(override.customManufacturer))
        let resolvedAsset = (override.customAssetName?.isEmpty == false ? override.customAssetName : nil) ?? override.customVisualKind?.assetName ?? headphone.customAssetName
        return Headphones(
            id: headphone.id, name: trimmedName.isEmpty ? headphone.name : trimmedName,
            modelLabel: headphone.modelLabel, generationKey: headphone.generationKey,
            modelCode: headphone.modelCode, bluetoothPID: headphone.bluetoothPID,
            manufacturer: trimmedMaker.isEmpty ? headphone.manufacturer : trimmedMaker,
            hardwareVersion: headphone.hardwareVersion, firmwareVersion: headphone.firmwareVersion,
            visualKind: override.customVisualKind ?? headphone.visualKind, customAssetName: resolvedAsset
        )
    }

    static func appleCanonicalAssetName(for canonicalKey: String) -> String? {
        switch canonicalKey {
        case "airpods-pro-3": "HardwareAirPodsPro3"
        case "airpods-pro-2", "airpods-pro-2-usbc", "airpods-pro-2-rev1": "HardwareAirPodsPro2"
        case "airpods-pro-1": "HardwareAirPodsPro"
        case "airpods-5", "airpods-5-wireless": "HardwareAirPods5"
        case "airpods-4", "airpods-4-anc": "HardwareAirPodsOpen"
        case "airpods-3": "HardwareAirPods3"
        case "airpods-2": "HardwareAirPodsClassic"
        case "airpods-1": "HardwareAirPods1"
        case "airpods-max-1", "airpods-max-usbc", "airpods-max-2": "HardwareAirPodsMax"
        case "earpods-usbc", "earpods-wired", "earpods-lightning": "HardwareEarPods"
        default: nil
        }
    }

    // MARK: - Layer 2: Bluetooth SIG Company Identifier (VID) Registry (45+ Official Audio Vendors)

    static let bluetoothVIDTable: [UInt16: (brandKey: String, maker: String)] = [
        0x004C: ("apple", "Apple Inc."), 0x00CC: ("beats", "Beats"), 0x012D: ("sony", "Sony"), 0x009E: ("bose", "Bose"),
        0x0075: ("samsung", "Samsung"), 0x027D: ("huawei", "HUAWEI"), 0x038F: ("xiaomi", "Xiaomi"), 0x079A: ("oppo", "OPPO"),
        0x08A4: ("vivo", "vivo"), 0x03DA: ("honor", "HONOR"), 0x07F1: ("realme", "realme"), 0x0208: ("meizu", "MEIZU"),
        0x0494: ("sennheiser", "Sennheiser"), 0x0057: ("jbl", "JBL"), 0x02E1: ("marshall", "Marshall"), 0x00E0: ("google", "Google"),
        0x010F: ("audiotechnica", "Audio-Technica"), 0x019E: ("bangolufsen", "Bang & Olufsen"), 0x00C4: ("bowerswilkins", "Bowers & Wilkins"), 0x0837: ("soundcore", "Soundcore"),
        0x038E: ("edifier", "Edifier"), 0x0067: ("jabra", "Jabra"), 0x01D0: ("shokz", "Shokz"), 0x013E: ("technics", "Technics"),
        0x0055: ("poly", "Poly"), 0x0640: ("nothing", "Nothing"), 0x006D: ("logitech", "Logitech"), 0x0307: ("razer", "Razer"),
        0x0111: ("steelseries", "SteelSeries"), 0x05A7: ("sonos", "Sonos"), 0x009A: ("skullcandy", "Skullcandy"), 0x02B0: ("1more", "1MORE"),
        0x0006: ("microsoft", "Microsoft"), 0x074A: ("dyson", "Dyson"), 0x0030: ("philips", "Philips"), 0x0131: ("jvc", "JVC"),
        0x01DA: ("denon", "Denon"), 0x024A: ("yamaha", "Yamaha"), 0x028C: ("beyerdynamic", "Beyerdynamic"), 0x01C7: ("shure", "Shure"),
        0x0087: ("garmin", "Garmin"), 0x0583: ("lenovo", "Lenovo"), 0x03F5: ("corsair", "Corsair"), 0x0109: ("asus", "ASUS"),
        0x0171: ("amazon", "Amazon"), 0x02B5: ("anker", "Anker")
    ]

    // MARK: - Layer 4: Universal World Audio Brand Registry (95+ Global Audio, Tech, Gaming & Hi-Fi Brands)

    struct WorldBrandEntry: Sendable {
        let brandKey, canonicalMaker: String
        let keywords: [String]
        var overEarAsset: String? = nil, inEarAsset: String? = nil, openEarAsset: String? = nil
    }

    static let worldBrandRegistry: [WorldBrandEntry] = [
        .init(brandKey: "apple", canonicalMaker: "Apple Inc.", keywords: ["airpods", "earpods", "apple inc"]),
        .init(brandKey: "beats", canonicalMaker: "Beats", keywords: ["beats", "powerbeats"], overEarAsset: "HardwareHeadphonesStudio", inEarAsset: "HardwareBeatsInEar", openEarAsset: "HardwareBeatsInEar"),
        .init(brandKey: "huawei", canonicalMaker: "HUAWEI", keywords: ["huawei", "华为", "freebuds", "freeclip", "freearc", "freelace"], overEarAsset: "HardwareHuaweiFreeBudsStudio", inEarAsset: "HardwareHuaweiFreeBudsPro", openEarAsset: "HardwareHuaweiFreeArc"),
        .init(brandKey: "redmi", canonicalMaker: "Redmi", keywords: ["redmi", "红米"], overEarAsset: "HardwareRedmiOverEar", inEarAsset: "HardwareRedmiBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "xiaomi", canonicalMaker: "Xiaomi", keywords: ["xiaomi", "小米", "openwear", "flipbuds"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareXiaomiBudsPro", openEarAsset: "HardwareXiaomiOpenWear"),
        .init(brandKey: "oneplus", canonicalMaker: "OnePlus", keywords: ["oneplus", "一加", "nord buds"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareOnePlusBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "oppo", canonicalMaker: "OPPO", keywords: ["oppo", "enco"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareOppoEnco", openEarAsset: "HardwareOppoEncoClip"),
        .init(brandKey: "iqoo", canonicalMaker: "iQOO", keywords: ["iqoo"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareIQOOTWS", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "vivo", canonicalMaker: "vivo", keywords: ["vivo"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareVivoTWS", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "honor", canonicalMaker: "HONOR", keywords: ["honor", "荣耀"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareHonorEarbuds", openEarAsset: "HardwareHonorOpen"),
        .init(brandKey: "realme", canonicalMaker: "realme", keywords: ["realme", "真我"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareRealmeBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "meizu", canonicalMaker: "MEIZU", keywords: ["meizu", "魅族", "pandaer", "lifeme", "魅蓝"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareMeizuBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "sony", canonicalMaker: "Sony", keywords: ["sony", "索尼", "wh 1000*", "wh1000*", "wf 1000*", "wf1000*", "linkbuds", "ult wear", "wh ch*", "wh xb*", "wf c7*", "wf c5*", "mdr *"], overEarAsset: "HardwareSonyWH", inEarAsset: "HardwareSonyWF", openEarAsset: "HardwareSonyWF"),
        .init(brandKey: "bose", canonicalMaker: "Bose", keywords: ["bose", "quietcomfort", "博士"], overEarAsset: "HardwareBoseQC", inEarAsset: "HardwareBoseEarbuds", openEarAsset: "HardwareBoseOpen"),
        .init(brandKey: "samsung", canonicalMaker: "Samsung", keywords: ["samsung", "galaxy buds", "三星"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareSamsungBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "sennheiser", canonicalMaker: "Sennheiser", keywords: ["sennheiser", "森海塞尔", "momentum 4", "momentum 3", "momentum true wireless", "momentum tw*", "accentum", "hd 450*", "hd 660*", "hd 650", "hd 600", "ie 900", "ie 600", "ie 200"], overEarAsset: "HardwareSennheiserOverEar", inEarAsset: "HardwareSennheiserMTW", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "shokz", canonicalMaker: "Shokz", keywords: ["shokz", "韶音", "aftershokz", "openrun", "openfit", "openswim", "opendots", "openmove", "opencomm"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareShokzOpenFit", openEarAsset: "HardwareShokzOpenRun"),
        .init(brandKey: "marshall", canonicalMaker: "Marshall", keywords: ["marshall", "马歇尔", "major v", "major iv", "monitor iii", "monitor ii", "motif ii", "minor iv"], overEarAsset: "HardwareMarshallOverEar", inEarAsset: "HardwareMarshallBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "jbl", canonicalMaker: "JBL", keywords: ["jbl"], overEarAsset: "HardwareJBLOverEar", inEarAsset: "HardwareJBLBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "nothing", canonicalMaker: "Nothing", keywords: ["nothing ear", "cmf buds", "nothing head"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareNothingEar", openEarAsset: "HardwareNothingEar"),
        .init(brandKey: "soundcore", canonicalMaker: "Soundcore", keywords: ["soundcore", "声阔", "liberty 4", "space a40", "space q45", "space one", "aerofit"], overEarAsset: "HardwareSoundcoreOverEar", inEarAsset: "HardwareSoundcoreBuds", openEarAsset: "HardwareSoundcoreBuds"),
        .init(brandKey: "edifier", canonicalMaker: "Edifier", keywords: ["edifier", "漫步者", "花再", "huazai", "neobuds", "lolli", "lolliclip", "comfo solo", "w820nb", "w830nb", "wh950nb", "stax spirit"], overEarAsset: "HardwareEdifierOverEar", inEarAsset: "HardwareEdifierBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "bowerswilkins", canonicalMaker: "Bowers & Wilkins", keywords: ["bowers", "宝华韦健", "px8", "px7", "pi8", "pi7"], overEarAsset: "HardwareBWOverEar", inEarAsset: "HardwareBWBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "bangolufsen", canonicalMaker: "Bang & Olufsen", keywords: ["bang olufsen", "beoplay", "beocom"], overEarAsset: "HardwareBOOverEar", inEarAsset: "HardwareBOBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "google", canonicalMaker: "Google", keywords: ["pixel buds", "google"]), .init(brandKey: "sonos", canonicalMaker: "Sonos", keywords: ["sonos ace", "sonos"]), .init(brandKey: "dyson", canonicalMaker: "Dyson", keywords: ["dyson", "ontrac", "dyson zone", "戴森"]),
        .init(brandKey: "microsoft", canonicalMaker: "Microsoft", keywords: ["surface headphones", "surface earbuds", "xbox wireless headset"]), .init(brandKey: "amazon", canonicalMaker: "Amazon", keywords: ["echo buds"]), .init(brandKey: "fairphone", canonicalMaker: "Fairphone", keywords: ["fairbuds", "fairphone"]),
        .init(brandKey: "playstation", canonicalMaker: "PlayStation", keywords: ["pulse explore", "pulse elite", "pulse 3d"]), .init(brandKey: "audiotechnica", canonicalMaker: "Audio-Technica", keywords: ["audio technica", "铁三角", "ath m*", "ath twx*", "ath cks*", "ath sr*", "ath anc*", "ath hl*"]),
        .init(brandKey: "technics", canonicalMaker: "Technics", keywords: ["technics", "eah az*", "eah a800"]), .init(brandKey: "denon", canonicalMaker: "Denon", keywords: ["denon", "天龙", "perl pro", "ah gc*", "ah d*"]), .init(brandKey: "devialet", canonicalMaker: "Devialet", keywords: ["devialet", "帝瓦雷", "gemini ii", "gemini 2"]),
        .init(brandKey: "focal", canonicalMaker: "Focal", keywords: ["focal", "劲浪", "bathys"]), .init(brandKey: "masterdynamic", canonicalMaker: "Master & Dynamic", keywords: ["master dynamic", "mw75", "mw09", "mw08", "mh40"]),
        .init(brandKey: "beyerdynamic", canonicalMaker: "Beyerdynamic", keywords: ["beyerdynamic", "拜雅", "拜亚动力", "amiron", "aventho", "free byrd", "dt 770*", "dt 990*", "dt 1990*"]),
        .init(brandKey: "akg", canonicalMaker: "AKG", keywords: ["akg", "n9 hybrid", "k371*", "n400*"]), .init(brandKey: "shure", canonicalMaker: "Shure", keywords: ["shure", "舒尔", "aonic", "se215", "se846", "tw2"]), .init(brandKey: "final", canonicalMaker: "final", keywords: ["final audio", "ze8000", "ze3000", "ux3000", "ag cotsubu"]),
        .init(brandKey: "yamaha", canonicalMaker: "Yamaha", keywords: ["yamaha", "雅马哈", "yh l700*", "yh e700*", "tw e*"]), .init(brandKey: "jvc", canonicalMaker: "JVC", keywords: ["jvc", "victor", "ha fx*", "ha a*"]), .init(brandKey: "philips", canonicalMaker: "Philips", keywords: ["philips", "飞利浦", "fidelio", "tah*", "tat*"]),
        .init(brandKey: "panasonic", canonicalMaker: "Panasonic", keywords: ["panasonic", "松下", "rz s500"]), .init(brandKey: "audeze", canonicalMaker: "Audeze", keywords: ["audeze", "maxwell", "mobius", "penrose"]),
        .init(brandKey: "hifiman", canonicalMaker: "HiFiMAN", keywords: ["hifiman", "svanar", "ananda bt", "deva pro", "sundara", "edition xs"], overEarAsset: "HardwareHiFiMANOverEar", inEarAsset: "HardwareGenericInEar", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "meze", canonicalMaker: "Meze Audio", keywords: ["meze", "99 classics", "109 pro"]), .init(brandKey: "grado", canonicalMaker: "Grado", keywords: ["grado", "gw100", "gt220"]), .init(brandKey: "koss", canonicalMaker: "Koss", keywords: ["koss", "porta pro", "ksc75"]),
        .init(brandKey: "noble", canonicalMaker: "Noble Audio", keywords: ["noble", "fokus"]), .init(brandKey: "cambridge", canonicalMaker: "Cambridge Audio", keywords: ["cambridge audio", "melomania"]), .init(brandKey: "kef", canonicalMaker: "KEF", keywords: ["kef", "mu7", "mu3"]),
        .init(brandKey: "klipsch", canonicalMaker: "Klipsch", keywords: ["klipsch", "杰士"]), .init(brandKey: "harmankardon", canonicalMaker: "Harman Kardon", keywords: ["harman kardon", "哈曼卡顿", "fly anc", "fly tws"]), .init(brandKey: "nura", canonicalMaker: "Nura", keywords: ["nuratrue", "nuraphone"]),
        .init(brandKey: "ultimateears", canonicalMaker: "Ultimate Ears", keywords: ["ultimate ears", "ue fits", "ue drops"]), .init(brandKey: "campfire", canonicalMaker: "Campfire Audio", keywords: ["campfire"]), .init(brandKey: "etymotic", canonicalMaker: "Etymotic", keywords: ["etymotic", "音特美"]),
        .init(brandKey: "jabra", canonicalMaker: "Jabra", keywords: ["jabra", "捷波朗", "elite 10", "elite 8", "elite 7", "elite 5", "elite 4", "evolve2", "evolve 2"]), .init(brandKey: "poly", canonicalMaker: "Poly", keywords: ["plantronics", "voyager", "backbeat", "poly free"]),
        .init(brandKey: "skullcandy", canonicalMaker: "Skullcandy", keywords: ["skullcandy", "crusher", "hesh anc", "rail anc", "dime", "indy"]), .init(brandKey: "jaybird", canonicalMaker: "Jaybird", keywords: ["jaybird", "vista 2"]), .init(brandKey: "urbanears", canonicalMaker: "Urbanears", keywords: ["urbanears"]), .init(brandKey: "earfun", canonicalMaker: "EarFun", keywords: ["earfun"]),
        .init(brandKey: "soundpeats", canonicalMaker: "SoundPEATS", keywords: ["soundpeats", "泥炭", "capsule3", "air4 pro", "air5", "air6", "engine4", "opera05", "gofree"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareSoundPEATSBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "tribit", canonicalMaker: "Tribit", keywords: ["tribit", "flybuds"]), .init(brandKey: "tozo", canonicalMaker: "TOZO", keywords: ["tozo"]), .init(brandKey: "jlab", canonicalMaker: "JLab", keywords: ["jlab", "jbuds", "go air"]), .init(brandKey: "raycon", canonicalMaker: "Raycon", keywords: ["raycon"]),
        .init(brandKey: "status", canonicalMaker: "Status Audio", keywords: ["status between", "between 3anc", "between pro"]),
        .init(brandKey: "cleer", canonicalMaker: "Cleer", keywords: ["cleer", "cleer arc", "arc 3", "arc ii", "arc 2", "arc 5"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareCleerOpen", openEarAsset: "HardwareCleerOpen"),
        .init(brandKey: "oladance", canonicalMaker: "Oladance", keywords: ["oladance", "ows pro", "ows 2", "ows sports"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareOladanceOpen", openEarAsset: "HardwareOladanceOpen"),
        .init(brandKey: "anker", canonicalMaker: "Anker", keywords: ["anker"]), .init(brandKey: "razer", canonicalMaker: "Razer", keywords: ["razer", "雷蛇", "barracuda", "hammerhead", "blackshark", "kraken", "opus"]),
        .init(brandKey: "steelseries", canonicalMaker: "SteelSeries", keywords: ["steelseries", "赛睿", "arctis", "gamebuds"]), .init(brandKey: "hyperx", canonicalMaker: "HyperX", keywords: ["hyperx", "cloud iii", "cloud ii", "cloud alpha", "cloud mix"]),
        .init(brandKey: "logitech", canonicalMaker: "Logitech", keywords: ["logitech", "罗技", "g pro x", "g733", "g435", "zone vibe", "zone wireless"]), .init(brandKey: "corsair", canonicalMaker: "Corsair", keywords: ["corsair", "海盗船", "virtuoso", "hs80", "void rgb"]),
        .init(brandKey: "turtlebeach", canonicalMaker: "Turtle Beach", keywords: ["turtle beach", "stealth pro", "stealth 700"]), .init(brandKey: "astro", canonicalMaker: "ASTRO", keywords: ["astro a50", "astro a30", "astro a40"]),
        .init(brandKey: "asus", canonicalMaker: "ASUS ROG", keywords: ["rog cetra", "rog delta", "rog pelta", "asus rog"]), .init(brandKey: "epos", canonicalMaker: "EPOS", keywords: ["epos", "h3pro", "gtw 270"]),
        .init(brandKey: "moondrop", canonicalMaker: "Moondrop", keywords: ["moondrop", "水月雨", "space travel", "太空漫游", "golden ages", "梦回", "robin", "知更鸟", "moca", "edge", "羽翼", "ultrasonic"], overEarAsset: "HardwareMoondropOverEar", inEarAsset: "HardwareMoondropBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "fiio", canonicalMaker: "FiiO", keywords: ["fiio", "飞傲", "fw5", "fw3", "utws", "eh3", "ft1", "ft3", "ft5", "jt1"], overEarAsset: "HardwareFiiOOverEar", inEarAsset: "HardwareFiiOBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "qcy", canonicalMaker: "QCY", keywords: ["qcy", "melobuds", "ailybuds", "crossky"], overEarAsset: "HardwareQCYOverEar", inEarAsset: "HardwareQCYBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "baseus", canonicalMaker: "Baseus", keywords: ["baseus", "倍思", "bowie", "eli sport"], overEarAsset: "HardwareBaseusOverEar", inEarAsset: "HardwareBaseusBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "1more", canonicalMaker: "1MORE", keywords: ["1more", "万魔", "sonoflow", "comfobuds", "pistonbuds"], overEarAsset: "Hardware1MoreOverEar", inEarAsset: "Hardware1MoreBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "fiil", canonicalMaker: "FIIL", keywords: ["fiil", "斐耳", "cc pro", "cc nano", "key pro", "cg pro"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareFIILBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "rosetechnics", canonicalMaker: "Rose Technics", keywords: ["rosetechnics", "rose technics", "roseselsa", "弱水时砂", "earfree", "ceramics x", "ceramics ultra", "琉璃 x", "琉璃 ultra", "寒武纪"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareRoseTechnicsBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "nank", canonicalMaker: "NANK", keywords: ["nank", "naenka", "南卡", "runner pro", "oe pro", "oe mix", "oe cc2"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareNankOpen", openEarAsset: "HardwareNankBone"),
        .init(brandKey: "sanag", canonicalMaker: "SANAG", keywords: ["sanag", "塞那"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareSanagClip", openEarAsset: "HardwareSanagClip"),
        .init(brandKey: "ugreen", canonicalMaker: "UGREEN", keywords: ["ugreen", "绿联", "hitune"], overEarAsset: "HardwareUGREENOverEar", inEarAsset: "HardwareUGREENBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "zhulinniao", canonicalMaker: "竹林鸟", keywords: ["zhulinniao", "竹林鸟", "惊鸿", "青鸾", "夜莺", "霜华"]), .init(brandKey: "hivi", canonicalMaker: "HiVi", keywords: ["hivi", "惠威", "aw 85", "aw 73"]), .init(brandKey: "soundmagic", canonicalMaker: "SoundMAGIC", keywords: ["soundmagic", "声美"]),
        .init(brandKey: "kugou", canonicalMaker: "Kugou", keywords: ["kugou", "酷狗", "潘多拉"]), .init(brandKey: "bgvp", canonicalMaker: "BGVP", keywords: ["bgvp"]), .init(brandKey: "lenovo", canonicalMaker: "Lenovo", keywords: ["lenovo", "联想", "thinkplus", "lp40", "gm2 pro"]),
        .init(brandKey: "monster", canonicalMaker: "Monster", keywords: ["monster", "魔声"]), .init(brandKey: "haylou", canonicalMaker: "Haylou", keywords: ["haylou", "嘿喽", "moripods", "purfree"]), .init(brandKey: "sabbat", canonicalMaker: "Sabbat", keywords: ["sabbat", "魔宴"]),
        .init(brandKey: "kz", canonicalMaker: "KZ", keywords: ["kz ", "cca "]), .init(brandKey: "truthear", canonicalMaker: "TRUTHEAR", keywords: ["truthear"]), .init(brandKey: "tanchjim", canonicalMaker: "TANCHJIM", keywords: ["tanchjim", "天使吉米"]),
        .init(brandKey: "dunu", canonicalMaker: "DUNU", keywords: ["dunu", "达音科"]), .init(brandKey: "shanling", canonicalMaker: "Shanling", keywords: ["shanling", "山灵"]), .init(brandKey: "hiby", canonicalMaker: "HiBy", keywords: ["hiby", "海贝"]),
        .init(brandKey: "simgot", canonicalMaker: "SIMGOT", keywords: ["simgot", "兴戈"]), .init(brandKey: "takstar", canonicalMaker: "Takstar", keywords: ["takstar", "得胜"])
    ]

    private static let worldBrandByKey: [String: WorldBrandEntry] = Dictionary(uniqueKeysWithValues: worldBrandRegistry.map { ($0.brandKey, $0) })
    static func canonicalMakerName(forBrandKey key: String) -> String? { worldBrandByKey[key]?.canonicalMaker }

    private static let compactAliasEntries: [(compact: String, spec: Spec)] = {
        var seen = Set<String>()
        return normalizedAliasEntries.compactMap { entry -> (String, Spec)? in
            let compact = entry.alias.replacingOccurrences(of: " ", with: "")
            return compact.count >= 5 && seen.insert("\(compact)|\(entry.spec.canonicalKey)").inserted ? (compact, entry.spec) : nil
        }.sorted { $0.0.count != $1.0.count ? $0.0.count > $1.0.count : $0.1.releaseYear > $1.1.releaseYear }
    }()

    private static let modelCodeTable: [String: Spec] = allSpecs.reduce(into: [:]) { m, s in s.modelCodes.forEach { m[$0.lowercased()] = s } }
    private static let bluetoothPIDTable: [UInt16: Spec] = allSpecs.reduce(into: [:]) { m, s in s.bluetoothPIDs.forEach { m[$0] = s } }
    private static let internalIDTable: [String: Spec] = allSpecs.reduce(into: [:]) { m, s in s.internalIDs.forEach { m[$0.lowercased()] = s } }
    private static let canonicalSpecTable: [String: Spec] = Dictionary(uniqueKeysWithValues: allSpecs.map { ($0.canonicalKey, $0) })
    private static let searchableSpecs: [(spec: Spec, haystack: String)] = allSpecs.map { s in
        (s, ([s.productName, s.family.rawValue, s.brandKey] + s.modelCodes + s.matchAliases).joined(separator: "\u{1F}").lowercased())
    }

    static func spec(forCanonicalKey key: String) -> Spec? { canonicalSpecTable[key] }
    static func searchSpecs(matching rawQuery: String) -> [Spec] {
        let q = clean(rawQuery).lowercased()
        return q.isEmpty ? allSpecs : searchableSpecs.compactMap { $0.haystack.contains(q) ? $0.spec : nil }
    }

    static func updatedArtworkDeviceID(for storedID: String) -> String? {
        let fields = storedID.components(separatedBy: "|")
        guard fields.count == 4, fields[0] == "headphone", spec(forCanonicalKey: fields[3]) == nil else { return nil }
        let hw = fields[3].split(separator: "/", maxSplits: 1)
        guard let resolved = resolve(name: fields[1], manufacturer: fields[2], model: hw.first.map(String.init), hardwareVersion: hw.dropFirst().first.map(String.init)),
              resolved.id != storedID else { return nil }
        switch resolved.id.split(separator: "|", omittingEmptySubsequences: false).last {
        case "huawei-freeclip-2", "shokz-opendots-2", "edifier-x3-air", "redmi-buds-se", "vivo-tws-a4": return resolved.id
        default: return nil
        }
    }

    static func resolve(
        name rawName: String?, manufacturer rawMaker: String?, model rawModel: String?,
        hardwareVersion rawHardware: String?, firmwareVersion rawFirmware: String? = nil, localIdentifier rawLocalID: String? = nil
    ) -> Headphones? {
        let (name, maker, model, hardware, firmware, localID) = (clean(rawName), clean(rawMaker), clean(rawModel), clean(rawHardware), clean(rawFirmware), clean(rawLocalID))
        guard !name.isEmpty || !model.isEmpty || !hardware.isEmpty,
              !isRecorderHardwareIdentifier(model), !isRecorderHardwareIdentifier(hardware) else { return nil }

        let sanitizedName = sanitizeBluetoothDisplayName(name), matchableName = stripOwnerPossessive(sanitizedName)
        let (extractedVID, extractedPID) = extractBluetoothVIDAndPID(model: model, hardware: hardware, name: name, localIdentifier: localID)
        let matchedSpec = matchSpec(pid: extractedPID, model: model, hardware: hardware, name: matchableName, rawName: name, localIdentifier: localID)
        if matchedSpec == nil && extractedPID == nil && extractedVID == nil && (isRecorderName(name) || isRecorderName(model)) { return nil }

        let inferredBrand = inferWorldBrand(vid: extractedVID, name: matchableName, manufacturer: maker, model: model, hardware: hardware)
        let displayName = matchedSpec?.productName
            ?? (!sanitizedName.isEmpty && !isRawCodeIdentifier(sanitizedName) ? sanitizedName : nil)
            ?? (!name.isEmpty && !isRawCodeIdentifier(name) ? name : nil)
            ?? (!name.isEmpty ? name : (model.isEmpty ? hardware : model))
        let visualKind = matchedSpec?.visualKind ?? inferVisualKind(
            name: matchableName.isEmpty ? displayName : matchableName, model: model,
            maker: maker.isEmpty ? (inferredBrand?.canonicalMaker ?? "") : maker
        )
        let (hardwareSlot, brandSlot): (String, String) = {
            if let s = matchedSpec { return (s.canonicalKey, s.brandKey) }
            if let pid = extractedPID {
                return (String(format: "pid-0x%04x", pid), inferredBrand?.brandKey ?? (maker.lowercased().contains("apple") ? "apple" : maker.lowercased()))
            }
            return ([model.lowercased(), hardware.lowercased()].filter { !$0.isEmpty }.joined(separator: "/"), inferredBrand?.brandKey ?? maker.lowercased())
        }()

        let formattedPID = extractedPID.map { String(format: "0x%04X", $0) } ?? matchedSpec?.primaryPID
        let nonMatchingModel = (!model.isEmpty && model.caseInsensitiveCompare(displayName) != .orderedSame) ? model : nil
        let nonMatchingHardware = (!hardware.isEmpty && hardware.caseInsensitiveCompare(displayName) != .orderedSame) ? hardware : nil
        let explicitCode = extractAppleModelNumber(from: [model, hardware, name]) ?? matchedSpec?.canonicalCode ?? formattedPID ?? nonMatchingModel ?? nonMatchingHardware
        let generationLabel: String? = matchedSpec.map { s in
            s.generationKey != nil && !displayName.localizedCaseInsensitiveContains(s.generationLabel) ? s.generationLabel : nil
        } ?? (nonMatchingModel ?? nonMatchingHardware)
        let resolvedMaker = !maker.isEmpty ? maker : (matchedSpec.map { canonicalMakerName(forBrandKey: $0.brandKey) ?? $0.family.rawValue } ?? inferredBrand?.canonicalMaker)
        let vidFallbackAsset: String? = {
            guard matchedSpec == nil, let brand = inferredBrand else { return nil }
            switch visualKind {
            case .genericOpenEar: return brand.openEarAsset
            case .genericInEar: return brand.inEarAsset
            case .studioOverEar, .unknown: return brand.overEarAsset ?? brand.inEarAsset
            default: return nil
            }
        }()

        return Headphones(
            id: ["headphone", displayName.lowercased(), brandSlot, hardwareSlot].joined(separator: "|"),
            name: displayName, modelLabel: generationLabel, generationKey: generationLabel != nil ? matchedSpec?.generationKey : nil,
            modelCode: explicitCode, bluetoothPID: formattedPID, manufacturer: resolvedMaker,
            hardwareVersion: hardware.isEmpty ? nil : hardware, firmwareVersion: firmware.isEmpty ? nil : firmware,
            visualKind: visualKind, customAssetName: vidFallbackAsset
        )
    }

    // MARK: - Layer 1: Bluetooth Transport Sanitizer & Unicode Folding

    static func sanitizeBluetoothDisplayName(_ raw: String) -> String {
        var s = raw.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "\u{00A0}", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }
        let prefixes = ["le_", "le-", "le ", "ble_", "ble-", "ble ", "bt_", "bt-", "[le] ", "[ble] "]
        while let p = prefixes.first(where: { s.lowercased().hasPrefix($0) }) {
            let next = String(s.dropFirst(p.count)).trimmingCharacters(in: .whitespaces)
            guard !next.isEmpty else { break }
            s = next
        }
        let suffixes = [" (ble)", " (le)", " [ble]", " [le]", "_ble", "-ble", "_le", "-le", " - find my", " find my"]
        while let suf = suffixes.first(where: { s.lowercased().hasSuffix($0) }) {
            let next = String(s.dropLast(suf.count)).trimmingCharacters(in: .whitespaces)
            guard !next.isEmpty else { break }
            s = next
        }
        if let openIdx = s.lastIndex(where: { $0 == "(" || $0 == "[" }), let lastChar = s.last,
           (s[openIdx] == "(" && lastChar == ")") || (s[openIdx] == "[" && lastChar == "]") {
            let inner = s[s.index(after: openIdx)..<s.index(before: s.endIndex)]
                .replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespaces)
            if (4...6).contains(inner.count) && inner.allSatisfy(\.isHexDigit) {
                let candidate = String(s[..<openIdx]).trimmingCharacters(in: .whitespaces)
                if !candidate.isEmpty { s = candidate }
            }
        }
        while s.contains("  ") { s = s.replacingOccurrences(of: "  ", with: " ") }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripOwnerPossessive(_ s: String) -> String {
        var out = s
        if out.hasPrefix("【"), let close = out.firstIndex(of: "】") {
            let rest = String(out[out.index(after: close)...]).trimmingCharacters(in: .whitespaces)
            if !rest.isEmpty { out = rest }
        }
        if let range = out.range(of: "'s ", options: .caseInsensitive) {
            let rest = String(out[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if rest.count >= 3 { out = rest }
        }
        for marker in ["的", "の", "의 "] {
            if let range = out.range(of: marker) {
                let rest = String(out[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if out.distance(from: out.startIndex, to: range.lowerBound) <= 8 && rest.count >= 3 {
                    out = rest
                    break
                }
            }
        }
        return out
    }

    private static let compiledWorldBrandEntries: [(entry: WorldBrandEntry, keywords: [(norm: String, isPrefix: Bool)])] =
        worldBrandRegistry.map { entry in
            (entry, entry.keywords.compactMap { kw in
                let isPrefix = kw.hasSuffix("*")
                let norm = normalizeMatchText(isPrefix ? String(kw.dropLast()) : kw)
                return norm.isEmpty ? nil : (norm, isPrefix)
            })
        }

    private static func inferWorldBrand(vid: UInt16?, name: String, manufacturer: String, model: String, hardware: String) -> WorldBrandEntry? {
        let joined = normalizeMatchText([name, manufacturer, model, hardware].joined(separator: " "))
        if !joined.isEmpty,
           let hit = compiledWorldBrandEntries.first(where: { $0.keywords.contains(where: { containsWholeAlias($0.norm, in: joined, requireTrailingBoundary: !$0.isPrefix) }) }) {
            return hit.entry
        }
        return vid.flatMap { bluetoothVIDTable[$0] }.flatMap { worldBrandByKey[$0.brandKey] }
    }

    private static func clean(_ text: String?) -> String { text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }

    private static func isRecorderHardwareIdentifier(_ field: String) -> Bool {
        let lower = field.lowercased()
        guard !lower.isEmpty else { return false }
        let prefixes = ["iphone", "ipad", "watch", "macbook", "macmini", "macpro", "macstudio", "imac", "appletv", "realitydevice"]
        return prefixes.contains(where: lower.hasPrefix) || (lower.hasPrefix("mac") && lower.dropFirst(3).first?.isNumber == true)
    }

    private static func isRecorderName(_ field: String) -> Bool {
        let lower = field.lowercased()
        guard !lower.isEmpty else { return false }
        let exact: Set<String> = ["iphone", "ipad", "apple watch", "watch", "mac", "imac", "macbook", "mac mini", "mac pro", "mac studio"]
        return exact.contains(lower) || lower.hasPrefix("watch")
            || ["iphone", "ipad", "apple watch", "macbook", "mac mini", "mac studio", "mac pro", "imac"].contains(where: lower.contains)
    }

    private static func isRawCodeIdentifier(_ text: String) -> Bool {
        let lower = text.lowercased()
        return (lower.hasPrefix("0x") && lower.count >= 6)
            || lower.hasPrefix("device1,") || lower.hasPrefix("iprod") || lower.hasPrefix("audio")
            || (lower.count == 5 && lower.first == "a" && lower.dropFirst().allSatisfy(\.isNumber))
            || (lower.count == 4 && UInt16(lower, radix: 16).map { bluetoothPIDTable[$0] != nil } == true)
    }

    private static let tokenSeparators = CharacterSet(charactersIn: " ,;:()[]/_-\\|=")

    private static func extractBluetoothVIDAndPID(model: String, hardware: String, name: String, localIdentifier: String) -> (vid: UInt16?, pid: UInt16?) {
        var foundVID: UInt16?, foundPID: UInt16?
        let isApplePID: (UInt16) -> Bool = { bluetoothPIDTable[$0] != nil || (0x2000...0x20FF).contains($0) }
        for field in [model, hardware, localIdentifier, name] where !field.isEmpty {
            let hexValues: [UInt16] = field.lowercased().components(separatedBy: tokenSeparators).compactMap { tok in
                guard tok.hasPrefix("0x") else { return nil }
                let hex = tok.dropFirst(2)
                return (3...4).contains(hex.count) ? UInt16(hex, radix: 16) : nil
            }
            if hexValues.count >= 2 {
                if foundVID == nil, bluetoothVIDTable[hexValues[0]] != nil { foundVID = hexValues[0] }
                if foundPID == nil, hexValues[0] == 0x004C, isApplePID(hexValues[1]) { foundPID = hexValues[1] }
            }
            for v in hexValues {
                if foundVID == nil, bluetoothVIDTable[v] != nil { foundVID = v }
                if foundPID == nil, v != 0x004C, isApplePID(v) { foundPID = v }
            }
        }
        if foundPID == nil {
            for field in [hardware, model, localIdentifier, name] where !field.isEmpty {
                let lower = field.lowercased()
                for prefix in ["device1,", "audio1,"] {
                    if let r = lower.range(of: prefix), let dec = UInt16(lower[r.upperBound...].prefix(while: \.isNumber)), isApplePID(dec) {
                        foundPID = dec
                        foundVID = foundVID ?? 0x004C
                        break
                    }
                }
            }
        }
        if foundPID == nil {
            for field in [model, hardware] where !field.isEmpty {
                for tok in field.lowercased().components(separatedBy: tokenSeparators) where tok.count == 4 {
                    if let v = UInt16(tok, radix: 16), bluetoothPIDTable[v] != nil {
                        foundPID = v
                        break
                    }
                }
            }
        }
        return (foundVID, foundPID)
    }

    private static let genAliases: [Int: (ord: String, roman: String?, cjk: [String])] = [
        1: ("1st", nil, ["第一代", "第1代", "1代"]), 2: ("2nd", "ii", ["第二代", "第2代", "2代"]),
        3: ("3rd", "iii", ["第三代", "第3代", "3代"]), 4: ("4th", nil, ["第四代", "第4代", "4代"]), 5: ("5th", nil, ["第五代", "第5代", "5代"])
    ]

    private static func hasGen(_ n: Int, in joined: String, compact: String, prefix: String? = nil) -> Bool {
        if let p = prefix {
            if joined.contains("\(p) \(n)") || compact.contains("\(p)\(n)") { return true }
            if let r = genAliases[n]?.roman, joined.contains("\(p) \(r)") { return true }
        }
        return genAliases[n].map { joined.contains($0.ord) || $0.cjk.contains(where: compact.contains) } ?? false
    }

    private static func matchSpec(pid: UInt16?, model: String, hardware: String, name: String, rawName: String, localIdentifier: String) -> Spec? {
        let candidates = [model, hardware, name, rawName, localIdentifier]
        for raw in candidates where !raw.isEmpty {
            let lowered = raw.lowercased()
            if let hit = modelCodeTable[lowered] { return hit }
            if let hit = lowered.components(separatedBy: tokenSeparators).lazy.compactMap({ modelCodeTable[$0] }).first { return hit }
        }
        if let pid, let hit = bluetoothPIDTable[pid] { return hit }

        let internalSeps = CharacterSet(charactersIn: " ;:()[]/_-\\|=")
        for raw in candidates where !raw.isEmpty {
            let lowered = raw.lowercased()
            if let hit = internalIDTable[lowered] { return hit }
            if let hit = lowered.components(separatedBy: internalSeps).lazy.compactMap({ internalIDTable[$0.trimmingCharacters(in: CharacterSet(charactersIn: ","))] }).first { return hit }
        }

        let joined = [model, hardware, name, rawName].filter { !$0.isEmpty }.joined(separator: " ").precomposedStringWithCompatibilityMapping.lowercased()
        let compact = joined.replacingOccurrences(of: " ", with: "")
        let isUSBC = joined.contains("usb-c") || joined.contains("usbc") || joined.contains("usb c")

        if joined.contains("studio buds+") || joined.contains("studio buds +") || joined.contains("studio buds plus") {
            return spec(forCanonicalKey: "beats-studio-buds-plus")
        }
        if joined.contains("airpods pro") || compact.contains("airpodspro") {
            if hasGen(3, in: joined, compact: compact, prefix: "pro") { return spec(forCanonicalKey: "airpods-pro-3") }
            if isUSBC { return spec(forCanonicalKey: "airpods-pro-2-usbc") }
            if hasGen(2, in: joined, compact: compact, prefix: "pro") {
                return Spec(canonicalKey: "airpods-pro-2", family: .airPods, brandKey: "apple", productName: "AirPods Pro 2", generationKey: "catalog.gen2", fallbackGeneration: "第 2 代", releaseYear: 2022, visualKind: .airPodsPro)
            }
            if hasGen(1, in: joined, compact: compact, prefix: "pro") { return spec(forCanonicalKey: "airpods-pro-1") }
        }
        if joined.contains("airpods max") || compact.contains("airpodsmax") {
            if hasGen(2, in: joined, compact: compact, prefix: "max") { return spec(forCanonicalKey: "airpods-max-2") }
            if isUSBC { return spec(forCanonicalKey: "airpods-max-usbc") }
        }
        let hasAirPods = joined.contains("airpods")
        if joined.contains("airpods 5") || compact.contains("airpods5") || (hasAirPods && hasGen(5, in: joined, compact: compact)) {
            return spec(forCanonicalKey: (joined.contains("wireless") || joined.contains("无线")) ? "airpods-5-wireless" : "airpods-5")
        }
        if joined.contains("airpods 4") || compact.contains("airpods4") || (hasAirPods && hasGen(4, in: joined, compact: compact)) {
            return spec(forCanonicalKey: (joined.contains("anc") || joined.contains("noise cancellation") || joined.contains("降噪")) ? "airpods-4-anc" : "airpods-4")
        }
        if joined.contains("airpods 3") || compact.contains("airpods3") || (hasAirPods && !joined.contains("pro") && hasGen(3, in: joined, compact: compact)) { return spec(forCanonicalKey: "airpods-3") }
        if joined.contains("airpods 2") || compact.contains("airpods2") || (hasAirPods && !joined.contains("pro") && !joined.contains("max") && hasGen(2, in: joined, compact: compact)) { return spec(forCanonicalKey: "airpods-2") }
        if joined.contains("airpods 1") || compact.contains("airpods1") || (hasAirPods && !joined.contains("pro") && !joined.contains("max") && hasGen(1, in: joined, compact: compact)) { return spec(forCanonicalKey: "airpods-1") }

        let normalizedJoined = normalizeMatchText(joined), romanFolded = foldRomanNumerals(normalizedJoined)
        for haystack in (romanFolded == normalizedJoined ? [normalizedJoined] : [normalizedJoined, romanFolded]) where !haystack.isEmpty {
            if let hit = normalizedAliasEntries.first(where: { containsWholeAlias($0.alias, in: haystack) }) { return hit.spec }
        }
        let compactFields = Set([model, hardware, name, rawName].map { normalizeMatchText($0).replacingOccurrences(of: " ", with: "") })
        return compactAliasEntries.first(where: { compactFields.contains($0.compact) || containsWholeAlias($0.compact, in: normalizedJoined) })?.spec
    }

    private static func foldRomanNumerals(_ normalized: String) -> String {
        let tokens = normalized.split(separator: " ")
        guard tokens.count >= 2 else { return normalized }
        let map = ["ii": "2", "iii": "3", "iv": "4", "v": "5"]
        return tokens.map { map[String($0)] ?? String($0) }.joined(separator: " ")
    }

    private static func normalizeMatchText(_ text: String) -> String {
        let folded = text.precomposedStringWithCompatibilityMapping
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .init(identifier: "en_US_POSIX")).lowercased()
        var out = ""
        out.reserveCapacity(folded.count)
        var prevSpace = true
        for ch in folded {
            if ch.isLetter || ch.isNumber {
                out.append(ch)
                prevSpace = false
            } else if !prevSpace {
                out.append(" ")
                prevSpace = true
            }
        }
        if out.last == " " { out.removeLast() }
        return out
    }

    private static func containsWholeAlias(_ alias: String, in haystack: String, requireTrailingBoundary: Bool = true) -> Bool {
        let isASCIIAlnum: (Character) -> Bool = { $0.isASCII && ($0.isLetter || $0.isNumber) }
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex, let range = haystack.range(of: alias, range: searchStart..<haystack.endIndex) {
            let leadingOK = range.lowerBound == haystack.startIndex || !isASCIIAlnum(alias.first!) || !isASCIIAlnum(haystack[haystack.index(before: range.lowerBound)])
            let trailingOK = !requireTrailingBoundary || range.upperBound == haystack.endIndex || !isASCIIAlnum(alias.last!) || !isASCIIAlnum(haystack[range.upperBound])
            if leadingOK && trailingOK { return true }
            searchStart = haystack.index(after: range.lowerBound)
        }
        return false
    }

    private static func extractAppleModelNumber(from candidates: [String]) -> String? {
        candidates.lazy.filter { !$0.isEmpty }.flatMap { $0.uppercased().components(separatedBy: tokenSeparators) }
            .first { $0.count == 5 && $0.first == "A" && $0.dropFirst().allSatisfy(\.isNumber) }
    }

    // MARK: - Layer 5: Multi-Lingual Acoustic Form-Factor Classifier

    private static func inferVisualKind(name: String, model: String, maker: String) -> HeadphoneVisualKind {
        let joined = "\(name) \(model) \(maker)".precomposedStringWithCompatibilityMapping.lowercased()
        let clipCues = ["耳夹", "夹耳", "ear clip", "earclip", "freeclip", "flyclip", "opendots", "open dots", "lolliclip"]
        if clipCues.contains(where: joined.contains) || containsWholeAlias("clip", in: joined) || containsWholeAlias("clips", in: joined) { return .genericEarClip }
        if joined.contains("airpods max") { return .airPodsMax }
        if joined.contains("airpods pro") { return .airPodsPro }
        if joined.contains("airpods 5") || joined.contains("airpods 4") || joined.contains("airpods 3") || joined.contains("airpods (3") { return .airPodsOpen }
        if joined.contains("airpods") || joined.contains("earpods") { return .airPodsClassic }
        let overEarCues = [
            "freebuds studio", "头戴", "耳罩", "包耳", "监听", "游戏耳机", "wh-", "wh1000", "ath-m", "ath-sr", "ath-anc",
            "hd 4", "hd 5", "hd 6", "hd 8", "dt 7", "dt 8", "dt 9", "dt 1", "quietcomfort headphones", "over-ear", "on-ear",
            "headset", "headphones", "bathys", "sonos ace", "ontrac", "sonoflow", "crusher", "hesh", "arctis", "barracuda",
            "blackshark", "kraken", "cloud ", "virtuoso", "hs80", "maxwell", "major ", "monitor ", "accentum wireless",
            "accentum plus", "space one", "space q", "life q", "tour one", "w820", "w830", "wh950", "bowie h", "qcy h3",
            "qcy h4", "px7", "px8", "beoplay h", "amiron", "aventho", "aonic 50", "aonic 40", "mw75", "mh40", "mu7",
            "stax spirit", "pulse elite", "pulse 3d", "g pro x", "g733", "g435", "zone vibe", "evolve2", "stealth 700", "a50"
        ]
        if overEarCues.contains(where: joined.contains) { return .studioOverEar }
        let openEarCues = [
            "freearc", "openwear", "openrun", "openfit", "openswim", "openmove", "opencomm", "ultra open", "earbuds open",
            "ows", "oladance", "cleer arc", "nank", "runner pro", "oe pro", "oe mix", "purfree", "crossky", "bowie eli",
            "aerofit", "sanag z", "soundgear", "耳挂", "挂耳", "骨传导", "气传导", "开放式", "不入耳"
        ]
        if openEarCues.contains(where: joined.contains) { return .genericOpenEar }
        let inEarCues = [
            "earbuds", "buds", "pods", "wf-", "wf1000", "linkbuds", "tws", "in-ear", "iem", "fit pro", "powerbeats",
            "freebuds", "enco", "meizu live", "meizu pop", "blus", "ath-twx", "ath-cks", "eah-az", "perl", "gemini",
            "mw09", "mw08", "pi8", "pi7", "pi6", "pi5", "beoplay ex", "beoplay eq", "beoplay e8", "beoplay eleven",
            "mtw", "true wireless", "elite 10", "elite 8", "elite 7", "elite 5", "elite 4", "hammerhead", "cetra",
            "pulse explore", "space travel", "太空漫游", "golden ages", "梦回", "melobuds", "ailybuds", "bowie m", "wm0",
            "comfobuds", "pistonbuds", "neobuds", "lolli", "motif", "minor", "liberty", "space a40", "fokus", "melomania",
            "ze8000", "ze3000", "se215", "se846", "nothing ear", "capsule3", "air4", "fw5", "fw3", "hitune", "入耳", "真无线", "半入耳"
        ]
        return inEarCues.contains(where: joined.contains) ? .genericInEar : .studioOverEar
    }
}
