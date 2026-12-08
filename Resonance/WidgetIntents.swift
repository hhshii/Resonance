import AppIntents
import Foundation

extension Notification.Name {
    static let resonanceDidEnqueueIntentDestination = Notification.Name("app.fawen.resonance.didEnqueueIntentDestination")
}

struct HeadphoneSnapshotEntity: AppEntity, Sendable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.entity.headphone")
    static let defaultQuery = HeadphoneSnapshotQuery()

    let id: String
    let name: String
    let subtitle: String?

    var displayRepresentation: DisplayRepresentation {
        if let subtitle, !subtitle.isEmpty {
            return DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)")
        }
        return DisplayRepresentation(title: "\(name)")
    }
}

struct HeadphoneSnapshotQuery: EntityQuery, EntityStringQuery, Sendable {
    func entities(for identifiers: [String]) async throws -> [HeadphoneSnapshotEntity] {
        let lookup = Dictionary(uniqueKeysWithValues: loadAll().map { ($0.id, $0) })
        return identifiers.compactMap { lookup[$0] }
    }

    func suggestedEntities() async throws -> [HeadphoneSnapshotEntity] {
        loadAll()
    }

    func entities(matching string: String) async throws -> [HeadphoneSnapshotEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return loadAll() }
        return loadAll().filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || ($0.subtitle?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private func loadAll() -> [HeadphoneSnapshotEntity] {
        guard let devices = ResonanceWidgetBridge.load()?.topDevices else { return [] }
        return devices.map {
            HeadphoneSnapshotEntity(id: $0.id, name: $0.shortName, subtitle: $0.subtitle)
        }
    }
}

struct HardwareSpotlightConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "intent.widget.hardware.title"
    static let description = IntentDescription("intent.widget.hardware.desc")

    @Parameter(title: "intent.widget.hardware.param_headphone")
    var headphone: HeadphoneSnapshotEntity?
}

enum ResonanceDestination: String, AppEnum, Sendable {
    case today = "today"
    case overview = "overview"
    case trend = "trend"
    case clock = "clock"
    case calendar = "calendar"
    case headphones = "headphones"
    case poster = "poster"

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.destination.type")

    static let caseDisplayRepresentations: [ResonanceDestination: DisplayRepresentation] = [
        .today: DisplayRepresentation(title: "intent.destination.today", image: .init(systemName: "sun.max.fill")),
        .overview: DisplayRepresentation(title: "intent.destination.overview", image: .init(systemName: "waveform")),
        .trend: DisplayRepresentation(title: "intent.destination.trend", image: .init(systemName: "chart.xyaxis.line")),
        .clock: DisplayRepresentation(title: "intent.destination.clock", image: .init(systemName: "clock")),
        .calendar: DisplayRepresentation(title: "intent.destination.calendar", image: .init(systemName: "calendar")),
        .headphones: DisplayRepresentation(title: "intent.destination.headphones", image: .init(systemName: "airpodspro")),
        .poster: DisplayRepresentation(title: "intent.destination.poster", image: .init(systemName: "square.and.arrow.up")),
    ]
}

struct OpenResonanceSectionIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.open.title"
    static let description = IntentDescription("intent.open.desc")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "intent.open.param_destination", default: .today)
    var destination: ResonanceDestination

    static var parameterSummary: some ParameterSummary {
        Summary("intent.open.summary \(\.$destination)")
    }

    init() {
        self.destination = .today
    }

    init(destination: ResonanceDestination) {
        self.destination = destination
    }

    func perform() async throws -> some IntentResult {
        let target = destination.rawValue
        ResonanceWidgetBridge.savePendingIntentDestination(target)
        await MainActor.run {
            NotificationCenter.default.post(name: .resonanceDidEnqueueIntentDestination, object: target)
        }
        return .result()
    }
}
