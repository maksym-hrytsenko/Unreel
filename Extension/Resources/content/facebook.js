// Facebook rules for Unreel (www.facebook.com, m.facebook.com and Messenger on the web).
"use strict";

(() => {
  const REEL_LINK = 'a[href*="/reel/"], a[href*="/reels/"]';
  // Outermost post containers on www and m.facebook.com, most specific first.
  const FEED_UNITS = ['[data-tracking-duration-id]', '[data-pagelet^="FeedUnit"]', 'div[role="article"]'];
  // Never hide something bigger than a single post: on m.facebook.com some of these attributes also sit
  // on feed-level wrappers, and hiding one of those stopped the whole feed.
  const MAX_POST_SCREENS = 2.5;
  const isSinglePost = (unit) => {
    if (unit.querySelectorAll("video").length > 2) return false;
    if (unit.querySelectorAll(FEED_UNITS.join(", ")).length > 3) return false;
    const height = unit.getBoundingClientRect().height;
    return height === 0 || height < window.innerHeight * MAX_POST_SCREENS;
  };
  const postOf = (el) => {
    for (const selector of FEED_UNITS) {
      const unit = el.closest(selector);
      if (unit && isSinglePost(unit)) return unit;
    }
    return null;
  };
  // Buttons that only appear on posts from accounts you don't follow (recommendations).
  const FOLLOW_LABELS = ["follow", "стежити", "підписатися", "подписаться", "отслеживать"];
  const JOIN_LABELS = ["join", "join group", "приєднатися", "вступить", "присоединиться"];
  // Call-to-action buttons that only sponsored posts carry (en / uk / ru).
  const AD_CTA_LABELS = [
    "learn more", "shop now", "sign up", "install now", "download", "book now", "apply now", "get offer", "order now",
    "send message", "contact us", "get quote", "subscribe", "watch more", "play game", "use app", "buy now",
    "докладніше", "дізнатися більше", "купити зараз", "зареєструватися", "встановити", "завантажити", "забронювати",
    "подати заявку", "отримати пропозицію", "замовити", "надіслати повідомлення", "зв'язатися з нами", "грати",
    "подробнее", "узнать больше", "купить", "в магазин", "зарегистрироваться", "установить", "скачать", "забронировать",
    "подать заявку", "получить предложение", "заказать", "отправить сообщение", "связаться с нами", "играть",
  ];
  const OPEN_APP_LABELS = ["open app", "відкрити додаток", "відкрити застосунок", "открыть приложение"];
  // Headings of the Reels carousel in the feed (English / Ukrainian / Russian UI).
  const CAROUSEL_TITLES = ["reels", "reels and short videos", "reels і короткі відео", "reels та короткі відео", "reels и короткие видео", "рілси"];
  // Recommendation units and ads.
  const SUGGESTION_TITLES = [
    "suggested for you", "people you may know", "suggested groups", "suggested pages",
    "рекомендовано для вас", "люди, яких ви можете знати", "рекомендовані групи",
    "рекомендации для вас", "люди, которых вы можете знать", "рекомендуемые группы",
  ];
  const AD_LABELS = ["sponsored", "реклама", "спонсоровано", "спонсорская реклама"];
  const isMessagePath = (path) => /^\/(messages|t)(\/|$)/i.test(path);
  // Stories are never filtered: the viewer pages are skipped and the stories tray on the feed is never collapsed.
  const isStoryPath = (path) => /^\/stories(\/|$)/i.test(path);
  const STORIES_TRAY = 'a[href*="/stories/"], [aria-label="Stories"], [aria-label="Історії"], [aria-label="Истории"]';
  const isStoriesUnit = (unit) => !!unit.querySelector(STORIES_TRAY) && !unit.querySelector(REEL_LINK);
  // Short-form pages; same rules as `ShortFormLink.pathStems` in Swift (see tools/fixtures/links.json).
  // `/watch/?v=` (long videos and some reels alike), posts, photos and `/share/p|v/` stay open.
  const SHORT_FORM_PATHS = [/^\/reels?(\/|$)/i, /^\/share\/r(\/|$)/i, /^\/watch\/reels?(\/|$)/i, /^\/[^/]+\/reels?(\/|$)/i];
  const isHomePath = (path) => path === "/" || /^\/home\.php$/i.test(path);

  // The mobile feed loads the next page only on scroll. When most posts are collapsed, the page may
  // be too short to scroll, so nudge the scroll position while the end of the feed is on screen.
  let lastNudge = 0;
  function nudgeFeedLoading() {
    const now = Date.now();
    if (now - lastNudge < 1500) return;
    const doc = document.scrollingElement || document.documentElement;
    if (doc.scrollHeight - (window.scrollY + window.innerHeight) > window.innerHeight * 0.5) return;
    lastNudge = now;
    window.scrollBy(0, 1);
    window.scrollBy(0, -1);
    window.dispatchEvent(new Event("scroll"));
  }

  // Text without Facebook's private-use icon glyphs.
  const meaningfulText = (el) => (el.textContent || "").replace(/[\uE000-\uF8FF]|[\uDB80-\uDBFF][\uDC00-\uDFFF]/g, "").replace(/\s+/g, " ").trim().toLowerCase();
  const VIEW_COUNTER = /^(\d+([.,]\d+)?\s?(тис|млн|тыс|k|m)?\.?\s?)+$/i;
  const isViewCounterOnly = (unit) => {
    const text = meaningfulText(unit).replace(/\u00a0/g, " ");
    return text.length > 0 && text.length < 24 && VIEW_COUNTER.test(text);
  };

  const textOf = (el) => (el.textContent || "").replace(/\s+/g, " ").trim().toLowerCase();

  globalThis.Unreel.register({
    id: "facebook",
    hosts: ["facebook.com", "messenger.com"],
    linkHosts: ["facebook.com", "fb.com"],
    shortFormName: "Reels",
    itemKind: "reel",
    homePath: "/",

    css(rules, path) {
      const parts = [];
      if (rules.hideTab) {
        parts.push(`
          a[aria-label="Reels"], a[href="/reel/"], a[href="/reels/"],
          a[href^="https://www.facebook.com/reel/?"], a[href="https://www.facebook.com/reel/"],
          li:has(> div > a[href="/reel/"]), li:has(a[href="https://www.facebook.com/reel/"])
          { display: none !important; }
        `);
      }
      if (rules.hideInFeed && !isMessagePath(path) && !isStoryPath(path)) {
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

    messages: {
      isMessagePath,
      reelSelector: `${REEL_LINK}, a[href*="fb.watch"], a[href*="instagram.com/reel/"], a[href*="l.facebook.com"][href*="reel"]`,
    },

    sweep(rules, hide, { collapse }) {
      if (isStoryPath(location.pathname)) return;
      document.querySelectorAll('h2, h3, h4, span[dir="auto"], [role="heading"]').forEach((heading) => {
        if (heading.children.length > 3) return;
        const text = textOf(heading);
        const isReels = rules.hideInFeed && CAROUSEL_TITLES.includes(text);
        const isSuggestion = (rules.hideSuggestedPages && SUGGESTION_TITLES.includes(text)) || (rules.hideAds && AD_LABELS.includes(text));
        if (!isReels && !isSuggestion) return;
        const unit = postOf(heading);
        if (unit) collapse(unit);
      });

      // The Reels carousel is two sibling units: the "Reels" header and a row of thumbnails whose only
      // text is a view counter ("1 млн", "2.5M"). Collapse the row as well.
      if (rules.hideInFeed) {
        document.querySelectorAll(FEED_UNITS.join(", ")).forEach((unit) => {
          if (unit.hasAttribute("data-unreel-collapsed") || unit.querySelector(FEED_UNITS.join(", "))) return;
          const previous = unit.previousElementSibling;
          const afterReelsHeader = previous && previous.hasAttribute("data-unreel-collapsed") && CAROUSEL_TITLES.includes(meaningfulText(previous));
          if ((afterReelsHeader || isViewCounterOnly(unit)) && !isStoriesUnit(unit)) collapse(unit);
        });
      }

      // "Open app" banner pushing to the native app.
      document.querySelectorAll('button, a, div[role="button"]').forEach((el) => {
        if (OPEN_APP_LABELS.includes(textOf(el))) hide(el.closest('[style*="position: fixed"], [style*="position:fixed"]') || el);
      });

      if (!isHomePath(location.pathname)) return;
      nudgeFeedLoading();

      // Ads: "Sponsored" is often split into single letters, so also look for ad-only signals.
      if (rules.hideAds) {
        document.querySelectorAll('a[href*="/ads/"], a[href*="ad_id="], [aria-label="Sponsored"], [aria-label="Реклама"], [aria-label="Спонсоровано"]')
          .forEach((el) => { const unit = postOf(el); if (unit) collapse(unit); });
        document.querySelectorAll('a[role="button"], div[role="button"], button, a[href*="l.facebook.com/l.php"]').forEach((el) => {
          if (el.children.length > 3 || !AD_CTA_LABELS.includes(textOf(el))) return;
          const unit = postOf(el);
          if (unit) collapse(unit);
        });
        // Letters of "Sponsored" rendered as separate spans inside the post header.
        // The label is a bare <span> next to the author ("Реклама"), sometimes split into letters.
        document.querySelectorAll("span, div[dir='auto']").forEach((el) => {
          if (el.children.length > 12) return;
          const squashed = (el.textContent || "").replace(/[\s·•]/g, "").toLowerCase();
          if (squashed.length > 16 || !/^(sponsored|реклама|спонсоровано|спонсорская|спонсорованареклама)$/.test(squashed)) return;
          const unit = postOf(el);
          if (unit && !unit.querySelector(FEED_UNITS.join(", "))) collapse(unit);
        });
      }

      // Posts from pages you don't follow carry "Follow"; from groups you haven't joined, "Join".
      const followLabels = [...(rules.hideSuggestedPages ? FOLLOW_LABELS : []), ...(rules.hideSuggestedGroups ? JOIN_LABELS : [])];
      if (followLabels.length) {
        document.querySelectorAll('button, a, div[role="button"], span[role="button"], [data-action-id]').forEach((el) => {
          if (el.children.length > 3 || !followLabels.includes(textOf(el))) return;
          const unit = postOf(el);
          if (unit) collapse(unit);
        });
      }

      // Vertical videos in the feed are reels even without a Reels label.
      if (rules.hideVerticalVideos) {
        document.querySelectorAll("video").forEach((video) => {
          const rect = video.getBoundingClientRect();
          const portrait = (video.videoHeight > video.videoWidth * 1.1) || (rect.width > 0 && rect.height > rect.width * 1.1);
          if (!portrait) return;
          const unit = postOf(video);
          if (unit && !isStoriesUnit(unit)) collapse(unit);
        });
      }
    },

    // No "open without video" view: a reel has no stable post URL on Facebook's mobile site.
    isShortFormPath(path) {
      return SHORT_FORM_PATHS.some((pattern) => pattern.test(path));
    },

    // No redirect to a chronological feed: m.facebook.com ignores `home.php?sk=h_chr` and rewrites
    // the URL back to "/", which caused repeated reloads. Recommendations are hidden in `sweep`.
  });
})();
