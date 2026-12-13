import SwiftUI
import UIKit
import UserNotifications

struct NotificationSettingsView: View {
    let store: ListeningStore
    var onDone: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var center = ListeningBriefingCenter.shared

    // Display Monday -> Sunday while storing Foundation Calendar weekday (Sun=1, Mon=2 ... Sat=7)
    private static let weekdayChoices: [(foundationWeekday: Int, mondayIndex: Int)] = [
        (2, 0), (3, 1), (4, 2), (5, 3), (6, 4), (7, 5), (1, 6)
    ]

    private var toggleAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.24) }

    private var masterBinding: Binding<Bool> {
        Binding(get: { center.preferences.masterEnabled }, set: { newValue in
            guard newValue else {
                withAnimation(toggleAnimation) { center.preferences.masterEnabled = false }
                syncNow()
                return
            }
            Task {
                let granted = await center.requestAuthorizationIfNeeded()
                withAnimation(toggleAnimation) { center.preferences.masterEnabled = granted || center.authorizationStatus == .denied }
                if granted { syncNow() }
            }
        })
    }

    var body: some View {
        Form {
            if center.authorizationStatus == .denied {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label { Text(L10n.tr("notifications.denied.title")).font(.subheadline.weight(.semibold)) } icon: {
                            Image(systemName: "bell.slash.fill").foregroundStyle(Palette.amber)
                        }
                        Text(L10n.tr("notifications.denied.desc"))
                            .font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                        Button {
                            TactileEngine.shared.faderDetent()
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            Text(L10n.tr("notifications.denied.open_settings")).font(.subheadline.weight(.semibold))
                        }
                        .padding(.top, 2)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Toggle(isOn: masterBinding) {
                    Label { Text(L10n.tr("notifications.master.title")) } icon: { SettingsRowIconBadge.notifications }
                }
                .accessibilityIdentifier("notifications-master-toggle")
            }

            if center.preferences.masterEnabled {
                Section(L10n.tr("notifications.section.schedule")) {
                    scheduleLink(.daily, title: L10n.tr("notifications.daily.toggle"), description: L10n.tr("notifications.daily.footer"), enabled: \.dailyEnabled, hour: \.dailyHour, minute: \.dailyMinute)
                    scheduleLink(.weekly, title: L10n.tr("notifications.weekly.toggle"), description: L10n.tr("notifications.weekly.footer"), enabled: \.weeklyEnabled, hour: \.weeklyHour, minute: \.weeklyMinute)
                    scheduleLink(.monthly, title: L10n.tr("notifications.monthly.toggle"), description: L10n.tr("notifications.monthly.footer"), enabled: \.monthlyEnabled, hour: \.monthlyHour, minute: \.monthlyMinute)
                }

                Section(L10n.tr("notifications.section.details")) {
                    prefToggle(L10n.tr("notifications.detail.include_db"), \.includeDecibels, id: "notifications-detail-db-toggle")
                    prefToggle(L10n.tr("notifications.detail.include_device"), \.includeTopHeadphone, id: "notifications-detail-device-toggle")
                    prefToggle(L10n.tr("notifications.detail.include_loud_share"), \.includeLoudShare, id: "notifications-detail-loud-toggle")
                    prefToggle(L10n.tr("notifications.detail.quiet_no_record"), \.quietWhenNoRecord, id: "notifications-detail-quiet-toggle")
                }
            }
        }
        .navigationTitle(L10n.tr("settings.notifications.title"))
        .navigationBarTitleDisplayMode(.inline)
        .settingsDoneToolbar(onDone)
        .task { await center.refreshAuthorizationStatus() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await center.refreshAuthorizationStatus()
                syncNow()
            }
        }
    }

    private func prefToggle(_ title: String, _ keyPath: WritableKeyPath<BriefingPreferences, Bool>, id: String) -> some View {
        Toggle(title, isOn: Binding(get: { center.preferences[keyPath: keyPath] }, set: { value in
            center.preferences[keyPath: keyPath] = value
            syncNow()
        }))
        .accessibilityIdentifier(id)
    }

    private func scheduleLink(
        _ period: BriefingNotificationRoute,
        title: String,
        description: String,
        enabled: WritableKeyPath<BriefingPreferences, Bool>,
        hour: WritableKeyPath<BriefingPreferences, Int>,
        minute: WritableKeyPath<BriefingPreferences, Int>
    ) -> some View {
        let time = timeBinding(hour: hour, minute: minute)
        let isOn = Binding(get: { center.preferences[keyPath: enabled] }, set: { value in
            withAnimation(toggleAnimation) { center.preferences[keyPath: enabled] = value }
            syncNow()
        })
        let summary = isOn.wrappedValue ? scheduleSummary(period, at: time.wrappedValue) : L10n.tr("notifications.status.off")

        return NavigationLink {
            Form {
                Section {
                    Toggle(L10n.tr("notifications.schedule.enable"), isOn: isOn)
                        .accessibilityIdentifier("notifications-\(period.rawValue)-toggle")
                } footer: { Text(description) }
                if isOn.wrappedValue {
                    Section(L10n.tr("notifications.section.schedule")) {
                        if period == .weekly { weeklyDayPicker }
                        DatePicker(L10n.tr("notifications.time_label"), selection: time, displayedComponents: .hourAndMinute)
                            .accessibilityIdentifier("notifications-\(period.rawValue)-time")
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        } label: {
            LabeledContent(title, value: summary)
        }
        .accessibilityIdentifier("notifications-\(period.rawValue)-schedule")
    }

    private func scheduleSummary(_ period: BriefingNotificationRoute, at date: Date) -> String {
        let time = date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: calendar.timeZone))
        switch period {
        case .daily: return time
        case .weekly: return "\(L10n.weekdayFull((center.preferences.weeklyWeekday + 5) % 7, calendar: calendar)) \(time)"
        case .monthly: return L10n.fmt("notifications.schedule.monthly_fmt", time)
        }
    }

    private var weeklyDayPicker: some View {
        Picker(L10n.tr("notifications.weekly.weekday"), selection: Binding(get: { center.preferences.weeklyWeekday }, set: { weekday in
            TactileEngine.shared.faderDetent()
            center.preferences.weeklyWeekday = weekday
            syncNow()
        })) {
            ForEach(Self.weekdayChoices, id: \.foundationWeekday) { item in
                Text(L10n.weekdayFull(item.mondayIndex, calendar: calendar)).tag(item.foundationWeekday)
            }
        }
    }

    private func syncNow() {
        center.scheduleSync(index: store.sampleIndex, headphones: store.headphones, calendar: calendar)
    }

    private func timeBinding(hour: WritableKeyPath<BriefingPreferences, Int>, minute: WritableKeyPath<BriefingPreferences, Int>) -> Binding<Date> {
        Binding(get: {
            var components = calendar.dateComponents([.year, .month, .day], from: .now)
            components.hour = center.preferences[keyPath: hour]
            components.minute = center.preferences[keyPath: minute]
            return calendar.date(from: components) ?? .now
        }, set: { newDate in
            let components = calendar.dateComponents([.hour, .minute], from: newDate)
            center.preferences[keyPath: hour] = components.hour ?? 9
            center.preferences[keyPath: minute] = components.minute ?? 0
            syncNow()
        })
    }
}
