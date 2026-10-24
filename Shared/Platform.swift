import Foundation

/// Social networks Unreel filters. Raw values are shared with the JS filter scripts.
enum Platform: String, CaseIterable, Codable, Identifiable, Sendable {
    case instagram
    case facebook
    case youtube

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .instagram: "Instagram"
        case .facebook: "Facebook"
        case .youtube: "YouTube"
        }
    }

    /// Name of the short-form video feature on this platform.
    var shortFormName: String {
        switch self {
        case .instagram, .facebook: "Reels"
        case .youtube: "Shorts"
        }
    }

    var homeURL: URL {
        switch self {
        case .instagram: URL(string: "https://www.instagram.com/")!
        case .facebook: URL(string: "https://m.facebook.com/")!
        case .youtube: URL(string: "https://m.youtube.com/")!
        }
    }

    /// Start page honoring `followingFeedOnly`: Instagram's "Following" feed. Facebook's mobile site has
    /// no working chronological URL, so it starts at the normal home (recommendations are hidden by the filter).
    func homeURL(rules: PlatformRules, filtering: Bool) -> URL {
        guard filtering, rules.followingFeedOnly else { return homeURL }
        switch self {
        case .instagram: return URL(string: "https://www.instagram.com/?variant=following")!
        case .facebook, .youtube: return homeURL
        }
    }

    /// Registrable domain used to match hosts like `m.youtube.com`.
    var domain: String {
        switch self {
        case .instagram: "instagram.com"
        case .facebook: "facebook.com"
        case .youtube: "youtube.com"
        }
    }

    /// Hosts the platform view may navigate to: the platform itself plus its sign-in providers.
    /// Anything else opens in the default browser.
    var allowedDomains: [String] {
        switch self {
        case .instagram: ["instagram.com", "facebook.com", "fbcdn.net"]
        case .facebook: ["facebook.com", "fb.com", "messenger.com", "fbcdn.net", "instagram.com"]
        case .youtube: ["youtube.com", "youtu.be", "google.com", "gstatic.com", "googleusercontent.com"]
        }
    }

    func allows(host: String?) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return allowedDomains.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// JS file in `Extension/Resources/content` with this platform's rules.
    var scriptName: String { rawValue }

    static func matching(host: String?) -> Platform? {
        guard let host = host?.lowercased() else { return nil }
        return allCases.first { host == $0.domain || host.hasSuffix("." + $0.domain) }
    }

    /// Native fallback of `isBlockedPath` from the JS rules; used only for real page loads in the in-app browser.
    func isShortFormPath(_ path: String) -> Bool {
        let path = path.lowercased()
        switch self {
        case .instagram, .facebook:
            return path.range(of: #"(^|/)reels?(/|$)"#, options: .regularExpression) != nil
        case .youtube:
            return path.range(of: #"(^|/)shorts(/|$)"#, options: .regularExpression) != nil
        }
    }
}
