import SwiftUI
import WidgetKit

struct ResonanceWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ResonanceWidgetSnapshot?
    let isPreview: Bool

    var themeColor: WidgetThemeColor {
        WidgetThemeColor.resolved(snapshot?.themeColorRaw ?? "sapphire")
    }
}

struct ResonanceTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ResonanceWidgetEntry {
        ResonanceWidgetEntry(
            date: .now,
            snapshot: ResonanceWidgetSnapshot.placeholder(calendar: .current, now: .now),
            isPreview: true
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ResonanceWidgetEntry) -> Void) {
        if context.isPreview {
            let live = ResonanceWidgetBridge.load()
            let snap = live ?? ResonanceWidgetSnapshot.placeholder(calendar: .current, now: .now)
            completion(ResonanceWidgetEntry(date: .now, snapshot: snap, isPreview: live == nil))
            return
        }
        completion(ResonanceWidgetEntry(date: .now, snapshot: ResonanceWidgetBridge.load(), isPreview: false))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ResonanceWidgetEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = ResonanceWidgetBridge.load()

        var entries = [ResonanceWidgetEntry(date: now, snapshot: snapshot, isPreview: false)]

        if let tomorrow = calendar.dateInterval(of: .day, for: now)?.end {
            entries.append(ResonanceWidgetEntry(date: tomorrow, snapshot: snapshot, isPreview: false))
        }

        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

@main
struct ResonanceWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TodayPulseWidget()
        ListeningHeatmapWidget()
        CircadianChronometerWidget()
        HardwareSpotlightWidget()
        WeeklyRhythmWidget()
    }
}
