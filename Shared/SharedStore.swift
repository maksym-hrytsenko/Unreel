import Foundation

/// Persistence shared by the app and the Safari extension through an App Group.
final class SharedStore: @unchecked Sendable {
    static let appGroupID = "group.com.maksymhrytsenko.unreel"
    static let shared = SharedStore()

    private enum Key {
        static let settings = "filterSettings"
        static let stats = "blockStats"
        static let extensionLastSeen = "extensionLastSeen"
        static let language = "resolvedLanguage"
        static let lock = "protectionLock"
    }

    let defaults: UserDefaults
    /// False when the App Group is unavailable (e.g. signing without the capability).
    let isUsingAppGroup: Bool
    let clock: TrustedClock

    init() {
        if let groupDefaults = UserDefaults(suiteName: SharedStore.appGroupID),
           FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroupID) != nil {
            defaults = groupDefaults
            isUsingAppGroup = true
        } else {
            defaults = .standard
            isUsingAppGroup = false
        }
        clock = TrustedClock(defaults: defaults)
    }

    // MARK: Settings

    func loadSettings() -> FilterSettings {
        guard let data = defaults.data(forKey: Key.settings),
              let settings = try? JSONDecoder().decode(FilterSettings.self, from: data) else {
            return FilterSettings()
        }
        return settings
    }

    func save(_ settings: FilterSettings) {
        defaults.set(settings.jsonData(), forKey: Key.settings)
    }

    // MARK: Stats

    func loadStats() -> BlockStats {
        guard let data = defaults.data(forKey: Key.stats),
              let stats = try? JSONDecoder().decode(BlockStats.self, from: data) else {
            return BlockStats()
        }
        return stats.normalized()
    }

    func recordBlocked(count: Int = 1) {
        guard count > 0 else { return }
        var stats = loadStats()
        stats.today += count
        stats.total += count
        if let data = try? JSONEncoder().encode(stats) {
            defaults.set(data, forKey: Key.stats)
        }
    }

    // MARK: Protection lock

    /// App Group copy of the lock. The app also keeps it in the Keychain so it survives reinstalls.
    var lock: ProtectionLock? {
        get { defaults.data(forKey: Key.lock).flatMap { try? JSONDecoder().decode(ProtectionLock.self, from: $0) } }
        set { defaults.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.lock) }
    }

    var lockStatus: LockStatus { LockStatus.of(lock, clock: clock) }

    /// Saves settings coming from outside the app (extension popup), honoring an active lock.
    func saveRespectingLock(_ settings: FilterSettings) {
        let stored = loadSettings()
        save(lockStatus.isLocked ? settings.tightened(toAtLeast: stored) : settings)
    }

    // MARK: Language

    /// Resolved UI language code (`en`, `uk`, `ru`) chosen in the app, shared with the extension.
    var languageCode: String {
        get { defaults.string(forKey: Key.language) ?? "en" }
        set { defaults.set(newValue, forKey: Key.language) }
    }

    // MARK: Extension heartbeat

    var extensionLastSeen: Date? {
        defaults.object(forKey: Key.extensionLastSeen) as? Date
    }

    func markExtensionSeen() {
        defaults.set(Date(), forKey: Key.extensionLastSeen)
    }
}
