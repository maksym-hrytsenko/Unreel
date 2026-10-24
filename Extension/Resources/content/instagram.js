// Instagram rules for Unreel.
"use strict";

(() => {
  const REEL_LINK = 'a[href^="/reel/"], a[href*="/reel/"], a[href^="/reels/"]';

  globalThis.Unreel.register({
    id: "instagram",
    hosts: ["instagram.com"],
    shortFormName: "Reels",
    homePath: "/",

    css(rules) {
      const parts = [];
      if (rules.hideTab) {
        parts.push(`
          a[href="/reels/"], a[href^="/reels/?"], a[href="/reels"],
          a[role="tab"][href$="/reels/"], a[role="tab"][href*="/reels/"]
          { display: none !important; }
        `);
      }
      if (rules.hideInFeed) {
        parts.push(`
          article:has(${REEL_LINK}),
          main a[href*="/reel/"],
          div[role="dialog"] a[href*="/reel/"]
          { display: none !important; }
        `);
      }
      if (rules.hideExplore) {
        parts.push(`a[href="/explore/"], a[href^="/explore/?"] { display: none !important; }`);
      }
      return parts.join("\n");
    },

    labels: {
      selector: 'a[role="link"], a[href], div[role="button"], span[role="link"]',
      words: ["Reels", "Рілси", "Відео Reels"],
      container: null,
    },

    // `/reels/`, `/reel/ID`, `/username/reels/`, `/username/reel/ID`
    isBlockedPath(path) {
      return /(^|\/)reels?(\/|$)/i.test(path);
    },
  });
})();
