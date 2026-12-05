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

    private var masterBinding: Binding<Bool> {
        Binding(
            get: { center.preferences.masterEnabled },
            set: { newValue in
                if newValue {
                    Task {
                        let granted = await center.requestAuthorizationIfNeeded()
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                            center.preferences.masterEnabled = granted || center.authorizationStatus == .denied
                        }
                        if granted {
                            syncNow()
                        }
                    }
                } else {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                        center.preferences.masterEnabled = false
                    }
                    syncNow()
                }
            }
        )
    }

    private var weekdayChoices: [(foundationWeekday: Int, mondayIndex: Int)] {
        // Display Monday -> Sunday cleanly while storing Foundation Calendar weekday (Sun=1, Mon=2 ... Sat=7)
        [(2, 0), (3, 1), (4, 2), (5, 3), (6, 4), (7, 5), (1, 6)]
    }

    var body: some View {
        Form {
            if center.authorizationStatus == .denied {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label {
                            Text(L10n.tr("notifications.denied.title"))
                                .font(.subheadline.weight(.semibold))
                        } icon: {
                            Image(systemName: "bell.slash.fill")
                                .foregroundStyle(Palette.amber)
                        }

                        Text(L10n.tr("notifications.denied.desc"))
                            .font(.caption)
                            .foregroundStyle(Palette.muted)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            TactileEngine.shared.faderDetent()
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        } label: {
                            Text(L10n.tr("notifications.denied.open_settings"))
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.top, 2)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Toggle(isOn: masterBinding) {
                    Label {
                        Text(L10n.tr("notifications.master.title"))
                    } icon: {
                        NotificationRowBadge(
                            symbol: "bell.badge.fill",
                            colors: [
                                Color(red: 1.00, green: 0.36, blue: 0.32),
                                Color(red: 0.90, green: 0.16, blue: 0.24)
                            ]
                        )
                    }
                }
                .accessibilityIdentifier("notifications-master-toggle")
            }

            if center.preferences.masterEnabled {
                Section {
                    scheduleLink(
                        .daily,
                        title: L10n.tr("notifications.daily.toggle"),
                        description: L10n.tr("notifications.daily.footer"),
                        enabled: \.dailyEnabled,
                        time: timeBinding(hour: \.dailyHour, minute: \.dailyMinute)
                    )
                    scheduleLink(
                        .weekly,
                        title: L10n.tr("notifications.weekly.toggle"),
                        description: L10n.tr("notifications.weekly.footer"),
                        enabled: \.weeklyEnabled,
                        time: timeBinding(hour: \.weeklyHour, minute: \.weeklyMinute)
                    )
                    scheduleLink(
                        .monthly,
                        title: L10n.tr("notifications.monthly.toggle"),
                        description: L10n.tr("notifications.monthly.footer"),
                        enabled: \.monthlyEnabled,
                        time: timeBinding(hour: \.monthlyHour, minute: \.monthlyMinute)
                    )
                } header: {
                    Text(L10n.tr("notifications.section.schedule"))
                }

                // Content Detail Switches
                Section {
                    Toggle(
                        L10n.tr("notifications.detail.include_db"),
                        isOn: Binding(
                            get: { center.preferences.includeDecibels },
                            set: { val in
                                center.preferences.includeDecibels = val
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-detail-db-toggle")

                    Toggle(
                        L10n.tr("notifications.detail.include_device"),
                        isOn: Binding(
                            get: { center.preferences.includeTopHeadphone },
                            set: { val in
                                center.preferences.includeTopHeadphone = val
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-detail-device-toggle")

                    Toggle(
                        L10n.tr("notifications.detail.include_loud_share"),
                        isOn: Binding(
                            get: { center.preferences.includeLoudShare },
                            set: { val in
                                center.preferences.includeLoudShare = val
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-detail-loud-toggle")

                    Toggle(
                        L10n.tr("notifications.detail.quiet_no_record"),
                        isOn: Binding(
                            get: { center.preferences.quietWhenNoRecord },
                            set: { val in
                                center.preferences.quietWhenNoRecord = val
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-detail-quiet-toggle")
                } header: {
                    Text(L10n.tr("notifications.section.details"))
                }
            }
        }
        .navigationTitle(L10n.tr("settings.notifications.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done")) { onDone() }
                        .accessibilityIdentifier("settings-done-button")
                }
            }
        }
        .task {
            await center.refreshAuthorizationStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    await center.refreshAuthorizationStatus()
                    syncNow()
                }
            }
        }
    }

    private func scheduleLink(
        _ period: BriefingNotificationRoute,
        title: String,
        description: String,
        enabled: WritableKeyPath<BriefingPreferences, Bool>,
        time: Binding<Date>
    ) -> some View {
        let isOn = Binding(
            get: { center.preferences[keyPath: enabled] },
            set: { value in
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                    center.preferences[keyPath: enabled] = value
                }
                syncNow()
            }
        )
        let summary = isOn.wrappedValue
            ? scheduleSummary(period, at: time.wrappedValue)
            : L10n.tr("notifications.status.off")

        return NavigationLink {
            Form {
                Section {
                    Toggle(L10n.tr("notifications.schedule.enable"), isOn: isOn)
                        .accessibilityIdentifier("notifications-\(period.rawValue)-toggle")
                } footer: {
                    Text(description)
                }

                if isOn.wrappedValue {
                    Section {
                        if period == .weekly {
                            weeklyDayPicker
                        }
                        DatePicker(
                            L10n.tr("notifications.time_label"),
                            selection: time,
                            displayedComponents: .hourAndMinute
                        )
                        .accessibilityIdentifier("notifications-\(period.rawValue)-time")
                    } header: {
                        Text(L10n.tr("notifications.section.schedule"))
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
        let time = date.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: calendar.timeZone)
        )
        switch period {
        case .daily:
            return time
        case .weekly:
            let mondayIndex = (center.preferences.weeklyWeekday + 5) % 7
            return "\(L10n.weekdayFull(mondayIndex, calendar: calendar)) \(time)"
        case .monthly:
            return L10n.fmt("notifications.schedule.monthly_fmt", time)
        }
    }

    private var weeklyDayPicker: some View {
        Picker(
            L10n.tr("notifications.weekly.weekday"),
            selection: Binding(
                get: { center.preferences.weeklyWeekday },
                set: { weekday in
                    TactileEngine.shared.faderDetent()
                    center.preferences.weeklyWeekday = weekday
                    syncNow()
                }
            )
        ) {
            ForEach(weekdayChoices, id: \.foundationWeekday) { item in
                Text(L10n.weekdayFull(item.mondayIndex, calendar: calendar))
                    .tag(item.foundationWeekday)
            }
        }
    }

    private func syncNow() {
        center.scheduleSync(samples: store.samples, headphones: store.headphones, calendar: calendar)
    }

    private func timeBinding(
        hour: WritableKeyPath<BriefingPreferences, Int>,
        minute: WritableKeyPath<BriefingPreferences, Int>
    ) -> Binding<Date> {
        Binding(
            get: {
                var components = calendar.dateComponents([.year, .month, .day], from: .now)
                components.hour = center.preferences[keyPath: hour]
                components.minute = center.preferences[keyPath: minute]
                return calendar.date(from: components) ?? .now
            },
            set: { newDate in
                let components = calendar.dateComponents([.hour, .minute], from: newDate)
                center.preferences[keyPath: hour] = components.hour ?? 9
                center.preferences[keyPath: minute] = components.minute ?? 0
                syncNow()
            }
        )
    }
}

private struct NotificationRowBadge: View {
    let symbol: String
    let colors: [Color]
    var size: CGFloat = 29

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        ZStack {
            shape
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.32), .white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.6
                    )
                }

            Image(systemName: symbol)
                .font(.system(size: size * 0.50, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.14), radius: 1, y: 0.5)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
