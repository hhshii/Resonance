import Foundation
import os

/// Thread-safe, lock-cached localization state shared by `HeadphoneCatalog` and `ListeningReport`
/// so standalone report tests compile without UI dependencies while avoiding per-call UserDefaults
/// and filesystem `Bundle(path:)` lookups.
enum ReportLocalizationCache {
    private struct State {
        var resolved = false
        var locale: Locale = .autoupdatingCurrent
        var isCJK: Bool = true
        var observerInstalled = false
    }

    private static let lock = OSAllocatedUnfairLock<State>(initialState: State())

    static func invalidate() {
        lock.withLock { $0.resolved = false }
    }

    private static func resolved() -> (locale: Locale, isCJK: Bool) {
        let shouldInstallObserver = lock.withLock { state -> Bool in
            if !state.observerInstalled {
                state.observerInstalled = true
                return true
            }
            return false
        }
        if shouldInstallObserver {
            NotificationCenter.default.addObserver(
                forName: NSLocale.currentLocaleDidChangeNotification,
                object: nil,
                queue: nil
            ) { _ in
                invalidate()
            }
        }

        if let cached = lock.withLock({ state -> (Locale, Bool)? in
            guard state.resolved else { return nil }
            return (state.locale, state.isCJK)
        }) {
            return cached
        }

        let locale = Locale.autoupdatingCurrent
        let langPrefix = (Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first ?? "zh").lowercased()
        let isCJK = langPrefix.hasPrefix("zh") || langPrefix.hasPrefix("ja")

        lock.withLock { state in
            state.resolved = true
            state.locale = locale
            state.isCJK = isCJK
        }
        return (locale, isCJK)
    }

    static func localized(_ key: String, value: String) -> String {
        NSLocalizedString(key, value: value, comment: "")
    }

    static var activeLocale: Locale {
        resolved().locale
    }

    static var usesCJKPunctuation: Bool {
        resolved().isCJK
    }
}

enum HeadphoneVisualKind: String, Sendable, Hashable, CaseIterable, Codable {
    case airPodsProCase   // AirPods Pro 2 (USB-C) / AirPods Pro 3
    case airPodsPro       // AirPods Pro (1st gen / 2nd gen) / in-ear branded specs
    case airPodsMax       // AirPods Max (1st gen / USB-C / Max 2)
    case airPodsOpen      // AirPods 3 / AirPods 4 / AirPods 4 ANC / AirPods 5
    case airPodsClassic   // AirPods 1 / AirPods 2 / EarPods
    case studioOverEar    // Generic / third-party over-ear headphones
    case genericInEar     // Unbranded generic in-ear TWS earbuds fallback
    case genericOpenEar   // Unbranded generic open-ear / ear-hook fallback
    case genericEarClip   // Unbranded clip-on open-ear earbuds
    case unknown          // Unknown / missing metadata

    var assetName: String {
        switch self {
        case .airPodsProCase: "HardwareAirPodsPro2"
        case .airPodsPro: "HardwareAirPodsPro"
        case .airPodsMax: "HardwareAirPodsMax"
        case .airPodsOpen: "HardwareAirPodsOpen"
        case .airPodsClassic: "HardwareAirPodsClassic"
        case .studioOverEar: "HardwareGenericOverEar"
        case .genericInEar: "HardwareGenericInEar"
        case .genericOpenEar: "HardwareGenericOpenEar"
        case .genericEarClip: "HardwareGenericEarClip"
        case .unknown: "HardwareGenericOverEar"
        }
    }

    var fallbackSymbol: String {
        switch self {
        case .airPodsPro, .airPodsProCase: "airpodspro"
        case .airPodsMax: "airpodsmax"
        case .airPodsOpen: "airpods.gen3"
        case .airPodsClassic: "airpods"
        case .genericInEar, .genericOpenEar, .genericEarClip: "earbuds"
        case .studioOverEar: "headphones"
        case .unknown: "headphones"
        }
    }
}

extension Headphones {
    /// Generation- and brand-specific no-case studio hardware asset name (falls back cleanly to `visualKind.assetName`).
    var productAssetName: String {
        if let customAssetName, !customAssetName.isEmpty {
            return customAssetName
        }
        // Headphones.id format is "headphone|<name>|<brand>|<canonicalKey>"
        let canonicalKey = id.split(separator: "|").last.map(String.init) ?? id
        switch canonicalKey {
        case "airpods-pro-3":
            return "HardwareAirPodsPro3"
        case "airpods-pro-2", "airpods-pro-2-usbc", "airpods-pro-2-rev1":
            return "HardwareAirPodsPro2"
        case "airpods-pro-1":
            return "HardwareAirPodsPro"
        case "airpods-5", "airpods-5-wireless":
            return "HardwareAirPods5"
        case "airpods-4", "airpods-4-anc":
            return "HardwareAirPodsOpen"
        case "airpods-3":
            return "HardwareAirPods3"
        case "airpods-2":
            return "HardwareAirPodsClassic"
        case "airpods-1":
            return "HardwareAirPods1"
        case "airpods-max-1", "airpods-max-usbc", "airpods-max-2":
            return "HardwareAirPodsMax"
        case "earpods-usbc", "earpods-wired", "earpods-lightning":
            return "HardwareEarPods"
        case "beats-fit-pro", "powerbeats-fit", "powerbeats-pro", "powerbeats-pro-2",
             "beats-solo-buds", "beats-studio-buds", "beats-studio-buds-plus",
             "beats-flex", "powerbeats-4", "beats-x", "powerbeats-3", "beats-powerbeats-3":
            return "HardwareBeatsInEar"
        default:
            if let mapped = HeadphoneCatalog.assetName(forCanonicalKey: canonicalKey) {
                return mapped
            }
            if visualKind == .genericEarClip {
                return visualKind.assetName
            }
            if let inferred = HeadphoneCatalog.inferBrandAssetName(
                name: name,
                manufacturer: manufacturer,
                modelCode: modelCode,
                modelLabel: modelLabel
            ) {
                return inferred
            }
            return visualKind.assetName
        }
    }
}

struct HeadphoneCatalog {
    enum Family: String, Sendable, Hashable {
        case airPods = "AirPods"
        case beats = "Beats"
        case appleWired = "Apple Wired"
        case huawei = "HUAWEI"
        case xiaomi = "Xiaomi"
        case redmi = "Redmi"
        case oppo = "OPPO"
        case onePlus = "OnePlus"
        case vivo = "vivo"
        case iqoo = "iQOO"
        case honor = "HONOR"
        case realme = "realme"
        case meizu = "MEIZU"
        case sony = "Sony"
        case bose = "Bose"
        case samsung = "Samsung"
        case sennheiser = "Sennheiser"
        case shokz = "Shokz"
        case marshall = "Marshall"
        case jbl = "JBL"
        case nothing = "Nothing"
        case soundcore = "Soundcore"
        case edifier = "Edifier"
        case bowersWilkins = "Bowers & Wilkins"
        case bangOlufsen = "Bang & Olufsen"
        case qcy = "QCY"
        case baseus = "Baseus"
        case moondrop = "Moondrop"
        case oneMore = "1MORE"
        case fiil = "FIIL"
        case roseTechnics = "Rose Technics"
        case nank = "NANK"
        case fiio = "FiiO"
        case ugreen = "UGREEN"
        case soundpeats = "SoundPEATS"
        case sanag = "SANAG"
        case cleer = "Cleer"
        case oladance = "Oladance"
        case hifiman = "HiFiMAN"
    }

    struct Spec: Identifiable, Sendable, Hashable {
        var id: String { canonicalKey }
        let canonicalKey: String
        let family: Family
        let brandKey: String
        let productName: String
        let generationKey: String?
        let fallbackGeneration: String
        let releaseYear: Int
        let modelCodes: [String]
        let bluetoothPIDs: [UInt16]
        let internalIDs: [String]
        let visualKind: HeadphoneVisualKind
        var assetName: String? = nil
        var matchAliases: [String] = []

        var generationLabel: String {
            guard let generationKey else { return fallbackGeneration }
            return ReportLocalizationCache.localized(generationKey, value: fallbackGeneration)
        }

        var canonicalCode: String? { modelCodes.first }
        var primaryPID: String? { bluetoothPIDs.first.map { String(format: "0x%04X", $0) } }
        var formattedPIDs: [String] { bluetoothPIDs.map { String(format: "0x%04X", $0) } }
    }

    // MARK: - Complete Authoritative AirPods Catalog (2016–2026, All 14 Generations & Hardware Editions)

