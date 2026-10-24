import UIKit

/// Home Screen quick actions (long-press on the Unreel icon) that open a platform directly.
enum QuickActions {
    private static let typePrefix = "com.maksymhrytsenko.unreel.open."

    @MainActor
    static func update(for settings: FilterSettings) {
        UIApplication.shared.shortcutItems = settings.enabledPlatforms.map { platform in
            UIApplicationShortcutItem(
                type: typePrefix + platform.rawValue,
                localizedTitle: platform.displayName,
                localizedSubtitle: L("quickAction.subtitle", platform.shortFormName),
                icon: UIApplicationShortcutIcon(systemImageName: platform == .youtube ? "play.rectangle" : "camera"),
                userInfo: nil
            )
        }
    }

    @MainActor
    static func handle(_ item: UIApplicationShortcutItem) {
        guard item.type.hasPrefix(typePrefix),
              let platform = Platform(rawValue: String(item.type.dropFirst(typePrefix.count))) else { return }
        AppModel.shared.open(platform)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem {
            MainActor.assumeIsolated { QuickActions.handle(item) }
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        await MainActor.run { QuickActions.handle(shortcutItem) }
        return true
    }
}
