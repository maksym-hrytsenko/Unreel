#!/usr/bin/env swift
// Functional tests for the JS filter: loads HTML fixtures under real platform URLs in a WKWebView,
// injects the filter exactly like the app does and checks the resulting DOM / redirects.
// Usage: swift tools/test_filters.swift

import AppKit
import WebKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let contentDir = root.appendingPathComponent("Extension/Resources/content")
let scripts = ["i18n", "core", "instagram", "facebook", "youtube"].map {
    try! String(contentsOf: contentDir.appendingPathComponent("\($0).js"), encoding: .utf8)
}

struct TestCase {
    let name: String
    let url: String
    let html: String
    var settings = #"{"language":"en"}"#
    /// JS run at document start before the filter (e.g. to seed sessionStorage).
    var setup: String?
    /// JS expression evaluated after the filter ran; must return `true`.
    var check: String?
    /// Expected URL the filter redirects to (prefix match).
    var expectedRedirect: String?
}

/// Links that must and must not be blocked; shared with tools/LinkTests (Swift `ShortFormLink`).
let linkFixtures = try! String(contentsOf: root.appendingPathComponent("tools/fixtures/links.json"), encoding: .utf8)

/// The block screen's host element (its content is a closed shadow root; state is mirrored in attributes).
let blockScreen = "document.getElementById('unreel-block-screen')"

/// Shown to the user: not removed and not collapsed into a "Hidden by Unreel" row.
let visible = "(s) => { const e = document.querySelector(s); return !!e && getComputedStyle(e).display !== 'none' && !e.closest('[data-unreel-collapsed]'); }"

