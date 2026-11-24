// Unreel filter core. Shared by the Safari extension (content script) and the
// in-app browser (WKUserScript). Platform files call `Unreel.register(...)`.
"use strict";

(() => {
  if (globalThis.Unreel) return;

  const DEFAULT_RULES = {
    enabled: true,
    hideTab: true,
    hideInFeed: true,
    blockPages: true,
    hideExplore: true,
    blockInMessages: true,
    followingFeedOnly: true,
    hideAds: true,
    hideSuggestedPages: true,
    hideSuggestedGroups: false,
    hideVerticalVideos: true,
    shortsAsRegularVideo: false,
  };

  const STYLE_ID = "unreel-style";
  const OVERLAY_ID = "unreel-block-screen";
  const STORAGE_KEY = "unreelSettings";
  const URL_POLL_MS = 400;
  const REDIRECT_GUARD_MS = 10000;
  const SWEEP_DELAY_MS = 150;
  const NO_VIDEO_KEY = "unreelNoVideo";
  const NO_VIDEO_LIMIT = 20;

  // Every platform definition, including ones for other sites: `classifyLink` needs them all.
  const definitions = [];
  const hostMatches = (hostname, hosts) => hosts.some((h) => hostname === h || hostname.endsWith("." + h));

  // ---------- Environment bridge ----------

  // In the app's platform views the app defines `__UNREEL_BRIDGE__` before this file runs.
  const appBridge = globalThis.__UNREEL_BRIDGE__ || null;
  const extensionAPI = globalThis.browser || globalThis.chrome || null;
  const isExtension = !appBridge && !!(extensionAPI && extensionAPI.runtime && extensionAPI.runtime.sendMessage);

  const bridge = {
    async loadCached() {
      if (appBridge) return appBridge.settings || null;
      if (!isExtension || !extensionAPI.storage) return null;
      try {
        const stored = await extensionAPI.storage.local.get(STORAGE_KEY);
        return stored[STORAGE_KEY] || null;
      } catch (_) {
        return null;
      }
    },
    async fetchFresh() {
      if (!isExtension) return null;
      try {
        const response = await extensionAPI.runtime.sendMessage({ type: "getSettings" });
        return response && response.settings ? response.settings : null;
      } catch (_) {
        return null;
      }
    },
    recordBlocked(count) {
      try {
        if (appBridge) {
          globalThis.webkit.messageHandlers.unreel.postMessage({ type: "recordBlocked", count });
        } else if (isExtension) {
          extensionAPI.runtime.sendMessage({ type: "recordBlocked", count }).catch(() => {});
        }
      } catch (_) {
        // Stats are best-effort.
      }
    },
  };

  // ---------- State ----------

  let platform = null;
  let rules = { ...DEFAULT_RULES };
  let lastPath = null;
  let sweepTimer = null;
  let videoPauseTimer = null;
  // UI language chosen in the app; travels as `settings.language`.
  let language = null;

  const tr = (key) => globalThis.UnreelI18n.t(language, key, { name: platform.shortFormName });
  // "Reel" or "Short" wording for single blocked items.
  const itemKey = (reelKey, shortKey) => (platform.itemKind === "short" ? shortKey : reelKey);

  // Short-form pages, plus platform extras such as Instagram's Explore grid.
  function isBlockedPath(path) {
    return platform.isShortFormPath(path) || !!(platform.isExtraBlockedPath && platform.isExtraBlockedPath(path, rules));
  }
  function mergeRules(settings) {
    const merged = { ...DEFAULT_RULES, ...((settings && platform && settings[platform.id]) || {}) };
    // Master switch from the app: protection off means no filtering at all.
    if (settings && settings.protectionEnabled === false) merged.enabled = false;
    return merged;
  }

  // ---------- CSS layer ----------

  const BASE_CSS = `
    [data-unreel-hidden] { display: none !important; }
    [data-unreel-reel-blocked] {
      position: relative !important; display: block !important; min-width: 180px; min-height: 48px;
      pointer-events: none !important;
    }
    [data-unreel-reel-blocked] > * { visibility: hidden !important; }
    [data-unreel-reel-blocked] video { display: none !important; }
    [data-unreel-reel-blocked]::after {
      content: attr(data-unreel-label); visibility: visible; position: absolute; inset: 0;
      display: flex; align-items: center; justify-content: center; gap: 6px; padding: 8px 12px;
      border-radius: 14px; background: rgba(128, 128, 128, 0.16); color: inherit;
      font: 600 14px -apple-system, BlinkMacSystemFont, sans-serif; text-align: center;
    }
    /* Keeps the post's height: Facebook's mobile feed positions posts and decides when to load more
       from their heights, so shrinking them stalled the feed. Only the content is covered. */
    [data-unreel-collapsed] { position: relative !important; overflow: hidden !important; }
    [data-unreel-collapsed] > * { visibility: hidden !important; }
    [data-unreel-collapsed]::after {
      content: attr(data-unreel-label); visibility: visible; position: absolute; inset: 0;
      display: flex; align-items: flex-start; justify-content: center; padding-top: 20px;
      background: rgba(128, 128, 128, 0.08); color: #8a8d91;
      font: 13px -apple-system, BlinkMacSystemFont, sans-serif;
    }
    [data-unreel-video-covered] { visibility: hidden !important; }
    [data-unreel-cover] {
      position: absolute !important; inset: 0 !important; z-index: 2 !important; pointer-events: none !important;
      display: flex !important; align-items: center; justify-content: center; padding: 24px; box-sizing: border-box;
      background: #111 !important; color: #fff !important; text-align: center;
      font: 600 18px -apple-system, BlinkMacSystemFont, sans-serif !important;
    }
  `;

  function applyStyle() {
    const css = rules.enabled ? BASE_CSS + platform.css(rules, location.pathname) : "";
    let style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement("style");
      style.id = STYLE_ID;
      (document.head || document.documentElement).appendChild(style);
    }
    if (style.textContent !== css) style.textContent = css;
    // Keep our style last so it wins over late-loaded site styles.
    if (style.parentNode && style !== style.parentNode.lastElementChild && document.readyState !== "loading") {
      style.parentNode.appendChild(style);
    }
  }

  // ---------- Label-based hiding ----------

  const normalize = (text) => (text || "").replace(/\s+/g, " ").trim().toLowerCase();

  function hideByLabels() {
    if (!rules.hideTab || !platform.labels) return;
    const { selector, words, container } = platform.labels;
    const wanted = new Set(words.map(normalize));
    document.querySelectorAll(selector).forEach((el) => {
      if (el.hasAttribute("data-unreel-hidden")) return;
      const label = normalize(el.getAttribute("aria-label")) || normalize(el.textContent);
      if (!wanted.has(label)) return;
      const target = (container && el.closest(container)) || el;
      target.setAttribute("data-unreel-hidden", "");
    });
  }

  function sweep() {
    sweepTimer = null;
    if (!rules.enabled) return;
    releaseRecycled();
    applyStyle();
    hideByLabels();
    blockReelsInMessages();
    coverNoVideoPage();
    if (platform.sweep) {
      try {
        platform.sweep(rules, markHidden, { coverVideo, collapse: markCollapsed });
      } catch (_) {
        // A broken platform sweep must not break the page.
      }
    }
  }

  // Replaces shared reels in Direct / Messenger with a neutral placeholder.
  function blockReelsInMessages() {
    if (!rules.blockInMessages || !platform.messages || !platform.messages.isMessagePath(location.pathname)) return;
    const label = tr("reelBlocked");
    document.querySelectorAll(platform.messages.reelSelector).forEach((el) => {
      if (!el.hasAttribute("data-unreel-reel-blocked")) {
        el.setAttribute("data-unreel-reel-blocked", "");
        el.setAttribute("data-unreel-label", label);
        el.setAttribute("aria-label", label);
        el.setAttribute("tabindex", "-1");
      }
      el.querySelectorAll("video").forEach((video) => {
        try {
          video.muted = true;
          video.removeAttribute("autoplay");
          if (!video.paused) video.pause();
        } catch (_) {}
      });
    });
  }

  // ---------- "Open post without video" ----------
  // The block screen can open a blocked reel as its regular post page. Its media ID is remembered for the
  // tab (sessionStorage), and any page containing that ID shows caption and comments with videos covered.

  function noVideoIds() {
    try {
      const ids = JSON.parse(sessionStorage.getItem(NO_VIDEO_KEY) || "[]");
      return Array.isArray(ids) ? ids : [];
    } catch (_) {
      return [];
    }
  }

  function rememberNoVideo(id) {
    const ids = noVideoIds().filter((known) => known !== id);
    ids.push(id);
    try {
      sessionStorage.setItem(NO_VIDEO_KEY, JSON.stringify(ids.slice(-NO_VIDEO_LIMIT)));
    } catch (_) {}
  }

  const isNoVideoPage = () => noVideoIds().some((id) => location.href.includes(id));

  function coverNoVideoPage() {
    if (isNoVideoPage()) document.querySelectorAll("video").forEach(coverVideo);
  }

  // ---------- Video cover ----------

  function stopVideo(video) {
    try {
      video.muted = true;
      video.removeAttribute("autoplay");
      if (!video.paused) video.pause();
    } catch (_) {}
  }

  // Hides a video and lays a "Reel blocked" plate over it. A <video> can't host ::after, so the plate
  // is a sibling element; it is re-added if the site re-renders the player.
  function coverVideo(video) {
    stopVideo(video);
    if (!video.hasAttribute("data-unreel-video-covered")) {
      video.setAttribute("data-unreel-video-covered", "");
      video.addEventListener("play", () => {
        if (video.hasAttribute("data-unreel-video-covered")) stopVideo(video);
      }, true);
    }
    const host = video.parentElement;
    if (!host || host.querySelector(":scope > [data-unreel-cover]")) return;
    if (getComputedStyle(host).position === "static") host.style.position = "relative";
    const cover = document.createElement("div");
    cover.setAttribute("data-unreel-cover", "");
    cover.textContent = tr(itemKey("reelBlocked", "shortBlocked"));
    host.appendChild(cover);
  }

  function uncoverVideo(video) {
    if (!video.hasAttribute("data-unreel-video-covered")) return;
    video.removeAttribute("data-unreel-video-covered");
    const cover = video.parentElement && video.parentElement.querySelector(":scope > [data-unreel-cover]");
    if (cover) cover.remove();
  }

  // Covers a post with a "Hidden by Unreel" plate, keeping its size. Used where the site lays out
  // and lazy-loads the feed from post heights (Facebook's mobile feed).
  function markCollapsed(el) {
    if (!el || el.hasAttribute("data-unreel-collapsed")) return;
    el.setAttribute("data-unreel-collapsed", "");
    el.setAttribute("data-unreel-label", tr("postCollapsed"));
    el.setAttribute("data-unreel-signature", signatureOf(el));
    el.querySelectorAll("video").forEach(stopVideo);
  }

  function markHidden(el) {
    if (!el || el.hasAttribute("data-unreel-hidden")) return;
    el.setAttribute("data-unreel-hidden", "");
    el.setAttribute("data-unreel-signature", signatureOf(el));
  }

  // Virtualized feeds (m.facebook.com, Instagram) reuse the same element for a different post while
  // scrolling. A short fingerprint of the content tells whether a marked element still holds what we hid.
  function signatureOf(el) {
    const text = (el.textContent || "").replace(/\s+/g, " ").trim().slice(0, 160);
    const image = el.querySelector("img, video");
    return `${text}|${image ? (image.currentSrc || image.src || "").slice(-60) : ""}`;
  }

  // Un-marks elements whose content changed, so they are judged again by this sweep.
  function releaseRecycled() {
    document.querySelectorAll("[data-unreel-signature]").forEach((el) => {
      if (el.getAttribute("data-unreel-signature") === signatureOf(el)) return;
      el.removeAttribute("data-unreel-hidden");
      el.removeAttribute("data-unreel-collapsed");
      el.removeAttribute("data-unreel-signature");
    });
  }

  function scheduleSweep() {
    if (sweepTimer === null) sweepTimer = setTimeout(sweep, SWEEP_DELAY_MS);
  }

  // ---------- Block screen ----------

  function pauseVideos() {
    document.querySelectorAll("video").forEach((video) => {
      try {
        video.muted = true;
        if (!video.paused) video.pause();
      } catch (_) {}
    });
  }

  // Neutral screen instead of a short-form page: "Reel blocked", "Back" and, when the platform has one,
  // "Open post without video". Rebuilt when the blocked path changes (the SPA moved to another reel).
  function showBlockScreen(path) {
    const existing = document.getElementById(OVERLAY_ID);
    if (existing && existing.getAttribute("data-path") === path) return;
    hideBlockScreen();

    const shortForm = platform.isShortFormPath(path);
    const alternative = shortForm && platform.alternativeFor ? platform.alternativeFor(path) : null;
    const title = shortForm ? tr(itemKey("reelBlockedTitle", "shortBlockedTitle")) : tr("blockedTitle");
    const text = shortForm ? tr("linkBlockedText") : tr("blockedText");
    const primary = alternative
      ? `<button class="primary" data-action="alternative">${tr("openWithoutVideo")}</button>`
      : `<button class="primary" data-action="home">${tr("home")}</button>`;

    const host = document.createElement("div");
    host.id = OVERLAY_ID;
    host.setAttribute("data-path", path);
    host.setAttribute("data-kind", shortForm ? "short-form" : "page");
    if (alternative) host.setAttribute("data-alternative", alternative.path);
    host.style.cssText = "position:fixed;inset:0;z-index:2147483647;";
    const root = host.attachShadow({ mode: "closed" });
    root.innerHTML = `
      <style>
        :host { --bg: #f2f2f7; --glow: #e9defc; --text: #1c1c1e; --muted: #6c6c70; --button: #e5e5ea; }
        @media (prefers-color-scheme: dark) {
          :host { --bg: #0b0912; --glow: #2a1747; --text: #f3f0fa; --muted: #a39cb8; --button: #1e1930; }
        }
        .screen { position: fixed; inset: 0; display: flex; flex-direction: column; align-items: center;
          justify-content: center; gap: 14px; padding: 32px; box-sizing: border-box; text-align: center;
          background: radial-gradient(circle at 50% 35%, var(--glow) 0%, var(--bg) 65%);
          color: var(--text); font: 16px/1.4 -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif; }
        .mark { width: 76px; height: 76px; border-radius: 22px; display: grid; place-items: center;
          background: linear-gradient(135deg, #ff5f6d, #8c5cf5); font-size: 36px; box-shadow: 0 12px 40px #8c5cf555; }
        h1 { font-size: 24px; margin: 8px 0 0; font-weight: 700; }
        p { margin: 0; max-width: 320px; color: var(--muted); }
        .row { display: flex; flex-wrap: wrap; justify-content: center; gap: 10px; margin-top: 12px; }
        button { appearance: none; border: 0; border-radius: 14px; padding: 13px 20px; font: 600 16px -apple-system, sans-serif; }
        .primary { background: linear-gradient(135deg, #ff5f6d, #8c5cf5); color: #fff; }
        .secondary { background: var(--button); color: var(--text); }
      </style>
      <div class="screen" role="dialog" aria-label="Unreel">
        <div class="mark">⏸︎</div>
        <h1>${title}</h1>
        <p>${text}</p>
        <div class="row">
          <button class="secondary" data-action="back">${tr("back")}</button>
          ${primary}
        </div>
      </div>`;
    root.addEventListener("click", (event) => {
      const action = event.target && event.target.getAttribute && event.target.getAttribute("data-action");
      if (action === "back") {
        if (history.length > 1) history.back();
        else location.assign(platform.homePath || "/");
      } else if (action === "home") {
        location.assign(platform.homePath || "/");
      } else if (action === "alternative" && alternative) {
        rememberNoVideo(alternative.id);
        location.assign(alternative.path);
      }
    });
    document.documentElement.appendChild(host);
    pauseVideos();
    videoPauseTimer = setInterval(pauseVideos, 300);
  }

  function hideBlockScreen() {
    const host = document.getElementById(OVERLAY_ID);
    if (host) host.remove();
    if (videoPauseTimer) {
      clearInterval(videoPauseTimer);
      videoPauseTimer = null;
    }
  }

  // ---------- URL guard ----------

  function checkLocation(force) {
    const path = location.pathname;
    if (!force && path === lastPath) return;
    lastPath = path;
    // Some CSS rules depend on the page (e.g. reels in messages get a placeholder instead of being hidden).
    applyStyle();

    if (!rules.enabled) {
      hideBlockScreen();
      return;
    }
    if (platform.redirect) {
      const target = platform.redirect(location, rules);
      if (target && target !== location.href && !recentlyRedirectedTo(target)) {
        location.replace(target);
        return;
      }
    }
    // A reel opened "without video" stays readable: its videos are covered by the sweep instead.
    if (rules.blockPages && isBlockedPath(path) && !isNoVideoPage()) {
      if (!document.getElementById(OVERLAY_ID)) bridge.recordBlocked(1);
      showBlockScreen(path);
    } else {
      hideBlockScreen();
    }
  }

  // Protects against redirect loops: if the site sends us back within REDIRECT_GUARD_MS after a
  // redirect, the target is treated as unsupported for the rest of the session and never retried.
  function recentlyRedirectedTo(target) {
    const key = "unreelRedirects";
    try {
      const now = Date.now();
      const state = JSON.parse(sessionStorage.getItem(key) || "{}");
      state.unsupported = state.unsupported || [];
      if (state.unsupported.includes(target)) return true;
      if (state.last && state.last.target === target && now - state.last.at < REDIRECT_GUARD_MS) {
        state.unsupported.push(target);
        sessionStorage.setItem(key, JSON.stringify(state));
        return true;
      }
      state.last = { target, at: now };
      sessionStorage.setItem(key, JSON.stringify(state));
    } catch (_) {}
    return false;
  }

  // Stop clicks on short-form links before the SPA router handles them.
  function onClickCapture(event) {
    if (!rules.enabled || !rules.blockPages) return;
    const link = event.target && event.target.closest && event.target.closest("a[href]");
    if (!link) return;
    let url;
    try {
      url = new URL(link.href, location.href);
    } catch (_) {
      return;
    }
    if (!hostMatches(url.hostname.toLowerCase(), platform.linkHosts || platform.hosts)) return;
    if (platform.redirect && platform.redirect(url, rules)) return; // Let redirect handle it after navigation.
    if (!isBlockedPath(url.pathname)) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    bridge.recordBlocked(1);
    showToast(tr("toast"));
  }

  function showToast(text) {
    const toast = document.createElement("div");
    toast.textContent = text;
    toast.style.cssText =
      "position:fixed;left:50%;bottom:max(24px,env(safe-area-inset-bottom));transform:translateX(-50%);" +
      "z-index:2147483647;padding:10px 16px;border-radius:12px;background:#1c1c1e;color:#fff;" +
      "font:600 14px -apple-system,sans-serif;box-shadow:0 8px 30px #0008;pointer-events:none;";
    document.documentElement.appendChild(toast);
    setTimeout(() => toast.remove(), 1800);
  }

  // ---------- Lifecycle ----------

  function apply(settings) {
    if (settings && settings.language) language = settings.language;
    rules = mergeRules(settings);
    if (!rules.enabled) {
      document.querySelectorAll("[data-unreel-hidden]").forEach((el) => el.removeAttribute("data-unreel-hidden"));
      document.querySelectorAll("[data-unreel-collapsed]").forEach((el) => el.removeAttribute("data-unreel-collapsed"));
      document.querySelectorAll("video[data-unreel-video-covered]").forEach(uncoverVideo);
    }
    applyStyle();
    checkLocation(true);
    scheduleSweep();
  }

  function start() {
    applyStyle();
    checkLocation(true);

    new MutationObserver(scheduleSweep).observe(document.documentElement, { childList: true, subtree: true });
    document.addEventListener("click", onClickCapture, true);
    window.addEventListener("popstate", () => checkLocation(false));
    setInterval(() => checkLocation(false), URL_POLL_MS);
    document.addEventListener("DOMContentLoaded", scheduleSweep);

    if (isExtension && extensionAPI.runtime.onMessage) {
      extensionAPI.runtime.onMessage.addListener((message) => {
        if (message && message.type === "settingsChanged") apply(message.settings);
      });
    }
  }

  // Classifies any link independently of the current page (tests and diagnostics):
  // `{ platform, blocked, alternative }`, or null for sites Unreel doesn't know.
  function classifyLink(href) {
    let url;
    try {
      url = new URL(href);
    } catch (_) {
      return null;
    }
    const hostname = url.hostname.toLowerCase();
    const definition = definitions.find((d) => hostMatches(hostname, d.linkHosts || d.hosts));
    if (!definition) return null;
    const blocked = definition.isShortFormPath(url.pathname);
    const alternative = blocked && definition.alternativeFor ? definition.alternativeFor(url.pathname) : null;
    return { platform: definition.id, blocked, alternative: alternative ? alternative.path : null };
  }

  async function register(definition) {
    if (!definitions.includes(definition)) definitions.push(definition);
    const hostname = location.hostname.toLowerCase();
    if (!hostMatches(hostname, definition.hosts)) return;
    if (platform) return;
    platform = definition;

    // Hide with defaults right away so short videos never flash, then refine with stored settings.
    rules = mergeRules(null);
    applyStyle();
    const cached = await bridge.loadCached();
    if (cached && cached.language) language = cached.language;
    rules = mergeRules(cached);
    start();

    const fresh = await bridge.fetchFresh();
    if (fresh) apply(fresh);
  }

  globalThis.Unreel = { register, classifyLink, DEFAULT_RULES };
})();
