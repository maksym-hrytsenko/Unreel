import Foundation

/// Links that open a short-form video page (reels, Shorts), wherever they come from: a message,
/// another app or a tap inside a platform view.
///
/// Used by the platform views' navigation guard and by the Safari content blocker. The JS platform files
/// (`isShortFormPath`, `linkHosts`) implement the same rules; both sides are checked against
/// `tools/fixtures/links.json`, so change them together.
enum ShortFormLink {
    /// Bundle identifier of the content blocker extension, for reloading its rules.
    static let contentBlockerIdentifier = "com.maksymhrytsenko.unreel.links"

    /// Hosts whose links belong to the platform, including short-link domains (`youtu.be` links are
    /// regular videos and never blocked, but they still open in the YouTube view).
    static func linkDomains(for platform: Platform) -> [String] {
        switch platform {
        case .instagram: ["instagram.com", "instagr.am"]
        case .facebook: ["facebook.com", "fb.com"]
        case .youtube: ["youtube.com", "youtu.be"]
        }
    }

    /// Path prefixes of short-form pages as regular expressions. No alternation (`|`): WebKit content rules
    /// don't support it. A stem matches when it is followed by `/`, `?`, `#` or the end of the URL.
    ///
    /// Stories, posts (`/p/`, `/posts/`, `story.php`), `/watch?v=` and `/tv/` are deliberately not here.
    static func pathStems(for platform: Platform) -> [String] {
        switch platform {
        case .instagram:
            // `/reel/ID`, `/reels/…` (feed, audio pages), `/share/reel/…`, `/<user>/reels/`, `/<user>/reel/ID`.
            [#"/reels?"#, #"/share/reels?"#, #"/[^/?#]+/reels?"#]
        case .facebook:
            // `/reel/ID`, `/reels/`, `/share/r/…` (reel share links), `/watch/reels/`, `/<page>/reels/`.
            [#"/reels?"#, #"/share/r"#, #"/watch/reels?"#, #"/[^/?#]+/reels?"#]
        case .youtube:
            // `/shorts/ID` and channel tabs like `/@name/shorts`.
            [#"/([^?#]*/)?shorts"#]
        }
    }

    static func platform(forHost host: String?) -> Platform? {
        guard let host = host?.lowercased() else { return nil }
        return Platform.allCases.first { platform in
            linkDomains(for: platform).contains { host == $0 || host.hasSuffix("." + $0) }
        }
    }

    static func isShortForm(path: String, on platform: Platform) -> Bool {
        let path = path.isEmpty ? "/" : path
        return pathStems(for: platform).contains {
            path.range(of: "^\($0)(/|$)", options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    /// The platform whose short-form page `url` opens, or nil for anything else.
    static func platform(of url: URL) -> Platform? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let platform = platform(forHost: url.host),
              isShortForm(path: url.path, on: platform) else { return nil }
        return platform
    }

    /// WebKit content rules that block page loads of short-form links for every platform that filters
    /// and blocks pages. Never empty: WebKit rejects an empty rule list.
    static func contentBlockerRules(for settings: FilterSettings) -> [[String: Any]] {
        var rules: [[String: Any]] = []
        for platform in Platform.allCases where settings.isFiltering(platform) && settings[platform].blockPages {
            for domain in linkDomains(for: platform) {
                let host = #"^https?://([^/]+\.)?"# + NSRegularExpression.escapedPattern(for: domain)
                for stem in pathStems(for: platform) {
                    for ending in ["[/?#]", "$"] {
                        rules.append([
                            "trigger": ["url-filter": host + stem + ending, "resource-type": ["document"]],
                            "action": ["type": "block"],
                        ])
                    }
                }
            }
        }
        if rules.isEmpty {
            // Matches nothing; keeps the list valid while protection is off.
            rules.append(["trigger": ["url-filter": #"^unreel-disabled:"#], "action": ["type": "block"]])
        }
        return rules
    }
}
