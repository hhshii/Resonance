import Foundation
import Observation
import UIKit
import UserNotifications

enum AppQuickAction: String, CaseIterable, Sendable {
    case poster = "app.fawen.resonance.quickaction.poster"
    case clock = "app.fawen.resonance.quickaction.clock"
    case trend = "app.fawen.resonance.quickaction.trend"
    case headphones = "app.fawen.resonance.quickaction.headphones"

    private var metadata: (title: String, icon: String) {
        switch self {
        case .poster: (L10n.tr("quick_action.poster.title"), "square.and.arrow.up")
        case .clock: (L10n.tr("quick_action.clock.title"), "clock")
        case .trend: (L10n.tr("quick_action.trend.title"), "chart.xyaxis.line")
        case .headphones: (L10n.tr("quick_action.headphones.title"), "airpodspro")
        }
    }

    var localizedTitle: String { metadata.title }
    var systemImageName: String { metadata.icon }
    func makeShortcutItem() -> UIApplicationShortcutItem {
        let info = metadata
        return UIApplicationShortcutItem(type: rawValue, localizedTitle: info.title, localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: info.icon))
    }
}

@Observable
@MainActor final class AppLaunchRouter {
    static let shared = AppLaunchRouter()
    var pendingQuickAction: AppQuickAction?
    var pendingBriefingRoute: BriefingDestination?
    var pendingIntentDestination: ResonanceDestination?
    private init() {}

    func registerHomeScreenShortcuts() { UIApplication.shared.shortcutItems = AppQuickAction.allCases.map { $0.makeShortcutItem() } }
    @discardableResult
    func handleShortcutItem(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard let action = AppQuickAction(rawValue: shortcutItem.type) else { return false }
        pendingQuickAction = action
        return true
    }
    func pullPendingIntentDestinationFromBridge() {
        if let raw = ResonanceWidgetBridge.consumePendingIntentDestination(),
           let dest = ResonanceDestination(rawValue: raw) {
            pendingIntentDestination = dest
        }
    }
    func consumeQuickAction() -> AppQuickAction? {
        defer { pendingQuickAction = nil }
        return pendingQuickAction
    }
    func consumeBriefingRoute() -> BriefingDestination? {
        defer { pendingBriefingRoute = nil }
        return pendingBriefingRoute
    }
    func consumeIntentDestination() -> ResonanceDestination? {
        defer { pendingIntentDestination = nil }
        return pendingIntentDestination
    }
}

final class ResonanceAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        MainActor.assumeIsolated {
            BackgroundRefreshCoordinator.shared.installOnLaunch()
            AppLaunchRouter.shared.registerHomeScreenShortcuts()
        }
        return true
    }
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = ResonanceSceneDelegate.self
        return config
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list, .sound] }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        guard let raw = info["resonanceBriefingRoute"] as? String, let route = BriefingNotificationRoute(rawValue: raw) else { return }
        let fireDate = (info["resonanceBriefingFireDate"] as? Double).map(Date.init(timeIntervalSince1970:)) ?? response.notification.date
        await MainActor.run { AppLaunchRouter.shared.pendingBriefingRoute = BriefingDestination(route: route, fireDate: fireDate) }
    }
}

final class ResonanceSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let shortcutItem = connectionOptions.shortcutItem {
            Task { @MainActor in _ = AppLaunchRouter.shared.handleShortcutItem(shortcutItem) }
        }
    }
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        Task { @MainActor in completionHandler(AppLaunchRouter.shared.handleShortcutItem(shortcutItem)) }
    }
}
