import SwiftUI
import WidgetKit

struct ResonanceWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ResonanceWidgetSnapshot?
    let isPreview: Bool
    var themeColor: WidgetThemeColor { .resolved(snapshot?.themeColorRaw ?? "sapphire") }
}

struct ResonanceTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> ResonanceWidgetEntry {
        ResonanceWidgetEntry(date: .now, snapshot: .placeholder(calendar: .current, now: .now), isPreview: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (ResonanceWidgetEntry) -> Void) {
        let live = ResonanceWidgetBridge.load()
        let snap = context.isPreview ? (live ?? .placeholder(calendar: .current, now: .now)) : live
        completion(ResonanceWidgetEntry(date: .now, snapshot: snap, isPreview: context.isPreview && live == nil))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ResonanceWidgetEntry>) -> Void) {
        let now = Date.now, snapshot = ResonanceWidgetBridge.load()
        var entries = [ResonanceWidgetEntry(date: now, snapshot: snapshot, isPreview: false)]
        if let tomorrow = Calendar.current.dateInterval(of: .day, for: now)?.end {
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
        OpenTodayControlWidget()
        OpenPosterControlWidget()
    }
}
