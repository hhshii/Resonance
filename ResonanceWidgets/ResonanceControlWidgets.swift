import AppIntents
import SwiftUI
import WidgetKit

struct OpenTodayControlWidget: ControlWidget {
    static let kind = "ResonanceOpenTodayControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenResonanceSectionIntent(destination: .today)) {
                Label(L10n.tr("control.today.title"), systemImage: "headphones")
            }
        }
        .displayName(LocalizedStringResource("control.today.display_name"))
        .description(LocalizedStringResource("control.today.description"))
    }
}

struct OpenPosterControlWidget: ControlWidget {
    static let kind = "ResonanceOpenPosterControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenResonanceSectionIntent(destination: .poster)) {
                Label(L10n.tr("control.poster.title"), systemImage: "square.and.arrow.up")
            }
        }
        .displayName(LocalizedStringResource("control.poster.display_name"))
        .description(LocalizedStringResource("control.poster.description"))
    }
}
