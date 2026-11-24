// UI strings for the block screen, toast and extension popup.
"use strict";

(() => {
  if (globalThis.UnreelI18n) return;

  const STRINGS = {
    en: {
      reelBlockedTitle: "Reel blocked",
      shortBlockedTitle: "Short blocked",
      linkBlockedText: "Unreel doesn't show short videos, even from a link. Posts, stories and regular videos work as usual.",
      openWithoutVideo: "Open post without video",
      shortBlocked: "🚫 Short blocked",
      blockedTitle: "{name} hidden",
      blockedText: "Unreel blocked this page. Messages, posts and regular videos work as usual.",
      back: "Back",
      home: "Home",
      toast: "{name} blocked by Unreel",
      reelBlocked: "🚫 Reel blocked",
      postCollapsed: "Hidden by Unreel",
      popupTagline: "Social media without reels",
      popupHint: "More settings are in the Unreel app.",
    },
    uk: {
      reelBlockedTitle: "Рілс заблоковано",
      shortBlockedTitle: "Шортс заблоковано",
      linkBlockedText: "Unreel не показує короткі відео, навіть відкриті за посиланням. Пости, сторіс і звичайні відео працюють як завжди.",
      openWithoutVideo: "Відкрити допис без відео",
      shortBlocked: "🚫 Шортс заблоковано",
      blockedTitle: "{name} приховано",
      blockedText: "Unreel заблокував цю сторінку. Повідомлення, пости й звичайні відео доступні як завжди.",
      back: "Назад",
      home: "На головну",
      toast: "{name} заблоковано Unreel",
      reelBlocked: "🚫 Рілс заблоковано",
      postCollapsed: "Приховано Unreel",
      popupTagline: "Соцмережі без рілсів",
      popupHint: "Детальні налаштування є в застосунку Unreel.",
    },
    ru: {
      reelBlockedTitle: "Рилс заблокирован",
      shortBlockedTitle: "Шортс заблокирован",
      linkBlockedText: "Unreel не показывает короткие видео, даже открытые по ссылке. Посты, сторис и обычные видео работают как обычно.",
      openWithoutVideo: "Открыть пост без видео",
      shortBlocked: "🚫 Шортс заблокирован",
      blockedTitle: "{name} скрыты",
      blockedText: "Unreel заблокировал эту страницу. Сообщения, посты и обычные видео доступны как обычно.",
      back: "Назад",
      home: "На главную",
      toast: "{name} заблокированы Unreel",
      reelBlocked: "🚫 Рилс заблокирован",
      postCollapsed: "Скрыто Unreel",
      popupTagline: "Соцсети без рилсов",
      popupHint: "Подробные настройки — в приложении Unreel.",
    },
  };

  /// Resolves an explicit language, falling back to the browser language and then English.
  function resolve(language) {
    const candidates = [language, ...(navigator.languages || [navigator.language])];
    for (const candidate of candidates) {
      const code = (candidate || "").slice(0, 2).toLowerCase();
      if (STRINGS[code]) return code;
    }
    return "en";
  }

  function t(language, key, params) {
    const table = STRINGS[resolve(language)];
    let text = table[key] || STRINGS.en[key] || key;
    for (const [name, value] of Object.entries(params || {})) text = text.replace(`{${name}}`, value);
    return text;
  }

  globalThis.UnreelI18n = { t, resolve };
})();
