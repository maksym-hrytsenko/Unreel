import Foundation

/// Per-platform filter switches. JSON keys must match `DEFAULT_RULES` in `content/core.js`.
///
/// Every field is classified in `tightened(toAtLeast:)` as stricter-when-true or looser-when-true;
/// keep that function in sync when adding fields, otherwise the lock can be bypassed.
struct PlatformRules: Codable, Equatable, Sendable {
    var enabled = true
    var hideTab = true
    var hideInFeed = true
    var blockPages = true
    /// Instagram only: block Explore (the button and the page; search stays available).
    var hideExplore = true
    /// Instagram, Facebook: replace reels shared in Direct / Messenger with a placeholder.
    var blockInMessages = true
    /// Instagram: open the chronological "Following" feed.
    var followingFeedOnly = true
    /// Instagram, Facebook: hide sponsored posts.
    var hideAds = true
    /// Instagram, Facebook: hide posts from accounts/pages you don't follow and "Suggested for you" blocks.
    var hideSuggestedPages = true
    /// Facebook: hide posts from groups you haven't joined ("Join" button).
    var hideSuggestedGroups = false
    /// Facebook: hide feed posts with vertical (reel-like) videos.
    var hideVerticalVideos = true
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
        blockInMessages = try container.decodeIfPresent(Bool.self, forKey: .blockInMessages) ?? defaults.blockInMessages
        followingFeedOnly = try container.decodeIfPresent(Bool.self, forKey: .followingFeedOnly) ?? defaults.followingFeedOnly
        hideAds = try container.decodeIfPresent(Bool.self, forKey: .hideAds) ?? defaults.hideAds
        hideSuggestedPages = try container.decodeIfPresent(Bool.self, forKey: .hideSuggestedPages) ?? defaults.hideSuggestedPages
        hideSuggestedGroups = try container.decodeIfPresent(Bool.self, forKey: .hideSuggestedGroups) ?? defaults.hideSuggestedGroups
        hideVerticalVideos = try container.decodeIfPresent(Bool.self, forKey: .hideVerticalVideos) ?? defaults.hideVerticalVideos
        shortsAsRegularVideo = try container.decodeIfPresent(Bool.self, forKey: .shortsAsRegularVideo) ?? defaults.shortsAsRegularVideo
    }

    /// Rules at least as strict as `floor`: switches can be turned stricter, never looser.
    func tightened(toAtLeast floor: PlatformRules) -> PlatformRules {
        var rules = self
        rules.enabled = enabled || floor.enabled
        rules.hideTab = hideTab || floor.hideTab
        rules.hideInFeed = hideInFeed || floor.hideInFeed
        rules.blockPages = blockPages || floor.blockPages
        rules.hideExplore = hideExplore || floor.hideExplore
        rules.blockInMessages = blockInMessages || floor.blockInMessages
        rules.followingFeedOnly = followingFeedOnly || floor.followingFeedOnly
        rules.hideAds = hideAds || floor.hideAds
        rules.hideSuggestedPages = hideSuggestedPages || floor.hideSuggestedPages
        rules.hideSuggestedGroups = hideSuggestedGroups || floor.hideSuggestedGroups
        rules.hideVerticalVideos = hideVerticalVideos || floor.hideVerticalVideos
        rules.shortsAsRegularVideo = shortsAsRegularVideo && floor.shortsAsRegularVideo
        return rules
    }
}

/// All filter settings, shared between the app, the platform views and the Safari extension.
struct FilterSettings: Codable, Equatable, Sendable {
    /// v2 added the master switch, message/feed rules and Explore blocking by default.
    /// v3 split the feed rules into ads / suggested pages / suggested groups / vertical videos.
    static let currentSchemaVersion = 3

    var schemaVersion = FilterSettings.currentSchemaVersion
    /// Master switch. When false, nothing is filtered anywhere.
    var protectionEnabled = true
    var instagram = PlatformRules()
    var facebook = PlatformRules()
    var youtube = PlatformRules()

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        protectionEnabled = try container.decodeIfPresent(Bool.self, forKey: .protectionEnabled) ?? true
        instagram = try container.decodeIfPresent(PlatformRules.self, forKey: .instagram) ?? PlatformRules()
        facebook = try container.decodeIfPresent(PlatformRules.self, forKey: .facebook) ?? PlatformRules()
        youtube = try container.decodeIfPresent(PlatformRules.self, forKey: .youtube) ?? PlatformRules()
        if version < 2 {
            // v1 stored `hideExplore = false` by default; Explore is now blocked unless turned off.
            instagram.hideExplore = true
        }
        schemaVersion = FilterSettings.currentSchemaVersion
    }

    /// Settings at least as strict as `floor`. Used while the protection lock is active.
    func tightened(toAtLeast floor: FilterSettings) -> FilterSettings {
        var settings = self
        settings.protectionEnabled = protectionEnabled || floor.protectionEnabled
        for platform in Platform.allCases {
            settings[platform] = self[platform].tightened(toAtLeast: floor[platform])
        }
        return settings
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

    /// Platforms shown in the app (their views open even while protection is off, just unfiltered).
    var enabledPlatforms: [Platform] { Platform.allCases.filter { self[$0].enabled } }

    /// Whether filtering is actually applied to `platform` right now.
    func isFiltering(_ platform: Platform) -> Bool { protectionEnabled && self[platform].enabled }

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
