import SwiftUI
import UIKit
import UserNotifications

struct NotificationSettingsView: View {
    let store: ListeningStore
    var onDone: (() -> Void)? = nil

    private enum TestSendState: Equatable { case idle, sending, sent }

    @Environment(\.openURL) private var openURL
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var center = ListeningBriefingCenter.shared
    @State private var activeIcon: AppIconOption = .from(alternateIconName: UIApplication.shared.alternateIconName)
    @State private var selectedPreviewRoute: BriefingNotificationRoute?
    @State private var previewSources: [BriefingNotificationRoute: BriefingPreviewSource] = [:]
    @State private var testSendState: TestSendState = .idle
    @State private var testFeedbackTask: Task<Void, Never>?

    // Display Monday -> Sunday while storing Foundation Calendar weekday (Sun=1, Mon=2 ... Sat=7)
    private static let weekdayChoices: [(foundationWeekday: Int, mondayIndex: Int)] = [
        (2, 0), (3, 1), (4, 2), (5, 3), (6, 4), (7, 5), (1, 6)
    ]

    private var toggleAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.24) }
    private var enabledRoutes: [BriefingNotificationRoute] {
        BriefingNotificationRoute.allCases.filter { $0.isEnabled(in: center.preferences) }
    }
    private var activePreviewRoute: BriefingNotificationRoute {
        if let selectedPreviewRoute, enabledRoutes.contains(selectedPreviewRoute) { return selectedPreviewRoute }
        return enabledRoutes.first ?? .daily
    }
    private var currentPreview: BriefingPreviewSnapshot {
        let route = activePreviewRoute
        let source = previewSources[route]
            ?? BriefingPreviewSource(metrics: ListeningBriefingComposer.sampleMetrics(for: route, headphones: store.headphones), usesSampleData: true)
        return ListeningBriefingComposer.makePreview(route: route, preferences: center.preferences, source: source)
    }
    private var previewLoadTaskID: String {
        "\(store.revision)-\(calendar.identifier)-\(calendar.timeZone.identifier)-\(center.preferences.masterEnabled)"
    }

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
        let preview = currentPreview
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
                if !enabledRoutes.isEmpty {
                    previewSection(preview: preview)
                }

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

                if center.isSystemAuthorized && !enabledRoutes.isEmpty {
                    Section {
                        Button {
                            sendTestPreview(preview)
                        } label: {
                            HStack(spacing: 10) {
                                Label {
                                    Text(testSendState == .sent ? L10n.tr("notifications.preview.sent") : L10n.tr("notifications.preview.send_test"))
                                        .fontWeight(.medium)
                                        .contentTransition(.opacity)
                                } icon: {
                                    Image(systemName: testSendState == .sent ? "checkmark.circle.fill" : "paperplane.fill")
                                        .foregroundStyle(testSendState == .sent ? Palette.teal : Palette.accent)
                                        .contentTransition(.symbolEffect(.replace))
                                }
                                Spacer(minLength: 8)
                                if testSendState == .sending {
                                    ProgressView().controlSize(.small)
                                }
                            }
                        }
                        .disabled(testSendState == .sending)
                        .accessibilityIdentifier("notifications-send-test-button")
                    }
                }
            }
        }
        .navigationTitle(L10n.tr("settings.notifications.title"))
        .navigationBarTitleDisplayMode(.inline)
        .settingsDoneToolbar(onDone)
        .onAppear { activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName) }
        .onDisappear { testFeedbackTask?.cancel() }
        .task { await center.refreshAuthorizationStatus() }
        .task(id: previewLoadTaskID) { await refreshPreviewSources() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            activeIcon = .from(alternateIconName: UIApplication.shared.alternateIconName)
            Task {
                await center.refreshAuthorizationStatus()
                syncNow()
            }
        }
    }

    private func previewSection(preview: BriefingPreviewSnapshot) -> some View {
        let routes = enabledRoutes
        return Section {
            HStack(alignment: .top, spacing: 12) {
                AppIconSquircle(
                    assetName: activeIcon.previewAssetName, size: 38, cornerRadius: 9,
                    shadowRadius: 3, shadowY: 1.5, darkShadowOpacity: 0.30, lightShadowOpacity: 0.10
                )
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(preview.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                        if preview.usesSampleData {
                            Text(L10n.tr("notifications.preview.sample_badge"))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Palette.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Palette.innerWell, in: Capsule())
                        }
                        Spacer(minLength: 4)
                        HStack(spacing: 3) {
                            if preview.wouldBeSilent {
                                Image(systemName: "bell.slash.fill")
                                    .font(.caption2)
                                    .foregroundStyle(Palette.muted)
                            }
                            Text(previewTimeLabel(for: preview.route))
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(Palette.muted)
                                .lineLimit(1)
                        }
                    }

                    Text(preview.body)
                        .font(.footnote)
                        .foregroundStyle(.primary.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }
            }
            .padding(.vertical, 4)
            .opacity(preview.wouldBeSilent ? 0.68 : 1.0)
            .animation(toggleAnimation, value: preview)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("notifications-preview-banner")
        } header: {
            HStack(alignment: .center, spacing: 8) {
                Text(L10n.tr("notifications.section.preview"))
                Spacer(minLength: 4)
                if routes.count >= 2 {
                    HStack(spacing: 4) {
                        ForEach(routes) { route in
                            let selected = route == preview.route
                            Button {
                                guard selectedPreviewRoute != route else { return }
                                TactileEngine.shared.faderDetent()
                                withAnimation(toggleAnimation) { selectedPreviewRoute = route }
                            } label: {
                                Text(L10n.tr(route.toggleTitleKey))
                                    .font(.caption2.weight(selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? Palette.accent : Palette.muted)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(selected ? Palette.accent.opacity(0.14) : Color.clear, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("notifications-preview-route-\(route.rawValue)")
                        }
                    }
                    .textCase(nil)
                }
            }
        } footer: {
            Text(previewFooterText(for: preview))
        }
    }

    private func previewFooterText(for preview: BriefingPreviewSnapshot) -> String {
        if !preview.usesSampleData {
            return L10n.tr("notifications.preview.footer_live")
        }
        return L10n.tr(preview.wouldBeSilent ? "notifications.preview.footer_sample_silent" : "notifications.preview.footer_sample")
    }

    private func previewTimeLabel(for route: BriefingNotificationRoute) -> String {
        let time: Date
        switch route {
        case .daily: time = timeBinding(hour: \.dailyHour, minute: \.dailyMinute).wrappedValue
        case .weekly: time = timeBinding(hour: \.weeklyHour, minute: \.weeklyMinute).wrappedValue
        case .monthly: time = timeBinding(hour: \.monthlyHour, minute: \.monthlyMinute).wrappedValue
        }
        return time.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: calendar.timeZone))
    }

    private func refreshPreviewSources() async {
        guard center.preferences.masterEnabled else { return }
        let index = store.sampleIndex
        let headphones = store.headphones
        let cal = calendar
        let now = Date.now
        let worker = Task.detached(priority: .userInitiated) {
            var resolved: [BriefingNotificationRoute: BriefingPreviewSource] = [:]
            for route in BriefingNotificationRoute.allCases {
                if Task.isCancelled { return resolved }
                resolved[route] = ListeningBriefingComposer.previewSource(
                    for: route, index: index, headphones: headphones, now: now, calendar: cal
                )
            }
            return resolved
        }
        let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { return }
        withAnimation(toggleAnimation) { previewSources = result }
    }

    private func sendTestPreview(_ preview: BriefingPreviewSnapshot) {
        guard testSendState != .sending else { return }
        TactileEngine.shared.lockConfirm()
        testFeedbackTask?.cancel()
        withAnimation(toggleAnimation) { testSendState = .sending }
        testFeedbackTask = Task {
            let sent = await center.sendTestNotification(title: preview.title, body: preview.body)
            guard !Task.isCancelled else { return }
            withAnimation(toggleAnimation) { testSendState = sent ? .sent : .idle }
            guard sent else { return }
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(toggleAnimation) { testSendState = .idle }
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
