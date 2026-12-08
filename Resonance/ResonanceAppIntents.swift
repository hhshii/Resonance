import AppIntents
import Foundation

enum ListeningPeriodOption: String, AppEnum, Sendable {
    case week = "week"
    case month = "month"
    case all = "all"

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.period.type")

    static let caseDisplayRepresentations: [ListeningPeriodOption: DisplayRepresentation] = [
        .week: DisplayRepresentation(title: "intent.period.week"),
        .month: DisplayRepresentation(title: "intent.period.month"),
        .all: DisplayRepresentation(title: "intent.period.all"),
    ]
}

private enum IntentSnapshotLoader {
    static func loadFreshSnapshot() async -> ResonanceWidgetSnapshot? {
        let now = Date.now
        let calendar = Calendar.current
        if let cached = ResonanceWidgetBridge.load(),
           cached.isSameDay(as: now, calendar: calendar),
           now.timeIntervalSince(cached.generatedAt) < 900 {
            return cached
        }
        _ = await BackgroundRefreshCoordinator.shared.performBackgroundSync(reason: "app-intent")
        return ResonanceWidgetBridge.load()
    }
}

struct GetTodayListeningIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.today.title"
    static let description = IntentDescription("intent.today.desc")
    static let openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        guard let snap = await IntentSnapshotLoader.loadFreshSnapshot() else {
            let empty = L10n.tr("intent.error.no_data")
            return .result(value: empty, dialog: IntentDialog(stringLiteral: empty))
        }
        let now = Date.now
        let calendar = Calendar.current
        let seconds = snap.effectiveTodaySeconds(at: now, calendar: calendar)
        guard seconds > 0 else {
            let msg = L10n.tr("intent.today.dialog_empty")
            return .result(value: msg, dialog: IntentDialog(stringLiteral: msg))
        }
        var parts = [L10n.fmt("notifications.lead.today_fmt", L10n.duration(seconds))]
        if let db = snap.effectiveTodayDecibels(at: now, calendar: calendar) {
            parts.append(L10n.fmt("notifications.part.db_fmt", Int(db.rounded())))
        }
        if let top = snap.effectiveTodayTopDeviceName(at: now, calendar: calendar), !top.isEmpty {
            parts.append(L10n.fmt("notifications.part.top_device_fmt", top))
        }
        let summary = parts.joined(separator: " · ")
        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }
}

struct GetListeningSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.summary.title"
    static let description = IntentDescription("intent.summary.desc")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "intent.summary.param_period", default: .week)
    var period: ListeningPeriodOption

    static var parameterSummary: some ParameterSummary {
        Summary("intent.summary.summary \(\.$period)")
    }

    init() {
        self.period = .week
    }

    init(period: ListeningPeriodOption) {
        self.period = period
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        guard let snap = await IntentSnapshotLoader.loadFreshSnapshot() else {
            let empty = L10n.tr("intent.error.no_data")
            return .result(value: empty, dialog: IntentDialog(stringLiteral: empty))
        }
        let now = Date.now
        let calendar = Calendar.current
        let text: String
        switch period {
        case .week:
            let week = snap.week(at: now, calendar: calendar)
            if week.totalSeconds <= 0 {
                text = L10n.tr("notifications.body.no_record")
            } else {
                text = L10n.fmt("intent.summary.week_fmt", L10n.duration(week.totalSeconds), L10n.duration(week.dailyAverage))
            }
        case .month:
            let cutoff = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now)) ?? now
            let recent30 = snap.recent140Days.filter { calendar.startOfDay(for: $0.date) >= cutoff }
            let total = recent30.reduce(0.0) { $0 + $1.seconds }
            let active = recent30.filter { $0.seconds > 0 }.count
            if total <= 0 {
                text = L10n.tr("notifications.body.no_record")
            } else {
                text = L10n.fmt("intent.summary.month_fmt", L10n.duration(total), L10n.days(active))
            }
        case .all:
            if snap.allTimeSeconds <= 0 {
                text = L10n.tr("notifications.body.no_record")
            } else {
                text = L10n.fmt("intent.summary.all_fmt", L10n.duration(snap.allTimeSeconds), L10n.days(snap.allTimeActiveDays))
            }
        }
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}

struct GetHeadphoneStatsIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.headphone.title"
    static let description = IntentDescription("intent.headphone.desc")
    static let openAppWhenRun: Bool = false

    @Parameter(title: "intent.headphone.param_device")
    var headphone: HeadphoneSnapshotEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("intent.headphone.summary \(\.$headphone)")
    }

    init() {
        self.headphone = nil
    }

    init(headphone: HeadphoneSnapshotEntity?) {
        self.headphone = headphone
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        guard let snap = await IntentSnapshotLoader.loadFreshSnapshot(), !snap.topDevices.isEmpty else {
            let empty = L10n.tr("intent.error.no_data")
            return .result(value: empty, dialog: IntentDialog(stringLiteral: empty))
        }
        let target: WidgetDeviceSummary
        if let requested = headphone, let matched = snap.topDevices.first(where: { $0.id == requested.id }) {
            target = matched
        } else {
            target = snap.topDevices[0]
        }
        let msg = L10n.fmt(
            "intent.headphone.dialog_fmt",
            target.shortName,
            L10n.duration(target.seconds),
            L10n.sharePercent(target.share, maxFractionDigits: 0),
            L10n.days(target.activeDays)
        )
        return .result(value: msg, dialog: IntentDialog(stringLiteral: msg))
    }
}

struct ResonanceAppShortcuts: AppShortcutsProvider {
    static var shortcutTileColor: ShortcutTileColor { .blue }

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GetTodayListeningIntent(),
            phrases: [
                "查看 \(.applicationName) 今日聆听",
                "在 \(.applicationName) 看看今天听了多久",
            ],
            shortTitle: "intent.shortcut.today",
            systemImageName: "headphones"
        )
        AppShortcut(
            intent: GetListeningSummaryIntent(period: .week),
            phrases: [
                "查看 \(.applicationName) 本周聆听统计",
            ],
            shortTitle: "intent.shortcut.week",
            systemImageName: "chart.xyaxis.line"
        )
        AppShortcut(
            intent: GetHeadphoneStatsIntent(),
            phrases: [
                "查看 \(.applicationName) 主力耳机统计",
            ],
            shortTitle: "intent.shortcut.headphone",
            systemImageName: "airpodspro"
        )
        AppShortcut(
            intent: OpenResonanceSectionIntent(destination: .poster),
            phrases: [
                "在 \(.applicationName) 生成聆听海报",
            ],
            shortTitle: "intent.shortcut.poster",
            systemImageName: "square.and.arrow.up"
        )
    }
}
