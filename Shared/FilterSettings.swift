import Foundation

/// Per-platform filter switches. JSON keys must match `DEFAULT_RULES` in `content/core.js`.
struct PlatformRules: Codable, Equatable, Sendable {
    var enabled = true
    var hideTab = true
    var hideInFeed = true
    var blockPages = true
    /// Instagram only: hide the Explore tab.
    var hideExplore = false
    /// YouTube only: open `/shorts/ID` as a regular `/watch?v=ID` video instead of blocking it.
    var shortsAsRegularVideo = false

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = PlatformRules()
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? defaults.enabled
        hideTab = try container.decodeIfPresent(Bool.self, forKey: .hideTab) ?? defaults.hideTab
        hideInFeed = try container.decodeIfPresent(Bool.self, forKey: .hideInFeed) ?? defaults.hideInFeed
        blockPages = try container.decodeIfPresent(Bool.self, forKey: .blockPages) ?? defaults.blockPages
        hideExplore = try container.decodeIfPresent(Bool.self, forKey: .hideExplore) ?? defaults.hideExplore
        shortsAsRegularVideo = try container.decodeIfPresent(Bool.self, forKey: .shortsAsRegularVideo) ?? defaults.shortsAsRegularVideo
    }
}

/// All filter settings, shared between the app, the in-app browser and the Safari extension.
struct FilterSettings: Codable, Equatable, Sendable {
    var instagram = PlatformRules()
    var facebook = PlatformRules()
    var youtube = PlatformRules()

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        instagram = try container.decodeIfPresent(PlatformRules.self, forKey: .instagram) ?? PlatformRules()
        facebook = try container.decodeIfPresent(PlatformRules.self, forKey: .facebook) ?? PlatformRules()
        youtube = try container.decodeIfPresent(PlatformRules.self, forKey: .youtube) ?? PlatformRules()
    }

    subscript(platform: Platform) -> PlatformRules {
        get {
            switch platform {
            case .instagram: instagram
            case .facebook: facebook
            case .youtube: youtube
            }
        }
        set {
            switch platform {
            case .instagram: instagram = newValue
            case .facebook: facebook = newValue
            case .youtube: youtube = newValue
            }
        }
    }

    var enabledPlatforms: [Platform] { Platform.allCases.filter { self[$0].enabled } }

    func jsonData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data("{}".utf8)
    }

    func jsonString() -> String { String(decoding: jsonData(), as: UTF8.self) }

    /// Foundation object suitable for `SFExtensionMessageKey` payloads.
    func jsonObject() -> Any { (try? JSONSerialization.jsonObject(with: jsonData())) ?? [:] }

    /// Settings plus the UI language, in the shape the JS filter expects (`settings.language`).
    func scriptPayload(language: String) -> [String: Any] {
        var payload = jsonObject() as? [String: Any] ?? [:]
        payload["language"] = language
        return payload
    }

    func scriptPayloadJSON(language: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: scriptPayload(language: language), options: .sortedKeys)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    static func from(jsonObject: Any) -> FilterSettings? {
        guard JSONSerialization.isValidJSONObject(jsonObject),
              let data = try? JSONSerialization.data(withJSONObject: jsonObject) else { return nil }
        return try? JSONDecoder().decode(FilterSettings.self, from: data)
    }
}

/// Counters of blocked short-form videos.
struct BlockStats: Codable, Equatable, Sendable {
    var day = BlockStats.dayKey(for: Date())
    var today = 0
    var total = 0

    static func dayKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }

    /// Returns stats with `today` reset if the stored day is not the current one.
    func normalized(now: Date = Date()) -> BlockStats {
        var copy = self
        let key = BlockStats.dayKey(for: now)
        if copy.day != key {
            copy.day = key
            copy.today = 0
        }
        return copy
    }
}
