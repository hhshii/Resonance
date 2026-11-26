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
    case airPodsPro       // AirPods Pro (1st gen / 2nd gen) / in-ear Beats
    case airPodsMax       // AirPods Max (1st gen / USB-C / Max 2)
    case airPodsOpen      // AirPods 3 / AirPods 4 / AirPods 4 ANC / AirPods 5
    case airPodsClassic   // AirPods 1 / AirPods 2 / EarPods
    case studioOverEar    // Beats over-ear / Sony / Bose / generic over-ear
    case unknown          // Unknown / missing metadata

    var assetName: String {
        switch self {
        case .airPodsProCase: "HardwareAirPodsPro2"
        case .airPodsPro: "HardwareAirPodsPro"
        case .airPodsMax: "HardwareAirPodsMax"
        case .airPodsOpen: "HardwareAirPodsOpen"
        case .airPodsClassic: "HardwareAirPodsClassic"
        case .studioOverEar: "HardwareHeadphonesStudio"
        case .unknown: "HardwareHeadphonesStudio"
        }
    }

    var fallbackSymbol: String {
        switch self {
        case .airPodsPro, .airPodsProCase: "airpodspro"
        case .airPodsMax: "airpodsmax"
        case .airPodsOpen: "airpods.gen3"
        case .airPodsClassic: "airpods"
        case .studioOverEar: "headphones"
        case .unknown: "headphones"
        }
    }
}

extension Headphones {
    /// Generation-specific no-case studio hardware asset name (falls back cleanly to `visualKind.assetName`).
    var productAssetName: String {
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
            return visualKind.assetName
        }
    }
}

