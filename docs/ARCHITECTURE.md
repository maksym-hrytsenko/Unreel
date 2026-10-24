# Архітектура Unreel

## Огляд

```
┌──────────────────────────── iPhone ─────────────────────────────┐
│                                                                  │
│  Unreel.app (SwiftUI)                 UnreelExtension.appex      │
│  ┌──────────────────────────┐         (Safari Web Extension)     │
│  │ Онбординг · Огляд ·      │         ┌───────────────────────┐  │
│  │ Браузер · Налаштування   │         │ SafariWebExtension-   │  │
│  │                          │         │ Handler.swift         │  │
│  │ AppModel ──┐             │         └──────────▲────────────┘  │
│  │            ▼             │      native msg    │               │
│  │   SharedStore ◄──────────┼── App Group ───────┘               │
│  │   (UserDefaults suite)   │   UserDefaults     │               │
│  │            ▲             │                    │ runtime msg   │
│  │ FilteredBrowser          │         ┌──────────┴────────────┐  │
│  │ (WKWebView)              │         │ background.js         │  │
│  │   └─ WKUserScript ───────┼── ті самі ──► content/*.js      │  │
│  │      (core + platform)   │   файли    (у сторінках Safari)│  │
│  └──────────────────────────┘         └───────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

Два «двигуни» фільтрації використовують **один і той самий** JS-код (`Extension/Resources/content/`):

1. **Safari Web Extension**: скрипти впроваджуються в `instagram.com`, `facebook.com`, `youtube.com` у Safari.
2. **Вбудований браузер** (`WKWebView`): ті самі файли копіюються в бандл застосунку й впроваджуються як `WKUserScript` в ізольованому світі `WKContentWorld.defaultClient`.

## Структура репозиторію

```
Unreel/
├── project.yml              # XcodeGen: джерело правди для .xcodeproj
├── App/                     # Таргет застосунку (SwiftUI, iOS 17+)
│   ├── UnreelApp.swift      # Точка входу, deep links
│   ├── AppModel.swift       # Стан застосунку (@Observable)
│   ├── Router.swift         # Навігація з інтентів і URL-схеми
│   ├── Theme/               # Кольори, типографіка, спільні компоненти
│   ├── Onboarding/          # Онбординг
│   ├── Home/                # Головний екран
│   ├── Browser/             # Вбудований браузер і впровадження скриптів
│   ├── Settings/            # Налаштування платформ
│   ├── Guides/              # Інструкції (Safari, Команди, Екранний час)
│   ├── Intents/             # App Intents для Команд
│   └── Resources/           # Assets.xcassets, entitlements
├── Extension/               # Таргет Safari Web Extension
│   ├── SafariWebExtensionHandler.swift
│   └── Resources/
│       ├── manifest.json        # копіюються в корінь .appex
│       ├── background.js
│       ├── content/         # core.js + instagram.js / facebook.js / youtube.js
│       ├── popup/           # Спливне вікно розширення
│       └── images/
├── Shared/                  # Swift-код, що компілюється в обидва таргети
│   ├── Platform.swift
│   ├── FilterSettings.swift
│   └── SharedStore.swift
├── branding/                # Іконка, лого (PNG/SVG)
├── tools/                   # Скрипти (генерація іконки)
└── docs/
```

## Модель налаштувань

`FilterSettings` (Swift, `Codable`) серіалізується в JSON, і цей самий JSON читає JS:

```json
{
  "instagram": { "enabled": true, "hideTab": true, "hideInFeed": true, "blockPages": true, "hideExplore": false, "shortsAsRegularVideo": false },
  "facebook":  { "enabled": true, "hideTab": true, "hideInFeed": true, "blockPages": true, "hideExplore": false, "shortsAsRegularVideo": false },
  "youtube":   { "enabled": true, "hideTab": true, "hideInFeed": true, "blockPages": true, "hideExplore": false, "shortsAsRegularVideo": false }
}
```

Поля з префіксом платформи (`hideExplore` для Instagram, `shortsAsRegularVideo` для YouTube) інші платформи ігнорують. Нові поля додаємо з дефолтом у `init(from:)`, щоб старі збережені дані не ламались.

## Потоки даних

### Налаштування → Safari
1. Користувач змінює перемикач у застосунку → `AppModel.settings` → `SharedStore.save()` (App Group `group.com.maksymhrytsenko.unreel`).
2. Сторінка в Safari завантажується → `content/core.js` одразу застосовує кеш із `browser.storage.local` і просить `background.js` про свіжі налаштування.
3. `background.js` → `browser.runtime.sendNativeMessage` → `SafariWebExtensionHandler` читає `SharedStore` → відповідь → кеш і повторне застосування.
4. Спливне вікно розширення може змінити налаштування у зворотному напрямку (`setSettings`).

### Налаштування → вбудований браузер
`BrowserSession` генерує скрипт `globalThis.__UNREEL_BRIDGE__ = { settings }`, що виконується перед `core.js`. Після зміни налаштувань скрипти перевстановлюються, а сторінка перезавантажується.

### Статистика
`core.js` повідомляє `recordBlocked` (через background і native handler або через `WKScriptMessageHandler`) → `SharedStore.recordBlocked` → лічильник «сьогодні / усього». Розширення під час кожного звернення оновлює `extensionLastSeen`, і застосунок показує, що розширення працює.

## Як працює фільтр (content/core.js)

| Шар | Що робить | Коли |
|---|---|---|
| CSS | Ховає вкладки й блоки (`display:none !important`, `:has()`) | `document_start`, до відмальовування |
| Мітки | Ховає пункти навігації з текстом/`aria-label` «Reels», «Shorts» | `MutationObserver` з тротлінгом |
| URL-guard | Перевіряє `location.pathname` (polling 400 мс + `popstate`) | SPA-навігація |
| Перехоплення кліків | `click` у фазі capture на посиланнях `/reel/`, `/shorts/` | До переходу |
| Екран блокування | Shadow-DOM оверлей, пауза всіх `<video>`, кнопки «Назад» / «На головну» | Коли відкрито заблокований URL |
| Swift-guard | `decidePolicyFor` скасовує завантаження заблокованих URL | Лише вбудований браузер |

Кожна платформа реєструється через `Unreel.register({ id, hosts, css(rules), isBlockedPath(path), labels, redirect?(url, rules), sweep?(rules) })`.

## Обмеження підпису (Personal Team)
- Профіль діє 7 днів, потім застосунок треба перевстановити з Xcode (дані зберігаються).
- App Group підтримується; якщо підпис її не дозволить, `SharedStore` перейде на `UserDefaults.standard`. Тоді застосунок і розширення житимуть з окремими налаштуваннями, а розширення налаштовуватиметься через своє спливне вікно.
- FamilyControls недоступний (див. `docs/RESEARCH.md`).
