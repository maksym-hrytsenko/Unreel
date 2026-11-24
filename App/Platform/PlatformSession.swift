import Foundation
import Observation
import UIKit
import WebKit

/// Keeps one filtered web view per platform so closing and reopening preserves state.
@MainActor
final class PlatformSessions {
    private var sessions: [Platform: PlatformSession] = [:]
    private var settings: FilterSettings
    private var language: String
    var onBlocked: ((Int) -> Void)?

    init(settings: FilterSettings, language: String) {
        self.settings = settings
        self.language = language
    }

    func session(for platform: Platform) -> PlatformSession {
        if let session = sessions[platform] { return session }
        let session = PlatformSession(platform: platform, settings: settings, language: language)
        session.onBlocked = { [weak self] count in self?.onBlocked?(count) }
        sessions[platform] = session
        return session
    }

    func apply(settings: FilterSettings, language: String) {
        self.settings = settings
        self.language = language
        sessions.values.forEach { $0.apply(settings: settings, language: language) }
    }

    /// Signs out of all networks inside Unreel.
    func clearWebsiteData() async {
        let store = WKWebsiteDataStore.default()
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        sessions.values.forEach { $0.reloadHome() }
    }
}

/// A single social network rendered with Unreel filter scripts.
///
/// This is deliberately not a browser: there is no address bar, and navigation is locked to
/// the platform's domains. Other links open in the system default browser.
@MainActor
@Observable
final class PlatformSession: NSObject {
    let platform: Platform
    let webView: WKWebView

    private(set) var isLoading = false
    private(set) var progress: Double = 0
    /// Short message shown after a blocked navigation; cleared by the view.
    var blockedNotice: String?

    @ObservationIgnored var onBlocked: ((Int) -> Void)?
    @ObservationIgnored private var settings: FilterSettings
    @ObservationIgnored private var language: String
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var hasLoaded = false
    /// Address of the block page being shown; its own load must pass the navigation guard once.
    @ObservationIgnored private var blockPageURL: URL?

    /// Empty document under a blocked address: `core.js` recognizes the short-form path and draws the
    /// "Reel blocked" screen with "Back" and "Open post without video", like on any blocked page.
    private static let blockPageHTML = #"<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1"></head><body></body></html>"#

    /// Mobile Safari user agent: Google refuses sign-in from the default WKWebView agent.
    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Mobile/15E148 Safari/604.1"

    /// Scripts from `Extension/Resources/content`, copied into the app bundle.
    private static let filterScripts: [String] = ["i18n", "core", "instagram", "facebook", "youtube"].compactMap { name in
        guard let url = Bundle.main.url(forResource: name, withExtension: "js") else {
            assertionFailure("Missing filter script \(name).js")
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    init(platform: Platform, settings: FilterSettings, language: String) {
        self.platform = platform
        self.settings = settings
        self.language = language

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = Self.userAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        #if DEBUG
        webView.isInspectable = true
        #endif

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        installScripts()
        observe()

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(pullToRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
    }

    // MARK: Public

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        reloadHome()
    }

    func load(_ url: URL) {
        hasLoaded = true
        webView.load(URLRequest(url: url))
    }

    func reloadHome() {
        hasLoaded = true
        webView.load(URLRequest(url: homeURL))
    }

    private var homeURL: URL {
        platform.homeURL(rules: settings[platform], filtering: settings.isFiltering(platform))
    }

    func apply(settings newSettings: FilterSettings, language newLanguage: String) {
        guard newSettings != settings || newLanguage != language else { return }
        settings = newSettings
        language = newLanguage
        installScripts()
        if hasLoaded { webView.reload() }
    }

    /// Saves the current page DOM (after filtering) to Documents/Snapshots for diagnosing selectors.
    /// Stays on the device; read it with `devicectl device copy from` (see CLAUDE.md).
    func saveSnapshot() async -> Bool {
        let script = "(() => JSON.stringify({ url: location.href, html: document.documentElement.outerHTML }))()"
        guard let json = try? await webView.evaluateJavaScript(script, contentWorld: .defaultClient) as? String,
              let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return false }
        let folder = documents.appendingPathComponent("Snapshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let file = folder.appendingPathComponent("\(platform.rawValue)-\(stamp).json")
        return (try? Data(json.utf8).write(to: file)) != nil
    }

    // MARK: Private

    private func installScripts() {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllScriptMessageHandlers()

        let world = WKContentWorld.defaultClient
        let bridge = "globalThis.__UNREEL_BRIDGE__ = { settings: \(settings.scriptPayloadJSON(language: language)) };"
        for source in [bridge] + Self.filterScripts {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: world))
        }
        controller.add(ScriptMessageProxy(target: self), contentWorld: world, name: "unreel")
    }

