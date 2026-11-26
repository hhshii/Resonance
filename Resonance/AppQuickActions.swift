import Foundation
import Observation
import UIKit
import UserNotifications

enum AppQuickAction: String, CaseIterable, Sendable {
    case poster = "app.fawen.resonance.quickaction.poster"
    case clock = "app.fawen.resonance.quickaction.clock"
    case trend = "app.fawen.resonance.quickaction.trend"
    case headphones = "app.fawen.resonance.quickaction.headphones"

    var localizedTitle: String {
        switch self {
        case .poster: L10n.tr("quick_action.poster.title")
        case .clock: L10n.tr("quick_action.clock.title")
        case .trend: L10n.tr("quick_action.trend.title")
        case .headphones: L10n.tr("quick_action.headphones.title")
        }
    }

    var localizedSubtitle: String {
        switch self {
        case .poster: L10n.tr("quick_action.poster.subtitle")
        case .clock: L10n.tr("quick_action.clock.subtitle")
        case .trend: L10n.tr("quick_action.trend.subtitle")
        case .headphones: L10n.tr("quick_action.headphones.subtitle")
        }
    }

    var systemImageName: String {
        switch self {
        case .poster: "square.and.arrow.up"
        case .clock: "clock"
        case .trend: "chart.xyaxis.line"
        case .headphones: "airpodspro"
        }
    }

    func makeShortcutItem() -> UIApplicationShortcutItem {
        UIApplicationShortcutItem(
            type: rawValue,
            localizedTitle: localizedTitle,
            localizedSubtitle: localizedSubtitle,
            icon: UIApplicationShortcutIcon(systemImageName: systemImageName)
        )
    }
}

enum BriefingNotificationRoute: String, Sendable {
    case daily = "daily"
    case weekly = "weekly"
    case monthly = "monthly"
    case preview = "preview"
}

@Observable
@MainActor final class AppLaunchRouter {
    static let shared = AppLaunchRouter()

    var pendingQuickAction: AppQuickAction?
    var pendingBriefingRoute: BriefingNotificationRoute?

    private init() {}

    func registerHomeScreenShortcuts() {
        UIApplication.shared.shortcutItems = AppQuickAction.allCases.map { $0.makeShortcutItem() }
    }

    @discardableResult
    func handleShortcutItem(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        guard let action = AppQuickAction(rawValue: shortcutItem.type) else { return false }
        pendingQuickAction = action
        return true
    }

    func enqueueBriefingRoute(_ route: BriefingNotificationRoute) {
        pendingBriefingRoute = route
    }

    func consumeQuickAction() -> AppQuickAction? {
        defer { pendingQuickAction = nil }
        return pendingQuickAction
    }

    func consumeBriefingRoute() -> BriefingNotificationRoute? {
        defer { pendingBriefingRoute = nil }
        return pendingBriefingRoute
    }
}

final class ResonanceAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        if let shortcutItem = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
            Task { @MainActor in
                _ = AppLaunchRouter.shared.handleShortcutItem(shortcutItem)
            }
        }
        Task { @MainActor in
            AppLaunchRouter.shared.registerHomeScreenShortcuts()
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let shortcutItem = options.shortcutItem {
            Task { @MainActor in
                _ = AppLaunchRouter.shared.handleShortcutItem(shortcutItem)
            }
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = ResonanceSceneDelegate.self
        return configuration
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        let rawRoute = userInfo["resonanceBriefingRoute"] as? String
        let route = rawRoute.flatMap(BriefingNotificationRoute.init(rawValue:)) ?? .weekly
        await MainActor.run {
            AppLaunchRouter.shared.enqueueBriefingRoute(route)
        }
    }
}

final class ResonanceSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        if let shortcutItem = connectionOptions.shortcutItem {
            Task { @MainActor in
                _ = AppLaunchRouter.shared.handleShortcutItem(shortcutItem)
            }
        }
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        Task { @MainActor in
            let handled = AppLaunchRouter.shared.handleShortcutItem(shortcutItem)
            completionHandler(handled)
        }
    }
}
