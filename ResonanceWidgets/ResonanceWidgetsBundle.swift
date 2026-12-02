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

        // Schedule a midnight rollover entry so "Today" automatically resets to 0m at 00:00 even before the app reopens.
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            entries.append(ResonanceWidgetEntry(date: tomorrow, snapshot: snapshot, isPreview: false))
        }

        // The app reloads timelines when the snapshot changes. Retry if the shared file was unavailable.
        completion(Timeline(entries: entries, policy: snapshot == nil ? .atEnd : .never))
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
