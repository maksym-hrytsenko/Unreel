import Foundation
import Observation
import WebKit

/// Keeps one filtered web view per platform so switching tabs preserves state.
@MainActor
final class BrowserSessions {
    private var sessions: [Platform: BrowserSession] = [:]
    private var settings: FilterSettings
    var onBlocked: ((Int) -> Void)?

    init(settings: FilterSettings) {
        self.settings = settings
    }

    func session(for platform: Platform) -> BrowserSession {
        if let session = sessions[platform] { return session }
        let session = BrowserSession(platform: platform, settings: settings)
        session.onBlocked = { [weak self] count in self?.onBlocked?(count) }
        sessions[platform] = session
        return session
    }

    func apply(_ settings: FilterSettings) {
        self.settings = settings
        sessions.values.forEach { $0.apply(settings) }
    }

    /// Signs out of all networks in the in-app browser.
    func clearWebsiteData() async {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await store.removeData(ofTypes: types, modifiedSince: .distantPast)
        sessions.values.forEach { $0.goHome() }
    }
}

/// A `WKWebView` with Unreel filter scripts injected.
@MainActor
@Observable
final class BrowserSession: NSObject {
    let platform: Platform
    let webView: WKWebView

    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var isLoading = false
    private(set) var progress: Double = 0
    /// Short message shown after a blocked navigation; cleared by the view.
    var blockedNotice: String?

    @ObservationIgnored var onBlocked: ((Int) -> Void)?
    @ObservationIgnored private var settings: FilterSettings
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var hasLoaded = false

    /// Mobile Safari user agent: Google refuses sign-in from the default WKWebView agent.
    private static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 Mobile/15E148 Safari/604.1"

    /// Scripts from `Extension/Resources/content`, copied into the app bundle.
    private static let filterScripts: [String] = ["core", "instagram", "facebook", "youtube"].compactMap { name in
        guard let url = Bundle.main.url(forResource: name, withExtension: "js") else {
            assertionFailure("Missing filter script \(name).js")
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    init(platform: Platform, settings: FilterSettings) {
        self.platform = platform
        self.settings = settings

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.customUserAgent = Self.userAgent
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        #if DEBUG
        webView.isInspectable = true
        #endif

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        installScripts()
        observe()

        let refresh = UIRefreshControl()
        refresh.tintColor = .white
        refresh.addTarget(self, action: #selector(pullToRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
    }

    // MARK: Public

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        webView.load(URLRequest(url: platform.homeURL))
    }

    func goHome() {
        hasLoaded = true
        webView.load(URLRequest(url: platform.homeURL))
    }

    func apply(_ newSettings: FilterSettings) {
        guard newSettings != settings else { return }
        settings = newSettings
        installScripts()
        if hasLoaded { webView.reload() }
    }

    /// URL that opens the current page in Safari instead of the native app.
    var safariURL: URL? {
        let current = webView.url ?? platform.homeURL
        guard var components = URLComponents(url: current, resolvingAgainstBaseURL: false) else { return nil }
        components.scheme = "x-safari-https"
        return components.url
    }

    // MARK: Private

    private func installScripts() {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.removeAllScriptMessageHandlers()

        let world = WKContentWorld.defaultClient
        let bridge = "globalThis.__UNREEL_BRIDGE__ = { settings: \(settings.jsonString()) };"
        for source in [bridge] + Self.filterScripts {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: world))
        }
        controller.add(ScriptMessageProxy(target: self), contentWorld: world, name: "unreel")
    }

    private func observe() {
        observations = [
            webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.canGoBack = webView.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated { self?.canGoForward = webView.canGoForward }
            },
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
        blockedNotice = "\(platform.shortFormName) заблоковано"
    }
}

// MARK: - WKNavigationDelegate

extension BrowserSession: WKNavigationDelegate {
    /// `WKNavigationActionPolicy.allow` without opening universal links in the native app.
    private static let allowWithoutAppLink = WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .allow }

        // Never bounce into native apps through custom schemes (instagram://, youtube://, intent://).
        if let scheme = url.scheme?.lowercased(), !["http", "https", "about", "blob", "data"].contains(scheme) {
            return .cancel
        }

        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        if isMainFrame, let target = Platform.matching(host: url.host) {
            let rules = settings[target]
            if rules.enabled, target.isShortFormPath(url.path) {
                let components = url.pathComponents
                if target == .youtube, rules.shortsAsRegularVideo, components.count > 2, components[1] == "shorts" {
                    let videoID = components[2]
                    webView.load(URLRequest(url: URL(string: "https://m.youtube.com/watch?v=\(videoID)")!))
                    return .cancel
                }
                if rules.blockPages {
                    notifyBlocked()
                    if webView.url == nil { goHome() }
                    return .cancel
                }
            }
        }
        return Self.allowWithoutAppLink
    }
}

// MARK: - WKUIDelegate

extension BrowserSession: WKUIDelegate {
    /// Opens `target=_blank` links in the same web view.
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
    weak var target: BrowserSession?

    init(target: BrowserSession) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        let body = message.body
        MainActor.assumeIsolated { target?.handleScriptMessage(body) }
    }
}
