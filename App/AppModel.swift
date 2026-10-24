import Foundation
import Observation

enum AppTab: Hashable {
    case home
    case browser
    case settings
}

/// Root state of the app. Shared with App Intents through `shared`.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    private let store = SharedStore.shared
    private static let onboardingKey = "hasCompletedOnboarding"

    var settings: FilterSettings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            browser.apply(settings)
        }
    }

    private(set) var stats: BlockStats
    private(set) var extensionLastSeen: Date?

    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Self.onboardingKey) }
    }

    var selectedTab: AppTab = .home
    var browserPlatform: Platform = .instagram

    let browser: BrowserSessions

    var isUsingAppGroup: Bool { store.isUsingAppGroup }

    /// The extension counts as active if it talked to the app during the last week.
    var isExtensionActive: Bool {
        guard let extensionLastSeen else { return false }
        return Date().timeIntervalSince(extensionLastSeen) < 7 * 24 * 3600
    }

    private init() {
        let settings = store.loadSettings()
        self.settings = settings
        stats = store.loadStats()
        extensionLastSeen = store.extensionLastSeen
        hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingKey)
        browser = BrowserSessions(settings: settings)
        browser.onBlocked = { [weak self] count in self?.recordBlocked(count: count) }

        #if DEBUG
        // Launch argument for UI checks: `-UnreelDebugOpen youtube`
        if let raw = UserDefaults.standard.string(forKey: "UnreelDebugOpen"), let platform = Platform(rawValue: raw) {
            open(platform)
        }
        #endif
    }

    /// Pulls changes made by the Safari extension (popup toggles, stats, heartbeat).
    func refresh() {
        let stored = store.loadSettings()
        if stored != settings { settings = stored }
        stats = store.loadStats()
        extensionLastSeen = store.extensionLastSeen
    }

    func recordBlocked(count: Int) {
        store.recordBlocked(count: count)
        stats = store.loadStats()
    }

    func open(_ platform: Platform) {
        browserPlatform = platform
        selectedTab = .browser
    }

    /// Handles `unreel://open/<platform>`.
    func handle(url: URL) {
        guard url.scheme == "unreel" else { return }
        let target = url.host == "open" ? url.pathComponents.dropFirst().first : url.host
        if let target, let platform = Platform(rawValue: target.lowercased()) {
            if !hasCompletedOnboarding { hasCompletedOnboarding = true }
            open(platform)
        }
    }
}