let cases: [TestCase] = [
    TestCase(
        name: "Instagram: reel shared in Direct becomes a placeholder, other messages untouched",
        url: "https://www.instagram.com/direct/t/123/",
        html: #"<main><div><a id="reel" href="/reel/ABC/"><img><video autoplay></video></a></div><div><a id="post" href="/p/XYZ/">post</a></div></main>"#,
        check: """
        (() => { const v = \(visible); const r = document.getElementById('reel');
          return r.hasAttribute('data-unreel-reel-blocked') && r.getAttribute('data-unreel-label') === '🚫 Reel blocked'
            && v('#reel') && v('#post') && !document.getElementById('post').hasAttribute('data-unreel-reel-blocked'); })()
        """
    ),
    TestCase(
        name: "Instagram: placeholder text follows the app language (uk)",
        url: "https://www.instagram.com/direct/t/123/",
        html: #"<main><a id="reel" href="/reel/ABC/">x</a></main>"#,
        settings: #"{"language":"uk"}"#,
        check: "document.getElementById('reel').getAttribute('data-unreel-label') === '🚫 Рілс заблоковано'"
    ),
    TestCase(
        name: "Instagram: following feed hides reels, suggestions, ads and the Reels button",
        url: "https://www.instagram.com/?variant=following",
        html: """
        <main><article id="reelpost"><a href="/reel/1/">r</a></article><article id="post"><a href="/p/2/">p</a></article>
        <article id="sugg"><div><span>Suggested for you</span></div></article><article id="ad"><span>Sponsored</span><a href="/p/3/">x</a></article></main>
        <nav><a id="reelsTab" href="/reels/">Reels</a><a id="search" href="/explore/">Search</a><a id="direct" href="/direct/inbox/">DM</a></nav>
        """,
        check: """
        (() => { const v = \(visible);
          return !v('#reelpost') && v('#post') && !v('#sugg') && !v('#ad') && !v('#reelsTab') && v('#search') && v('#direct'); })()
        """
    ),
    TestCase(
        name: "Instagram: protection off shows everything",
        url: "https://www.instagram.com/?variant=following",
        html: #"<main><article id="reelpost"><a href="/reel/1/">r</a></article></main><nav><a id="reelsTab" href="/reels/">Reels</a></nav>"#,
        settings: #"{"language":"en","protectionEnabled":false}"#,
        check: "(() => { const v = \(visible); return v('#reelpost') && v('#reelsTab'); })()"
    ),
    TestCase(
        name: "Instagram: home redirects to the Following feed",
        url: "https://www.instagram.com/",
        html: "<main>feed</main>",
        expectedRedirect: "https://www.instagram.com/?variant=following"
    ),
    TestCase(
        name: "Instagram: Explore grid redirects to search",
        url: "https://www.instagram.com/explore/",
        html: "<main>grid</main>",
        expectedRedirect: "https://www.instagram.com/explore/search/"
    ),
    TestCase(
        name: "Instagram: Following redirect off when the rule is off",
        url: "https://www.instagram.com/",
        html: #"<main id="m">feed</main>"#,
        settings: #"{"language":"en","instagram":{"followingFeedOnly":false}}"#,
        check: "document.getElementById('m') !== null && location.pathname === '/'"
    ),
    TestCase(
        name: "Facebook: reel in Messenger thread becomes a placeholder",
        url: "https://www.facebook.com/messages/t/42/",
        html: #"<div role="main"><a id="reel" href="https://www.facebook.com/reel/987/">reel</a><a id="photo" href="/photo/?fbid=1">photo</a></div>"#,
        check: "document.getElementById('reel').hasAttribute('data-unreel-reel-blocked') && !document.getElementById('photo').hasAttribute('data-unreel-reel-blocked')"
    ),
    TestCase(
        name: "Facebook: home does not redirect (no reload loop)",
        url: "https://m.facebook.com/",
        html: #"<div id="feed">feed</div>"#,
        check: "document.getElementById('feed') !== null && location.pathname === '/'"
    ),
    TestCase(
        name: "Facebook: suggestions, ads and reels carousel hidden in the feed",
        url: "https://m.facebook.com/",
        html: """
        <div role="article" id="friend"><span dir="auto">Ann posted</span></div>
        <div role="article" id="pymk"><h3>People you may know</h3></div>
        <div role="article" id="ad"><span dir="auto">Sponsored</span></div>
        <div role="article" id="reels"><span dir="auto">Reels and short videos</span></div>
        """,
        check: "(() => { const v = \(visible); return v('#friend') && !v('#pymk') && !v('#ad') && !v('#reels'); })()"
    ),
    TestCase(
        name: "Instagram: stories are not filtered, even a reel re-shared to a story",
        url: "https://www.instagram.com/stories/someone/123/",
        html: #"<section><div id="media"><video id="v" src="" muted></video></div><a id="watch" href="/reel/XYZ/">Watch reel</a><textarea>Reply</textarea></section>"#,
        check: "(() => { const v = \(visible); return !document.querySelector('[data-unreel-cover]') && !document.getElementById('v').hasAttribute('data-unreel-video-covered') && v('#watch') && !\(blockScreen); })()"
    ),
    TestCase(
        name: "Instagram: story with a music sticker (/reels/audio/ link) keeps its video",
        url: "https://www.instagram.com/stories/someone/125/",
        html: #"<section><div id="story"><div><video id="v" src=""></video><div><a href="/someone/">someone</a><a href="/reels/audio/123456/">Song · Artist</a></div></div></div><textarea>Reply</textarea></section>"#,
        check: "!document.querySelector('[data-unreel-cover]') && !document.getElementById('v').hasAttribute('data-unreel-video-covered')"
    ),
    TestCase(
        name: "Instagram: stories tray on the feed stays visible",
        url: "https://www.instagram.com/?variant=following",
        html: #"<main><div id="tray" role="menu"><a id="story" href="/stories/friend/1/"><img></a></div><article id="post"><a href="/p/2/">p</a></article></main>"#,
        check: "(() => { const v = \(visible); return v('#tray') && v('#story') && v('#post'); })()"
    ),
    TestCase(
        name: "Facebook: stories viewer is not filtered",
        url: "https://m.facebook.com/stories/123456/UzpfSTEw/",
        html: #"<div data-tracking-duration-id="1" id="story" style="height:700px"><video style="width:200px;height:360px;display:block"></video><span dir="auto">Reels</span></div>"#,
        check: "(() => { const v = \(visible); return v('#story') && !\(blockScreen); })()"
    ),
    TestCase(
        name: "Facebook: stories tray with a vertical video preview is not collapsed",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="1" id="tray" style="height:220px"><a href="/stories/111/abc/"><video style="width:110px;height:200px;display:block"></video></a><span>1 млн</span></div>
        <div data-tracking-duration-id="2" id="vertical" style="height:400px"><video style="width:200px;height:360px;display:block"></video></div>
        """,
        check: "(() => { const v = \(visible); return v('#tray') && !v('#vertical'); })()"
    ),
    TestCase(
        name: "Instagram link: reel opened from a link shows “Reel blocked” with “Open post without video”",
        url: "https://www.instagram.com/reel/C1a2B3c4D5e/?igsh=abc",
        html: #"<main><video id="v" autoplay muted src=""></video></main>"#,
        check: "(() => { const s = \(blockScreen); return !!s && s.getAttribute('data-kind') === 'short-form' && s.getAttribute('data-alternative') === '/p/C1a2B3c4D5e/' && document.getElementById('v').paused; })()"
    ),
    TestCase(
        name: "Instagram link: post opened “without video” shows caption with the video covered",
        url: "https://www.instagram.com/p/C1a2B3c4D5e/",
        html: #"<main><div id="media"><video id="v" src=""></video></div><span id="caption">caption</span></main>"#,
        setup: "sessionStorage.setItem('unreelNoVideo', JSON.stringify(['C1a2B3c4D5e']));",
        check: "(() => { const v = \(visible); return !\(blockScreen) && document.getElementById('v').hasAttribute('data-unreel-video-covered') && v('#caption'); })()"
    ),
    TestCase(
        name: "Instagram link: the same reel after “without video” is covered, not blocked; another reel is blocked",
        url: "https://www.instagram.com/reel/C1a2B3c4D5e/",
        html: #"<main><div><video id="v" src=""></video></div></main>"#,
        setup: "sessionStorage.setItem('unreelNoVideo', JSON.stringify(['C1a2B3c4D5e']));",
        check: """
        new Promise((resolve) => {
          const firstOk = !\(blockScreen) && document.getElementById('v').hasAttribute('data-unreel-video-covered');
          history.pushState({}, '', '/reel/Zz9Yy8Xx7Ww/');
          setTimeout(() => resolve(firstOk && !!\(blockScreen) && \(blockScreen).getAttribute('data-alternative') === '/p/Zz9Yy8Xx7Ww/'), 700);
        })
        """
    ),
    TestCase(
        name: "Instagram link: regular post with a video is not blocked or covered",
        url: "https://www.instagram.com/p/C1a2B3c4D5e/",
        html: #"<main><article><video id="v" src=""></video><a href="/someone/">someone</a></article></main>"#,
        check: "!\(blockScreen) && !document.getElementById('v').hasAttribute('data-unreel-video-covered')"
    ),
    TestCase(
        name: "Instagram link: profile page is not blocked",
        url: "https://www.instagram.com/someone/",
        html: #"<main><a href="/p/1/">p</a></main>"#,
        check: "!\(blockScreen)"
    ),
    TestCase(
        name: "YouTube link: Short shows “Short blocked” with the watch page as alternative",
        url: "https://m.youtube.com/shorts/dQw4w9WgXcQ",
        html: #"<video id="v" src=""></video>"#,
        settings: #"{"language":"uk"}"#,
        check: "(() => { const s = \(blockScreen); return !!s && s.getAttribute('data-alternative') === '/watch?v=dQw4w9WgXcQ'; })()"
    ),
    TestCase(
        name: "YouTube link: regular video is not blocked",
        url: "https://m.youtube.com/watch?v=dQw4w9WgXcQ",
        html: #"<video id="v" src=""></video>"#,
        check: "!\(blockScreen) && !document.getElementById('v').hasAttribute('data-unreel-video-covered')"
    ),
    TestCase(
        name: "Facebook link: reel is blocked with only Back / Home",
        url: "https://m.facebook.com/reel/1234567890123456/",
        html: #"<video src=""></video>"#,
        check: "(() => { const s = \(blockScreen); return !!s && s.getAttribute('data-kind') === 'short-form' && !s.hasAttribute('data-alternative'); })()"
    ),
    TestCase(
        name: "Facebook link: post, long video and share links stay open",
        url: "https://www.facebook.com/watch/?v=1234567890",
        html: #"<video id="v" src=""></video>"#,
        check: "!\(blockScreen) && !document.getElementById('v').hasAttribute('data-unreel-video-covered')"
    ),
    TestCase(
        name: "Links: JS classifier matches tools/fixtures/links.json",
        url: "https://www.instagram.com/p/fixture/",
        html: "<main></main>",
        check: """
        (() => { const cases = \(linkFixtures);
          const wrong = cases.filter((c) => { const r = Unreel.classifyLink(c.url);
            if (c.platform === null) return r !== null;
            return !r || r.platform !== c.platform || r.blocked !== c.blocked || r.alternative !== (c.alternative || null); });
          return wrong.length === 0 || JSON.stringify(wrong.map((c) => [c.url, Unreel.classifyLink(c.url)])); })()
        """
    ),
    TestCase(
        name: "Links: protection off never shows the block screen",
        url: "https://www.instagram.com/reel/C1a2B3c4D5e/",
        html: "<main></main>",
        settings: #"{"language":"en","protectionEnabled":false}"#,
        check: "!\(blockScreen)"
    ),
    TestCase(
        name: "Instagram: regular story video is not covered",
        url: "https://www.instagram.com/stories/someone/124/",
        html: #"<section><div id="media"><video src=""></video></div><textarea>Reply</textarea></section>"#,
        check: "!document.querySelector('[data-unreel-cover]')"
    ),
    TestCase(
        name: "Instagram: home post with a Follow button (recommendation) hidden",
        url: "https://www.instagram.com/?variant=following",
        html: #"<main><article id="rec"><header><a href="/page/">page</a><button>Follow</button></header></article><article id="friend"><a href="/p/1/">p</a></article></main>"#,
        check: "(() => { const v = \(visible); return !v('#rec') && v('#friend'); })()"
    ),
    TestCase(
        name: "Facebook: recommended post with Follow (Стежити) hidden, friend post kept",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="1" id="rec"><div><span>Mikle Swar</span><div role="button">Стежити</div></div><p>casino</p></div>
        <div data-tracking-duration-id="2" id="friend"><div><span>Ann</span></div><p>hello</p></div>
        """,
        check: "(() => { const v = \(visible); return !v('#rec') && v('#friend'); })()"
    ),
    TestCase(
        name: "Facebook: vertical video post hidden, landscape video kept",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="1" id="vertical"><video style="width:200px;height:360px;display:block"></video></div>
        <div data-tracking-duration-id="2" id="landscape"><video style="width:360px;height:200px;display:block"></video></div>
        """,
        check: "(() => { const v = \(visible); return !v('#vertical') && v('#landscape'); })()"
    ),
    TestCase(
        name: "Facebook: ads hidden by CTA button and split “Sponsored”, friend post kept",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="1" id="cta"><span dir="auto">Brand</span><p>buy</p><a role="button" href="#">Shop now</a></div>
        <div data-tracking-duration-id="2" id="split"><div><h4>Brand</h4><span><span>S</span><span>p</span><span>o</span><span>n</span><span>s</span><span>o</span><span>r</span><span>e</span><span>d</span></span></div></div>
        <div data-tracking-duration-id="3" id="friend"><div><h4>Ann</h4><span>2 h</span></div><p>hi</p></div>
        """,
        check: "(() => { const v = \(visible); return !v('#cta') && !v('#split') && v('#friend'); })()"
    ),
    TestCase(
        name: "Facebook: “Open app” banner hidden",
        url: "https://m.facebook.com/",
        html: #"<div id="banner" style="position: fixed; bottom: 0"><button>Відкрити додаток</button></div><div id="feed">feed</div>"#,
        check: "(() => { const v = \(visible); return !v('#banner') && v('#feed'); })()"
    ),
    TestCase(
        name: "Instagram Direct (real structure): shared reel player covered, Suggested reels removed",
        url: "https://www.instagram.com/direct/t/116448999752059/",
        html: """
        <div id="viewer"><div class="list">
          <div id="shared"><div><div><div class="box"><video id="v1" style="object-fit: cover"></video>
            <div><span>Audio is muted</span><a href="/vezenskasluzba/reels/">vezenskasluzba</a><div role="button">Follow</div>
            <a href="/reels/audio/28747512164876424/">Audio image</a></div></div></div></div></div>
          <div id="suggested"><div><span>Suggested</span><div><div class="box"><video id="v2"></video>
            <div><a href="/_patriot_pulse/reels/">_patriot_pulse</a><a href="/reels/audio/39465189189795835/">Audio</a></div></div></div></div></div>
        </div></div>
        <div id="composer"><textarea>Reply</textarea></div>
        <div id="ownvideo"><video id="v3"></video><span>my clip</span></div>
        """,
        check: """
        (() => { const v = \(visible); const cover = document.querySelector('#shared [data-unreel-cover]');
          return !!cover && cover.textContent === '🚫 Reel blocked' && document.getElementById('v1').hasAttribute('data-unreel-video-covered')
            && document.getElementById('v1').paused && !v('#suggested') && v('#composer')
            && !document.getElementById('v3').hasAttribute('data-unreel-video-covered'); })()
        """
    ),
    TestCase(
        name: "Instagram: covers removed when protection is off",
        url: "https://www.instagram.com/direct/t/1/",
        html: #"<div id="shared"><div><video id="v1"></video><a href="/reels/audio/1/">a</a></div></div><textarea></textarea>"#,
        settings: #"{"language":"en","protectionEnabled":false}"#,
        check: "!document.querySelector('[data-unreel-cover]') && !document.getElementById('v1').hasAttribute('data-unreel-video-covered')"
    ),
    TestCase(
        name: "Facebook: feed-level wrapper is never hidden, only the ad post inside it",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="feed" id="feed" style="height: 4000px">
          <div data-tracking-duration-id="1" id="ad" style="height: 500px"><span dir="auto">iFortuna.cz</span><span dir="auto">Реклама</span></div>
          <div data-tracking-duration-id="2" id="friend" style="height: 500px"><span dir="auto">Ann</span></div>
          <div data-tracking-duration-id="3" style="height: 500px"><div role="button">Стежити</div></div>
          <div data-tracking-duration-id="4" style="height: 500px"><span dir="auto">Bob</span></div>
        </div>
        """,
        check: "(() => { const v = \(visible); return v('#feed') && !v('#ad') && v('#friend'); })()"
    ),
    TestCase(
        name: "Facebook (real m.facebook.com markup): bare <span>Реклама</span> ad covered at full height, group post kept",
        url: "https://m.facebook.com/",
        html: """
        <div data-dcm-id="1" data-tracking-duration-id="13" data-mcomponent="MContainer" id="group" style="height:255px"><div dir="auto"><span>Free stuff in Prague</span></div></div>
        <div data-dcm-id="1" data-tracking-duration-id="8" data-mcomponent="MContainer" id="ad" style="height:764px">
          <div data-mcomponent="TextArea"><div dir="auto" class="native-text"><span class="rtl-ignore f2 a" role="link">Odon dentální hygiena</span></div></div>
          <div data-mcomponent="TextArea"><div dir="auto" class="native-text"><span class="f5">Реклама</span><span>·</span></div></div>
        </div>
        """,
        check: "(() => { const v = \(visible); const ad = document.getElementById('ad'); return v('#group') && !v('#ad') && ad.hasAttribute('data-unreel-collapsed') && ad.getAttribute('data-unreel-label') === 'Hidden by Unreel' && ad.getBoundingClientRect().height >= 700; })()"
    ),
    TestCase(
        name: "Facebook: recycled post container is re-checked when its content changes",
        url: "https://m.facebook.com/",
        html: #"<div data-tracking-duration-id="1" id="slot" style="height:600px"><div dir="auto"><span class="f5">Реклама</span></div><p>ad</p></div>"#,
        check: """
        new Promise((resolve) => {
          const slot = document.getElementById('slot');
          const wasCollapsed = slot.hasAttribute('data-unreel-collapsed');
          slot.innerHTML = '<div dir="auto"><span>Ann</span></div><p>friend post</p>';
          setTimeout(() => resolve(wasCollapsed && !slot.hasAttribute('data-unreel-collapsed')), 600);
        })
        """
    ),
    TestCase(
        name: "Facebook (real markup): Reels carousel header and its thumbnail row both collapsed",
        url: "https://m.facebook.com/",
        html: """
        <div><div data-tracking-duration-id="24" id="header" style="height:516px"><span>\u{F08DD}</span><span dir="auto">Reels</span></div>
        <div data-tracking-duration-id="34" id="row" style="height:456px; width:406px"><span>\u{F1F4D}</span><span>1&nbsp;млн</span><img></div>
        <div data-tracking-duration-id="26" id="post" style="height:550px"><span>Free stuff in Prague</span><span>Ana</span></div></div>
        """,
        check: "(() => { const v = \(visible); return !v('#header') && !v('#row') && v('#post'); })()"
    ),
    TestCase(
        name: "Facebook: group posts (Join) shown by default, hidden when the switch is on",
        url: "https://m.facebook.com/",
        html: #"<div data-tracking-duration-id="1" id="group" style="height:500px"><div role="button">Приєднатися</div><p>kitten</p></div>"#,
        check: "(() => { const v = \(visible); return v('#group'); })()"
    ),
    TestCase(
        name: "Facebook: group posts hidden with hideSuggestedGroups",
        url: "https://m.facebook.com/",
        html: #"<div data-tracking-duration-id="1" id="group" style="height:500px"><div role="button">Приєднатися</div><p>kitten</p></div>"#,
        settings: #"{"language":"en","facebook":{"hideSuggestedGroups":true}}"#,
        check: "(() => { const v = \(visible); return !v('#group'); })()"
    ),
    TestCase(
        name: "Facebook: ads shown when hideAds is off, suggested pages still hidden",
        url: "https://m.facebook.com/",
        html: """
        <div data-tracking-duration-id="1" id="ad" style="height:500px"><div dir="auto"><span class="f5">Реклама</span></div></div>
        <div data-tracking-duration-id="2" id="page" style="height:500px"><div role="button">Стежити</div></div>
        """,
        settings: #"{"language":"en","facebook":{"hideAds":false}}"#,
        check: "(() => { const v = \(visible); return v('#ad') && !v('#page'); })()"
    ),
    TestCase(
        name: "YouTube: Shorts tab and shelf hidden, regular video kept",
        url: "https://m.youtube.com/",
        html: """
        <ytm-pivot-bar-renderer><ytm-pivot-bar-item-renderer id="home"><div class="pivot-home"></div>Home</ytm-pivot-bar-item-renderer>
        <ytm-pivot-bar-item-renderer id="shorts"><div class="pivot-shorts"></div>Shorts</ytm-pivot-bar-item-renderer></ytm-pivot-bar-renderer>
        <ytm-reel-shelf-renderer id="shelf">s</ytm-reel-shelf-renderer>
        <ytm-video-with-context-renderer id="video"><a href="/watch?v=1">v</a></ytm-video-with-context-renderer>
        """,
        check: "(() => { const v = \(visible); return v('#home') && !v('#shorts') && !v('#shelf') && v('#video'); })()"
    ),
]

@MainActor
final class Runner: NSObject, WKNavigationDelegate {
    private var index = 0
    private var failures = 0
    private var webView: WKWebView!
    private var redirectedTo: String?
    private var loaded = false

    func start() { next() }

    private func next() {
        guard index < cases.count else {
            print(failures == 0 ? "\n✅ All \(cases.count) filter tests passed" : "\n❌ \(failures) of \(cases.count) failed")
            exit(failures == 0 ? 0 : 1)
        }
        let test = cases[index]
        redirectedTo = nil
        loaded = false

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let controller = configuration.userContentController
        let bridge = "globalThis.__UNREEL_BRIDGE__ = { settings: \(test.settings) };"
        for source in [test.setup, bridge].compactMap({ $0 }) + scripts {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
        }
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 390, height: 844), configuration: configuration)
        webView.navigationDelegate = self
        webView.loadHTMLString("<!doctype html><html><head></head><body>\(test.html)</body></html>", baseURL: URL(string: test.url)!)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.evaluate(test) }
    }

    private func evaluate(_ test: TestCase) {
        if let expected = test.expectedRedirect {
            report(test, passed: redirectedTo?.hasPrefix(expected) == true, detail: "redirected to \(redirectedTo ?? "nothing")")
            return
        }
        // callAsyncJavaScript awaits checks that return a Promise.
        webView.callAsyncJavaScript("return await (\(test.check ?? "false"));", arguments: [:], in: nil, in: .defaultClient) { [weak self] result in
            MainActor.assumeIsolated {
                switch result {
                case .success(let value): self?.report(test, passed: (value as? Bool) == true, detail: "returned \(String(describing: value))")
                case .failure(let error): self?.report(test, passed: false, detail: "\(error)")
                }
            }
        }
    }

    private func report(_ test: TestCase, passed: Bool, detail: String) {
        print("\(passed ? "✓" : "✗") \(test.name)\(passed ? "" : " — \(detail)")")
        if !passed { failures += 1 }
        index += 1
        next()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        // The fixture itself loads as about:blank-ish HTML; any later main-frame navigation is a filter redirect.
        if loaded, navigationAction.targetFrame?.isMainFrame == true, let url = navigationAction.request.url?.absoluteString {
            redirectedTo = url
            return .cancel
        }
        loaded = true
        return .allow
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
MainActor.assumeIsolated {
    let runner = Runner()
    runner.start()
    objc_setAssociatedObject(app, "runner", runner, .OBJC_ASSOCIATION_RETAIN)
}
app.run()
