// YouTube rules for Unreel (www.youtube.com and m.youtube.com). Only Shorts are affected.
"use strict";

(() => {
  const SHORTS_LINK = 'a[href^="/shorts/"], a[href*="youtube.com/shorts/"]';

  globalThis.Unreel.register({
    id: "youtube",
    hosts: ["youtube.com"],
    linkHosts: ["youtube.com", "youtu.be"],
    shortFormName: "Shorts",
    itemKind: "short",
    homePath: "/",

    css(rules) {
      const parts = [];
      if (rules.hideTab) {
        parts.push(`
          /* Mobile bottom bar */
          ytm-pivot-bar-item-renderer:has(.pivot-shorts),
          ytm-pivot-bar-item-renderer:has([class*="pivot-shorts"]),
          ytm-pivot-bar-item-renderer:has(${SHORTS_LINK}),
          /* Desktop / iPad side guide */
          ytd-guide-entry-renderer:has(a[title="Shorts"]),
          ytd-guide-entry-renderer:has(${SHORTS_LINK}),
          ytd-mini-guide-entry-renderer[aria-label="Shorts"],
          ytd-mini-guide-entry-renderer:has(${SHORTS_LINK}),
          /* Channel tabs and filter chips */
          yt-tab-shape[tab-title="Shorts"],
          ytm-chip-cloud-chip-renderer:has(${SHORTS_LINK})
          { display: none !important; }
        `);
      }
      if (rules.hideInFeed) {
        parts.push(`
          ytm-reel-shelf-renderer, ytd-reel-shelf-renderer,
          ytd-rich-shelf-renderer[is-shorts],
          ytd-rich-section-renderer:has(ytd-rich-shelf-renderer[is-shorts]),
          ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2, ytm-reel-shelf-renderer, ${SHORTS_LINK}),
          grid-shelf-view-model:has(ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2),
          ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2, ytd-reel-item-renderer,
          ytm-rich-item-renderer:has(${SHORTS_LINK}), ytd-rich-item-renderer:has(${SHORTS_LINK}),
          ytm-video-with-context-renderer:has(${SHORTS_LINK}), ytd-video-renderer:has(${SHORTS_LINK}),
          ytm-compact-video-renderer:has(${SHORTS_LINK}), ytd-compact-video-renderer:has(${SHORTS_LINK}),
          ytd-grid-video-renderer:has(${SHORTS_LINK})
          { display: none !important; }
        `);
      }
      return parts.join("\n");
    },

    labels: {
      selector: "ytm-pivot-bar-item-renderer, ytd-guide-entry-renderer, ytd-mini-guide-entry-renderer, yt-tab-shape, ytm-chip-cloud-chip-renderer, [role='tab']",
      words: ["Shorts"],
      container: null,
    },

    // Search results and shelves sometimes use a section title instead of a tag.
    sweep(rules, hide) {
      if (!rules.hideInFeed) return;
      document.querySelectorAll("ytm-shelf-renderer, ytd-shelf-renderer, ytm-item-section-renderer").forEach((shelf) => {
        const title = shelf.querySelector("h2, .shelf-title, #title");
        if (title && (title.textContent || "").trim().toLowerCase() === "shorts") hide(shelf);
      });
    },

    // `/shorts/ID` and channel tabs like `/@name/shorts`; same rule as `ShortFormLink.pathStems` in Swift.
    isShortFormPath(path) {
      return /(^|\/)shorts(\/|$)/i.test(path);
    },

    // The regular watch page of the same video (description and comments; the player stays covered).
    alternativeFor(path) {
      const match = /^\/shorts\/([\w-]{6,})/.exec(path);
      return match ? { id: match[1], path: `/watch?v=${match[1]}` } : null;
    },

    redirect(url, rules) {
      if (!rules.shortsAsRegularVideo) return null;
      const match = /^\/shorts\/([\w-]{6,})/.exec(url.pathname);
      return match ? `${url.origin}/watch?v=${match[1]}` : null;
    },
  });
})();
