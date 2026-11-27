import SwiftUI
import UIKit
import UserNotifications

struct NotificationSettingsView: View {
    let store: ListeningStore
    var onDone: (() -> Void)? = nil

    @Environment(\.openURL) private var openURL
    @Environment(\.calendar) private var calendar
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

    private var dailyTimeBinding: Binding<Date> {
        timeBinding(
            hour: { center.preferences.dailyHour },
            minute: { center.preferences.dailyMinute },
            set: { h, m in
                center.preferences.dailyHour = h
                center.preferences.dailyMinute = m
                syncNow()
            }
        )
    }

    private var weeklyTimeBinding: Binding<Date> {
        timeBinding(
            hour: { center.preferences.weeklyHour },
            minute: { center.preferences.weeklyMinute },
            set: { h, m in
                center.preferences.weeklyHour = h
                center.preferences.weeklyMinute = m
                syncNow()
            }
        )
    }

    private var monthlyTimeBinding: Binding<Date> {
        timeBinding(
            hour: { center.preferences.monthlyHour },
            minute: { center.preferences.monthlyMinute },
            set: { h, m in
                center.preferences.monthlyHour = h
                center.preferences.monthlyMinute = m
                syncNow()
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
                // Daily Briefing
                Section {
                    Toggle(
                        L10n.tr("notifications.daily.toggle"),
                        isOn: Binding(
                            get: { center.preferences.dailyEnabled },
                            set: { val in
                                withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                    center.preferences.dailyEnabled = val
                                }
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-daily-toggle")

                    if center.preferences.dailyEnabled {
                        DatePicker(
                            L10n.tr("notifications.time_label"),
                            selection: dailyTimeBinding,
                            displayedComponents: .hourAndMinute
                        )
                    }
                } header: {
                    Text(L10n.tr("notifications.section.schedule"))
                }

                // Weekly Briefing
                Section {
                    Toggle(
                        L10n.tr("notifications.weekly.toggle"),
                        isOn: Binding(
                            get: { center.preferences.weeklyEnabled },
                            set: { val in
                                withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                    center.preferences.weeklyEnabled = val
                                }
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-weekly-toggle")

                    if center.preferences.weeklyEnabled {
                        Picker(
                            L10n.tr("notifications.weekly.weekday"),
                            selection: Binding(
                                get: { center.preferences.weeklyWeekday },
                                set: { val in
                                    TactileEngine.shared.faderDetent()
                                    center.preferences.weeklyWeekday = val
                                    syncNow()
                                }
                            )
                        ) {
                            ForEach(weekdayChoices, id: \.foundationWeekday) { item in
                                Text(L10n.weekdayFull(item.mondayIndex, calendar: calendar))
                                    .tag(item.foundationWeekday)
                            }
                        }

                        DatePicker(
                            L10n.tr("notifications.time_label"),
                            selection: weeklyTimeBinding,
                            displayedComponents: .hourAndMinute
                        )
                    }
                }

                // Monthly Briefing
                Section {
                    Toggle(
                        L10n.tr("notifications.monthly.toggle"),
                        isOn: Binding(
                            get: { center.preferences.monthlyEnabled },
                            set: { val in
                                withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                    center.preferences.monthlyEnabled = val
                                }
                                syncNow()
                            }
                        )
                    )
                    .accessibilityIdentifier("notifications-monthly-toggle")

                    if center.preferences.monthlyEnabled {
                        DatePicker(
                            L10n.tr("notifications.monthly.time_label"),
                            selection: monthlyTimeBinding,
                            displayedComponents: .hourAndMinute
                        )
                    }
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

    private func syncNow() {
        center.scheduleSync(samples: store.samples, headphones: store.headphones, calendar: calendar)
    }

    private func timeBinding(
        hour: @escaping () -> Int,
        minute: @escaping () -> Int,
        set: @escaping (Int, Int) -> Void
    ) -> Binding<Date> {
        Binding<Date>(
            get: {
                var components = calendar.dateComponents([.year, .month, .day], from: .now)
                components.hour = hour()
                components.minute = minute()
                return calendar.date(from: components) ?? .now
            },
            set: { newDate in
                let components = calendar.dateComponents([.hour, .minute], from: newDate)
                set(components.hour ?? 9, components.minute ?? 0)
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
