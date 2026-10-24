import Foundation
import Observation

/// Root state of the app. Shared with App Intents and quick actions through `shared`.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    private let store = SharedStore.shared

    private enum Key {
        static let onboarding = "hasCompletedOnboarding"
        static let language = "appLanguage"
        static let appearance = "appAppearance"
    }

    var settings: FilterSettings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            platforms.apply(settings: settings, language: language.resolvedCode)
            QuickActions.update(for: settings)
        }
    }

    var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Key.language)
            applyLanguage()
        }
    }

    var appearance: AppAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Key.appearance) }
    }

    private(set) var stats: BlockStats
    private(set) var extensionLastSeen: Date?

    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Key.onboarding) }
    }

    /// Platform shown full screen, if any.
    var activePlatform: Platform?

    let platforms: PlatformSessions

    var isUsingAppGroup: Bool { store.isUsingAppGroup }

    /// The extension counts as active if it talked to the app during the last week.
    var isExtensionActive: Bool {
        guard let extensionLastSeen else { return false }
        return Date().timeIntervalSince(extensionLastSeen) < 7 * 24 * 3600
    }

    private init() {
        let defaults = UserDefaults.standard
        let settings = store.loadSettings()
        let language = AppLanguage(rawValue: defaults.string(forKey: Key.language) ?? "") ?? .system
        self.settings = settings
        self.language = language
        appearance = AppAppearance(rawValue: defaults.string(forKey: Key.appearance) ?? "") ?? .system
        stats = store.loadStats()
        extensionLastSeen = store.extensionLastSeen
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboarding)
        platforms = PlatformSessions(settings: settings, language: language.resolvedCode)
        platforms.onBlocked = { [weak self] count in self?.recordBlocked(count: count) }
        applyLanguage()

        #if DEBUG
        // Launch argument for UI checks: `-UnreelDebugOpen youtube`
        if let raw = defaults.string(forKey: "UnreelDebugOpen"), let platform = Platform(rawValue: raw) {
            if defaults.object(forKey: "UnreelDebugShortsAsVideo") != nil {
                self.settings.youtube.shortsAsRegularVideo = defaults.bool(forKey: "UnreelDebugShortsAsVideo")
            }
            open(platform)
            // `-UnreelDebugURL https://m.youtube.com/shorts/<id>` loads a specific page in that platform view.
            if let raw = defaults.string(forKey: "UnreelDebugURL"), let url = URL(string: raw) {
                platforms.session(for: platform).load(url)
            }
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
        if !hasCompletedOnboarding { hasCompletedOnboarding = true }
        activePlatform = platform
    }

    /// Handles `unreel://open/<platform>`.
    func handle(url: URL) {
        guard url.scheme == "unreel" else { return }
        let target = url.host == "open" ? url.pathComponents.dropFirst().first : url.host
        if let target, let platform = Platform(rawValue: target.lowercased()) {
            open(platform)
        }
    }

    private func applyLanguage() {
        let code = language.resolvedCode
        Localizer.setLanguage(code: code)
        store.languageCode = code
        platforms.apply(settings: settings, language: code)
        QuickActions.update(for: settings)
    }
}
