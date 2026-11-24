import Foundation
import Observation
import SafariServices
import SwiftUI

/// Screens pushed on the main navigation stack besides guides and platform settings.
enum AppRoute: Hashable {
    case settings
}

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
            // Single choke point for the lock: while it is active, settings can only get stricter.
            // With @Observable, assigning here re-enters didSet, so only assign when it changes
            // something; the re-entry then saves the allowed value.
            if lockStatus.isLocked {
                let allowed = settings.tightened(toAtLeast: oldValue)
                if allowed != settings {
                    settings = allowed
                    return
                }
            }
            guard settings != oldValue else { return }
            store.save(settings)
            platforms.apply(settings: settings, language: language.resolvedCode)
            QuickActions.update(for: settings)
            Self.reloadContentBlocker()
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

    /// Active or pending protection lock (mirrored to the App Group and the Keychain).
    private(set) var lock: ProtectionLock?

    /// Re-evaluated on every read, so views refreshed by a timeline see the countdown move.
    var lockStatus: LockStatus { LockStatus.of(lock, clock: store.clock) }

    var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Key.onboarding) }
    }

    /// Platform shown full screen, if any.
    var activePlatform: Platform?

    /// Navigation stack of the main screen; reset to Home when a platform opens.
    var navigationPath = NavigationPath()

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
        lock = Self.restoreLock(store: store)
        platforms = PlatformSessions(settings: settings, language: language.resolvedCode)
        platforms.onBlocked = { [weak self] count in self?.recordBlocked(count: count) }
        applyLanguage()
        Self.reloadContentBlocker()

        #if DEBUG
        // Launch arguments for lock checks: `-UnreelDebugLock 3600 -UnreelDebugTryDisable YES`
        let debugLockSeconds = defaults.double(forKey: "UnreelDebugLock")
        let debugTryDisable = defaults.bool(forKey: "UnreelDebugTryDisable")
        if debugLockSeconds > 0 || debugTryDisable {
            Task { @MainActor in
                if debugLockSeconds > 0 { self.startLock(until: self.store.clock.now().date.addingTimeInterval(debugLockSeconds)) }
                if debugTryDisable {
                    self.settings.protectionEnabled = false
                    self.settings.instagram.blockInMessages = false
                }
            }
        }

        // `-UnreelDebugOpenFromSettings facebook`: push Settings → platform, then press "Open".
        if let raw = defaults.string(forKey: "UnreelDebugOpenFromSettings"), let platform = Platform(rawValue: raw) {
            Task { @MainActor in
                self.navigationPath.append(AppRoute.settings)
                self.navigationPath.append(platform)
                try? await Task.sleep(for: .seconds(2))
                self.open(platform)
            }
        }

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

    /// Pulls changes made by the Safari extension (popup toggles, stats, heartbeat) and re-checks the time.
    func refresh() {
        let stored = store.loadSettings()
        if stored != settings { settings = stored }
        stats = store.loadStats()
        extensionLastSeen = store.extensionLastSeen
        Task { await syncTrustedTime() }
    }

    // MARK: Protection lock

    /// Locks turning protection off until `end`. An active lock can only be extended.
    func startLock(until end: Date) {
        let now = store.clock.now()
        if !now.isVerified {
            // No trusted timeline for this boot yet: start one now. Doing this before the lock exists
            // can't be abused, the lock end is computed on the same timeline.
            store.clock.anchor(at: now.date)
        }
        let start = store.clock.now().date
        guard end > start else { return }
        settings.protectionEnabled = true
        let newLock = ProtectionLock(startedAt: start, endsAt: end).merged(with: lockStatus.isLocked ? lock : nil)
        persist(lock: newLock)
        Task { await syncTrustedTime() }
    }

    /// Anchors the clock to network time; clears the lock once it has verifiably expired.
    func syncTrustedTime() async {
        if let date = await NetworkTime.fetch() {
            store.clock.anchor(at: date)
        }
        if lock != nil, !lockStatus.isLocked {
            persist(lock: nil)
        }
    }

    private func persist(lock newLock: ProtectionLock?) {
        lock = newLock
        store.lock = newLock
        LockKeychain.save(newLock)
    }

    /// Keychain survives reinstalls, the App Group copy is what the extension reads; keep the longer one.
    private static func restoreLock(store: SharedStore) -> ProtectionLock? {
        let keychain = LockKeychain.load()
        let shared = store.lock
        let merged: ProtectionLock? = keychain.map { $0.merged(with: shared) } ?? shared
        if merged != shared { store.lock = merged }
        if merged != keychain { LockKeychain.save(merged) }
        return merged
    }

    func recordBlocked(count: Int) {
        store.recordBlocked(count: count)
        stats = store.loadStats()
    }

    func open(_ platform: Platform) {
        if !hasCompletedOnboarding { hasCompletedOnboarding = true }
        guard !navigationPath.isEmpty else {
            activePlatform = platform
            return
        }
        // Pop to Home first; presenting during the pop animation can be dropped, so wait for it.
        navigationPath = NavigationPath()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            self.activePlatform = platform
        }
    }

    /// Opens a link in the matching platform view, where reels and Shorts get the block screen
    /// (with "Open post without video"). Links to other sites go to the default browser.
    func openLink(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        guard let platform = ShortFormLink.platform(forHost: url.host) else {
            UIApplication.shared.open(url)
            return
        }
        open(platform)
        platforms.session(for: platform).load(url)
    }

    /// The content blocker reads settings from the App Group; ask Safari to rebuild its rules.
    static func reloadContentBlocker() {
        SFContentBlockerManager.reloadContentBlocker(withIdentifier: ShortFormLink.contentBlockerIdentifier) { _ in }
    }

    /// Handles `unreel://open/<platform>` and `unreel://open?url=<link>`.
    func handle(url: URL) {
        guard url.scheme == "unreel" else { return }
        if url.host == "open",
           let link = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "url" })?.value,
           let target = URL(string: link) {
            openLink(target)
            return
        }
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
