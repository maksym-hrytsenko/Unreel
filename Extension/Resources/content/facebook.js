// Facebook rules for Unreel (www.facebook.com and m.facebook.com).
"use strict";

(() => {
  const REEL_LINK = 'a[href*="/reel/"], a[href*="/reels/"]';
  const FEED_UNIT = '[data-pagelet^="FeedUnit"], div[role="article"], [data-tracking-duration-id], div[data-mcomponent="MContainer"]';
  // Headings of the Reels carousel in the feed (English / Ukrainian / Russian UI).
  const CAROUSEL_TITLES = ["reels", "reels and short videos", "reels і короткі відео", "reels та короткі відео", "reels и короткие видео", "рілси"];

  globalThis.Unreel.register({
    id: "facebook",
    hosts: ["facebook.com"],
    shortFormName: "Reels",
    homePath: "/",

    css(rules) {
      const parts = [];
      if (rules.hideTab) {
        parts.push(`
          a[aria-label="Reels"], a[href="/reel/"], a[href="/reels/"],
          a[href^="https://www.facebook.com/reel/?"], a[href="https://www.facebook.com/reel/"],
          li:has(> div > a[href="/reel/"]), li:has(a[href="https://www.facebook.com/reel/"])
          { display: none !important; }
        `);
      }
      if (rules.hideInFeed) {
        parts.push(`
          div[role="article"]:has(${REEL_LINK}),
          [data-pagelet^="FeedUnit"]:has(${REEL_LINK}),
          div[aria-label="Reels"], div[aria-label="Рілси"]
          { display: none !important; }
        `);
      }
      return parts.join("\n");
    },

    labels: {
      selector: 'a[role="link"], a[href], div[role="tab"], div[role="button"], [aria-label]',
      words: ["Reels", "Рілси", "Відео Reels"],
      container: null,
    },

    // Hide the "Reels and short videos" carousel, which has no stable selector.
    sweep(rules, hide) {
      if (!rules.hideInFeed) return;
      document.querySelectorAll('h2, h3, span[dir="auto"], [role="heading"]').forEach((heading) => {
        const text = (heading.textContent || "").trim().toLowerCase();
        if (!CAROUSEL_TITLES.includes(text)) return;
        const unit = heading.closest(FEED_UNIT);
        if (unit) hide(unit);
      });
    },

    isBlockedPath(path) {
      return /(^|\/)reels?(\/|$)/i.test(path);
    },
  });
})();