    static let allAirPods: [Spec] = [
        // 2026
        Spec(
            canonicalKey: "airpods-5-wireless", family: .airPods, brandKey: "apple",
            productName: "AirPods 5", generationKey: "catalog.gen5_wireless", fallbackGeneration: "第 5 代 · 无线充电版", releaseYear: 2026,
            modelCodes: ["A3439", "A3440", "A3441", "A3529"],
            bluetoothPIDs: [0x2030],
            internalIDs: ["airpods3,8"],
            visualKind: .airPodsOpen
        ),
        Spec(
            canonicalKey: "airpods-5", family: .airPods, brandKey: "apple",
            productName: "AirPods 5", generationKey: "catalog.gen5", fallbackGeneration: "第 5 代 · 标准版", releaseYear: 2026,
            modelCodes: ["A3531", "A3532", "A3533", "A3530"],
            bluetoothPIDs: [0x2036],
            internalIDs: ["airpods3,7"],
            visualKind: .airPodsOpen
        ),
        Spec(
            canonicalKey: "airpods-max-2", family: .airPods, brandKey: "apple",
            productName: "AirPods Max 2", generationKey: "catalog.gen2_h2", fallbackGeneration: "第 2 代 · H2", releaseYear: 2026,
            modelCodes: ["A3454"],
            bluetoothPIDs: [0x202D],
            internalIDs: ["airpodsmax1,2", "airpods3,6"],
            visualKind: .airPodsMax
        ),

        // 2025
        Spec(
            canonicalKey: "airpods-pro-3", family: .airPods, brandKey: "apple",
            productName: "AirPods Pro 3", generationKey: "catalog.gen3", fallbackGeneration: "第 3 代", releaseYear: 2025,
            modelCodes: ["A3063", "A3064", "A3065", "A3122"],
            bluetoothPIDs: [0x2027, 0x2028],
            internalIDs: ["airpodspro1,3", "airpods3,4"],
            visualKind: .airPodsProCase
        ),

        // 2024
        Spec(
            canonicalKey: "airpods-max-usbc", family: .airPods, brandKey: "apple",
            productName: "AirPods Max (USB-C)", generationKey: nil, fallbackGeneration: "USB-C", releaseYear: 2024,
            modelCodes: ["A3184"],
            bluetoothPIDs: [0x201F],
            internalIDs: [],
            visualKind: .airPodsMax
        ),
        Spec(
            canonicalKey: "airpods-4-anc", family: .airPods, brandKey: "apple",
            productName: "AirPods 4 (ANC)", generationKey: "catalog.gen4_anc", fallbackGeneration: "第 4 代 · 主动降噪", releaseYear: 2024,
            modelCodes: ["A3056", "A3055", "A3057", "A3059"],
            bluetoothPIDs: [0x201B],
            internalIDs: ["airpods1,5", "airpods3,3"],
            visualKind: .airPodsOpen
        ),
        Spec(
            canonicalKey: "airpods-4", family: .airPods, brandKey: "apple",
            productName: "AirPods 4", generationKey: "catalog.gen4", fallbackGeneration: "第 4 代 · 标准版", releaseYear: 2024,
            modelCodes: ["A3053", "A3050", "A3054", "A3058"],
            bluetoothPIDs: [0x2019],
            internalIDs: ["airpods1,4", "airpods3,2"],
            visualKind: .airPodsOpen
        ),

        // 2023
        Spec(
            canonicalKey: "airpods-pro-2-usbc", family: .airPods, brandKey: "apple",
            productName: "AirPods Pro 2", generationKey: "catalog.usbc", fallbackGeneration: "USB-C 版", releaseYear: 2023,
            modelCodes: ["A3048", "A3047", "A3049", "A2968"],
            bluetoothPIDs: [0x2024],
            internalIDs: [],
            visualKind: .airPodsProCase
        ),

        // 2022
        Spec(
            canonicalKey: "airpods-pro-2-rev1", family: .airPods, brandKey: "apple",
            productName: "AirPods Pro 2", generationKey: "catalog.gen2_lightning", fallbackGeneration: "第 2 代 · Lightning", releaseYear: 2022,
            modelCodes: ["A2698", "A2699", "A2700", "A2931"],
            bluetoothPIDs: [0x2014],
            internalIDs: ["airpodspro1,2", "airpods3,1"],
            visualKind: .airPodsPro
        ),

        // 2021
        Spec(
            canonicalKey: "airpods-3", family: .airPods, brandKey: "apple",
            productName: "AirPods 3", generationKey: "catalog.gen3", fallbackGeneration: "第 3 代", releaseYear: 2021,
            modelCodes: ["A2565", "A2564", "A2566", "A2897"],
            bluetoothPIDs: [0x2013],
            internalIDs: ["airpods1,3", "audio2,1"],
            visualKind: .airPodsOpen
        ),

        // 2020
        Spec(
            canonicalKey: "airpods-max-1", family: .airPods, brandKey: "apple",
            productName: "AirPods Max", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2020,
            modelCodes: ["A2096"],
            bluetoothPIDs: [0x200A],
            internalIDs: ["iprod8,6", "airpodsmax1,1"],
            visualKind: .airPodsMax
        ),

        // 2019
        Spec(
            canonicalKey: "airpods-pro-1", family: .airPods, brandKey: "apple",
            productName: "AirPods Pro", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2019,
            modelCodes: ["A2084", "A2083", "A2190"],
            bluetoothPIDs: [0x200E],
            internalIDs: ["iprod8,1", "airpods2,2", "airpodspro1,1"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "airpods-2", family: .airPods, brandKey: "apple",
            productName: "AirPods 2", generationKey: "catalog.gen2", fallbackGeneration: "第 2 代", releaseYear: 2019,
            modelCodes: ["A2032", "A2031", "A1938"],
            bluetoothPIDs: [0x200F],
            internalIDs: ["airpods2,1"],
            visualKind: .airPodsClassic
        ),

        // 2016
        Spec(
            canonicalKey: "airpods-1", family: .airPods, brandKey: "apple",
            productName: "AirPods", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2016,
            modelCodes: ["A1523", "A1722", "A1602"],
            bluetoothPIDs: [0x2002],
            internalIDs: ["airpods1,1"],
            visualKind: .airPodsClassic
        )
    ]

    // MARK: - Complete Apple-Ecosystem Beats & EarPods Catalog (2016–2026)

    static let allBeatsAndWired: [Spec] = [
        Spec(
            canonicalKey: "powerbeats-fit", family: .beats, brandKey: "beats",
            productName: "Powerbeats Fit", generationKey: nil, fallbackGeneration: "Powerbeats Fit", releaseYear: 2025,
            modelCodes: ["A3476", "A3477", "A3479"],
            bluetoothPIDs: [0x202F],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["powerbeats fit"]
        ),
        Spec(
            canonicalKey: "powerbeats-pro-2", family: .beats, brandKey: "beats",
            productName: "Powerbeats Pro 2", generationKey: "catalog.gen2_h2", fallbackGeneration: "第 2 代 · H2", releaseYear: 2025,
            modelCodes: ["A3157", "A3158", "A3159", "A3160"],
            bluetoothPIDs: [0x201D],
            internalIDs: ["powerb3,1"],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["powerbeats pro 2", "powerbeats pro 第 2 代", "powerbeats pro 第二代"]
        ),
        Spec(
            canonicalKey: "beats-solo-buds", family: .beats, brandKey: "beats",
            productName: "Beats Solo Buds", generationKey: nil, fallbackGeneration: "Solo Buds", releaseYear: 2024,
            modelCodes: ["A3150", "A3151", "A3152", "A3153"],
            bluetoothPIDs: [0x2026],
            internalIDs: ["beatssolobuds1,1"],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beats solo buds"]
        ),
        Spec(
            canonicalKey: "beats-solo-4", family: .beats, brandKey: "beats",
            productName: "Beats Solo 4", generationKey: nil, fallbackGeneration: "Solo 4", releaseYear: 2024,
            modelCodes: ["A3140"],
            bluetoothPIDs: [0x2025],
            internalIDs: ["beatssolo4,1"],
            visualKind: .studioOverEar,
            assetName: "HardwareHeadphonesStudio",
            matchAliases: ["beats solo 4", "beats solo4"]
        ),
        Spec(
            canonicalKey: "beats-studio-pro", family: .beats, brandKey: "beats",
            productName: "Beats Studio Pro", generationKey: nil, fallbackGeneration: "Studio Pro", releaseYear: 2023,
            modelCodes: ["A2924"],
            bluetoothPIDs: [0x2017],
            internalIDs: ["beatsstudiopro1,1"],
            visualKind: .studioOverEar,
            assetName: "HardwareHeadphonesStudio",
            matchAliases: ["beats studio pro"]
        ),
        Spec(
            canonicalKey: "beats-studio-buds-plus", family: .beats, brandKey: "beats",
            productName: "Beats Studio Buds +", generationKey: nil, fallbackGeneration: "Studio Buds +", releaseYear: 2023,
            modelCodes: ["A2871", "A2872", "A2870"],
            bluetoothPIDs: [0x2016],
            internalIDs: ["beatsstudiobuds1,2"],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beats studio buds plus"]
        ),
        Spec(
            canonicalKey: "beats-fit-pro", family: .beats, brandKey: "beats",
            productName: "Beats Fit Pro", generationKey: nil, fallbackGeneration: "Fit Pro", releaseYear: 2021,
            modelCodes: ["A2576", "A2577", "A2578"],
            bluetoothPIDs: [0x2012],
            internalIDs: ["beatsfitpro1,1", "audio2,2"],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beats fit pro"]
        ),
        Spec(
            canonicalKey: "beats-studio-buds", family: .beats, brandKey: "beats",
            productName: "Beats Studio Buds", generationKey: nil, fallbackGeneration: "Studio Buds", releaseYear: 2021,
            modelCodes: ["A2512", "A2513", "A2514"],
            bluetoothPIDs: [0x2011],
            internalIDs: ["beatsstudiobuds1,1"],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beats studio buds"]
        ),
        Spec(
            canonicalKey: "beats-flex", family: .beats, brandKey: "beats",
            productName: "Beats Flex", generationKey: nil, fallbackGeneration: "Flex", releaseYear: 2020,
            modelCodes: ["A2295"],
            bluetoothPIDs: [0x2010],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beats flex"]
        ),
        Spec(
            canonicalKey: "powerbeats-4", family: .beats, brandKey: "beats",
            productName: "Powerbeats", generationKey: "catalog.gen4", fallbackGeneration: "第 4 代", releaseYear: 2020,
            modelCodes: ["A2015"],
            bluetoothPIDs: [0x200D],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["powerbeats 4", "powerbeats4"]
        ),
        Spec(
            canonicalKey: "beats-solo-pro", family: .beats, brandKey: "beats",
            productName: "Beats Solo Pro", generationKey: nil, fallbackGeneration: "Solo Pro", releaseYear: 2019,
            modelCodes: ["A1881"],
            bluetoothPIDs: [0x200C],
            internalIDs: [],
            visualKind: .studioOverEar,
            assetName: "HardwareHeadphonesStudio",
            matchAliases: ["beats solo pro"]
        ),
        Spec(
            canonicalKey: "powerbeats-pro", family: .beats, brandKey: "beats",
            productName: "Powerbeats Pro", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2019,
            modelCodes: ["A2047", "A2048"],
            bluetoothPIDs: [0x200B],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["powerbeats pro"]
        ),
        Spec(
            canonicalKey: "beats-studio3", family: .beats, brandKey: "beats",
            productName: "Beats Studio3 Wireless", generationKey: nil, fallbackGeneration: "Studio3 Wireless", releaseYear: 2017,
            modelCodes: ["A1914"],
            bluetoothPIDs: [0x2009, 0x2007],
            internalIDs: [],
            visualKind: .studioOverEar,
            assetName: "HardwareHeadphonesStudio",
            matchAliases: ["beats studio3 wireless", "beats studio3", "beats studio 3"]
        ),
        Spec(
            canonicalKey: "beats-solo3", family: .beats, brandKey: "beats",
            productName: "Beats Solo3 Wireless", generationKey: nil, fallbackGeneration: "Solo3 Wireless", releaseYear: 2016,
            modelCodes: ["A1796"],
            bluetoothPIDs: [0x2006],
            internalIDs: [],
            visualKind: .studioOverEar,
            assetName: "HardwareHeadphonesStudio",
            matchAliases: ["beats solo3 wireless", "beats solo3", "beats solo 3"]
        ),
        Spec(
            canonicalKey: "beats-x", family: .beats, brandKey: "beats",
            productName: "BeatsX", generationKey: nil, fallbackGeneration: "BeatsX", releaseYear: 2017,
            modelCodes: ["A1763"],
            bluetoothPIDs: [0x2005],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["beatsx", "beats x"]
        ),
        Spec(
            canonicalKey: "powerbeats-3", family: .beats, brandKey: "beats",
            productName: "Powerbeats3 Wireless", generationKey: nil, fallbackGeneration: "Powerbeats3 Wireless", releaseYear: 2016,
            modelCodes: ["A1747"],
            bluetoothPIDs: [0x2003],
            internalIDs: [],
            visualKind: .airPodsPro,
            assetName: "HardwareBeatsInEar",
            matchAliases: ["powerbeats3 wireless", "powerbeats3", "powerbeats 3"]
        ),
        Spec(
            canonicalKey: "earpods-usbc", family: .appleWired, brandKey: "apple",
            productName: "EarPods (USB-C)", generationKey: nil, fallbackGeneration: "USB-C", releaseYear: 2023,
            modelCodes: ["A3046"],
            bluetoothPIDs: [],
            internalIDs: [],
            visualKind: .airPodsClassic,
            assetName: "HardwareEarPods",
            matchAliases: ["earpods usb c", "earpods usbc"]
        ),
        Spec(
            canonicalKey: "earpods-wired", family: .appleWired, brandKey: "apple",
            productName: "EarPods", generationKey: "catalog.wired", fallbackGeneration: "有线版", releaseYear: 2016,
            modelCodes: ["A1748"],
            bluetoothPIDs: [],
            internalIDs: [],
            visualKind: .airPodsClassic,
            assetName: "HardwareEarPods",
            matchAliases: ["earpods lightning", "earpods 3 5", "earpods"]
        )
    ]

    // MARK: - Mainstream Mainland China Smartphone Brands Headphones Catalog (2020–2026)

    static let allChinaPhoneBrandHeadphones: [Spec] = [
        // MARK: HUAWEI 华为 (FreeBuds Pro 4-5 黑金 / Pro 1-3 / 数字水滴 5-7 / 直柄 4·SE / 圆柄 i / FreeClip / FreeArc / Studio)
        Spec(
            canonicalKey: "huawei-freebuds-pro-5", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Pro 5", generationKey: nil, fallbackGeneration: "FreeBuds Pro 5", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro4",
            matchAliases: ["huawei freebuds pro 5", "freebuds pro 5", "华为 freebuds pro 5", "华为freebuds pro 5"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-pro-4", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Pro 4", generationKey: nil, fallbackGeneration: "FreeBuds Pro 4", releaseYear: 2024,
            modelCodes: ["T0022", "T0022C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro4",
            matchAliases: ["huawei freebuds pro 4", "freebuds pro 4", "华为 freebuds pro 4", "华为freebuds pro 4"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-pro-3", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Pro 3", generationKey: nil, fallbackGeneration: "FreeBuds Pro 3", releaseYear: 2023,
            modelCodes: ["T0018", "T0018C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro",
            matchAliases: ["huawei freebuds pro 3", "freebuds pro 3", "华为 freebuds pro 3", "华为freebuds pro 3"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-pro-2", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Pro 2", generationKey: nil, fallbackGeneration: "FreeBuds Pro 2", releaseYear: 2022,
            modelCodes: ["T0006", "T0006C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro",
            matchAliases: ["huawei freebuds pro 2", "freebuds pro 2", "华为 freebuds pro 2", "华为freebuds pro 2"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-pro", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Pro", generationKey: nil, fallbackGeneration: "FreeBuds Pro", releaseYear: 2020,
            modelCodes: ["T0003", "T0003C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsPro",
            matchAliases: ["huawei freebuds pro", "freebuds pro", "华为 freebuds pro", "华为freebuds pro"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-7", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 7", generationKey: nil, fallbackGeneration: "FreeBuds 7", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen",
            matchAliases: ["huawei freebuds 7", "freebuds 7", "华为 freebuds 7", "华为freebuds 7"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-6", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 6", generationKey: nil, fallbackGeneration: "FreeBuds 6", releaseYear: 2025,
            modelCodes: ["T0020", "T0020C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen",
            matchAliases: ["huawei freebuds 6", "freebuds 6", "华为 freebuds 6", "华为freebuds 6"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-5", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 5", generationKey: nil, fallbackGeneration: "FreeBuds 5", releaseYear: 2023,
            modelCodes: ["T0013", "T0013C", "T0013L"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBudsOpen",
            matchAliases: ["huawei freebuds 5", "freebuds 5", "华为 freebuds 5", "华为freebuds 5"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-4e", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 4E", generationKey: nil, fallbackGeneration: "FreeBuds 4E", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4",
            matchAliases: ["huawei freebuds 4e", "freebuds 4e", "华为 freebuds 4e"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-4", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 4", generationKey: nil, fallbackGeneration: "FreeBuds 4", releaseYear: 2021,
            modelCodes: ["T0004"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4",
            matchAliases: ["huawei freebuds 4", "freebuds 4", "华为 freebuds 4"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-7i", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 7i", generationKey: nil, fallbackGeneration: "FreeBuds 7i", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds 7i", "freebuds 7i", "华为 freebuds 7i", "华为freebuds 7i"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-6i", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 6i", generationKey: nil, fallbackGeneration: "FreeBuds 6i", releaseYear: 2024,
            modelCodes: ["T0019", "T0019C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds 6i", "freebuds 6i", "华为 freebuds 6i", "华为freebuds 6i"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-5i", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 5i", generationKey: nil, fallbackGeneration: "FreeBuds 5i", releaseYear: 2022,
            modelCodes: ["T0014", "T0014L"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds 5i", "freebuds 5i", "华为 freebuds 5i", "华为freebuds 5i"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-4i", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds 4i", generationKey: nil, fallbackGeneration: "FreeBuds 4i", releaseYear: 2021,
            modelCodes: ["T0001I"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds 4i", "freebuds 4i", "华为 freebuds 4i", "华为freebuds 4i"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-se-4-anc", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds SE 4 ANC", generationKey: nil, fallbackGeneration: "FreeBuds SE 4 ANC", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds se 4", "freebuds se 4 anc", "freebuds se 4"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-se-3", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds SE 3", generationKey: nil, fallbackGeneration: "FreeBuds SE 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4",
            matchAliases: ["huawei freebuds se 3", "freebuds se 3"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-se-2", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds SE 2", generationKey: nil, fallbackGeneration: "FreeBuds SE 2", releaseYear: 2023,
            modelCodes: ["T0016", "T0016L"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHuaweiFreeBuds4",
            matchAliases: ["huawei freebuds se 2", "freebuds se 2"]
        ),
        Spec(
            canonicalKey: "huawei-freeclip-2", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeClip 2", generationKey: nil, fallbackGeneration: "FreeClip 2", releaseYear: 2025,
            modelCodes: ["T0027", "T0027C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareHuaweiFreeClip",
            matchAliases: ["huawei freeclip 2", "freeclip 2", "华为 freeclip 2", "华为freeclip 2"]
        ),
        Spec(
            canonicalKey: "huawei-freeclip", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeClip", generationKey: nil, fallbackGeneration: "FreeClip", releaseYear: 2023,
            modelCodes: ["T0017", "T0017C"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareHuaweiFreeClip",
            matchAliases: ["huawei freeclip", "freeclip", "华为 freeclip", "华为freeclip", "华为耳夹耳机"]
        ),
        Spec(
            canonicalKey: "huawei-freearc", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeArc", generationKey: nil, fallbackGeneration: "FreeArc", releaseYear: 2025,
            modelCodes: ["T0025"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareHuaweiFreeArc",
            matchAliases: ["huawei freearc", "freearc", "华为 freearc", "华为freearc"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-neo", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Neo", generationKey: nil, fallbackGeneration: "FreeBuds Neo", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHuaweiFreeBudsI",
            matchAliases: ["huawei freebuds neo", "freebuds neo", "华为 freebuds neo", "华为freebuds neo"]
        ),
        Spec(
            canonicalKey: "huawei-freelace-pro-2", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeLace Pro 2", generationKey: nil, fallbackGeneration: "FreeLace Pro 2", releaseYear: 2024,
            modelCodes: ["M0006"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareHuaweiFreeLace",
            matchAliases: ["huawei freelace pro 2", "freelace pro 2", "华为 freelace pro 2", "华为freelace pro 2"]
        ),
        Spec(
            canonicalKey: "huawei-freelace", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeLace", generationKey: nil, fallbackGeneration: "FreeLace", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareHuaweiFreeLace",
            matchAliases: ["huawei freelace pro", "huawei freelace", "freelace pro", "freelace", "华为 freelace"]
        ),
        Spec(
            canonicalKey: "huawei-freebuds-studio", family: .huawei, brandKey: "huawei",
            productName: "HUAWEI FreeBuds Studio", generationKey: nil, fallbackGeneration: "FreeBuds Studio", releaseYear: 2020,
            modelCodes: ["T0001"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareHuaweiFreeBudsStudio",
            matchAliases: ["huawei freebuds studio", "freebuds studio", "华为 freebuds studio"]
        ),

        // MARK: Xiaomi 小米 & Redmi 红米
        Spec(
            canonicalKey: "xiaomi-buds-6", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 6", generationKey: nil, fallbackGeneration: "Buds 6", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds",
            matchAliases: ["xiaomi buds 6", "小米 buds 6", "小米buds 6"]
        ),
        Spec(
            canonicalKey: "xiaomi-buds-5-pro", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 5 Pro", generationKey: nil, fallbackGeneration: "Buds 5 Pro", releaseYear: 2025,
            modelCodes: ["M2437E1", "M2438E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro",
            matchAliases: ["xiaomi buds 5 pro", "小米 buds 5 pro", "小米buds 5 pro"]
        ),
        Spec(
            canonicalKey: "xiaomi-buds-5", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 5", generationKey: nil, fallbackGeneration: "Buds 5", releaseYear: 2024,
            modelCodes: ["M2341E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds",
            matchAliases: ["xiaomi buds 5", "小米 buds 5", "小米buds 5"]
        ),
        Spec(
            canonicalKey: "xiaomi-buds-4-pro", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 4 Pro", generationKey: nil, fallbackGeneration: "Buds 4 Pro", releaseYear: 2022,
            modelCodes: ["M2126E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro",
            matchAliases: ["xiaomi buds 4 pro", "小米 buds 4 pro", "小米buds 4 pro"]
        ),
        Spec(
            canonicalKey: "xiaomi-buds-4", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 4", generationKey: nil, fallbackGeneration: "Buds 4", releaseYear: 2022,
            modelCodes: ["M2137E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareXiaomiBuds",
            matchAliases: ["xiaomi buds 4", "小米 buds 4", "小米buds 4"]
        ),
        Spec(
            canonicalKey: "xiaomi-buds-3-pro", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi Buds 3 Pro", generationKey: nil, fallbackGeneration: "Buds 3 Pro", releaseYear: 2021,
            modelCodes: ["M2103E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareXiaomiBudsPro",
            matchAliases: ["xiaomi buds 3 pro", "小米 buds 3 pro", "小米降噪耳机 pro", "xiaomi flipbuds pro"]
        ),
        Spec(
            canonicalKey: "xiaomi-openwear-stereo-pro", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi OpenWear Stereo Pro", generationKey: nil, fallbackGeneration: "OpenWear Stereo Pro", releaseYear: 2025,
            modelCodes: ["M2503E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareXiaomiOpenWear",
            matchAliases: ["xiaomi openwear stereo pro", "openwear stereo pro", "小米开放式耳机 pro", "小米开放式耳机pro"]
        ),
        Spec(
            canonicalKey: "xiaomi-openwear-stereo", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi OpenWear Stereo", generationKey: nil, fallbackGeneration: "OpenWear Stereo", releaseYear: 2024,
            modelCodes: ["M2319E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareXiaomiOpenWear",
            matchAliases: ["xiaomi openwear stereo", "openwear stereo", "小米开放式耳机"]
        ),
        Spec(
            canonicalKey: "xiaomi-ear-clip", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi 耳夹式耳机", generationKey: nil, fallbackGeneration: "耳夹式耳机", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["xiaomi 耳夹式耳机", "xiaomi ear clip", "小米耳夹式耳机", "小米耳夹耳机"]
        ),
        Spec(
            canonicalKey: "xiaomi-bone-conduction-2", family: .xiaomi, brandKey: "xiaomi",
            productName: "Xiaomi 骨传导耳机 2", generationKey: nil, fallbackGeneration: "骨传导耳机 2", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareGenericOpenEar",
            matchAliases: ["xiaomi 骨传导耳机 2", "xiaomi bone conduction 2", "小米骨传导耳机 2", "小米骨传导耳机2", "小米骨传导耳机"]
        ),
        Spec(
            canonicalKey: "redmi-buds-8-pro", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 8 Pro", generationKey: nil, fallbackGeneration: "Buds 8 Pro", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 8 pro", "红米 buds 8 pro", "红米buds 8 pro"]
        ),
        Spec(
            canonicalKey: "redmi-buds-8s", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 8S", generationKey: nil, fallbackGeneration: "Buds 8S", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen",
            matchAliases: ["redmi buds 8s", "红米 buds 8s", "红米buds 8s"]
        ),
        Spec(
            canonicalKey: "redmi-buds-8-youth", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 8 青春版", generationKey: nil, fallbackGeneration: "Buds 8 青春版", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 8 青春版", "redmi buds 8 youth", "红米 buds 8 青春版"]
        ),
        Spec(
            canonicalKey: "redmi-buds-8-active", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 8 活力版", generationKey: nil, fallbackGeneration: "Buds 8 Active", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen",
            matchAliases: ["redmi buds 8 活力版", "redmi buds 8 active", "红米 buds 8 活力版"]
        ),
        Spec(
            canonicalKey: "redmi-buds-8", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 8", generationKey: nil, fallbackGeneration: "Buds 8", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 8", "红米 buds 8", "红米buds 8"]
        ),
        Spec(
            canonicalKey: "redmi-buds-se", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds SE", generationKey: nil, fallbackGeneration: "Buds SE", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds se", "红米 buds se", "红米buds se"]
        ),
        Spec(
            canonicalKey: "redmi-clip-neo", family: .redmi, brandKey: "redmi",
            productName: "Redmi Clip Neo", generationKey: nil, fallbackGeneration: "Clip Neo", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["redmi clip neo", "红米 clip neo", "redmi 耳夹耳机"]
        ),
        Spec(
            canonicalKey: "redmi-headphone-neo", family: .redmi, brandKey: "redmi",
            productName: "Redmi 耳罩式耳机 Neo", generationKey: nil, fallbackGeneration: "耳罩式耳机 Neo", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareRedmiOverEar",
            matchAliases: ["redmi 耳罩式耳机 neo", "redmi 头戴耳机 neo", "redmi headphones neo", "红米头戴式耳机"]
        ),
        Spec(
            canonicalKey: "redmi-buds-7s", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 7S", generationKey: nil, fallbackGeneration: "Buds 7S", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen",
            matchAliases: ["redmi buds 7s", "红米 buds 7s", "红米buds 7s"]
        ),
        Spec(
            canonicalKey: "redmi-buds-6-pro", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 6 Pro", generationKey: nil, fallbackGeneration: "Buds 6 Pro", releaseYear: 2024,
            modelCodes: ["M2430E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 6 pro", "红米 buds 6 pro", "红米buds 6 pro"]
        ),
        Spec(
            canonicalKey: "redmi-buds-6s", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 6S", generationKey: nil, fallbackGeneration: "Buds 6S", releaseYear: 2024,
            modelCodes: ["M2407E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen",
            matchAliases: ["redmi buds 6s", "红米 buds 6s", "红米buds 6s"]
        ),
        Spec(
            canonicalKey: "redmi-buds-6-active", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 6 活力版", generationKey: nil, fallbackGeneration: "Buds 6 Active", releaseYear: 2024,
            modelCodes: ["M2344E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareRedmiBudsOpen",
            matchAliases: ["redmi buds 6 active", "redmi buds 6 活力版", "红米 buds 6 活力版"]
        ),
        Spec(
            canonicalKey: "redmi-buds-6", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 6", generationKey: nil, fallbackGeneration: "Buds 6", releaseYear: 2024,
            modelCodes: ["M2420E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 6", "红米 buds 6", "红米buds 6", "redmi buds 6 lite", "redmi buds 6 play"]
        ),
        Spec(
            canonicalKey: "redmi-buds-5-pro", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 5 Pro", generationKey: nil, fallbackGeneration: "Buds 5 Pro", releaseYear: 2023,
            modelCodes: ["M2317E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 5 pro", "红米 buds 5 pro", "红米buds 5 pro"]
        ),
        Spec(
            canonicalKey: "redmi-buds-5", family: .redmi, brandKey: "redmi",
            productName: "Redmi Buds 5", generationKey: nil, fallbackGeneration: "Buds 5", releaseYear: 2023,
            modelCodes: ["M2316E1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRedmiBuds",
            matchAliases: ["redmi buds 5", "红米 buds 5", "红米buds 5"]
        ),

        // MARK: OPPO & OnePlus 一加
        Spec(
            canonicalKey: "oppo-enco-x4", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco X4", generationKey: nil, fallbackGeneration: "Enco X4", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco x4", "enco x4"]
        ),
        Spec(
            canonicalKey: "oppo-enco-x3i", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco X3i", generationKey: nil, fallbackGeneration: "Enco X3i", releaseYear: 2024,
            modelCodes: ["E509A"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco x3i", "enco x3i"]
        ),
        Spec(
            canonicalKey: "oppo-enco-x3", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco X3", generationKey: nil, fallbackGeneration: "Enco X3", releaseYear: 2024,
            modelCodes: ["ETED1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco x3", "enco x3"]
        ),
        Spec(
            canonicalKey: "oppo-enco-x2", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco X2", generationKey: nil, fallbackGeneration: "Enco X2", releaseYear: 2022,
            modelCodes: ["ETE01"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco x2", "enco x2"]
        ),
        Spec(
            canonicalKey: "oppo-enco-free4", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Free4", generationKey: nil, fallbackGeneration: "Enco Free4", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco free4", "oppo enco free 4", "enco free4", "enco free 4"]
        ),
        Spec(
            canonicalKey: "oppo-enco-free3", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Free3", generationKey: nil, fallbackGeneration: "Enco Free3", releaseYear: 2023,
            modelCodes: ["ETE31"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco free3", "oppo enco free 3", "enco free3", "enco free 3"]
        ),
        Spec(
            canonicalKey: "oppo-enco-clip-2", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Clip 2", generationKey: nil, fallbackGeneration: "Enco Clip 2", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareOppoEncoClip",
            matchAliases: ["oppo enco clip 2", "oppo enco clip2", "enco clip 2", "enco clip2"]
        ),
        Spec(
            canonicalKey: "oppo-enco-clip", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Clip", generationKey: nil, fallbackGeneration: "Enco Clip", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareOppoEncoClip",
            matchAliases: ["oppo enco clip", "enco clip"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air5-pro", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air5 Pro", generationKey: nil, fallbackGeneration: "Enco Air5 Pro", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco air5 pro", "oppo enco air 5 pro", "enco air5 pro", "enco air 5 pro"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air5s", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air5s", generationKey: nil, fallbackGeneration: "Enco Air5s", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen",
            matchAliases: ["oppo enco air5s", "oppo enco air 5s", "enco air5s", "enco air 5s"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air4-pro", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air4 Pro", generationKey: nil, fallbackGeneration: "Enco Air4 Pro", releaseYear: 2024,
            modelCodes: ["ETE91"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco air4 pro", "oppo enco air 4 pro", "enco air4 pro", "enco air 4 pro"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air4", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air4", generationKey: nil, fallbackGeneration: "Enco Air4", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco air4", "oppo enco air 4", "enco air4", "enco air 4"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air3-pro", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air3 Pro", generationKey: nil, fallbackGeneration: "Enco Air3 Pro", releaseYear: 2023,
            modelCodes: ["ETE51"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco air3 pro", "oppo enco air 3 pro", "enco air3 pro", "enco air 3 pro"]
        ),
        Spec(
            canonicalKey: "oppo-enco-air3", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Air3", generationKey: nil, fallbackGeneration: "Enco Air3", releaseYear: 2023,
            modelCodes: ["ETE31A"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen",
            matchAliases: ["oppo enco air3", "oppo enco air 3", "enco air3", "enco air 3"]
        ),
        Spec(
            canonicalKey: "oppo-enco-r3", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco R3", generationKey: nil, fallbackGeneration: "Enco R3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareOppoEncoOpen",
            matchAliases: ["oppo enco r3", "enco r3", "oppo enco r3 pro"]
        ),
        Spec(
            canonicalKey: "oppo-enco-buds3", family: .oppo, brandKey: "oppo",
            productName: "OPPO Enco Buds3", generationKey: nil, fallbackGeneration: "Enco Buds3", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOppoEnco",
            matchAliases: ["oppo enco buds3", "oppo enco buds 3", "enco buds3"]
        ),
        Spec(
            canonicalKey: "oneplus-buds-4", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Buds 4", generationKey: nil, fallbackGeneration: "Buds 4", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus buds 4", "一加 buds 4", "一加buds 4"]
        ),
        Spec(
            canonicalKey: "oneplus-buds-pro-3", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Buds Pro 3", generationKey: nil, fallbackGeneration: "Buds Pro 3", releaseYear: 2024,
            modelCodes: ["E512A"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus buds pro 3", "oneplus buds 3 pro", "一加 buds pro 3", "一加buds pro 3"]
        ),
        Spec(
            canonicalKey: "oneplus-buds-pro-2", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Buds Pro 2", generationKey: nil, fallbackGeneration: "Buds Pro 2", releaseYear: 2023,
            modelCodes: ["E507A"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus buds pro 2", "一加 buds pro 2", "一加buds pro 2"]
        ),
        Spec(
            canonicalKey: "oneplus-buds-3", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Buds 3", generationKey: nil, fallbackGeneration: "Buds 3", releaseYear: 2024,
            modelCodes: ["E509A-OP"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus buds 3", "一加 buds 3", "一加buds 3"]
        ),
        Spec(
            canonicalKey: "oneplus-buds-ace-2", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Buds Ace 2", generationKey: nil, fallbackGeneration: "Buds Ace 2", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus buds ace 2", "一加 buds ace 2", "一加buds ace 2"]
        ),
        Spec(
            canonicalKey: "oneplus-nord-buds-3-pro", family: .onePlus, brandKey: "oneplus",
            productName: "OnePlus Nord Buds 3 Pro", generationKey: nil, fallbackGeneration: "Nord Buds 3 Pro", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareOnePlusBuds",
            matchAliases: ["oneplus nord buds 3 pro", "nord buds 3 pro"]
        ),

        // MARK: vivo & iQOO
        Spec(
            canonicalKey: "vivo-tws-5-pro", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 5 Pro", generationKey: nil, fallbackGeneration: "TWS 5 Pro", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 5 pro", "vivo tws5 pro"]
        ),
        Spec(
            canonicalKey: "vivo-tws-5-hifi", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 5 Hi-Fi", generationKey: nil, fallbackGeneration: "TWS 5 Hi-Fi", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 5 hi-fi", "vivo tws 5 hifi", "vivo tws5 hifi"]
        ),
        Spec(
            canonicalKey: "vivo-tws-5", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 5", generationKey: nil, fallbackGeneration: "TWS 5", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 5", "vivo tws5"]
        ),
        Spec(
            canonicalKey: "vivo-tws-4-hifi", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 4 Hi-Fi", generationKey: nil, fallbackGeneration: "TWS 4 Hi-Fi", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 4 hi-fi", "vivo tws 4 hifi", "vivo tws4 hi-fi", "vivo tws4 hifi"]
        ),
        Spec(
            canonicalKey: "vivo-tws-4", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 4", generationKey: nil, fallbackGeneration: "TWS 4", releaseYear: 2024,
            modelCodes: ["XE320"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 4", "vivo tws4"]
        ),
        Spec(
            canonicalKey: "vivo-tws-3-pro", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 3 Pro", generationKey: nil, fallbackGeneration: "TWS 3 Pro", releaseYear: 2022,
            modelCodes: ["XE27"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 3 pro", "vivo tws3 pro"]
        ),
        Spec(
            canonicalKey: "vivo-tws-3e", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 3e", generationKey: nil, fallbackGeneration: "TWS 3e", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 3e", "vivo tws3e", "vivo tws 3i", "vivo tws3i"]
        ),
        Spec(
            canonicalKey: "vivo-tws-3", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS 3", generationKey: nil, fallbackGeneration: "TWS 3", releaseYear: 2022,
            modelCodes: ["XE25"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareVivoTWS",
            matchAliases: ["vivo tws 3", "vivo tws3"]
        ),
        Spec(
            canonicalKey: "vivo-tws-a4", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS A4", generationKey: nil, fallbackGeneration: "TWS A4", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["vivo tws a4", "vivo twsa4"]
        ),
        Spec(
            canonicalKey: "vivo-buds-clip", family: .vivo, brandKey: "vivo",
            productName: "vivo Buds Clip", generationKey: nil, fallbackGeneration: "Buds Clip", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["vivo buds clip", "vivo 耳夹耳机"]
        ),
        Spec(
            canonicalKey: "vivo-tws-air3-pro", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS Air3 Pro", generationKey: nil, fallbackGeneration: "TWS Air3 Pro", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["vivo tws air3 pro", "vivo tws air 3 pro"]
        ),
        Spec(
            canonicalKey: "vivo-tws-air3", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS Air3", generationKey: nil, fallbackGeneration: "TWS Air3", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["vivo tws air3", "vivo tws air 3"]
        ),
        Spec(
            canonicalKey: "vivo-tws-air2", family: .vivo, brandKey: "vivo",
            productName: "vivo TWS Air2", generationKey: nil, fallbackGeneration: "TWS Air2", releaseYear: 2023,
            modelCodes: ["XE29"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["vivo tws air2", "vivo tws air 2", "vivo tws air pro", "vivo tws air"]
        ),
        Spec(
            canonicalKey: "vivo-buds", family: .vivo, brandKey: "vivo",
            productName: "vivo Buds", generationKey: nil, fallbackGeneration: "Buds", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["vivo buds"]
        ),
        Spec(
            canonicalKey: "iqoo-tws-2", family: .iqoo, brandKey: "iqoo",
            productName: "iQOO TWS 2", generationKey: nil, fallbackGeneration: "TWS 2", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareIQOOTWS",
            matchAliases: ["iqoo tws 2", "iqoo tws2"]
        ),
        Spec(
            canonicalKey: "iqoo-tws-1", family: .iqoo, brandKey: "iqoo",
            productName: "iQOO TWS 1", generationKey: nil, fallbackGeneration: "TWS 1", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareIQOOTWS",
            matchAliases: ["iqoo tws 1", "iqoo tws1", "iqoo tws 1i"]
        ),
        Spec(
            canonicalKey: "iqoo-tws-air3", family: .iqoo, brandKey: "iqoo",
            productName: "iQOO TWS Air3", generationKey: nil, fallbackGeneration: "TWS Air3", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["iqoo tws air3", "iqoo tws air 3", "iqoo tws air3 pro"]
        ),
        Spec(
            canonicalKey: "iqoo-tws-air2", family: .iqoo, brandKey: "iqoo",
            productName: "iQOO TWS Air2", generationKey: nil, fallbackGeneration: "TWS Air2", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareVivoTWSAir",
            matchAliases: ["iqoo tws air2", "iqoo tws air 2", "iqoo tws air pro"]
        ),

        // MARK: HONOR 荣耀
        Spec(
            canonicalKey: "honor-earbuds-open", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds Open", generationKey: nil, fallbackGeneration: "Earbuds Open", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareHonorOpen",
            matchAliases: ["honor earbuds open", "荣耀 earbuds open", "荣耀开放式耳机"]
        ),
        Spec(
            canonicalKey: "honor-flyclip", family: .honor, brandKey: "honor",
            productName: "HONOR FlyClip", generationKey: nil, fallbackGeneration: "FlyClip", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["honor flyclip", "honor flyclip 3i", "荣耀 flyclip", "荣耀耳夹式耳机", "荣耀亲选耳夹", "honor earbuds clip"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-a-pro", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds A Pro", generationKey: nil, fallbackGeneration: "Earbuds A Pro", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds a pro", "荣耀 earbuds a pro", "荣耀earbuds a pro"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-5e", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds 5e", generationKey: nil, fallbackGeneration: "Earbuds 5e", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds 5e", "荣耀 earbuds 5e", "荣耀earbuds 5e"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-4i", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds 4i", generationKey: nil, fallbackGeneration: "Earbuds 4i", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds 4i", "荣耀 earbuds 4i"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-4", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds 4", generationKey: nil, fallbackGeneration: "Earbuds 4", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds 4", "荣耀 earbuds 4", "荣耀earbuds 4"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-3-pro", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds 3 Pro", generationKey: nil, fallbackGeneration: "Earbuds 3 Pro", releaseYear: 2022,
            modelCodes: ["RET-NOX1"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds 3 pro", "荣耀 earbuds 3 pro", "荣耀earbuds 3 pro"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-3i", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds 3i", generationKey: nil, fallbackGeneration: "Earbuds 3i", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareHonorEarbuds",
            matchAliases: ["honor earbuds 3i", "荣耀 earbuds 3i"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-x9", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds X9", generationKey: nil, fallbackGeneration: "Earbuds X9", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit",
            matchAliases: ["honor earbuds x9", "honor earbuds x8", "荣耀亲选 earbuds x9", "荣耀 earbuds x9", "荣耀 earbuds x8"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-x7", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds X7", generationKey: nil, fallbackGeneration: "Earbuds X7", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit",
            matchAliases: ["honor earbuds x7e", "honor earbuds x7", "荣耀亲选 earbuds x7", "荣耀 earbuds x7"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-x6", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds X6", generationKey: nil, fallbackGeneration: "Earbuds X6", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit",
            matchAliases: ["honor earbuds x6", "荣耀亲选 earbuds x6", "荣耀 earbuds x6"]
        ),
        Spec(
            canonicalKey: "honor-earbuds-x5", family: .honor, brandKey: "honor",
            productName: "HONOR Earbuds X5", generationKey: nil, fallbackGeneration: "Earbuds X5", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsOpen, assetName: "HardwareHonorOpenFit",
            matchAliases: ["honor earbuds x5", "荣耀亲选 earbuds x5", "荣耀 earbuds x5"]
        ),

        // MARK: realme 真我 & MEIZU 魅族
        Spec(
            canonicalKey: "realme-buds-air-8-pro", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 8 Pro", generationKey: nil, fallbackGeneration: "Buds Air 8 Pro", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 8 pro", "realme buds air8 pro", "真我 buds air 8 pro"]
        ),
        Spec(
            canonicalKey: "realme-buds-air-8", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 8", generationKey: nil, fallbackGeneration: "Buds Air 8", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 8", "realme buds air8", "真我 buds air 8"]
        ),
        Spec(
            canonicalKey: "realme-buds-air-7-pro", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 7 Pro", generationKey: nil, fallbackGeneration: "Buds Air 7 Pro", releaseYear: 2025,
            modelCodes: ["RMA2407"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 7 pro", "realme buds air7 pro", "真我 buds air 7 pro"]
        ),
        Spec(
            canonicalKey: "realme-buds-air-6-pro", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 6 Pro", generationKey: nil, fallbackGeneration: "Buds Air 6 Pro", releaseYear: 2024,
            modelCodes: ["RMA2401"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 6 pro", "realme buds air6 pro", "真我 buds air 6 pro"]
        ),
        Spec(
            canonicalKey: "realme-buds-air-6", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 6", generationKey: nil, fallbackGeneration: "Buds Air 6", releaseYear: 2024,
            modelCodes: ["RMA2402"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 6", "realme buds air6", "真我 buds air 6"]
        ),
        Spec(
            canonicalKey: "realme-buds-air-5-pro", family: .realme, brandKey: "realme",
            productName: "realme Buds Air 5 Pro", generationKey: nil, fallbackGeneration: "Buds Air 5 Pro", releaseYear: 2023,
            modelCodes: ["RMA2120"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareRealmeBuds",
            matchAliases: ["realme buds air 5 pro", "realme buds air5 pro", "真我 buds air 5 pro"]
        ),
        Spec(
            canonicalKey: "meizu-live-ai", family: .meizu, brandKey: "meizu",
            productName: "MEIZU LIVE AI", generationKey: nil, fallbackGeneration: "LIVE AI", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareMeizuBuds",
            matchAliases: ["meizu live ai", "魅族 live ai", "魅族live ai"]
        ),
        Spec(
            canonicalKey: "meizu-pop-pro", family: .meizu, brandKey: "meizu",
            productName: "MEIZU POP Pro", generationKey: nil, fallbackGeneration: "POP Pro", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareMeizuBuds",
            matchAliases: ["meizu pop pro", "魅族 pop pro"]
        ),
        Spec(
            canonicalKey: "meizu-blus-4", family: .meizu, brandKey: "meizu",
            productName: "MEIZU Blus 4", generationKey: nil, fallbackGeneration: "Blus 4", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareMeizuBuds",
            matchAliases: ["lifeme blus 4", "meizu blus 4", "魅族 blus 4", "魅蓝 blus 4", "blus 4"]
        ),
        Spec(
            canonicalKey: "meizu-blus-3", family: .meizu, brandKey: "meizu",
            productName: "MEIZU Blus 3", generationKey: nil, fallbackGeneration: "Blus 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareMeizuBuds",
            matchAliases: ["lifeme blus 3", "meizu blus 3", "魅族 blus 3", "魅蓝 blus 3", "blus 3"]
        ),
        Spec(
            canonicalKey: "meizu-pandaer-air-pro-3", family: .meizu, brandKey: "meizu",
            productName: "PANDAER Air Pro 3", generationKey: nil, fallbackGeneration: "Air Pro 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .airPodsPro, assetName: "HardwareMeizuBuds",
            matchAliases: ["pandaer air pro 3", "meizu pandaer air pro 3", "魅族 pandaer air pro 3"]
        )
    ]

    // MARK: - Mainstream Global Audio Brands Catalog (Sony, Bose, Samsung, Sennheiser, Shokz, Marshall, JBL, Nothing, Soundcore, Edifier, Bowers & Wilkins, Bang & Olufsen)

    static let allGlobalAudioHeadphones: [Spec] = [
        // MARK: Sony 索尼
        Spec(
            canonicalKey: "sony-wh-1000xm6", family: .sony, brandKey: "sony",
            productName: "Sony WH-1000XM6", generationKey: nil, fallbackGeneration: "WH-1000XM6", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["wh 1000xm6", "wh1000xm6", "sony wh 1000xm6", "索尼 wh 1000xm6"]
        ),
        Spec(
            canonicalKey: "sony-wh-1000xm5", family: .sony, brandKey: "sony",
            productName: "Sony WH-1000XM5", generationKey: nil, fallbackGeneration: "WH-1000XM5", releaseYear: 2022,
            modelCodes: ["YY2954"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["wh 1000xm5", "wh1000xm5", "sony wh 1000xm5", "索尼 wh 1000xm5"]
        ),
        Spec(
            canonicalKey: "sony-wh-1000xm4", family: .sony, brandKey: "sony",
            productName: "Sony WH-1000XM4", generationKey: nil, fallbackGeneration: "WH-1000XM4", releaseYear: 2020,
            modelCodes: ["YY2948"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["wh 1000xm4", "wh1000xm4", "sony wh 1000xm4", "索尼 wh 1000xm4"]
        ),
        Spec(
            canonicalKey: "sony-wh-1000xm3", family: .sony, brandKey: "sony",
            productName: "Sony WH-1000XM3", generationKey: nil, fallbackGeneration: "WH-1000XM3", releaseYear: 2018,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["wh 1000xm3", "wh1000xm3", "sony wh 1000xm3"]
        ),
        Spec(
            canonicalKey: "sony-ult-wear", family: .sony, brandKey: "sony",
            productName: "Sony ULT WEAR", generationKey: nil, fallbackGeneration: "ULT WEAR", releaseYear: 2024,
            modelCodes: ["WH-ULT900N"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["sony ult wear", "ult wear", "wh ult900n"]
        ),
        Spec(
            canonicalKey: "sony-wh-ch720n", family: .sony, brandKey: "sony",
            productName: "Sony WH-CH720N", generationKey: nil, fallbackGeneration: "WH-CH720N", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSonyWH",
            matchAliases: ["wh ch720n", "sony wh ch720n"]
        ),
        Spec(
            canonicalKey: "sony-wf-1000xm6", family: .sony, brandKey: "sony",
            productName: "Sony WF-1000XM6", generationKey: nil, fallbackGeneration: "WF-1000XM6", releaseYear: 2026,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSonyWF",
            matchAliases: ["wf 1000xm6", "wf1000xm6", "sony wf 1000xm6", "索尼 wf 1000xm6"]
        ),
        Spec(
            canonicalKey: "sony-wf-1000xm5", family: .sony, brandKey: "sony",
            productName: "Sony WF-1000XM5", generationKey: nil, fallbackGeneration: "WF-1000XM5", releaseYear: 2023,
            modelCodes: ["YY2963"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSonyWF",
            matchAliases: ["wf 1000xm5", "wf1000xm5", "sony wf 1000xm5", "索尼 wf 1000xm5"]
        ),
        Spec(
            canonicalKey: "sony-wf-1000xm4", family: .sony, brandKey: "sony",
            productName: "Sony WF-1000XM4", generationKey: nil, fallbackGeneration: "WF-1000XM4", releaseYear: 2021,
            modelCodes: ["YY2948E"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSonyWF",
            matchAliases: ["wf 1000xm4", "wf1000xm4", "sony wf 1000xm4"]
        ),
        Spec(
            canonicalKey: "sony-linkbuds-s", family: .sony, brandKey: "sony",
            productName: "Sony LinkBuds S", generationKey: nil, fallbackGeneration: "LinkBuds S", releaseYear: 2022,
            modelCodes: ["WF-LS900N"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSonyWF",
            matchAliases: ["linkbuds s", "sony linkbuds s", "wf ls900n"]
        ),

        // MARK: Bose 博士
        Spec(
            canonicalKey: "bose-qc-ultra-headphones", family: .bose, brandKey: "bose",
            productName: "Bose QuietComfort Ultra Headphones", generationKey: nil, fallbackGeneration: "QC Ultra", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBoseQC",
            matchAliases: ["bose quietcomfort ultra headphones", "bose qc ultra headphones", "quietcomfort ultra headphones"]
        ),
        Spec(
            canonicalKey: "bose-qc-headphones", family: .bose, brandKey: "bose",
            productName: "Bose QuietComfort Headphones", generationKey: nil, fallbackGeneration: "QuietComfort", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBoseQC",
            matchAliases: ["bose quietcomfort headphones"]
        ),
        Spec(
            canonicalKey: "bose-qc-45", family: .bose, brandKey: "bose",
            productName: "Bose QuietComfort 45", generationKey: nil, fallbackGeneration: "QC 45", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBoseQC",
            matchAliases: ["bose quietcomfort 45", "bose qc45", "bose qc 45"]
        ),
        Spec(
            canonicalKey: "bose-nc-700", family: .bose, brandKey: "bose",
            productName: "Bose Noise Cancelling Headphones 700", generationKey: nil, fallbackGeneration: "NC 700", releaseYear: 2019,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBoseQC",
            matchAliases: ["bose nc 700", "bose noise cancelling headphones 700"]
        ),
        Spec(
            canonicalKey: "bose-qc-ultra-earbuds", family: .bose, brandKey: "bose",
            productName: "Bose QuietComfort Ultra Earbuds", generationKey: nil, fallbackGeneration: "QC Ultra Earbuds", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBoseEarbuds",
            matchAliases: ["bose quietcomfort ultra earbuds", "bose qc ultra earbuds", "quietcomfort ultra earbuds"]
        ),
        Spec(
            canonicalKey: "bose-qc-earbuds-2", family: .bose, brandKey: "bose",
            productName: "Bose QuietComfort Earbuds II", generationKey: nil, fallbackGeneration: "QC Earbuds II", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBoseEarbuds",
            matchAliases: ["bose quietcomfort earbuds ii", "bose qc earbuds ii"]
        ),
        Spec(
            canonicalKey: "bose-ultra-open-earbuds", family: .bose, brandKey: "bose",
            productName: "Bose Ultra Open Earbuds", generationKey: nil, fallbackGeneration: "Ultra Open", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareBoseOpen",
            matchAliases: ["bose ultra open earbuds", "bose ultra open", "ultra open earbuds"]
        ),

        // MARK: Samsung 三星
        Spec(
            canonicalKey: "samsung-galaxy-buds4-pro", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds4 Pro", generationKey: nil, fallbackGeneration: "Galaxy Buds4 Pro", releaseYear: 2026,
            modelCodes: ["SM-R640"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds4 pro", "galaxy buds 4 pro", "samsung galaxy buds4 pro", "三星 galaxy buds4 pro"]
        ),
        Spec(
            canonicalKey: "samsung-galaxy-buds4", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds4", generationKey: nil, fallbackGeneration: "Galaxy Buds4", releaseYear: 2026,
            modelCodes: ["SM-R540"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds4", "galaxy buds 4", "samsung galaxy buds4"]
        ),
        Spec(
            canonicalKey: "samsung-galaxy-buds3-pro", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds3 Pro", generationKey: nil, fallbackGeneration: "Galaxy Buds3 Pro", releaseYear: 2024,
            modelCodes: ["SM-R630"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds3 pro", "galaxy buds 3 pro", "samsung galaxy buds3 pro", "三星 galaxy buds3 pro"]
        ),
        Spec(
            canonicalKey: "samsung-galaxy-buds3-fe", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds3 FE", generationKey: nil, fallbackGeneration: "Galaxy Buds3 FE", releaseYear: 2025,
            modelCodes: ["SM-R420"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds3 fe", "galaxy buds 3 fe"]
        ),
        Spec(
            canonicalKey: "samsung-galaxy-buds3", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds3", generationKey: nil, fallbackGeneration: "Galaxy Buds3", releaseYear: 2024,
            modelCodes: ["SM-R530"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds3", "galaxy buds 3", "samsung galaxy buds3"]
        ),
        Spec(
            canonicalKey: "samsung-galaxy-buds2-pro", family: .samsung, brandKey: "samsung",
            productName: "Samsung Galaxy Buds2 Pro", generationKey: nil, fallbackGeneration: "Galaxy Buds2 Pro", releaseYear: 2022,
            modelCodes: ["SM-R510"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSamsungBuds",
            matchAliases: ["galaxy buds2 pro", "galaxy buds 2 pro", "samsung galaxy buds2 pro"]
        ),

        // MARK: Sennheiser 森海塞尔
        Spec(
            canonicalKey: "sennheiser-momentum-4", family: .sennheiser, brandKey: "sennheiser",
            productName: "Sennheiser MOMENTUM 4 Wireless", generationKey: nil, fallbackGeneration: "MOMENTUM 4", releaseYear: 2022,
            modelCodes: ["M4AEBT"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSennheiserOverEar",
            matchAliases: ["momentum 4 wireless", "momentum 4", "sennheiser momentum 4", "森海塞尔 momentum 4"]
        ),
        Spec(
            canonicalKey: "sennheiser-mtw-4", family: .sennheiser, brandKey: "sennheiser",
            productName: "Sennheiser MOMENTUM True Wireless 4", generationKey: nil, fallbackGeneration: "MTW 4", releaseYear: 2024,
            modelCodes: ["MTW4"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSennheiserMTW",
            matchAliases: ["momentum true wireless 4", "momentum tw 4", "momentum tw4", "sennheiser mtw4"]
        ),
        Spec(
            canonicalKey: "sennheiser-mtw-3", family: .sennheiser, brandKey: "sennheiser",
            productName: "Sennheiser MOMENTUM True Wireless 3", generationKey: nil, fallbackGeneration: "MTW 3", releaseYear: 2022,
            modelCodes: ["MTW3"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSennheiserMTW",
            matchAliases: ["momentum true wireless 3", "momentum tw 3", "momentum tw3", "sennheiser mtw3"]
        ),

        // MARK: Shokz 韶音
        Spec(
            canonicalKey: "shokz-opendots-2", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenDots 2", generationKey: nil, fallbackGeneration: "OpenDots 2", releaseYear: 2026,
            modelCodes: ["E320"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["shokz opendots 2", "韶音 opendots 2", "opendots 2", "open dots 2"]
        ),
        Spec(
            canonicalKey: "shokz-openrun-pro-2", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenRun Pro 2", generationKey: nil, fallbackGeneration: "OpenRun Pro 2", releaseYear: 2024,
            modelCodes: ["S820"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun",
            matchAliases: ["openrun pro 2", "shokz openrun pro 2", "韶音 openrun pro 2"]
        ),
        Spec(
            canonicalKey: "shokz-openrun-pro", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenRun Pro", generationKey: nil, fallbackGeneration: "OpenRun Pro", releaseYear: 2022,
            modelCodes: ["S810"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun",
            matchAliases: ["openrun pro", "shokz openrun pro", "韶音 openrun pro"]
        ),
        Spec(
            canonicalKey: "shokz-openrun", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenRun", generationKey: nil, fallbackGeneration: "OpenRun", releaseYear: 2022,
            modelCodes: ["S803"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenRun",
            matchAliases: ["openrun", "shokz openrun", "韶音 openrun"]
        ),
        Spec(
            canonicalKey: "shokz-openfit-2", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenFit 2", generationKey: nil, fallbackGeneration: "OpenFit 2", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit",
            matchAliases: ["openfit 2", "shokz openfit 2", "韶音 openfit 2"]
        ),
        Spec(
            canonicalKey: "shokz-openfit-air", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenFit Air", generationKey: nil, fallbackGeneration: "OpenFit Air", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit",
            matchAliases: ["openfit air", "shokz openfit air", "韶音 openfit air"]
        ),
        Spec(
            canonicalKey: "shokz-openfit", family: .shokz, brandKey: "shokz",
            productName: "Shokz OpenFit", generationKey: nil, fallbackGeneration: "OpenFit", releaseYear: 2023,
            modelCodes: ["T910"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareShokzOpenFit",
            matchAliases: ["openfit", "shokz openfit", "韶音 openfit"]
        ),

        // MARK: Marshall 马歇尔
        Spec(
            canonicalKey: "marshall-major-v", family: .marshall, brandKey: "marshall",
            productName: "Marshall Major V", generationKey: nil, fallbackGeneration: "Major V", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar",
            matchAliases: ["marshall major v", "major v", "marshall major 5"]
        ),
        Spec(
            canonicalKey: "marshall-major-iv", family: .marshall, brandKey: "marshall",
            productName: "Marshall Major IV", generationKey: nil, fallbackGeneration: "Major IV", releaseYear: 2020,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar",
            matchAliases: ["marshall major iv", "major iv", "marshall major 4"]
        ),
        Spec(
            canonicalKey: "marshall-monitor-iii", family: .marshall, brandKey: "marshall",
            productName: "Marshall Monitor III A.N.C.", generationKey: nil, fallbackGeneration: "Monitor III A.N.C.", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareMarshallOverEar",
            matchAliases: ["marshall monitor iii", "monitor iii a n c", "monitor iii"]
        ),
        Spec(
            canonicalKey: "marshall-motif-ii", family: .marshall, brandKey: "marshall",
            productName: "Marshall Motif II A.N.C.", generationKey: nil, fallbackGeneration: "Motif II A.N.C.", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMarshallBuds",
            matchAliases: ["motif ii a n c", "motif ii", "marshall motif ii"]
        ),
        Spec(
            canonicalKey: "marshall-minor-iv", family: .marshall, brandKey: "marshall",
            productName: "Marshall Minor IV", generationKey: nil, fallbackGeneration: "Minor IV", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMarshallBuds",
            matchAliases: ["minor iv", "marshall minor iv"]
        ),

        // MARK: JBL
        Spec(
            canonicalKey: "jbl-tour-one-m3", family: .jbl, brandKey: "jbl",
            productName: "JBL Tour One M3", generationKey: nil, fallbackGeneration: "Tour One M3", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareJBLOverEar",
            matchAliases: ["jbl tour one m3"]
        ),
        Spec(
            canonicalKey: "jbl-tour-one-m2", family: .jbl, brandKey: "jbl",
            productName: "JBL Tour One M2", generationKey: nil, fallbackGeneration: "Tour One M2", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareJBLOverEar",
            matchAliases: ["jbl tour one m2"]
        ),
        Spec(
            canonicalKey: "jbl-tour-pro-3", family: .jbl, brandKey: "jbl",
            productName: "JBL Tour Pro 3", generationKey: nil, fallbackGeneration: "Tour Pro 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareJBLBuds",
            matchAliases: ["jbl tour pro 3"]
        ),
        Spec(
            canonicalKey: "jbl-tour-pro-2", family: .jbl, brandKey: "jbl",
            productName: "JBL Tour Pro 2", generationKey: nil, fallbackGeneration: "Tour Pro 2", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareJBLBuds",
            matchAliases: ["jbl tour pro 2"]
        ),
        Spec(
            canonicalKey: "jbl-live-beam-3", family: .jbl, brandKey: "jbl",
            productName: "JBL Live Beam 3", generationKey: nil, fallbackGeneration: "Live Beam 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareJBLBuds",
            matchAliases: ["jbl live beam 3"]
        ),

        // MARK: Nothing
        Spec(
            canonicalKey: "nothing-ear-3", family: .nothing, brandKey: "nothing",
            productName: "Nothing Ear (3)", generationKey: nil, fallbackGeneration: "Ear (3)", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareNothingEar",
            matchAliases: ["nothing ear 3"]
        ),
        Spec(
            canonicalKey: "nothing-ear-a", family: .nothing, brandKey: "nothing",
            productName: "Nothing Ear (a)", generationKey: nil, fallbackGeneration: "Ear (a)", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareNothingEar",
            matchAliases: ["nothing ear a"]
        ),
        Spec(
            canonicalKey: "nothing-ear-2", family: .nothing, brandKey: "nothing",
            productName: "Nothing Ear (2)", generationKey: nil, fallbackGeneration: "Ear (2)", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareNothingEar",
            matchAliases: ["nothing ear 2"]
        ),
        Spec(
            canonicalKey: "nothing-ear", family: .nothing, brandKey: "nothing",
            productName: "Nothing Ear", generationKey: nil, fallbackGeneration: "Ear", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareNothingEar",
            matchAliases: ["nothing ear"]
        ),

        // MARK: Soundcore 声阔 (Anker)
        Spec(
            canonicalKey: "soundcore-space-one-pro", family: .soundcore, brandKey: "soundcore",
            productName: "Soundcore Space One Pro", generationKey: nil, fallbackGeneration: "Space One Pro", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSoundcoreOverEar",
            matchAliases: ["soundcore space one pro"]
        ),
        Spec(
            canonicalKey: "soundcore-space-one", family: .soundcore, brandKey: "soundcore",
            productName: "Soundcore Space One", generationKey: nil, fallbackGeneration: "Space One", releaseYear: 2023,
            modelCodes: ["A3035"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareSoundcoreOverEar",
            matchAliases: ["soundcore space one"]
        ),
        Spec(
            canonicalKey: "soundcore-liberty-4-pro", family: .soundcore, brandKey: "soundcore",
            productName: "Soundcore Liberty 4 Pro", generationKey: nil, fallbackGeneration: "Liberty 4 Pro", releaseYear: 2024,
            modelCodes: ["A3954"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds",
            matchAliases: ["soundcore liberty 4 pro"]
        ),
        Spec(
            canonicalKey: "soundcore-liberty-4-nc", family: .soundcore, brandKey: "soundcore",
            productName: "Soundcore Liberty 4 NC", generationKey: nil, fallbackGeneration: "Liberty 4 NC", releaseYear: 2023,
            modelCodes: ["A3947"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds",
            matchAliases: ["soundcore liberty 4 nc"]
        ),
        Spec(
            canonicalKey: "soundcore-space-a40", family: .soundcore, brandKey: "soundcore",
            productName: "Soundcore Space A40", generationKey: nil, fallbackGeneration: "Space A40", releaseYear: 2022,
            modelCodes: ["A3936"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundcoreBuds",
            matchAliases: ["soundcore space a40"]
        ),

        // MARK: Edifier 漫步者 / 花再 Huazai
        Spec(
            canonicalKey: "edifier-wh950nb", family: .edifier, brandKey: "edifier",
            productName: "Edifier WH950NB", generationKey: nil, fallbackGeneration: "WH950NB", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar",
            matchAliases: ["edifier wh950nb", "漫步者 wh950nb"]
        ),
        Spec(
            canonicalKey: "edifier-w830nb", family: .edifier, brandKey: "edifier",
            productName: "Edifier W830NB", generationKey: nil, fallbackGeneration: "W830NB", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar",
            matchAliases: ["edifier w830nb", "漫步者 w830nb", "w830nb"]
        ),
        Spec(
            canonicalKey: "edifier-w820nb-plus", family: .edifier, brandKey: "edifier",
            productName: "Edifier W820NB Plus", generationKey: nil, fallbackGeneration: "W820NB Plus", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareEdifierOverEar",
            matchAliases: ["edifier w820nb plus", "漫步者 w820nb plus", "w820nb plus", "w820nb"]
        ),
        Spec(
            canonicalKey: "edifier-neobuds-pro-3", family: .edifier, brandKey: "edifier",
            productName: "Edifier NeoBuds Pro 3", generationKey: nil, fallbackGeneration: "NeoBuds Pro 3", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareEdifierBuds",
            matchAliases: ["edifier neobuds pro 3", "漫步者 neobuds pro 3", "neobuds pro 3"]
        ),
        Spec(
            canonicalKey: "edifier-neobuds-pro-2", family: .edifier, brandKey: "edifier",
            productName: "Edifier NeoBuds Pro 2", generationKey: nil, fallbackGeneration: "NeoBuds Pro 2", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareEdifierBuds",
            matchAliases: ["edifier neobuds pro 2", "漫步者 neobuds pro 2", "neobuds pro 2"]
        ),
        Spec(
            canonicalKey: "edifier-lolli-pro-3", family: .edifier, brandKey: "edifier",
            productName: "Edifier Lolli Pro 3", generationKey: nil, fallbackGeneration: "Lolli Pro 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareEdifierBuds",
            matchAliases: ["edifier lolli pro 3", "漫步者 lolli pro 3", "lolli pro 3", "lolli pro 3i"]
        ),
        Spec(
            canonicalKey: "edifier-x3-air", family: .edifier, brandKey: "edifier",
            productName: "Edifier X3 Air", generationKey: nil, fallbackGeneration: "X3 Air", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareEdifierBuds",
            matchAliases: ["edifier x3 air", "漫步者 x3 air", "漫步者x3 air"]
        ),
        Spec(
            canonicalKey: "edifier-lolli-clip", family: .edifier, brandKey: "edifier",
            productName: "Edifier LolliClip", generationKey: nil, fallbackGeneration: "LolliClip", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareGenericEarClip",
            matchAliases: ["edifier lolliclip", "漫步者 lolliclip", "lolliclip"]
        ),
        Spec(
            canonicalKey: "edifier-comfo-solo", family: .edifier, brandKey: "edifier",
            productName: "Edifier Comfo Solo", generationKey: nil, fallbackGeneration: "Comfo Solo", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareGenericOpenEar",
            matchAliases: ["edifier comfo solo", "漫步者 comfo solo", "comfo solo"]
        ),
        Spec(
            canonicalKey: "edifier-huazai-evo-pro", family: .edifier, brandKey: "edifier",
            productName: "Edifier 花再 Evo Pro", generationKey: nil, fallbackGeneration: "花再 Evo Pro", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareEdifierBuds",
            matchAliases: ["花再 evo pro", "漫步者花再 evo pro", "huazai evo pro", "花再 zero"]
        ),

        // MARK: Bowers & Wilkins 宝华韦健
        Spec(
            canonicalKey: "bw-px8", family: .bowersWilkins, brandKey: "bowerswilkins",
            productName: "Bowers & Wilkins Px8", generationKey: nil, fallbackGeneration: "Px8", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBWOverEar",
            matchAliases: ["bowers wilkins px8", "b w px8", "px8"]
        ),
        Spec(
            canonicalKey: "bw-px7-s2e", family: .bowersWilkins, brandKey: "bowerswilkins",
            productName: "Bowers & Wilkins Px7 S2e", generationKey: nil, fallbackGeneration: "Px7 S2e", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBWOverEar",
            matchAliases: ["bowers wilkins px7 s2e", "b w px7 s2e", "px7 s2e"]
        ),
        Spec(
            canonicalKey: "bw-pi8", family: .bowersWilkins, brandKey: "bowerswilkins",
            productName: "Bowers & Wilkins Pi8", generationKey: nil, fallbackGeneration: "Pi8", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBWBuds",
            matchAliases: ["bowers wilkins pi8", "b w pi8", "pi8"]
        ),

        // MARK: Bang & Olufsen (B&O)
        Spec(
            canonicalKey: "bo-beoplay-h100", family: .bangOlufsen, brandKey: "bangolufsen",
            productName: "Bang & Olufsen Beoplay H100", generationKey: nil, fallbackGeneration: "Beoplay H100", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBOOverEar",
            matchAliases: ["beoplay h100", "bang olufsen h100"]
        ),
        Spec(
            canonicalKey: "bo-beoplay-h95", family: .bangOlufsen, brandKey: "bangolufsen",
            productName: "Bang & Olufsen Beoplay H95", generationKey: nil, fallbackGeneration: "Beoplay H95", releaseYear: 2020,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBOOverEar",
            matchAliases: ["beoplay h95", "bang olufsen h95"]
        ),
        Spec(
            canonicalKey: "bo-beoplay-hx", family: .bangOlufsen, brandKey: "bangolufsen",
            productName: "Bang & Olufsen Beoplay HX", generationKey: nil, fallbackGeneration: "Beoplay HX", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBOOverEar",
            matchAliases: ["beoplay hx", "bang olufsen hx"]
        ),
        Spec(
            canonicalKey: "bo-beoplay-ex", family: .bangOlufsen, brandKey: "bangolufsen",
            productName: "Bang & Olufsen Beoplay EX", generationKey: nil, fallbackGeneration: "Beoplay EX", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBOBuds",
            matchAliases: ["beoplay ex", "bang olufsen ex"]
        )
    ]

    // MARK: - Mainstream Mainland China Audio / Hi-Fi / Open-Ear Brands Catalog (QCY, Baseus, Moondrop, 1MORE, FIIL, Rose Technics, NANK, FiiO, UGREEN, SoundPEATS, SANAG, Cleer, Oladance, HiFiMAN)

    static let allChinaAudioHeadphones: [Spec] = [
        // MARK: QCY
        Spec(
            canonicalKey: "qcy-melobuds-n70", family: .qcy, brandKey: "qcy",
            productName: "QCY MeloBuds N70", generationKey: nil, fallbackGeneration: "MeloBuds N70", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy melobuds n70", "melobuds n70"]
        ),
        Spec(
            canonicalKey: "qcy-melobuds-n60", family: .qcy, brandKey: "qcy",
            productName: "QCY MeloBuds N60", generationKey: nil, fallbackGeneration: "MeloBuds N60", releaseYear: 2025,
            modelCodes: ["HT19"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy melobuds n60", "melobuds n60"]
        ),
        Spec(
            canonicalKey: "qcy-melobuds-n50", family: .qcy, brandKey: "qcy",
            productName: "QCY MeloBuds N50", generationKey: nil, fallbackGeneration: "MeloBuds N50", releaseYear: 2024,
            modelCodes: ["HT12"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy melobuds n50", "melobuds n50"]
        ),
        Spec(
            canonicalKey: "qcy-melobuds-pro", family: .qcy, brandKey: "qcy",
            productName: "QCY MeloBuds Pro", generationKey: nil, fallbackGeneration: "MeloBuds Pro", releaseYear: 2024,
            modelCodes: ["HT08"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy melobuds pro", "melobuds pro", "qcy ht08"]
        ),
        Spec(
            canonicalKey: "qcy-melobuds-anc", family: .qcy, brandKey: "qcy",
            productName: "QCY MeloBuds ANC", generationKey: nil, fallbackGeneration: "MeloBuds ANC", releaseYear: 2022,
            modelCodes: ["HT05"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy melobuds anc", "melobuds anc", "qcy ht05"]
        ),
        Spec(
            canonicalKey: "qcy-ailybuds-pro-plus", family: .qcy, brandKey: "qcy",
            productName: "QCY AilyBuds Pro+", generationKey: nil, fallbackGeneration: "AilyBuds Pro+", releaseYear: 2024,
            modelCodes: ["HT10"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy ailybuds pro", "ailybuds pro", "qcy ht10"]
        ),
        Spec(
            canonicalKey: "qcy-t13-anc", family: .qcy, brandKey: "qcy",
            productName: "QCY T13 ANC", generationKey: nil, fallbackGeneration: "T13 ANC", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy t13 anc", "qcy t13 anc2"]
        ),
        Spec(
            canonicalKey: "qcy-t13", family: .qcy, brandKey: "qcy",
            productName: "QCY T13", generationKey: nil, fallbackGeneration: "T13", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareQCYBuds",
            matchAliases: ["qcy t13", "qcy t13x"]
        ),
        Spec(
            canonicalKey: "qcy-h3-pro", family: .qcy, brandKey: "qcy",
            productName: "QCY H3 Pro", generationKey: nil, fallbackGeneration: "H3 Pro", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareQCYOverEar",
            matchAliases: ["qcy h3 pro"]
        ),
        Spec(
            canonicalKey: "qcy-h3s", family: .qcy, brandKey: "qcy",
            productName: "QCY H3S", generationKey: nil, fallbackGeneration: "H3S", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareQCYOverEar",
            matchAliases: ["qcy h3s"]
        ),
        Spec(
            canonicalKey: "qcy-h3", family: .qcy, brandKey: "qcy",
            productName: "QCY H3", generationKey: nil, fallbackGeneration: "H3", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareQCYOverEar",
            matchAliases: ["qcy h3", "qcy h3 lite"]
        ),
        Spec(
            canonicalKey: "qcy-h4", family: .qcy, brandKey: "qcy",
            productName: "QCY H4", generationKey: nil, fallbackGeneration: "H4", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareQCYOverEar",
            matchAliases: ["qcy h4"]
        ),

        // MARK: Baseus 倍思
        Spec(
            canonicalKey: "baseus-bowie-m2s-pro", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie M2s Pro", generationKey: nil, fallbackGeneration: "Bowie M2s Pro", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBaseusBuds",
            matchAliases: ["baseus bowie m2s pro", "倍思 bowie m2s pro", "倍思 m2s pro", "bowie m2s pro"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-m2s", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie M2s", generationKey: nil, fallbackGeneration: "Bowie M2s", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBaseusBuds",
            matchAliases: ["baseus bowie m2s", "倍思 bowie m2s", "倍思 m2s", "bowie m2s"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-30", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie 30", generationKey: nil, fallbackGeneration: "Bowie 30", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBaseusBuds",
            matchAliases: ["baseus bowie 30", "倍思 bowie 30", "bowie 30"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-ma10", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie MA10", generationKey: nil, fallbackGeneration: "Bowie MA10", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareBaseusBuds",
            matchAliases: ["baseus bowie ma10", "baseus bowie ma10 pro", "bowie ma10"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-30-max", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie 30 Max", generationKey: nil, fallbackGeneration: "Bowie 30 Max", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar",
            matchAliases: ["baseus bowie 30 max", "倍思 bowie 30 max", "bowie 30 max"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-h1-pro", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie H1 Pro", generationKey: nil, fallbackGeneration: "Bowie H1 Pro", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar",
            matchAliases: ["baseus bowie h1 pro", "倍思 bowie h1 pro", "倍思 h1 pro", "bowie h1 pro"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-h1i", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie H1i", generationKey: nil, fallbackGeneration: "Bowie H1i", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar",
            matchAliases: ["baseus bowie h1i", "倍思 h1i", "bowie h1i"]
        ),
        Spec(
            canonicalKey: "baseus-bowie-d05", family: .baseus, brandKey: "baseus",
            productName: "Baseus Bowie D05", generationKey: nil, fallbackGeneration: "Bowie D05", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareBaseusOverEar",
            matchAliases: ["baseus bowie d05", "倍思 d05", "bowie d05"]
        ),

        // MARK: Moondrop 水月雨
        Spec(
            canonicalKey: "moondrop-space-travel-2", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Space Travel 2", generationKey: nil, fallbackGeneration: "太空漫游 2", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop space travel 2", "space travel 2", "水月雨太空漫游 2", "水月雨 太空漫游 2", "太空漫游 2", "太空漫游2"]
        ),
        Spec(
            canonicalKey: "moondrop-space-travel", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Space Travel", generationKey: nil, fallbackGeneration: "太空漫游", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop space travel", "space travel", "水月雨太空漫游", "水月雨 太空漫游", "太空漫游"]
        ),
        Spec(
            canonicalKey: "moondrop-golden-ages", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Golden Ages", generationKey: nil, fallbackGeneration: "梦回", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop golden ages", "golden ages", "水月雨梦回", "水月雨 梦回"]
        ),
        Spec(
            canonicalKey: "moondrop-robin", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Robin", generationKey: nil, fallbackGeneration: "知更鸟", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop robin", "水月雨知更鸟", "水月雨 知更鸟", "robin s earphones"]
        ),
        Spec(
            canonicalKey: "moondrop-moca", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Moca", generationKey: nil, fallbackGeneration: "Moca", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop moca", "水月雨 moca"]
        ),
        Spec(
            canonicalKey: "moondrop-ultrasonic", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Ultrasonic", generationKey: nil, fallbackGeneration: "Ultrasonic", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareMoondropBuds",
            matchAliases: ["moondrop ultrasonic", "水月雨 ultrasonic"]
        ),
        Spec(
            canonicalKey: "moondrop-edge-2", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Edge 2", generationKey: nil, fallbackGeneration: "羽翼 2", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareMoondropOverEar",
            matchAliases: ["moondrop edge 2", "moondrop edge2", "水月雨羽翼 2", "水月雨 羽翼 2"]
        ),
        Spec(
            canonicalKey: "moondrop-edge", family: .moondrop, brandKey: "moondrop",
            productName: "Moondrop Edge", generationKey: nil, fallbackGeneration: "羽翼", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareMoondropOverEar",
            matchAliases: ["moondrop edge", "水月雨羽翼", "水月雨 羽翼", "moondrop singer"]
        ),

        // MARK: 1MORE 万魔
        Spec(
            canonicalKey: "1more-evo", family: .oneMore, brandKey: "1more",
            productName: "1MORE EVO", generationKey: nil, fallbackGeneration: "EVO", releaseYear: 2022,
            modelCodes: ["EH902"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "Hardware1MoreBuds",
            matchAliases: ["1more evo", "万魔 evo"]
        ),
        Spec(
            canonicalKey: "1more-comfobuds-pro", family: .oneMore, brandKey: "1more",
            productName: "1MORE ComfoBuds Pro", generationKey: nil, fallbackGeneration: "ComfoBuds Pro", releaseYear: 2021,
            modelCodes: ["ES901"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "Hardware1MoreBuds",
            matchAliases: ["1more comfobuds pro", "comfobuds pro", "万魔 舒适豆 pro"]
        ),
        Spec(
            canonicalKey: "1more-comfobuds-mini", family: .oneMore, brandKey: "1more",
            productName: "1MORE ComfoBuds Mini", generationKey: nil, fallbackGeneration: "ComfoBuds Mini", releaseYear: 2022,
            modelCodes: ["ES603"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "Hardware1MoreBuds",
            matchAliases: ["1more comfobuds mini", "comfobuds mini", "万魔 迷你豆"]
        ),
        Spec(
            canonicalKey: "1more-pistonbuds-pro-q30", family: .oneMore, brandKey: "1more",
            productName: "1MORE PistonBuds Pro Q30", generationKey: nil, fallbackGeneration: "PistonBuds Pro Q30", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "Hardware1MoreBuds",
            matchAliases: ["1more pistonbuds pro q30", "pistonbuds pro q30", "1more pistonbuds pro", "1more q20", "1more q21"]
        ),
        Spec(
            canonicalKey: "1more-sonoflow-pro", family: .oneMore, brandKey: "1more",
            productName: "1MORE SonoFlow Pro", generationKey: nil, fallbackGeneration: "SonoFlow Pro", releaseYear: 2024,
            modelCodes: ["HQ51"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar",
            matchAliases: ["1more sonoflow pro", "sonoflow pro", "1more hq51", "万魔 sonoflow pro"]
        ),
        Spec(
            canonicalKey: "1more-sonoflow-hq60", family: .oneMore, brandKey: "1more",
            productName: "1MORE SonoFlow HQ60", generationKey: nil, fallbackGeneration: "SonoFlow HQ60", releaseYear: 2025,
            modelCodes: ["HQ60"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar",
            matchAliases: ["1more sonoflow hq60", "1more hq60", "sonoflow hq60"]
        ),
        Spec(
            canonicalKey: "1more-sonoflow", family: .oneMore, brandKey: "1more",
            productName: "1MORE SonoFlow", generationKey: nil, fallbackGeneration: "SonoFlow", releaseYear: 2022,
            modelCodes: ["HC905"], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "Hardware1MoreOverEar",
            matchAliases: ["1more sonoflow", "sonoflow", "sonoflow se", "万魔 sonoflow"]
        ),

        // MARK: FIIL 斐耳
        Spec(
            canonicalKey: "fiil-cc-pro-2", family: .fiil, brandKey: "fiil",
            productName: "FIIL CC Pro2", generationKey: nil, fallbackGeneration: "CC Pro2", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFIILBuds",
            matchAliases: ["fiil cc pro2", "fiil cc pro 2"]
        ),
        Spec(
            canonicalKey: "fiil-cc-pro", family: .fiil, brandKey: "fiil",
            productName: "FIIL CC Pro", generationKey: nil, fallbackGeneration: "CC Pro", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFIILBuds",
            matchAliases: ["fiil cc pro"]
        ),
        Spec(
            canonicalKey: "fiil-cc-nano", family: .fiil, brandKey: "fiil",
            productName: "FIIL CC Nano", generationKey: nil, fallbackGeneration: "CC Nano", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFIILBuds",
            matchAliases: ["fiil cc nano", "fiil cc2"]
        ),
        Spec(
            canonicalKey: "fiil-key-pro", family: .fiil, brandKey: "fiil",
            productName: "FIIL Key Pro", generationKey: nil, fallbackGeneration: "Key Pro", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFIILBuds",
            matchAliases: ["fiil key pro", "fiil key"]
        ),
        Spec(
            canonicalKey: "fiil-cg-pro", family: .fiil, brandKey: "fiil",
            productName: "FIIL CG Pro", generationKey: nil, fallbackGeneration: "CG Pro", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFIILBuds",
            matchAliases: ["fiil cg pro", "fiil t2 pro", "fiil t1 pro"]
        ),

        // MARK: Rose Technics 弱水时砂 (Roseselsa)
        Spec(
            canonicalKey: "rosetechnics-earfree-i5", family: .roseTechnics, brandKey: "rosetechnics",
            productName: "Rose Technics EarFree i5", generationKey: nil, fallbackGeneration: "EarFree i5", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds",
            matchAliases: ["roseselsa earfree i5", "rose technics earfree i5", "earfree i5", "弱水时砂 earfree i5", "弱水时砂 i5"]
        ),
        Spec(
            canonicalKey: "rosetechnics-earfree-i3", family: .roseTechnics, brandKey: "rosetechnics",
            productName: "Rose Technics EarFree i3", generationKey: nil, fallbackGeneration: "EarFree i3", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds",
            matchAliases: ["roseselsa earfree i3", "rose technics earfree i3", "earfree i3", "弱水时砂 earfree i3", "弱水时砂 i3"]
        ),
        Spec(
            canonicalKey: "rosetechnics-ceramics-x", family: .roseTechnics, brandKey: "rosetechnics",
            productName: "Rose Technics Ceramics X", generationKey: nil, fallbackGeneration: "琉璃 X", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds",
            matchAliases: ["roseselsa ceramics x", "ceramics x", "弱水时砂 琉璃 x", "弱水时砂琉璃x", "琉璃 x", "琉璃x"]
        ),
        Spec(
            canonicalKey: "rosetechnics-ceramics-ultra", family: .roseTechnics, brandKey: "rosetechnics",
            productName: "Rose Technics Ceramics Ultra", generationKey: nil, fallbackGeneration: "琉璃 Ultra", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareRoseTechnicsBuds",
            matchAliases: ["roseselsa ceramics ultra", "ceramics ultra", "弱水时砂 琉璃 ultra", "琉璃 ultra", "弱水时砂 寒武纪", "roseselsa cambrian"]
        ),

        // MARK: NANK 南卡
        Spec(
            canonicalKey: "nank-runner-pro-5", family: .nank, brandKey: "nank",
            productName: "NANK Runner Pro 5", generationKey: nil, fallbackGeneration: "Runner Pro 5", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareNankBone",
            matchAliases: ["nank runner pro 5", "naenka runner pro 5", "南卡 runner pro 5", "runner pro 5"]
        ),
        Spec(
            canonicalKey: "nank-runner-pro-4s", family: .nank, brandKey: "nank",
            productName: "NANK Runner Pro 4S", generationKey: nil, fallbackGeneration: "Runner Pro 4S", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareNankBone",
            matchAliases: ["nank runner pro 4s", "nank runner pro 4", "南卡 runner pro 4s", "南卡 runner pro 4", "nank runner 3", "nank neo2", "南卡 neo2"]
        ),
        Spec(
            canonicalKey: "nank-oe-pro-2", family: .nank, brandKey: "nank",
            productName: "NANK OE Pro 2", generationKey: nil, fallbackGeneration: "OE Pro 2", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareNankOpen",
            matchAliases: ["nank oe pro 2", "nank oe pro", "南卡 oe pro 2", "南卡 oe pro"]
        ),
        Spec(
            canonicalKey: "nank-oe-mix", family: .nank, brandKey: "nank",
            productName: "NANK OE Mix", generationKey: nil, fallbackGeneration: "OE Mix", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareNankOpen",
            matchAliases: ["nank oe mix", "南卡 oe mix", "nank oe cc2", "南卡 oe cc2", "nank ultra", "南卡 ultra"]
        ),

        // MARK: FiiO 飞傲
        Spec(
            canonicalKey: "fiio-fw5", family: .fiio, brandKey: "fiio",
            productName: "FiiO FW5", generationKey: nil, fallbackGeneration: "FW5", releaseYear: 2022,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFiiOBuds",
            matchAliases: ["fiio fw5", "飞傲 fw5"]
        ),
        Spec(
            canonicalKey: "fiio-fw3", family: .fiio, brandKey: "fiio",
            productName: "FiiO FW3", generationKey: nil, fallbackGeneration: "FW3", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareFiiOBuds",
            matchAliases: ["fiio fw3", "飞傲 fw3", "fiio utws5", "飞傲 utws5"]
        ),
        Spec(
            canonicalKey: "fiio-ft1", family: .fiio, brandKey: "fiio",
            productName: "FiiO FT1", generationKey: nil, fallbackGeneration: "FT1", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareFiiOOverEar",
            matchAliases: ["fiio ft1", "fiio ft1 pro", "飞傲 ft1", "fiio ft3", "fiio ft5", "fiio jt1", "fiio eh3 nc"]
        ),

        // MARK: UGREEN 绿联
        Spec(
            canonicalKey: "ugreen-hitune-t6", family: .ugreen, brandKey: "ugreen",
            productName: "UGREEN HiTune T6", generationKey: nil, fallbackGeneration: "HiTune T6", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareUGREENBuds",
            matchAliases: ["ugreen hitune t6", "ugreen hitune t6s", "hitune t6", "绿联 hitune t6", "绿联 t6", "ugreen hitune x6", "ugreen hitune s3"]
        ),
        Spec(
            canonicalKey: "ugreen-hitune-max5c", family: .ugreen, brandKey: "ugreen",
            productName: "UGREEN HiTune Max5c", generationKey: nil, fallbackGeneration: "HiTune Max5c", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareUGREENOverEar",
            matchAliases: ["ugreen hitune max5c", "hitune max5c", "绿联 hitune max5c", "绿联 max5c"]
        ),
        Spec(
            canonicalKey: "ugreen-hitune-max5", family: .ugreen, brandKey: "ugreen",
            productName: "UGREEN HiTune Max5", generationKey: nil, fallbackGeneration: "HiTune Max5", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareUGREENOverEar",
            matchAliases: ["ugreen hitune max5", "hitune max5", "绿联 hitune max5", "绿联 max5", "ugreen studio pro"]
        ),

        // MARK: SoundPEATS 泥炭
        Spec(
            canonicalKey: "soundpeats-air6-pro", family: .soundpeats, brandKey: "soundpeats",
            productName: "SoundPEATS Air6 Pro", generationKey: nil, fallbackGeneration: "Air6 Pro", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds",
            matchAliases: ["soundpeats air6 pro", "泥炭 air6 pro"]
        ),
        Spec(
            canonicalKey: "soundpeats-air5-pro", family: .soundpeats, brandKey: "soundpeats",
            productName: "SoundPEATS Air5 Pro", generationKey: nil, fallbackGeneration: "Air5 Pro", releaseYear: 2025,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds",
            matchAliases: ["soundpeats air5 pro", "soundpeats air5", "泥炭 air5 pro", "泥炭 air5"]
        ),
        Spec(
            canonicalKey: "soundpeats-air4-pro", family: .soundpeats, brandKey: "soundpeats",
            productName: "SoundPEATS Air4 Pro", generationKey: nil, fallbackGeneration: "Air4 Pro", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds",
            matchAliases: ["soundpeats air4 pro", "soundpeats air4", "泥炭 air4 pro"]
        ),
        Spec(
            canonicalKey: "soundpeats-capsule3-pro-plus", family: .soundpeats, brandKey: "soundpeats",
            productName: "SoundPEATS Capsule3 Pro+", generationKey: nil, fallbackGeneration: "Capsule3 Pro+", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareSoundPEATSBuds",
            matchAliases: ["soundpeats capsule3 pro", "capsule3 pro", "泥炭 capsule3 pro", "soundpeats engine4", "soundpeats opera05", "soundpeats h3"]
        ),

        // MARK: SANAG 塞那
        Spec(
            canonicalKey: "sanag-s6s", family: .sanag, brandKey: "sanag",
            productName: "SANAG S6S", generationKey: nil, fallbackGeneration: "S6S", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareSanagClip",
            matchAliases: ["sanag s6s", "sanag s6s pro", "sanag s6s ultra", "塞那 s6s", "sanag s7s", "塞那 s7s"]
        ),
        Spec(
            canonicalKey: "sanag-z50s-pro", family: .sanag, brandKey: "sanag",
            productName: "SANAG Z50S Pro", generationKey: nil, fallbackGeneration: "Z50S Pro", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericEarClip, assetName: "HardwareSanagClip",
            matchAliases: ["sanag z50s pro", "sanag z50s", "sanag z50", "塞那 z50s", "sanag z51", "sanag g6s"]
        ),

        // MARK: Cleer
        Spec(
            canonicalKey: "cleer-arc-3", family: .cleer, brandKey: "cleer",
            productName: "Cleer ARC 3", generationKey: nil, fallbackGeneration: "ARC 3", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareCleerOpen",
            matchAliases: ["cleer arc 3", "cleer arc3", "cleer arc 3 sport", "cleer arc 3 music", "cleer arc 5"]
        ),
        Spec(
            canonicalKey: "cleer-arc-2", family: .cleer, brandKey: "cleer",
            productName: "Cleer ARC II", generationKey: nil, fallbackGeneration: "ARC II", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareCleerOpen",
            matchAliases: ["cleer arc ii", "cleer arc 2", "cleer arc2", "cleer arc"]
        ),

        // MARK: Oladance
        Spec(
            canonicalKey: "oladance-ows-pro", family: .oladance, brandKey: "oladance",
            productName: "Oladance OWS Pro", generationKey: nil, fallbackGeneration: "OWS Pro", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareOladanceOpen",
            matchAliases: ["oladance ows pro", "ows pro"]
        ),
        Spec(
            canonicalKey: "oladance-ows-2", family: .oladance, brandKey: "oladance",
            productName: "Oladance OWS 2", generationKey: nil, fallbackGeneration: "OWS 2", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericOpenEar, assetName: "HardwareOladanceOpen",
            matchAliases: ["oladance ows 2", "oladance ows2", "oladance ows sports", "oladance wearable stereo"]
        ),

        // MARK: HiFiMAN
        Spec(
            canonicalKey: "hifiman-ananda-bt", family: .hifiman, brandKey: "hifiman",
            productName: "HiFiMAN Ananda BT", generationKey: nil, fallbackGeneration: "Ananda BT", releaseYear: 2024,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareHiFiMANOverEar",
            matchAliases: ["hifiman ananda bt", "ananda bt", "ananda bt r2r"]
        ),
        Spec(
            canonicalKey: "hifiman-deva-pro", family: .hifiman, brandKey: "hifiman",
            productName: "HiFiMAN Deva Pro", generationKey: nil, fallbackGeneration: "Deva Pro", releaseYear: 2021,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .studioOverEar, assetName: "HardwareHiFiMANOverEar",
            matchAliases: ["hifiman deva pro", "deva pro", "hifiman sundara", "hifiman edition xs", "hifiman arya"]
        ),
        Spec(
            canonicalKey: "hifiman-svanar-wireless", family: .hifiman, brandKey: "hifiman",
            productName: "HiFiMAN Svanar Wireless", generationKey: nil, fallbackGeneration: "Svanar Wireless", releaseYear: 2023,
            modelCodes: [], bluetoothPIDs: [], internalIDs: [],
            visualKind: .genericInEar, assetName: "HardwareGenericInEar",
            matchAliases: ["hifiman svanar wireless", "hifiman svanar", "svanar wireless"]
        )
    ]

    static let allSpecs: [Spec] = allAirPods + allBeatsAndWired + allChinaPhoneBrandHeadphones + allGlobalAudioHeadphones + allChinaAudioHeadphones

    private static let canonicalAssetTable: [String: String] = {
        var map: [String: String] = [:]
        for spec in allSpecs {
            if let asset = spec.assetName {
                map[spec.canonicalKey] = asset
            }
        }
        return map
    }()

    /// Sorted longest-alias-first so specific models (e.g. "freebuds pro 4", "xiaomi buds 5 pro", "oppo enco x3i")
    /// always take precedence over shorter sibling prefixes.
    private static let normalizedAliasEntries: [(alias: String, spec: Spec)] = {
        var entries: [(alias: String, spec: Spec)] = []
        for spec in allSpecs where !spec.matchAliases.isEmpty {
            for alias in spec.matchAliases {
                let norm = normalizeMatchText(alias)
                if !norm.isEmpty {
                    entries.append((norm, spec))
                }
            }
        }
        return entries.sorted { lhs, rhs in
            if lhs.alias.count != rhs.alias.count {
                return lhs.alias.count > rhs.alias.count
            }
            return lhs.spec.releaseYear > rhs.spec.releaseYear
        }
    }()

    static func assetName(forCanonicalKey key: String) -> String? {
        canonicalAssetTable[key]
    }

    /// Brand + form-factor hardware studio render fallback for unlisted or future models from mainstream
    /// mainland China smartphone brands (HUAWEI, Xiaomi/Redmi, OPPO/OnePlus, vivo/iQOO, HONOR, realme, MEIZU).
    static func inferBrandAssetName(
        name: String,
        manufacturer: String?,
        modelCode: String?,
        modelLabel: String?
    ) -> String? {
        let joined = [name, manufacturer ?? "", modelCode ?? "", modelLabel ?? ""]
            .joined(separator: " ")
            .lowercased()

        // Beats (unlisted Beats models stay within Beats artwork, never leak to non-Beats)
        if joined.contains("beats") || joined.contains("powerbeats") {
            if joined.contains("buds") || joined.contains("fit") || joined.contains("flex")
                || joined.contains("powerbeats") || joined.contains("beatsx") || joined.contains("beats x") {
                return "HardwareBeatsInEar"
            }
            return "HardwareHeadphonesStudio"
        }

        // HUAWEI 华为
        if joined.contains("freelace") {
            return "HardwareHuaweiFreeLace"
        }
        if joined.contains("freeclip") || (joined.contains("huawei") || joined.contains("华为")) && joined.contains("耳夹") {
            return "HardwareHuaweiFreeClip"
        }
        if joined.contains("freearc") {
            return "HardwareHuaweiFreeArc"
        }
        if joined.contains("freebuds studio") {
            return "HardwareHuaweiFreeBudsStudio"
        }
        if joined.contains("freebuds") || joined.contains("huawei") || joined.contains("华为") {
            if joined.contains("studio") || joined.contains("头戴") {
                return "HardwareHuaweiFreeBudsStudio"
            }
            if joined.contains("open") || joined.contains("开放") || joined.contains("耳挂") {
                return "HardwareHuaweiFreeArc"
            }
            if joined.contains("pro 4") || joined.contains("pro 5") || joined.contains("pro4") || joined.contains("pro5") {
                return "HardwareHuaweiFreeBudsPro4"
            }
            if joined.contains("7i") || joined.contains("6i") || joined.contains("5i") || joined.contains("4i") || joined.contains("se 4") || joined.contains("neo") {
                return "HardwareHuaweiFreeBudsI"
            }
            if joined.contains("freebuds 4") || joined.contains("freebuds 3") || joined.contains("se 2") || joined.contains("se 3") {
                if !joined.contains("pro") {
                    return "HardwareHuaweiFreeBuds4"
                }
            }
            if joined.contains("freebuds 7") || joined.contains("freebuds 6") || joined.contains("freebuds 5") || joined.contains("半入耳") {
                if !joined.contains("pro") {
                    return "HardwareHuaweiFreeBudsOpen"
                }
            }
            return "HardwareHuaweiFreeBudsPro"
        }

        // Redmi 红米 (check before Xiaomi so manufacturer="Xiaomi" doesn't shadow Redmi)
        if joined.contains("redmi") || joined.contains("红米") {
            if joined.contains("头戴") || joined.contains("耳罩") || joined.contains("headphones") {
                return "HardwareRedmiOverEar"
            }
            if joined.contains("clip") || joined.contains("耳夹") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("8s") || joined.contains("7s") || joined.contains("6s") || joined.contains("活力") || joined.contains("active") || joined.contains("半入耳") {
                return "HardwareRedmiBudsOpen"
            }
            return "HardwareRedmiBuds"
        }

        // Xiaomi 小米
        if joined.contains("openwear") || ((joined.contains("xiaomi") || joined.contains("小米")) && (joined.contains("开放") || joined.contains("open"))) {
            return "HardwareXiaomiOpenWear"
        }
        if (joined.contains("xiaomi") || joined.contains("小米")) && (joined.contains("clip") || joined.contains("耳夹") || joined.contains("骨传导") || joined.contains("bone")) {
            return "HardwareGenericOpenEar"
        }
        if joined.contains("xiaomi") || joined.contains("小米") {
            if joined.contains("pro") || joined.contains("flipbuds") || joined.contains("降噪耳机") {
                return "HardwareXiaomiBudsPro"
            }
            return "HardwareXiaomiBuds"
        }

        // OnePlus 一加 (check before OPPO)
        if joined.contains("oneplus") || joined.contains("一加") {
            return "HardwareOnePlusBuds"
        }

        // OPPO Enco
        if joined.contains("oppo") || joined.contains("enco") {
            if joined.contains("clip") || joined.contains("耳夹") {
                return "HardwareOppoEncoClip"
            }
            if joined.contains("air5s") || joined.contains("air 5s") || joined.contains("enco r") || joined.contains("半入耳")
                || ((joined.contains("air3") || joined.contains("air 3")) && !joined.contains("pro")) {
                return "HardwareOppoEncoOpen"
            }
            return "HardwareOppoEnco"
        }

        // iQOO (check before vivo)
        if joined.contains("iqoo") {
            if joined.contains("air") || joined.contains("半入耳") {
                return "HardwareVivoTWSAir"
            }
            return "HardwareIQOOTWS"
        }

        // vivo
        if joined.contains("vivo") {
            if joined.contains("clip") || joined.contains("耳夹") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("air") || joined.contains("半入耳") || joined.contains("vivo buds") {
                return "HardwareVivoTWSAir"
            }
            return "HardwareVivoTWS"
        }

        // HONOR 荣耀
        if joined.contains("honor") || joined.contains("荣耀") {
            if joined.contains("flyclip") || joined.contains("clip") || joined.contains("耳夹") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("open") || joined.contains("开放") || joined.contains("耳挂") {
                return "HardwareHonorOpen"
            }
            if joined.contains(" x9") || joined.contains(" x8") || joined.contains(" x7") || joined.contains(" x6") || joined.contains(" x5") || joined.contains("半入耳") {
                return "HardwareHonorOpenFit"
            }
            return "HardwareHonorEarbuds"
        }

        // realme 真我
        if joined.contains("realme") || joined.contains("真我") {
            return "HardwareRealmeBuds"
        }

        // MEIZU 魅族 / PANDAER / lifeme
        if joined.contains("meizu") || joined.contains("魅族") || joined.contains("pandaer") || joined.contains("魅蓝") || joined.contains("lifeme") {
            return "HardwareMeizuBuds"
        }

        // Sony 索尼
        if joined.contains("sony") || joined.contains("索尼") || joined.contains("wh-1000") || joined.contains("wf-1000") || joined.contains("linkbuds") {
            if joined.contains("wf-") || joined.contains("wf1000") || joined.contains("linkbuds") || joined.contains("buds") || joined.contains("earbuds") {
                return "HardwareSonyWF"
            }
            return "HardwareSonyWH"
        }

        // Bose 博士
        if joined.contains("bose") || joined.contains("quietcomfort") {
            if joined.contains("ultra open") || joined.contains("open earbuds") {
                return "HardwareBoseOpen"
            }
            if joined.contains("earbuds") || joined.contains("buds") {
                return "HardwareBoseEarbuds"
            }
            return "HardwareBoseQC"
        }

        // Samsung 三星
        if joined.contains("samsung") || joined.contains("galaxy buds") || joined.contains("三星") {
            return "HardwareSamsungBuds"
        }

        // Sennheiser 森海塞尔
        if joined.contains("sennheiser") || joined.contains("森海塞尔") || joined.contains("momentum") || joined.contains("accentum") {
            if joined.contains("true wireless") || joined.contains("mtw") || joined.contains("tw ") || joined.contains("earbuds") || joined.contains("sport") || joined.contains("cx ") {
                return "HardwareSennheiserMTW"
            }
            return "HardwareSennheiserOverEar"
        }

        // Shokz 韶音
        if joined.contains("shokz") || joined.contains("韶音") || joined.contains("aftershokz") || joined.contains("openrun") || joined.contains("openfit") || joined.contains("openswim") || joined.contains("opendots") {
            if joined.contains("openfit") || joined.contains("opendots") {
                return "HardwareShokzOpenFit"
            }
            return "HardwareShokzOpenRun"
        }

        // Marshall 马歇尔
        if joined.contains("marshall") || joined.contains("马歇尔") {
            if joined.contains("motif") || joined.contains("minor") || joined.contains("buds") || joined.contains("earbuds") {
                return "HardwareMarshallBuds"
            }
            return "HardwareMarshallOverEar"
        }

        // JBL
        if joined.contains("jbl") {
            if joined.contains("tour pro") || joined.contains("beam") || joined.contains("buds") || joined.contains("flex") || joined.contains("free") || joined.contains("earbuds") || joined.contains("clips") {
                return "HardwareJBLBuds"
            }
            return "HardwareJBLOverEar"
        }

        // Nothing / CMF
        if joined.contains("nothing ear") || joined.contains("cmf buds") || joined.contains("nothing ") {
            return "HardwareNothingEar"
        }

        // Soundcore 声阔
        if joined.contains("soundcore") || joined.contains("声阔") {
            if joined.contains("space one") || joined.contains("q45") || joined.contains("q35") || joined.contains("q30") || joined.contains("q20") || joined.contains("头戴") {
                return "HardwareSoundcoreOverEar"
            }
            return "HardwareSoundcoreBuds"
        }

        // Edifier 漫步者 / 花再
        if joined.contains("edifier") || joined.contains("漫步者") || joined.contains("花再") || joined.contains("huazai") {
            if joined.contains("clip") || joined.contains("comfo solo") || joined.contains("耳夹") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("wh") || joined.contains("w820") || joined.contains("w830") || joined.contains("stax") || joined.contains("头戴") {
                return "HardwareEdifierOverEar"
            }
            return "HardwareEdifierBuds"
        }

        // Bowers & Wilkins 宝华韦健
        if joined.contains("bowers") || joined.contains("宝华韦健") || joined.contains("b&w") {
            if joined.contains("pi8") || joined.contains("pi7") || joined.contains("pi6") || joined.contains("pi5") || joined.contains("buds") {
                return "HardwareBWBuds"
            }
            return "HardwareBWOverEar"
        }

        // Bang & Olufsen
        if joined.contains("bang & olufsen") || joined.contains("bang and olufsen") || joined.contains("beoplay") {
            if joined.contains("ex") || joined.contains("eq") || joined.contains("e8") || joined.contains("eleven") || joined.contains("buds") {
                return "HardwareBOBuds"
            }
            return "HardwareBOOverEar"
        }

        // QCY
        if joined.contains("qcy") || joined.contains("melobuds") || joined.contains("ailybuds") {
            if joined.contains("crossky") || joined.contains("耳夹") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("h3") || joined.contains("h4") || joined.contains("h2") || joined.contains("头戴") || joined.contains("headphones") {
                return "HardwareQCYOverEar"
            }
            return "HardwareQCYBuds"
        }

        // Baseus 倍思
        if joined.contains("baseus") || joined.contains("倍思") || joined.contains("bowie") {
            if joined.contains("eli") || joined.contains("mc1") || joined.contains("耳夹") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("h1") || joined.contains("d05") || joined.contains("30 max") || joined.contains("头戴") || joined.contains("headphones") {
                return "HardwareBaseusOverEar"
            }
            return "HardwareBaseusBuds"
        }

        // Moondrop 水月雨
        if joined.contains("moondrop") || joined.contains("水月雨") || joined.contains("太空漫游") || joined.contains("space travel") {
            if joined.contains("edge") || joined.contains("羽翼") || joined.contains("singer") || joined.contains("para") || joined.contains("头戴") || joined.contains("headphones") {
                return "HardwareMoondropOverEar"
            }
            return "HardwareMoondropBuds"
        }

        // 1MORE 万魔
        if joined.contains("1more") || joined.contains("万魔") || joined.contains("sonoflow") || joined.contains("comfobuds") || joined.contains("pistonbuds") {
            if joined.contains("sonoflow") || joined.contains("hq60") || joined.contains("hq51") || joined.contains("hq20") || joined.contains("hc905") || joined.contains("头戴") || joined.contains("over-ear") {
                return "Hardware1MoreOverEar"
            }
            if joined.contains("s30") || joined.contains("s50") || joined.contains("s70") || joined.contains("s20") || joined.contains("开放") || joined.contains("耳夹") {
                return "HardwareGenericOpenEar"
            }
            return "Hardware1MoreBuds"
        }

        // FIIL 斐耳
        if joined.contains("fiil") || joined.contains("斐耳") {
            if joined.contains("key max") || joined.contains("diva") || joined.contains("头戴") {
                return "HardwareGenericOverEar"
            }
            if joined.contains("gs") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            return "HardwareFIILBuds"
        }

        // Rose Technics 弱水时砂 (Roseselsa)
        if joined.contains("rosetechnics") || joined.contains("rose technics") || joined.contains("roseselsa")
            || joined.contains("弱水时砂") || joined.contains("earfree") || joined.contains("ceramics x") || joined.contains("琉璃") {
            if joined.contains("头戴") || joined.contains("over-ear") {
                return "HardwareGenericOverEar"
            }
            return "HardwareRoseTechnicsBuds"
        }

        // NANK 南卡
        if joined.contains("nank") || joined.contains("naenka") || joined.contains("南卡") {
            if joined.contains("oe ") || joined.contains("oe-") || joined.contains("ultra") || joined.contains("clip") || joined.contains("耳夹") || joined.contains("耳挂") {
                return "HardwareNankOpen"
            }
            return "HardwareNankBone"
        }

        // FiiO 飞傲
        if joined.contains("fiio") || joined.contains("飞傲") {
            if joined.contains("ft1") || joined.contains("ft3") || joined.contains("ft5") || joined.contains("jt1") || joined.contains("eh3") || joined.contains("头戴") || joined.contains("headphones") {
                return "HardwareFiiOOverEar"
            }
            return "HardwareFiiOBuds"
        }

        // UGREEN 绿联
        if joined.contains("ugreen") || joined.contains("绿联") || joined.contains("hitune") {
            if joined.contains("max5") || joined.contains("studio pro") || joined.contains("头戴") || joined.contains("headphones") {
                return "HardwareUGREENOverEar"
            }
            return "HardwareUGREENBuds"
        }

        // SoundPEATS 泥炭
        if joined.contains("soundpeats") || joined.contains("泥炭") {
            if joined.contains("clip") || joined.contains("gofree") || joined.contains("uu2") || joined.contains("耳夹") || joined.contains("开放") {
                return "HardwareGenericOpenEar"
            }
            if joined.contains("cove") || joined.contains("space") || joined.contains("头戴") || joined.contains("over-ear") {
                return "HardwareGenericOverEar"
            }
            return "HardwareSoundPEATSBuds"
        }

        // SANAG 塞那
        if joined.contains("sanag") || joined.contains("塞那") {
            return "HardwareSanagClip"
        }

        // Cleer
        if joined.contains("cleer") {
            if joined.contains("alpha") || joined.contains("enduro") || joined.contains("头戴") {
                return "HardwareGenericOverEar"
            }
            return "HardwareCleerOpen"
        }

        // Oladance
        if joined.contains("oladance") || joined.contains("ows pro") || joined.contains("ows 2") {
            return "HardwareOladanceOpen"
        }

        // HiFiMAN
        if joined.contains("hifiman") {
            if joined.contains("svanar") || joined.contains("tws") || joined.contains("buds") {
                return "HardwareGenericInEar"
            }
            return "HardwareHiFiMANOverEar"
        }

        return nil
    }

    // MARK: - Local On-Device Identity Override (Closes the 0.1% Renamed-Nickname Physical Limit)

    struct IdentityOverride: Codable, Sendable, Hashable {
        var canonicalSpecKey: String? = nil
        var customName: String? = nil
        var customManufacturer: String? = nil
        var customVisualKind: HeadphoneVisualKind? = nil
        var customAssetName: String? = nil

        var isEmpty: Bool {
            canonicalSpecKey == nil
                && (customName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                && (customManufacturer?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                && customVisualKind == nil
                && (customAssetName?.isEmpty ?? true)
        }
    }

    static func applying(_ override: IdentityOverride?, to headphone: Headphones) -> Headphones {
        guard let override, !override.isEmpty else { return headphone }
        if let specKey = override.canonicalSpecKey, let spec = spec(forCanonicalKey: specKey) {
            let genLabel: String? = {
                guard spec.generationKey != nil else { return nil }
                let g = spec.generationLabel
                return spec.productName.localizedCaseInsensitiveContains(g) ? nil : g
            }()
            return Headphones(
                id: headphone.id,
                name: spec.productName,
                modelLabel: genLabel,
                generationKey: genLabel != nil ? spec.generationKey : nil,
                modelCode: headphone.modelCode ?? spec.canonicalCode,
                bluetoothPID: headphone.bluetoothPID ?? spec.primaryPID,
                manufacturer: canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue,
                hardwareVersion: headphone.hardwareVersion,
                firmwareVersion: headphone.firmwareVersion,
                visualKind: spec.visualKind,
                customAssetName: assetName(forCanonicalKey: spec.canonicalKey) ?? appleCanonicalAssetName(for: spec.canonicalKey) ?? spec.visualKind.assetName
            )
        }
        let trimmedName = override.customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMaker = override.customManufacturer?.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveName = (trimmedName?.isEmpty == false ? trimmedName! : headphone.name)
        let effectiveMaker = (trimmedMaker?.isEmpty == false ? trimmedMaker! : headphone.manufacturer)
        let effectiveVisual = override.customVisualKind ?? headphone.visualKind
        let resolvedAsset: String? = {
            if let asset = override.customAssetName, !asset.isEmpty { return asset }
            if let customVK = override.customVisualKind {
                return customVK.assetName
            }
            return headphone.customAssetName
        }()
        return Headphones(
            id: headphone.id,
            name: effectiveName,
            modelLabel: headphone.modelLabel,
            generationKey: headphone.generationKey,
            modelCode: headphone.modelCode,
            bluetoothPID: headphone.bluetoothPID,
            manufacturer: effectiveMaker,
            hardwareVersion: headphone.hardwareVersion,
            firmwareVersion: headphone.firmwareVersion,
            visualKind: effectiveVisual,
            customAssetName: resolvedAsset
        )
    }

    static func appleCanonicalAssetName(for canonicalKey: String) -> String? {
        switch canonicalKey {
        case "airpods-pro-3": return "HardwareAirPodsPro3"
        case "airpods-pro-2", "airpods-pro-2-usbc", "airpods-pro-2-rev1": return "HardwareAirPodsPro2"
        case "airpods-pro-1": return "HardwareAirPodsPro"
        case "airpods-5", "airpods-5-wireless": return "HardwareAirPods5"
        case "airpods-4", "airpods-4-anc": return "HardwareAirPodsOpen"
        case "airpods-3": return "HardwareAirPods3"
        case "airpods-2": return "HardwareAirPodsClassic"
        case "airpods-1": return "HardwareAirPods1"
        case "airpods-max-1", "airpods-max-usbc", "airpods-max-2": return "HardwareAirPodsMax"
        case "earpods-usbc", "earpods-wired", "earpods-lightning": return "HardwareEarPods"
        default: return nil
        }
    }

    // MARK: - Layer 2: Bluetooth SIG Company Identifier (VID) Registry (45+ Official Audio Vendors)

    static let bluetoothVIDTable: [UInt16: (brandKey: String, maker: String)] = [
        0x004C: ("apple", "Apple Inc."),
        0x00CC: ("beats", "Beats"),
        0x012D: ("sony", "Sony"),
        0x009E: ("bose", "Bose"),
        0x0075: ("samsung", "Samsung"),
        0x027D: ("huawei", "HUAWEI"),
        0x038F: ("xiaomi", "Xiaomi"),
        0x079A: ("oppo", "OPPO"),
        0x08A4: ("vivo", "vivo"),
        0x03DA: ("honor", "HONOR"),
        0x07F1: ("realme", "realme"),
        0x0208: ("meizu", "MEIZU"),
        0x0494: ("sennheiser", "Sennheiser"),
        0x0057: ("jbl", "JBL"),
        0x02E1: ("marshall", "Marshall"),
        0x00E0: ("google", "Google"),
        0x010F: ("audiotechnica", "Audio-Technica"),
        0x019E: ("bangolufsen", "Bang & Olufsen"),
        0x00C4: ("bowerswilkins", "Bowers & Wilkins"),
        0x0837: ("soundcore", "Soundcore"),
        0x038E: ("edifier", "Edifier"),
        0x0067: ("jabra", "Jabra"),
        0x01D0: ("shokz", "Shokz"),
        0x013E: ("technics", "Technics"),
        0x0055: ("poly", "Poly"),
        0x0640: ("nothing", "Nothing"),
        0x006D: ("logitech", "Logitech"),
        0x0307: ("razer", "Razer"),
        0x0111: ("steelseries", "SteelSeries"),
        0x05A7: ("sonos", "Sonos"),
        0x009A: ("skullcandy", "Skullcandy"),
        0x02B0: ("1more", "1MORE"),
        0x0006: ("microsoft", "Microsoft"),
        0x074A: ("dyson", "Dyson"),
        0x0030: ("philips", "Philips"),
        0x0131: ("jvc", "JVC"),
        0x01DA: ("denon", "Denon"),
        0x024A: ("yamaha", "Yamaha"),
        0x028C: ("beyerdynamic", "Beyerdynamic"),
        0x01C7: ("shure", "Shure"),
        0x0087: ("garmin", "Garmin"),
        0x0583: ("lenovo", "Lenovo"),
        0x03F5: ("corsair", "Corsair"),
        0x0109: ("asus", "ASUS"),
        0x0171: ("amazon", "Amazon"),
        0x02B5: ("anker", "Anker"),
    ]

    // MARK: - Layer 4: Universal World Audio Brand Registry (95+ Global Audio, Tech, Gaming & Hi-Fi Brands)

    struct WorldBrandEntry: Sendable {
        let brandKey: String
        let canonicalMaker: String
        let keywords: [String]
        var overEarAsset: String? = nil
        var inEarAsset: String? = nil
        var openEarAsset: String? = nil
    }

    static let worldBrandRegistry: [WorldBrandEntry] = [
        // Apple & Beats
        .init(brandKey: "apple", canonicalMaker: "Apple Inc.", keywords: ["airpods", "earpods", "apple inc"]),
        .init(brandKey: "beats", canonicalMaker: "Beats", keywords: ["beats", "powerbeats"], overEarAsset: "HardwareHeadphonesStudio", inEarAsset: "HardwareBeatsInEar", openEarAsset: "HardwareBeatsInEar"),

        // Mainland China Smartphone Brands (10)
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

        // Global Flagship Audio (12 with official hardware art)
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

        // Global Tech & Smart Ecosystem
        .init(brandKey: "google", canonicalMaker: "Google", keywords: ["pixel buds", "google"]),
        .init(brandKey: "sonos", canonicalMaker: "Sonos", keywords: ["sonos ace", "sonos"]),
        .init(brandKey: "dyson", canonicalMaker: "Dyson", keywords: ["dyson", "ontrac", "dyson zone", "戴森"]),
        .init(brandKey: "microsoft", canonicalMaker: "Microsoft", keywords: ["surface headphones", "surface earbuds", "xbox wireless headset"]),
        .init(brandKey: "amazon", canonicalMaker: "Amazon", keywords: ["echo buds"]),
        .init(brandKey: "fairphone", canonicalMaker: "Fairphone", keywords: ["fairbuds", "fairphone"]),
        .init(brandKey: "playstation", canonicalMaker: "PlayStation", keywords: ["pulse explore", "pulse elite", "pulse 3d"]),

        // Japanese / European / US Audiophile & Studio
        .init(brandKey: "audiotechnica", canonicalMaker: "Audio-Technica", keywords: ["audio technica", "铁三角", "ath m*", "ath twx*", "ath cks*", "ath sr*", "ath anc*", "ath hl*"], overEarAsset: nil, inEarAsset: nil, openEarAsset: nil),
        .init(brandKey: "technics", canonicalMaker: "Technics", keywords: ["technics", "eah az*", "eah a800"]),
        .init(brandKey: "denon", canonicalMaker: "Denon", keywords: ["denon", "天龙", "perl pro", "ah gc*", "ah d*"]),
        .init(brandKey: "devialet", canonicalMaker: "Devialet", keywords: ["devialet", "帝瓦雷", "gemini ii", "gemini 2"]),
        .init(brandKey: "focal", canonicalMaker: "Focal", keywords: ["focal", "劲浪", "bathys"]),
        .init(brandKey: "masterdynamic", canonicalMaker: "Master & Dynamic", keywords: ["master dynamic", "mw75", "mw09", "mw08", "mh40"]),
        .init(brandKey: "beyerdynamic", canonicalMaker: "Beyerdynamic", keywords: ["beyerdynamic", "拜雅", "拜亚动力", "amiron", "aventho", "free byrd", "dt 770*", "dt 990*", "dt 1990*"]),
        .init(brandKey: "akg", canonicalMaker: "AKG", keywords: ["akg", "n9 hybrid", "k371*", "n400*"]),
        .init(brandKey: "shure", canonicalMaker: "Shure", keywords: ["shure", "舒尔", "aonic", "se215", "se846", "tw2"]),
        .init(brandKey: "final", canonicalMaker: "final", keywords: ["final audio", "ze8000", "ze3000", "ux3000", "ag cotsubu"]),
        .init(brandKey: "yamaha", canonicalMaker: "Yamaha", keywords: ["yamaha", "雅马哈", "yh l700*", "yh e700*", "tw e*"]),
        .init(brandKey: "jvc", canonicalMaker: "JVC", keywords: ["jvc", "victor", "ha fx*", "ha a*"]),
        .init(brandKey: "philips", canonicalMaker: "Philips", keywords: ["philips", "飞利浦", "fidelio", "tah*", "tat*"]),
        .init(brandKey: "panasonic", canonicalMaker: "Panasonic", keywords: ["panasonic", "松下", "rz s500"]),
        .init(brandKey: "audeze", canonicalMaker: "Audeze", keywords: ["audeze", "maxwell", "mobius", "penrose"]),
        .init(brandKey: "hifiman", canonicalMaker: "HiFiMAN", keywords: ["hifiman", "svanar", "ananda bt", "deva pro", "sundara", "edition xs"], overEarAsset: "HardwareHiFiMANOverEar", inEarAsset: "HardwareGenericInEar", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "meze", canonicalMaker: "Meze Audio", keywords: ["meze", "99 classics", "109 pro"]),
        .init(brandKey: "grado", canonicalMaker: "Grado", keywords: ["grado", "gw100", "gt220"]),
        .init(brandKey: "koss", canonicalMaker: "Koss", keywords: ["koss", "porta pro", "ksc75"]),
        .init(brandKey: "noble", canonicalMaker: "Noble Audio", keywords: ["noble", "fokus"]),
        .init(brandKey: "cambridge", canonicalMaker: "Cambridge Audio", keywords: ["cambridge audio", "melomania"]),
        .init(brandKey: "kef", canonicalMaker: "KEF", keywords: ["kef", "mu7", "mu3"]),
        .init(brandKey: "klipsch", canonicalMaker: "Klipsch", keywords: ["klipsch", "杰士"]),
        .init(brandKey: "harmankardon", canonicalMaker: "Harman Kardon", keywords: ["harman kardon", "哈曼卡顿", "fly anc", "fly tws"]),
        .init(brandKey: "nura", canonicalMaker: "Nura", keywords: ["nuratrue", "nuraphone"]),
        .init(brandKey: "ultimateears", canonicalMaker: "Ultimate Ears", keywords: ["ultimate ears", "ue fits", "ue drops"]),
        .init(brandKey: "campfire", canonicalMaker: "Campfire Audio", keywords: ["campfire"]),
        .init(brandKey: "etymotic", canonicalMaker: "Etymotic", keywords: ["etymotic", "音特美"]),

        // Sports / Office / Consumer Global
        .init(brandKey: "jabra", canonicalMaker: "Jabra", keywords: ["jabra", "捷波朗", "elite 10", "elite 8", "elite 7", "elite 5", "elite 4", "evolve2", "evolve 2"]),
        .init(brandKey: "poly", canonicalMaker: "Poly", keywords: ["plantronics", "voyager", "backbeat", "poly free"]),
        .init(brandKey: "skullcandy", canonicalMaker: "Skullcandy", keywords: ["skullcandy", "crusher", "hesh anc", "rail anc", "dime", "indy"]),
        .init(brandKey: "jaybird", canonicalMaker: "Jaybird", keywords: ["jaybird", "vista 2"]),
        .init(brandKey: "urbanears", canonicalMaker: "Urbanears", keywords: ["urbanears"]),
        .init(brandKey: "earfun", canonicalMaker: "EarFun", keywords: ["earfun"]),
        .init(brandKey: "soundpeats", canonicalMaker: "SoundPEATS", keywords: ["soundpeats", "泥炭", "capsule3", "air4 pro", "air5", "air6", "engine4", "opera05", "gofree"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareSoundPEATSBuds", openEarAsset: "HardwareGenericOpenEar"),
        .init(brandKey: "tribit", canonicalMaker: "Tribit", keywords: ["tribit", "flybuds"]),
        .init(brandKey: "tozo", canonicalMaker: "TOZO", keywords: ["tozo"]),
        .init(brandKey: "jlab", canonicalMaker: "JLab", keywords: ["jlab", "jbuds", "go air"]),
        .init(brandKey: "raycon", canonicalMaker: "Raycon", keywords: ["raycon"]),
        .init(brandKey: "status", canonicalMaker: "Status Audio", keywords: ["status between", "between 3anc", "between pro"]),
        .init(brandKey: "cleer", canonicalMaker: "Cleer", keywords: ["cleer", "cleer arc", "arc 3", "arc ii", "arc 2", "arc 5"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareCleerOpen", openEarAsset: "HardwareCleerOpen"),
        .init(brandKey: "oladance", canonicalMaker: "Oladance", keywords: ["oladance", "ows pro", "ows 2", "ows sports"], overEarAsset: "HardwareGenericOverEar", inEarAsset: "HardwareOladanceOpen", openEarAsset: "HardwareOladanceOpen"),
        .init(brandKey: "anker", canonicalMaker: "Anker", keywords: ["anker"]),

        // Gaming Headsets
        .init(brandKey: "razer", canonicalMaker: "Razer", keywords: ["razer", "雷蛇", "barracuda", "hammerhead", "blackshark", "kraken", "opus"]),
        .init(brandKey: "steelseries", canonicalMaker: "SteelSeries", keywords: ["steelseries", "赛睿", "arctis", "gamebuds"]),
        .init(brandKey: "hyperx", canonicalMaker: "HyperX", keywords: ["hyperx", "cloud iii", "cloud ii", "cloud alpha", "cloud mix"]),
        .init(brandKey: "logitech", canonicalMaker: "Logitech", keywords: ["logitech", "罗技", "g pro x", "g733", "g435", "zone vibe", "zone wireless"]),
        .init(brandKey: "corsair", canonicalMaker: "Corsair", keywords: ["corsair", "海盗船", "virtuoso", "hs80", "void rgb"]),
        .init(brandKey: "turtlebeach", canonicalMaker: "Turtle Beach", keywords: ["turtle beach", "stealth pro", "stealth 700"]),
        .init(brandKey: "astro", canonicalMaker: "ASTRO", keywords: ["astro a50", "astro a30", "astro a40"]),
        .init(brandKey: "asus", canonicalMaker: "ASUS ROG", keywords: ["rog cetra", "rog delta", "rog pelta", "asus rog"]),
        .init(brandKey: "epos", canonicalMaker: "EPOS", keywords: ["epos", "h3pro", "gtw 270"]),

        // Mainland China Audio / Hi-Fi / Value Brands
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
        .init(brandKey: "zhulinniao", canonicalMaker: "竹林鸟", keywords: ["zhulinniao", "竹林鸟", "惊鸿", "青鸾", "夜莺", "霜华"]),
        .init(brandKey: "hivi", canonicalMaker: "HiVi", keywords: ["hivi", "惠威", "aw 85", "aw 73"]),
        .init(brandKey: "soundmagic", canonicalMaker: "SoundMAGIC", keywords: ["soundmagic", "声美"]),
        .init(brandKey: "kugou", canonicalMaker: "Kugou", keywords: ["kugou", "酷狗", "潘多拉"]),
        .init(brandKey: "bgvp", canonicalMaker: "BGVP", keywords: ["bgvp"]),
        .init(brandKey: "lenovo", canonicalMaker: "Lenovo", keywords: ["lenovo", "联想", "thinkplus", "lp40", "gm2 pro"]),
        .init(brandKey: "monster", canonicalMaker: "Monster", keywords: ["monster", "魔声"]),
        .init(brandKey: "haylou", canonicalMaker: "Haylou", keywords: ["haylou", "嘿喽", "moripods", "purfree"]),
        .init(brandKey: "sabbat", canonicalMaker: "Sabbat", keywords: ["sabbat", "魔宴"]),
        .init(brandKey: "kz", canonicalMaker: "KZ", keywords: ["kz ", "cca "]),
        .init(brandKey: "truthear", canonicalMaker: "TRUTHEAR", keywords: ["truthear"]),
        .init(brandKey: "tanchjim", canonicalMaker: "TANCHJIM", keywords: ["tanchjim", "天使吉米"]),
        .init(brandKey: "dunu", canonicalMaker: "DUNU", keywords: ["dunu", "达音科"]),
        .init(brandKey: "shanling", canonicalMaker: "Shanling", keywords: ["shanling", "山灵"]),
        .init(brandKey: "hiby", canonicalMaker: "HiBy", keywords: ["hiby", "海贝"]),
        .init(brandKey: "simgot", canonicalMaker: "SIMGOT", keywords: ["simgot", "兴戈"]),
        .init(brandKey: "takstar", canonicalMaker: "Takstar", keywords: ["takstar", "得胜"]),
    ]

    private static let worldBrandByKey: [String: WorldBrandEntry] = Dictionary(
        uniqueKeysWithValues: worldBrandRegistry.map { ($0.brandKey, $0) }
    )

    static func canonicalMakerName(forBrandKey key: String) -> String? {
        worldBrandByKey[key]?.canonicalMaker
    }

    /// Space-collapsed alias index (len >= 5) so names like "WH1000XM5", "FreeBudsPro4", "GalaxyBuds3Pro" match cleanly.
    private static let compactAliasEntries: [(compact: String, spec: Spec)] = {
        var entries: [(compact: String, spec: Spec)] = []
        var seen = Set<String>()
        for entry in normalizedAliasEntries {
            let compact = entry.alias.replacingOccurrences(of: " ", with: "")
            guard compact.count >= 5 else { continue }
            let dedupe = "\(compact)|\(entry.spec.canonicalKey)"
            if seen.insert(dedupe).inserted {
                entries.append((compact, entry.spec))
            }
        }
        return entries.sorted { lhs, rhs in
            if lhs.compact.count != rhs.compact.count {
                return lhs.compact.count > rhs.compact.count
            }
            return lhs.spec.releaseYear > rhs.spec.releaseYear
        }
    }()

    private static let modelCodeTable: [String: Spec] = {
        var map: [String: Spec] = [:]
        for spec in allSpecs {
            for code in spec.modelCodes {
                map[code.lowercased()] = spec
            }
        }
        return map
    }()

    private static let bluetoothPIDTable: [UInt16: Spec] = {
        var map: [UInt16: Spec] = [:]
        for spec in allSpecs {
            for pid in spec.bluetoothPIDs {
                map[pid] = spec
            }
        }
        return map
    }()

    private static let internalIDTable: [String: Spec] = {
        var map: [String: Spec] = [:]
        for spec in allSpecs {
            for id in spec.internalIDs {
                map[id.lowercased()] = spec
            }
        }
        return map
    }()

    private static let canonicalSpecTable: [String: Spec] = {
        var map: [String: Spec] = [:]
        map.reserveCapacity(allSpecs.count)
        for spec in allSpecs {
            map[spec.canonicalKey] = spec
        }
        return map
    }()

    private static let searchableSpecs: [(spec: Spec, haystack: String)] = {
        allSpecs.map { spec in
            var parts: [String] = [spec.productName, spec.family.rawValue, spec.brandKey]
            parts.append(contentsOf: spec.modelCodes)
            parts.append(contentsOf: spec.matchAliases)
            return (spec, parts.joined(separator: "\u{1F}").lowercased())
        }
    }()

    static func spec(forCanonicalKey key: String) -> Spec? {
        canonicalSpecTable[key]
    }

    static func searchSpecs(matching rawQuery: String) -> [Spec] {
        let q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return allSpecs }
        return searchableSpecs.compactMap { entry in
            entry.haystack.contains(q) ? entry.spec : nil
        }
    }

    static func updatedArtworkDeviceID(for storedID: String) -> String? {
        let fields = storedID.components(separatedBy: "|")
        guard fields.count == 4, fields[0] == "headphone", spec(forCanonicalKey: fields[3]) == nil else { return nil }
        let hardwareFields = fields[3].split(separator: "/", maxSplits: 1)
        guard let resolved = resolve(
            name: fields[1],
            manufacturer: fields[2],
            model: hardwareFields.first.map(String.init),
            hardwareVersion: hardwareFields.dropFirst().first.map(String.init)
        ), resolved.id != storedID else { return nil }

        switch resolved.id.split(separator: "|", omittingEmptySubsequences: false).last {
        case "huawei-freeclip-2", "shokz-opendots-2", "edifier-x3-air", "redmi-buds-se", "vivo-tws-a4":
            return resolved.id
        default:
            return nil
        }
    }

    static func resolve(
        name rawName: String?,
        manufacturer rawMaker: String?,
        model rawModel: String?,
        hardwareVersion rawHardware: String?,
        firmwareVersion rawFirmware: String? = nil,
        localIdentifier rawLocalID: String? = nil
    ) -> Headphones? {
        let name = clean(rawName)
        let maker = clean(rawMaker)
        let model = clean(rawModel)
        let hardware = clean(rawHardware)
        let firmware = clean(rawFirmware)
        let localID = clean(rawLocalID)

        guard !name.isEmpty || !model.isEmpty || !hardware.isEmpty else { return nil }

        // Strong recorder model/hardware identifiers (e.g. iPhone18,2, iPad16,3, Watch7,5, Mac14,2) always reject.
        if isRecorderHardwareIdentifier(model) || isRecorderHardwareIdentifier(hardware) {
            return nil
        }

        let sanitizedName = sanitizeBluetoothDisplayName(name)
        let matchableName = stripOwnerPossessive(sanitizedName)
        let (extractedVID, extractedPID) = extractBluetoothVIDAndPID(
            model: model,
            hardware: hardware,
            name: name,
            localIdentifier: localID
        )
        let matchedSpec = matchSpec(
            pid: extractedPID,
            model: model,
            hardware: hardware,
            name: matchableName,
            rawName: name,
            localIdentifier: localID
        )

        // When no authoritative headphone spec/PID/VID matched, filter out generic phone/watch/computer recorder names.
        if matchedSpec == nil && extractedPID == nil && extractedVID == nil && (isRecorderName(name) || isRecorderName(model)) {
            return nil
        }

        // Resolve universal brand knowledge graph (95+ world brands + Bluetooth SIG VID)
        let inferredBrand = inferWorldBrand(
            vid: extractedVID,
            name: matchableName,
            manufacturer: maker,
            model: model,
            hardware: hardware
        )

        // Always prefer official product name when matched to an authoritative spec; otherwise use sanitized BT name (unifies LE_ / (4A2F) duplicates!).
        let displayName: String = {
            if let product = matchedSpec?.productName {
                return product
            }
            if !sanitizedName.isEmpty && !isRawCodeIdentifier(sanitizedName) {
                return sanitizedName
            }
            if !name.isEmpty && !isRawCodeIdentifier(name) {
                return name
            }
            if !name.isEmpty { return name }
            return model.isEmpty ? hardware : model
        }()

        let visualKind = matchedSpec?.visualKind ?? inferVisualKind(
            name: matchableName.isEmpty ? displayName : matchableName,
            model: model,
            maker: maker.isEmpty ? (inferredBrand?.canonicalMaker ?? "") : maker
        )

        let hardwareSlot: String
        let brandSlot: String
        if let spec = matchedSpec {
            hardwareSlot = spec.canonicalKey
            brandSlot = spec.brandKey
        } else if let pid = extractedPID {
            hardwareSlot = String(format: "pid-0x%04x", pid)
            brandSlot = inferredBrand?.brandKey ?? (maker.lowercased().contains("apple") ? "apple" : maker.lowercased())
        } else {
            hardwareSlot = [model.lowercased(), hardware.lowercased()]
                .filter { !$0.isEmpty }
                .joined(separator: "/")
            brandSlot = inferredBrand?.brandKey ?? maker.lowercased()
        }

        let id = [
            "headphone",
            displayName.lowercased(),
            brandSlot,
            hardwareSlot
        ].joined(separator: "|")

        let formattedPID: String? = {
            if let pid = extractedPID {
                return String(format: "0x%04X", pid)
            }
            return matchedSpec?.primaryPID
        }()

        let explicitCode: String? = {
            if let explicit = extractAppleModelNumber(from: [model, hardware, name]) {
                return explicit
            }
            if let specCode = matchedSpec?.canonicalCode {
                return specCode
            }
            if let pid = formattedPID {
                return pid
            }
            if !model.isEmpty && model.caseInsensitiveCompare(displayName) != .orderedSame {
                return model
            }
            if !hardware.isEmpty && hardware.caseInsensitiveCompare(displayName) != .orderedSame {
                return hardware
            }
            return nil
        }()

        let generationLabel: String? = {
            if let spec = matchedSpec {
                guard spec.generationKey != nil else { return nil }
                let gen = spec.generationLabel
                if displayName.localizedCaseInsensitiveContains(gen) { return nil }
                return gen
            }
            if !model.isEmpty && model.caseInsensitiveCompare(displayName) != .orderedSame {
                return model
            }
            if !hardware.isEmpty && hardware.caseInsensitiveCompare(displayName) != .orderedSame {
                return hardware
            }
            return nil
        }()

        let resolvedMaker: String? = {
            if !maker.isEmpty { return maker }
            if let spec = matchedSpec {
                return canonicalMakerName(forBrandKey: spec.brandKey) ?? spec.family.rawValue
            }
            return inferredBrand?.canonicalMaker
        }()

        // Brand artwork from Bluetooth SIG VID when Bluetooth name itself was nicknamed (e.g., "小黑" with Sony VID 0x012D).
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
            id: id,
            name: displayName,
            modelLabel: generationLabel,
            generationKey: generationLabel != nil ? matchedSpec?.generationKey : nil,
            modelCode: explicitCode,
            bluetoothPID: formattedPID,
            manufacturer: resolvedMaker,
            hardwareVersion: hardware.isEmpty ? nil : hardware,
            firmwareVersion: firmware.isEmpty ? nil : firmware,
            visualKind: visualKind,
            customAssetName: vidFallbackAsset
        )
    }

    // MARK: - Layer 1: Bluetooth Transport Sanitizer & Unicode Folding

    /// Strips Bluetooth transport affixes (`LE_`, `BLE-`, `_BLE`, `_L`/`_R`, `(4A2F)` MAC suffix) & folds full-width forms
    /// so duplicate HealthKit records (`LE_Sonos Ace` vs `Sonos Ace` vs `Sonos Ace (4A2F)`) unify cleanly.
    static func sanitizeBluetoothDisplayName(_ raw: String) -> String {
        var s = raw.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return "" }

        // Strip common Bluetooth Low-Energy / transport prefixes (case-insensitive)
        let prefixes = ["le_", "le-", "le ", "ble_", "ble-", "ble ", "bt_", "bt-", "[le] ", "[ble] "]
        var changed = true
        while changed {
            changed = false
            let lower = s.lowercased()
            for p in prefixes where lower.hasPrefix(p) {
                let candidate = String(s.dropFirst(p.count)).trimmingCharacters(in: .whitespaces)
                if !candidate.isEmpty {
                    s = candidate
                    changed = true
                    break
                }
            }
        }

        // Strip trailing transport suffixes ("_LE", "-LE", " (BLE)", " (LE)", "_BLE", "-BLE", "_L", "_R", " - Find My")
        let suffixes = [" (ble)", " (le)", " [ble]", " [le]", "_ble", "-ble", "_le", "-le", " - find my", " find my"]
        changed = true
        while changed {
            changed = false
            let lower = s.lowercased()
            for suf in suffixes where lower.hasSuffix(suf) {
                let candidate = String(s.dropLast(suf.count)).trimmingCharacters(in: .whitespaces)
                if !candidate.isEmpty {
                    s = candidate
                    changed = true
                    break
                }
            }
        }

        // Strip trailing 4-to-6 hex MAC address suffix in parentheses/brackets, e.g. "Galaxy Buds3 Pro (4A2F)" or "[A1B2]"
        if let openIdx = s.lastIndex(where: { $0 == "(" || $0 == "[" }),
           let lastChar = s.last,
           (s[openIdx] == "(" && lastChar == ")") || (s[openIdx] == "[" && lastChar == "]") {
            let inner = s[s.index(after: openIdx)..<s.index(before: s.endIndex)]
                .replacingOccurrences(of: ":", with: "")
                .replacingOccurrences(of: "-", with: "")
                .trimmingCharacters(in: .whitespaces)
            let isHexMAC = (4...6).contains(inner.count) && inner.allSatisfy { $0.isHexDigit }
            if isHexMAC {
                let candidate = String(s[..<openIdx]).trimmingCharacters(in: .whitespaces)
                if !candidate.isEmpty { s = candidate }
            }
        }

        // Collapse multiple spaces
        while s.contains("  ") {
            s = s.replacingOccurrences(of: "  ", with: " ")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Strips personal owner prefixes (`John's `, `张三的`, `我的`, `【我的】`, `太郎の`) for model matching only.
    private static func stripOwnerPossessive(_ s: String) -> String {
        var out = s
        // Strip leading bracket tags like "【我的】"
        if out.hasPrefix("【"), let close = out.firstIndex(of: "】") {
            let rest = String(out[out.index(after: close)...]).trimmingCharacters(in: .whitespaces)
            if !rest.isEmpty { out = rest }
        }
        // English possessive: "John's AirPods Pro" -> "AirPods Pro"
        if let range = out.range(of: "'s ", options: .caseInsensitive) {
            let rest = String(out[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            if rest.count >= 3 { out = rest }
        }
        // CJK possessive: "张三的华为FreeBuds Pro 4" / "小明的 AirPods 4" / "太郎のAirPods"
        for marker in ["的", "の", "의 "] {
            if let range = out.range(of: marker) {
                let prefixLen = out.distance(from: out.startIndex, to: range.lowerBound)
                let rest = String(out[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if prefixLen <= 8 && rest.count >= 3 {
                    out = rest
                    break
                }
            }
        }
        return out
    }

    private struct CompiledWorldBrandEntry: Sendable {
        let entry: WorldBrandEntry
        let compiledKeywords: [(norm: String, isPrefix: Bool)]
    }

    private static let compiledWorldBrandEntries: [CompiledWorldBrandEntry] = {
        worldBrandRegistry.map { entry in
            let kws: [(String, Bool)] = entry.keywords.compactMap { kw in
                let isPrefix = kw.hasSuffix("*")
                let rawKW = isPrefix ? String(kw.dropLast()) : kw
                let normKW = normalizeMatchText(rawKW)
                return normKW.isEmpty ? nil : (normKW, isPrefix)
            }
            return CompiledWorldBrandEntry(entry: entry, compiledKeywords: kws)
        }
    }()

    private static func inferWorldBrand(
        vid: UInt16?,
        name: String,
        manufacturer: String,
        model: String,
        hardware: String
    ) -> WorldBrandEntry? {
        let joined = normalizeMatchText([name, manufacturer, model, hardware].joined(separator: " "))
        if !joined.isEmpty {
            for compiled in compiledWorldBrandEntries {
                for kw in compiled.compiledKeywords {
                    if containsWholeAlias(kw.norm, in: joined, requireTrailingBoundary: !kw.isPrefix) {
                        return compiled.entry
                    }
                }
            }
        }
        if let vid, let info = bluetoothVIDTable[vid], let entry = worldBrandByKey[info.brandKey] {
            return entry
        }
        return nil
    }

    private static func clean(_ text: String?) -> String {
        text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func isRecorderHardwareIdentifier(_ field: String) -> Bool {
        let lower = field.lowercased()
        guard !lower.isEmpty else { return false }
        let prefixes = [
            "iphone", "ipad", "watch", "macbook", "macmini", "macpro", "macstudio", "imac", "appletv", "realitydevice"
        ]
        if prefixes.contains(where: { lower.hasPrefix($0) }) { return true }
        // Apple Silicon Mac identifiers like "Mac14,2", "Mac15,10"
        if lower.hasPrefix("mac"), let firstAfter = lower.dropFirst(3).first, firstAfter.isNumber {
            return true
        }
        return false
    }

    private static func isRecorderName(_ field: String) -> Bool {
        let lower = field.lowercased()
        guard !lower.isEmpty else { return false }
        let exact: Set<String> = [
            "iphone", "ipad", "apple watch", "watch", "mac", "imac", "macbook", "mac mini", "mac pro", "mac studio"
        ]
        if exact.contains(lower) { return true }
        return ["iphone", "ipad", "apple watch", "macbook", "mac mini", "mac studio", "mac pro", "imac"]
            .contains(where: lower.contains)
            || lower.hasPrefix("watch")
    }

    private static func isRawCodeIdentifier(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.hasPrefix("0x") && lower.count >= 6 { return true }
        if lower.hasPrefix("device1,") || lower.hasPrefix("iprod") || lower.hasPrefix("audio") { return true }
        if lower.count == 5, lower.first == "a", lower.dropFirst().allSatisfy(\.isNumber) { return true }
        if lower.count == 4, let value = UInt16(lower, radix: 16), bluetoothPIDTable[value] != nil { return true }
        return false
    }

    private static func extractBluetoothVIDAndPID(
        model: String,
        hardware: String,
        name: String,
        localIdentifier: String
    ) -> (vid: UInt16?, pid: UInt16?) {
        let separators = CharacterSet(charactersIn: " ,;:()[]/_-\\|=")
        var foundVID: UInt16?
        var foundPID: UInt16?

        for field in [model, hardware, localIdentifier, name] where !field.isEmpty {
            let tokens = field.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }
            var hexValues: [UInt16] = []
            for token in tokens where token.hasPrefix("0x") {
                let hexPart = String(token.dropFirst(2))
                if (3...4).contains(hexPart.count), let value = UInt16(hexPart, radix: 16) {
                    hexValues.append(value)
                }
            }
            // Pair format like "0x004C,0x2014" or "0x012D,0x0DF0" -> first is VID, second is PID
            if hexValues.count >= 2 {
                if foundVID == nil, bluetoothVIDTable[hexValues[0]] != nil {
                    foundVID = hexValues[0]
                }
                if foundPID == nil, hexValues[0] == 0x004C,
                   (bluetoothPIDTable[hexValues[1]] != nil || (0x2000...0x20FF).contains(hexValues[1])) {
                    foundPID = hexValues[1]
                }
            }
            for value in hexValues {
                if foundVID == nil, bluetoothVIDTable[value] != nil {
                    foundVID = value
                }
                if foundPID == nil, value != 0x004C,
                   (bluetoothPIDTable[value] != nil || (0x2000...0x20FF).contains(value)) {
                    foundPID = value
                }
            }
        }

        if foundPID == nil {
            for field in [hardware, model, localIdentifier, name] where !field.isEmpty {
                let lower = field.lowercased()
                for prefix in ["device1,", "audio1,"] {
                    if let range = lower.range(of: prefix) {
                        let digits = lower[range.upperBound...].prefix(while: \.isNumber)
                        if let dec = UInt16(digits), bluetoothPIDTable[dec] != nil || (0x2000...0x20FF).contains(dec) {
                            foundPID = dec
                            foundVID = foundVID ?? 0x004C
                            break
                        }
                    }
                }
            }
        }

        if foundPID == nil {
            for field in [model, hardware] where !field.isEmpty {
                let tokens = field.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }
                for token in tokens where token.count == 4 {
                    if let value = UInt16(token, radix: 16), bluetoothPIDTable[value] != nil {
                        foundPID = value
                        break
                    }
                }
            }
        }

        return (foundVID, foundPID)
    }

    private static func matchSpec(
        pid: UInt16?,
        model: String,
        hardware: String,
        name: String,
        rawName: String,
        localIdentifier: String
    ) -> Spec? {
        let candidates = [model, hardware, name, rawName, localIdentifier]
        let separators = CharacterSet(charactersIn: " ,;:()[]/_-\\|=")

        for raw in candidates where !raw.isEmpty {
            let lowered = raw.lowercased()
            if let hit = modelCodeTable[lowered] { return hit }
            for token in lowered.components(separatedBy: separators) where !token.isEmpty {
                if let hit = modelCodeTable[token] { return hit }
            }
        }

        if let pid, let hit = bluetoothPIDTable[pid] {
            return hit
        }

        // Preserve commas inside internal identifiers (e.g. "(iProd8,1)", "[AirPodsPro1,2]").
        let internalSeparators = CharacterSet(charactersIn: " ;:()[]/_-\\|=")
        for raw in candidates where !raw.isEmpty {
            let lowered = raw.lowercased()
            if let hit = internalIDTable[lowered] { return hit }
            for token in lowered.components(separatedBy: internalSeparators) where !token.isEmpty {
                let trimmed = token.trimmingCharacters(in: CharacterSet(charactersIn: ","))
                if let hit = internalIDTable[trimmed] { return hit }
            }
        }

        let joined = [model, hardware, name, rawName]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .precomposedStringWithCompatibilityMapping
            .lowercased()
        let compactJoined = joined.replacingOccurrences(of: " ", with: "")
        // Beats Studio Buds + uses a '+' punctuation character stripped by normalizeMatchText, so match it explicitly first.
        if joined.contains("studio buds+") || joined.contains("studio buds +") || joined.contains("studio buds plus") {
            return spec(forCanonicalKey: "beats-studio-buds-plus")
        }
        if joined.contains("airpods pro") || compactJoined.contains("airpodspro") {
            if joined.contains("pro 3") || compactJoined.contains("pro3") || joined.contains("pro iii")
                || joined.contains("3rd") || compactJoined.contains("第三代") || compactJoined.contains("第3代") || compactJoined.contains("3代") {
                return spec(forCanonicalKey: "airpods-pro-3")
            }
            if joined.contains("usb-c") || joined.contains("usbc") || joined.contains("usb c") {
                return spec(forCanonicalKey: "airpods-pro-2-usbc")
            }
            if joined.contains("pro 2") || compactJoined.contains("pro2") || joined.contains("pro ii")
                || joined.contains("2nd") || compactJoined.contains("第二代") || compactJoined.contains("第2代") || compactJoined.contains("2代") {
                return Spec(
                    canonicalKey: "airpods-pro-2", family: .airPods, brandKey: "apple",
                    productName: "AirPods Pro 2", generationKey: "catalog.gen2", fallbackGeneration: "第 2 代", releaseYear: 2022,
                    modelCodes: [], bluetoothPIDs: [], internalIDs: [], visualKind: .airPodsPro
                )
            }
            if joined.contains("pro 1") || compactJoined.contains("pro1")
                || joined.contains("1st") || compactJoined.contains("第一代") || compactJoined.contains("第1代") || compactJoined.contains("1代") {
                return spec(forCanonicalKey: "airpods-pro-1")
            }
        }
        if joined.contains("airpods max") || compactJoined.contains("airpodsmax") {
            if joined.contains("max 2") || compactJoined.contains("max2") || joined.contains("max ii")
                || joined.contains("2nd") || compactJoined.contains("第二代") || compactJoined.contains("第2代") || compactJoined.contains("2代") {
                return spec(forCanonicalKey: "airpods-max-2")
            }
            if joined.contains("usb-c") || joined.contains("usbc") || joined.contains("usb c") {
                return spec(forCanonicalKey: "airpods-max-usbc")
            }
        }
        if joined.contains("airpods 5") || compactJoined.contains("airpods5") || (joined.contains("airpods") && (joined.contains("5th") || compactJoined.contains("第五代") || compactJoined.contains("第5代") || compactJoined.contains("5代"))) {
            if joined.contains("wireless") || joined.contains("无线") {
                return spec(forCanonicalKey: "airpods-5-wireless")
            }
            return spec(forCanonicalKey: "airpods-5")
        }
        if joined.contains("airpods 4") || compactJoined.contains("airpods4") || (joined.contains("airpods") && (joined.contains("4th") || compactJoined.contains("第四代") || compactJoined.contains("第4代") || compactJoined.contains("4代"))) {
            if joined.contains("anc") || joined.contains("noise cancellation") || joined.contains("降噪") {
                return spec(forCanonicalKey: "airpods-4-anc")
            }
            return spec(forCanonicalKey: "airpods-4")
        }
        if joined.contains("airpods 3") || compactJoined.contains("airpods3") || (joined.contains("airpods") && !joined.contains("pro") && (joined.contains("3rd") || compactJoined.contains("第三代") || compactJoined.contains("第3代") || compactJoined.contains("3代"))) {
            return spec(forCanonicalKey: "airpods-3")
        }
        if joined.contains("airpods 2") || compactJoined.contains("airpods2") || (joined.contains("airpods") && !joined.contains("pro") && !joined.contains("max") && (joined.contains("2nd") || compactJoined.contains("第二代") || compactJoined.contains("第2代") || compactJoined.contains("2代"))) {
            return spec(forCanonicalKey: "airpods-2")
        }
        if joined.contains("airpods 1") || compactJoined.contains("airpods1") || (joined.contains("airpods") && !joined.contains("pro") && !joined.contains("max") && (joined.contains("1st") || compactJoined.contains("第一代") || compactJoined.contains("第1代") || compactJoined.contains("1代"))) {
            return spec(forCanonicalKey: "airpods-1")
        }

        // Layer 3A: Word-boundary guarded longest-alias-first match (including Roman<->Arabic normalized pass)
        let normalizedJoined = normalizeMatchText(joined)
        let romanFoldedJoined = foldRomanNumerals(normalizedJoined)
        for haystack in (romanFoldedJoined == normalizedJoined ? [normalizedJoined] : [normalizedJoined, romanFoldedJoined]) where !haystack.isEmpty {
            for entry in normalizedAliasEntries {
                if containsWholeAlias(entry.alias, in: haystack) {
                    return entry.spec
                }
            }
        }

        // Compact only within a field so the sanitised and raw names keep their boundaries.
        let compactFields = Set([model, hardware, name, rawName].map {
            normalizeMatchText($0).replacingOccurrences(of: " ", with: "")
        })
        for entry in compactAliasEntries {
            if compactFields.contains(entry.compact) || containsWholeAlias(entry.compact, in: normalizedJoined) {
                return entry.spec
            }
        }

        return nil
    }

    private static func foldRomanNumerals(_ normalized: String) -> String {
        let tokens = normalized.split(separator: " ").map(String.init)
        guard tokens.count >= 2 else { return normalized }
        let mapped = tokens.map { tok -> String in
            switch tok {
            case "ii": return "2"
            case "iii": return "3"
            case "iv": return "4"
            case "v": return "5"
            default: return tok
            }
        }
        return mapped.joined(separator: " ")
    }

    private static func normalizeMatchText(_ text: String) -> String {
        let folded = text.precomposedStringWithCompatibilityMapping
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .init(identifier: "en_US_POSIX"))
            .lowercased()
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
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: alias, range: searchStart..<haystack.endIndex) {
            let leadingOK: Bool = {
                guard range.lowerBound > haystack.startIndex else { return true }
                let prev = haystack[haystack.index(before: range.lowerBound)]
                let first = alias.first!
                // Require non-ASCII-alphanumeric boundary when alias starts with ASCII letter/digit
                if first.isASCII && (first.isLetter || first.isNumber) {
                    return !(prev.isASCII && (prev.isLetter || prev.isNumber))
                }
                return true
            }()
            let trailingOK: Bool = {
                guard requireTrailingBoundary else { return true }
                guard range.upperBound < haystack.endIndex else { return true }
                let next = haystack[range.upperBound]
                let last = alias.last!
                if last.isASCII && (last.isLetter || last.isNumber) {
                    return !(next.isASCII && (next.isLetter || next.isNumber))
                }
                return true
            }()
            if leadingOK && trailingOK { return true }
            searchStart = haystack.index(after: range.lowerBound)
        }
        return false
    }

    private static func extractAppleModelNumber(from candidates: [String]) -> String? {
        for raw in candidates where !raw.isEmpty {
            let tokens = raw.uppercased().components(separatedBy: CharacterSet(charactersIn: " ,;:()[]/_-\\|="))
            for token in tokens {
                if token.count == 5, token.first == "A", token.dropFirst().allSatisfy(\.isNumber) {
                    return token
                }
            }
        }
        return nil
    }

    // MARK: - Layer 5: Multi-Lingual Acoustic Form-Factor Classifier

    private static func inferVisualKind(name: String, model: String, maker: String) -> HeadphoneVisualKind {
        let joined = "\(name) \(model) \(maker)".precomposedStringWithCompatibilityMapping.lowercased()
        let clipCues = ["耳夹", "夹耳", "ear clip", "earclip", "freeclip", "flyclip", "opendots", "open dots", "lolliclip"]
        if clipCues.contains(where: joined.contains) || containsWholeAlias("clip", in: joined) || containsWholeAlias("clips", in: joined) {
            return .genericEarClip
        }

        // AirPods visual kinds are strictly reserved for Apple AirPods/EarPods — never assigned to third-party brands.
        if joined.contains("airpods max") { return .airPodsMax }
        if joined.contains("airpods pro") { return .airPodsPro }
        if joined.contains("airpods 5") || joined.contains("airpods 4") || joined.contains("airpods 3") || joined.contains("airpods (3") {
            return .airPodsOpen
        }
        if joined.contains("airpods") || joined.contains("earpods") { return .airPodsClassic }

        // 1. Explicit Over-Ear / On-Ear / Studio / Gaming Headset cues
        let overEarCues = [
            "freebuds studio", "头戴", "耳罩", "包耳", "监听", "游戏耳机",
            "wh-", "wh1000", "ath-m", "ath-sr", "ath-anc", "hd 4", "hd 5", "hd 6", "hd 8", "dt 7", "dt 8", "dt 9", "dt 1",
            "quietcomfort headphones", "over-ear", "on-ear", "headset", "headphones",
            "bathys", "sonos ace", "ontrac", "sonoflow", "crusher", "hesh",
            "arctis", "barracuda", "blackshark", "kraken", "cloud ", "virtuoso", "hs80", "maxwell",
            "major ", "monitor ", "accentum wireless", "accentum plus", "space one", "space q", "life q",
            "tour one", "w820", "w830", "wh950", "bowie h", "qcy h3", "qcy h4", "px7", "px8",
            "beoplay h", "amiron", "aventho", "aonic 50", "aonic 40", "mw75", "mh40", "mu7", "stax spirit",
            "pulse elite", "pulse 3d", "g pro x", "g733", "g435", "zone vibe", "evolve2", "stealth 700", "a50"
        ]
        if overEarCues.contains(where: joined.contains) {
            return .studioOverEar
        }

        // 2. Open-Ear / Ear-Hook / Bone-Conduction cues
        let openEarCues = [
            "freearc", "openwear", "openrun", "openfit", "openswim", "openmove", "opencomm",
            "ultra open", "earbuds open", "ows", "oladance", "cleer arc", "nank", "runner pro", "oe pro", "oe mix",
            "purfree", "crossky", "bowie eli", "aerofit", "sanag z", "soundgear",
            "耳挂", "挂耳", "骨传导", "气传导", "开放式", "不入耳"
        ]
        if openEarCues.contains(where: joined.contains) {
            return .genericOpenEar
        }

        // 3. In-Ear / TWS / IEM cues
        let inEarCues = [
            "earbuds", "buds", "pods", "wf-", "wf1000", "linkbuds", "tws", "in-ear", "iem",
            "fit pro", "powerbeats", "freebuds", "enco", "meizu live", "meizu pop", "blus",
            "ath-twx", "ath-cks", "eah-az", "perl", "gemini", "mw09", "mw08", "pi8", "pi7", "pi6", "pi5",
            "beoplay ex", "beoplay eq", "beoplay e8", "beoplay eleven", "mtw", "true wireless",
            "elite 10", "elite 8", "elite 7", "elite 5", "elite 4", "hammerhead", "cetra", "pulse explore",
            "space travel", "太空漫游", "golden ages", "梦回", "melobuds", "ailybuds", "bowie m", "wm0",
            "comfobuds", "pistonbuds", "neobuds", "lolli", "motif", "minor", "liberty", "space a40",
            "fokus", "melomania", "ze8000", "ze3000", "se215", "se846", "nothing ear", "capsule3", "air4",
            "fw5", "fw3", "hitune", "入耳", "真无线", "半入耳"
        ]
        if inEarCues.contains(where: joined.contains) {
            return .genericInEar
        }
        return .studioOverEar
    }
}