    private func observe() {
        observations = [
            webView.observe(\.isLoading, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.isLoading = webView.isLoading }
            },
            webView.observe(\.estimatedProgress, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.progress = webView.estimatedProgress }
            },
        ]
    }

    @objc private func pullToRefresh(_ control: UIRefreshControl) {
        webView.reload()
        control.endRefreshing()
    }

    fileprivate func handleScriptMessage(_ body: Any) {
        guard let message = body as? [String: Any], message["type"] as? String == "recordBlocked" else { return }
        onBlocked?(message["count"] as? Int ?? 1)
    }

    private func notifyBlocked() {
        onBlocked?(1)
        blockedNotice = L("platform.blockedToast", platform.shortFormName)
    }

    /// Shows the block screen instead of loading `url`. Deferred: loading inside a policy decision is dropped.
    /// Not counted here: the filter records the block when it draws the screen.
    private func showBlockPage(for url: URL) {
        blockPageURL = url
        DispatchQueue.main.async { [weak self] in
            self?.webView.loadHTMLString(Self.blockPageHTML, baseURL: url)
        }
    }
}

// MARK: - WKNavigationDelegate

extension PlatformSession: WKNavigationDelegate {
    /// `WKNavigationActionPolicy.allow` without opening universal links in the native app.
    private static let allowWithoutAppLink = WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .allow }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        if let pending = blockPageURL, pending == url, isMainFrame {
            blockPageURL = nil
            return .allow
        }

        // Never bounce into native apps through custom schemes (instagram://, youtube://, intent://).
        if let scheme = url.scheme?.lowercased(), !["http", "https", "about", "blob", "data"].contains(scheme) {
            return .cancel
        }
        guard isMainFrame, url.scheme?.hasPrefix("http") == true else { return Self.allowWithoutAppLink }

        // Domain lock: this is a single-network view, not a browser.
        if !platform.allows(host: url.host) {
            await UIApplication.shared.open(url)
            return .cancel
        }

        // Reels and Shorts as full page loads: links opened from other apps, redirects, taps the filter missed.
        if let target = ShortFormLink.platform(of: url), settings.isFiltering(target) {
            let rules = settings[target]
            let components = url.pathComponents
            if target == .youtube, rules.shortsAsRegularVideo, components.count > 2, components[1] == "shorts" {
                webView.load(URLRequest(url: URL(string: "https://m.youtube.com/watch?v=\(components[2])")!))
                return .cancel
            }
            if rules.blockPages {
                // A link tapped on a page that is on screen: stay there with a short notice.
                // Opened from outside, by a redirect or onto an empty view: show the block screen.
                let tappedOnPage = navigationAction.navigationType == .linkActivated
                    && webView.url != nil && webView.url?.path != url.path
                if tappedOnPage {
                    notifyBlocked()
                } else {
                    showBlockPage(for: url)
                }
                return .cancel
            }
        }
        return Self.allowWithoutAppLink
    }
}

// MARK: - WKUIDelegate

extension PlatformSession: WKUIDelegate {
    /// Opens `target=_blank` links in the same view (or externally via the domain lock).
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}

/// Breaks the retain cycle between `WKUserContentController` and the session.
private final class ScriptMessageProxy: NSObject, WKScriptMessageHandler {
    weak var target: PlatformSession?

    init(target: PlatformSession) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        let body = message.body
        MainActor.assumeIsolated { target?.handleScriptMessage(body) }
    }
}