struct HeadphoneCatalog {
    enum Family: String, Sendable, Hashable {
        case airPods = "AirPods"
        case beats = "Beats"
        case appleWired = "Apple Wired"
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
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "powerbeats-pro-2", family: .beats, brandKey: "beats",
            productName: "Powerbeats Pro 2", generationKey: "catalog.gen2_h2", fallbackGeneration: "第 2 代 · H2", releaseYear: 2025,
            modelCodes: ["A3157", "A3158", "A3159", "A3160"],
            bluetoothPIDs: [0x201D],
            internalIDs: ["powerb3,1"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-solo-buds", family: .beats, brandKey: "beats",
            productName: "Beats Solo Buds", generationKey: nil, fallbackGeneration: "Solo Buds", releaseYear: 2024,
            modelCodes: ["A3150", "A3151", "A3152", "A3153"],
            bluetoothPIDs: [0x2026],
            internalIDs: ["beatssolobuds1,1"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-solo-4", family: .beats, brandKey: "beats",
            productName: "Beats Solo 4", generationKey: nil, fallbackGeneration: "Solo 4", releaseYear: 2024,
            modelCodes: ["A3140"],
            bluetoothPIDs: [0x2025],
            internalIDs: ["beatssolo4,1"],
            visualKind: .studioOverEar
        ),
        Spec(
            canonicalKey: "beats-studio-pro", family: .beats, brandKey: "beats",
            productName: "Beats Studio Pro", generationKey: nil, fallbackGeneration: "Studio Pro", releaseYear: 2023,
            modelCodes: ["A2924"],
            bluetoothPIDs: [0x2017],
            internalIDs: ["beatsstudiopro1,1"],
            visualKind: .studioOverEar
        ),
        Spec(
            canonicalKey: "beats-studio-buds-plus", family: .beats, brandKey: "beats",
            productName: "Beats Studio Buds +", generationKey: nil, fallbackGeneration: "Studio Buds +", releaseYear: 2023,
            modelCodes: ["A2871", "A2872", "A2870"],
            bluetoothPIDs: [0x2016],
            internalIDs: ["beatsstudiobuds1,2"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-fit-pro", family: .beats, brandKey: "beats",
            productName: "Beats Fit Pro", generationKey: nil, fallbackGeneration: "Fit Pro", releaseYear: 2021,
            modelCodes: ["A2576", "A2577", "A2578"],
            bluetoothPIDs: [0x2012],
            internalIDs: ["beatsfitpro1,1", "audio2,2"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-studio-buds", family: .beats, brandKey: "beats",
            productName: "Beats Studio Buds", generationKey: nil, fallbackGeneration: "Studio Buds", releaseYear: 2021,
            modelCodes: ["A2512", "A2513", "A2514"],
            bluetoothPIDs: [0x2011],
            internalIDs: ["beatsstudiobuds1,1"],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-flex", family: .beats, brandKey: "beats",
            productName: "Beats Flex", generationKey: nil, fallbackGeneration: "Flex", releaseYear: 2020,
            modelCodes: ["A2295"],
            bluetoothPIDs: [0x2010],
            internalIDs: [],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "powerbeats-4", family: .beats, brandKey: "beats",
            productName: "Powerbeats", generationKey: "catalog.gen4", fallbackGeneration: "第 4 代", releaseYear: 2020,
            modelCodes: ["A2015"],
            bluetoothPIDs: [0x200D],
            internalIDs: [],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-solo-pro", family: .beats, brandKey: "beats",
            productName: "Beats Solo Pro", generationKey: nil, fallbackGeneration: "Solo Pro", releaseYear: 2019,
            modelCodes: ["A1881"],
            bluetoothPIDs: [0x200C],
            internalIDs: [],
            visualKind: .studioOverEar
        ),
        Spec(
            canonicalKey: "powerbeats-pro", family: .beats, brandKey: "beats",
            productName: "Powerbeats Pro", generationKey: "catalog.gen1", fallbackGeneration: "第 1 代", releaseYear: 2019,
            modelCodes: ["A2047", "A2048"],
            bluetoothPIDs: [0x200B],
            internalIDs: [],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "beats-studio3", family: .beats, brandKey: "beats",
            productName: "Beats Studio3 Wireless", generationKey: nil, fallbackGeneration: "Studio3 Wireless", releaseYear: 2017,
            modelCodes: ["A1914"],
            bluetoothPIDs: [0x2009, 0x2007],
            internalIDs: [],
            visualKind: .studioOverEar
        ),
        Spec(
            canonicalKey: "beats-solo3", family: .beats, brandKey: "beats",
            productName: "Beats Solo3 Wireless", generationKey: nil, fallbackGeneration: "Solo3 Wireless", releaseYear: 2016,
            modelCodes: ["A1796"],
            bluetoothPIDs: [0x2006],
            internalIDs: [],
            visualKind: .studioOverEar
        ),
        Spec(
            canonicalKey: "beats-x", family: .beats, brandKey: "beats",
            productName: "BeatsX", generationKey: nil, fallbackGeneration: "BeatsX", releaseYear: 2017,
            modelCodes: ["A1763"],
            bluetoothPIDs: [0x2005],
            internalIDs: [],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "powerbeats-3", family: .beats, brandKey: "beats",
            productName: "Powerbeats3 Wireless", generationKey: nil, fallbackGeneration: "Powerbeats3 Wireless", releaseYear: 2016,
            modelCodes: ["A1747"],
            bluetoothPIDs: [0x2003],
            internalIDs: [],
            visualKind: .airPodsPro
        ),
        Spec(
            canonicalKey: "earpods-usbc", family: .appleWired, brandKey: "apple",
            productName: "EarPods (USB-C)", generationKey: nil, fallbackGeneration: "USB-C", releaseYear: 2023,
            modelCodes: ["A3046"],
            bluetoothPIDs: [],
            internalIDs: [],
            visualKind: .airPodsClassic
        ),
        Spec(
            canonicalKey: "earpods-wired", family: .appleWired, brandKey: "apple",
            productName: "EarPods", generationKey: "catalog.wired", fallbackGeneration: "有线版", releaseYear: 2016,
            modelCodes: ["A1748"],
            bluetoothPIDs: [],
            internalIDs: [],
            visualKind: .airPodsClassic
        )
    ]

    static let allSpecs: [Spec] = allAirPods + allBeatsAndWired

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

    static func spec(forCanonicalKey key: String) -> Spec? {
        allSpecs.first { $0.canonicalKey == key }
    }

    static func resolve(
        name rawName: String?,
        manufacturer rawMaker: String?,
        model rawModel: String?,
        hardwareVersion rawHardware: String?,
        firmwareVersion rawFirmware: String? = nil
    ) -> Headphones? {
        let name = clean(rawName)
        let maker = clean(rawMaker)
        let model = clean(rawModel)
        let hardware = clean(rawHardware)
        let firmware = clean(rawFirmware)

        guard !name.isEmpty || !model.isEmpty || !hardware.isEmpty else { return nil }

        // Strong recorder model/hardware identifiers (e.g. iPhone18,2, iPad16,3, Watch7,5, Mac14,2) always reject.
        if isRecorderHardwareIdentifier(model) || isRecorderHardwareIdentifier(hardware) {
            return nil
        }

        let extractedPID = extractBluetoothPID(model: model, hardware: hardware, name: name)
        let matchedSpec = matchSpec(pid: extractedPID, model: model, hardware: hardware, name: name)

        // When no authoritative headphone spec/PID matched, filter out generic phone/watch/computer recorder names.
        if matchedSpec == nil && extractedPID == nil && (isRecorderName(name) || isRecorderName(model)) {
            return nil
        }

        // Always prefer official Apple Store product name when matched to an authoritative Apple/Beats spec.
        let displayName: String = {
            if let product = matchedSpec?.productName {
                return product
            }
            if !name.isEmpty && !isRawCodeIdentifier(name) {
                return name
            }
            if !name.isEmpty { return name }
            return model.isEmpty ? hardware : model
        }()

        let visualKind = matchedSpec?.visualKind ?? inferVisualKind(name: displayName, model: model, maker: maker)

        let hardwareSlot: String
        let brandSlot: String
        if let spec = matchedSpec {
            hardwareSlot = spec.canonicalKey
            brandSlot = spec.brandKey
        } else if let pid = extractedPID {
            hardwareSlot = String(format: "pid-0x%04x", pid)
            brandSlot = maker.lowercased().contains("apple") ? "apple" : maker.lowercased()
        } else {
            hardwareSlot = [model.lowercased(), hardware.lowercased()]
                .filter { !$0.isEmpty }
                .joined(separator: "/")
            brandSlot = maker.lowercased()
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
                return spec.brandKey == "apple" ? "Apple Inc." : "Beats"
            }
            return nil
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
            visualKind: visualKind
        )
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

    private static func extractBluetoothPID(model: String, hardware: String, name: String) -> UInt16? {
        let separators = CharacterSet(charactersIn: " ,;:()[]/_-\\|=")

        for field in [model, hardware, name] where !field.isEmpty {
            let tokens = field.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }
            for token in tokens {
                if token.hasPrefix("0x") {
                    let hexPart = String(token.dropFirst(2))
                    if (3...4).contains(hexPart.count),
                       let value = UInt16(hexPart, radix: 16),
                       value != 0x004C {
                        if bluetoothPIDTable[value] != nil || (0x2000...0x20FF).contains(value) {
                            return value
                        }
                    }
                }
            }
        }

        for field in [hardware, model, name] where !field.isEmpty {
            let lower = field.lowercased()
            for prefix in ["device1,", "audio1,"] {
                if let range = lower.range(of: prefix) {
                    let digits = lower[range.upperBound...].prefix(while: \.isNumber)
                    if let dec = UInt16(digits), bluetoothPIDTable[dec] != nil || (0x2000...0x20FF).contains(dec) {
                        return dec
                    }
                }
            }
        }

        for field in [model, hardware] where !field.isEmpty {
            let tokens = field.lowercased().components(separatedBy: separators).filter { !$0.isEmpty }
            for token in tokens where token.count == 4 {
                if let value = UInt16(token, radix: 16), bluetoothPIDTable[value] != nil {
                    return value
                }
            }
        }

        return nil
    }

    private static func matchSpec(pid: UInt16?, model: String, hardware: String, name: String) -> Spec? {
        let candidates = [model, hardware, name]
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

        let joined = candidates.joined(separator: " ").lowercased()
        if joined.contains("airpods pro") {
            if joined.contains("pro 3") || joined.contains("3rd") || joined.contains("第三代") {
                return spec(forCanonicalKey: "airpods-pro-3")
            }
            if joined.contains("usb-c") || joined.contains("usbc") {
                return spec(forCanonicalKey: "airpods-pro-2-usbc")
            }
            if joined.contains("pro 2") || joined.contains("2nd") || joined.contains("第二代") {
                return Spec(
                    canonicalKey: "airpods-pro-2", family: .airPods, brandKey: "apple",
                    productName: "AirPods Pro", generationKey: "catalog.gen2", fallbackGeneration: "第 2 代", releaseYear: 2022,
                    modelCodes: [], bluetoothPIDs: [], internalIDs: [], visualKind: .airPodsPro
                )
            }
        }
        if joined.contains("airpods max") {
            if joined.contains("max 2") || joined.contains("2nd") || joined.contains("第二代") {
                return spec(forCanonicalKey: "airpods-max-2")
            }
            if joined.contains("usb-c") || joined.contains("usbc") {
                return spec(forCanonicalKey: "airpods-max-usbc")
            }
        }
        if joined.contains("airpods 5") {
            if joined.contains("wireless") || joined.contains("无线") {
                return spec(forCanonicalKey: "airpods-5-wireless")
            }
            return spec(forCanonicalKey: "airpods-5")
        }
        if joined.contains("airpods 4") {
            if joined.contains("anc") || joined.contains("降噪") {
                return spec(forCanonicalKey: "airpods-4-anc")
            }
            return spec(forCanonicalKey: "airpods-4")
        }
        return nil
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

    private static func inferVisualKind(name: String, model: String, maker: String) -> HeadphoneVisualKind {
        let joined = "\(name) \(model) \(maker)".lowercased()
        if joined.contains("airpods max") { return .airPodsMax }
        if joined.contains("airpods pro") { return .airPodsPro }
        if joined.contains("airpods 5") || joined.contains("airpods 4") || joined.contains("airpods 3") || joined.contains("airpods (3") {
            return .airPodsOpen
        }
        if joined.contains("airpods") || joined.contains("earpods") { return .airPodsClassic }
        if joined.contains("earbuds") || joined.contains("buds") || joined.contains("wf-") || joined.contains("fit pro") || joined.contains("powerbeats") {
            return .airPodsPro
        }
        return .studioOverEar
    }
}
