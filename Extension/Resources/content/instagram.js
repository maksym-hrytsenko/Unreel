// Instagram rules for Unreel.
"use strict";

(() => {
  // Links to a single reel. Note: `/reels/audio/…` (a reel's sound) and `/<user>/reels/` (profile tab)
  // are not reels themselves, but they appear on every embedded reel player.
  const REEL_LINK = 'a[href^="/reel/"], a[href*="/reel/"]';
  const REEL_PLAYER_LINK = 'a[href*="/reels/audio/"], a[href$="/reels/"]';
  const SUGGESTED_LABELS = ["suggested", "рекомендовано", "рекомендації", "рекомендации", "рекомендуемое"];
  const MAX_ITEM_DEPTH = 14;
  const isMessagePath = (path) => /^\/direct(\/|$)/i.test(path);
  // Stories are never filtered (including reels re-shared to a story and stories with a music sticker,
  // which links to `/reels/audio/…`).
  const isStoryPath = (path) => /^\/stories(\/|$)/i.test(path);
  // Short-form pages; same rules as `ShortFormLink.pathStems` in Swift (see tools/fixtures/links.json).
  const SHORT_FORM_PATHS = [/^\/reels?(\/|$)/i, /^\/share\/reels?(\/|$)/i, /^\/[^/]+\/reels?(\/|$)/i];
  // `/reel/ID`, `/reels/ID`, `/<user>/reel/ID` → the same media as a regular post page.
  const REEL_ID_PATH = /^\/(?:([^/]+)\/)?reels?\/([\w-]{5,})(\/|$)/i;

  // Labels of recommendation blocks and ads (English / Ukrainian / Russian UI).
  const SUGGESTION_TITLES = [
    "suggested for you", "suggested posts", "suggested reels", "suggestions for you",
    "рекомендації для вас", "рекомендовані дописи", "рекомендовано для вас",
    "рекомендации для вас", "рекомендуемые публикации", "рекомендуемые",
  ];
  const AD_LABELS = ["sponsored", "реклама", "спонсорована реклама", "спонсорский контент"];
  const FOLLOW_LABELS = ["follow", "стежити", "підписатися", "подписаться"];

  const textOf = (el) => (el.textContent || "").replace(/\s+/g, " ").trim().toLowerCase();

  // Largest ancestor that holds only this video and a reel player link (one reel "card").
  function reelItemOf(video) {
    let item = null;
    let el = video.parentElement;
    for (let depth = 0; el && el !== document.body && depth < MAX_ITEM_DEPTH; depth += 1) {
      if (el.querySelectorAll("video").length > 1 || el.querySelector("textarea, [contenteditable='true']")) break;
      if (el.querySelector(REEL_PLAYER_LINK)) item = el;
      el = el.parentElement;
    }
    return item;
  }

  function isSuggestedItem(item) {
    return Array.from(item.querySelectorAll("span, div")).some((el) => el.children.length === 0 && SUGGESTED_LABELS.includes(textOf(el)));
  }

  globalThis.Unreel.register({
    id: "instagram",
    hosts: ["instagram.com"],
    linkHosts: ["instagram.com", "instagr.am"],
    shortFormName: "Reels",
    itemKind: "reel",
    homePath: "/",

    css(rules, path) {
      const parts = [];
      if (rules.hideTab) {
        parts.push(`
          a[href="/reels/"], a[href^="/reels/?"], a[href="/reels"],
          a[role="tab"][href$="/reels/"], a[role="tab"][href*="/reels/"]
          { display: none !important; }
        `);
      }
      // In Direct, shared reels get a placeholder (see `messages`) instead of disappearing.
      if (rules.hideInFeed && !isMessagePath(path) && !isStoryPath(path)) {
        parts.push(`
          article:has(${REEL_LINK}), article:has(a[href*="/reels/audio/"]),
          main a[href*="/reel/"],
          div[role="dialog"] a[href*="/reel/"]
          { display: none !important; }
        `);
      }
      if (rules.followingFeedOnly) {
        // Home feed tabs ("For you" / "Following") – keep only Following.
        parts.push(`a[href="/?variant=home"], a[href="/?variant=for_you"] { display: none !important; }`);
      }
      return parts.join("\n");
    },

    labels: {
      selector: 'a[role="link"], a[href], div[role="button"], span[role="link"]',
      words: ["Reels", "Рілси", "Відео Reels"],
      container: null,
    },

    messages: {
      isMessagePath,
      reelSelector: `${REEL_LINK}, a[href*="instagram.com/reel/"]`,
    },

    sweep(rules, hide, { coverVideo }) {
      // Embedded reel players (Direct, profile): the shared one is covered,
      // the "Suggested" reels Instagram appends below it are removed entirely. Never in stories.
      if ((rules.blockInMessages || rules.hideInFeed) && !isStoryPath(location.pathname)) {
        document.querySelectorAll("video").forEach((video) => {
          const item = reelItemOf(video);
          if (!item) return;
          if (isSuggestedItem(item)) hide(item);
          else coverVideo(video);
        });
      }

      // On the home feed, posts with a Follow button come from accounts you don't follow.
      if (rules.hideSuggestedPages && location.pathname === "/") {
        document.querySelectorAll("article button, article div[role='button']").forEach((el) => {
          if (FOLLOW_LABELS.includes(textOf(el))) hide(el.closest("article"));
        });
      }
      // Recommendation carousels and "Suggested for you" sections; sponsored posts.
      document.querySelectorAll('span, h2, h3, h4, div[role="heading"]').forEach((el) => {
        if (el.children.length > 2) return;
        const text = textOf(el);
        if (rules.hideSuggestedPages && SUGGESTION_TITLES.includes(text)) {
          hide(el.closest("article") || el.closest('div[role="presentation"]') || el.parentElement?.parentElement?.parentElement);
        } else if (rules.hideAds && AD_LABELS.includes(text)) {
          const post = el.closest("article");
          if (post) hide(post);
        }
      });
    },

    // `/reels/`, `/reel/ID`, `/share/reel/…`, `/<user>/reels/`, `/<user>/reel/ID`. Not `/p/`, `/tv/`, stories.
    isShortFormPath(path) {
      return SHORT_FORM_PATHS.some((pattern) => pattern.test(path));
    },

    // Explore grid when `hideExplore`.
    isExtraBlockedPath(path, rules) {
      return !!(rules && rules.hideExplore && /^\/explore\/?$/i.test(path));
    },

    // A reel's shortcode also opens its regular post page (`/p/ID/`): caption, likes and comments.
    alternativeFor(path) {
      const match = REEL_ID_PATH.exec(path);
      if (!match || (match[1] || "").toLowerCase() === "share" || match[2].toLowerCase() === "audio") return null;
      return { id: match[2], path: `/p/${match[2]}/` };
    },

    redirect(url, rules) {
      // Home → chronological "Following" feed.
      if (rules.followingFeedOnly && url.pathname === "/" && !/variant=following/.test(url.search)) {
        return `${url.origin}/?variant=following`;
      }
      // Explore grid → search page (search stays usable).
      if (rules.hideExplore && /^\/explore\/?$/i.test(url.pathname)) {
        return `${url.origin}/explore/search/`;
      }
      return null;
    },
  });
})();
