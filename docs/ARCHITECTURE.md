# Архітектура Unreel

_Версія 1.3. Додано блокування рілсів і шортсів за посиланнями (`ShortFormLink`, Content Blocker, екран «Рілс заблоковано» з «Відкрити допис без відео»); сторіс більше не фільтруються. Див. `docs/LINKS.md`._

## Огляд

```
┌──────────────────────────── iPhone ─────────────────────────────┐
│                                                                  │
│  Unreel.app (SwiftUI)                 UnreelExtension.appex      │
│  ┌──────────────────────────┐         (Safari, необов'язково)    │
│  │ Онбординг · Головна ·    │         ┌───────────────────────┐  │
│  │ Налаштування · Інструкції│         │ SafariWebExtension-   │  │
│  │                          │         │ Handler.swift         │  │
│  │ AppModel ──┐             │         └──────────▲────────────┘  │
│  │            ▼             │      native msg    │               │
│  │   SharedStore ◄──────────┼── App Group ───────┘               │
│  │   (налаштування, мова,   │   UserDefaults     │               │
│  │    статистика)           │                    │ runtime msg   │
│  │            ▲             │         ┌──────────┴────────────┐  │
│  │ PlatformScreen           │         │ background.js         │  │
│  │ (WKWebView, 1 домен)     │         │                       │  │
│  │   └─ WKUserScript ───────┼── ті самі ──► content/*.js      │  │
│  │      (i18n+core+platform)│   файли    (у сторінках Safari)│  │
│  └──────────────────────────┘         └───────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

Фільтр (`Extension/Resources/content/*.js`) — **один** для двох місць:

1. **Вікна соцмереж у застосунку** (`PlatformSession`): основний сценарій. Скрипти впроваджуються як `WKUserScript` в ізольований світ `WKContentWorld.defaultClient`.
2. **Розширення Safari**: необов'язкове, для тих, хто відкриває сайти в Safari.

Третє місце — **Content Blocker «Unreel: посилання»** (`ContentBlocker/`, `UnreelContentBlocker.appex`). Він не використовує JS: правила WebKit генерує `ShortFormLink.contentBlockerRules` з налаштувань у App Group. Блокує завантаження сторінок рілсів і шортсів у Safari та у вбудованих вікнах Safari (`SFSafariViewController`) інших застосунків.

У Google Chrome на iOS впроваджувати код неможливо (див. `docs/RESEARCH.md`, 3.7, і `docs/LINKS.md`).

## Структура репозиторію

```
Unreel/
├── project.yml                 # XcodeGen: джерело правди для .xcodeproj
├── App/                        # Таргет застосунку (SwiftUI, iOS 17+)
│   ├── UnreelApp.swift         # Точка входу, RootView, deep links, тема, мова
│   ├── AppModel.swift          # Стан застосунку (@Observable)
│   ├── QuickActions.swift      # Швидкі дії з іконки + AppDelegate/SceneDelegate
│   ├── Localization/           # AppLanguage, AppAppearance, Localizer, L()
│   ├── Theme/                  # Токени на системних кольорах, компоненти
│   ├── Onboarding/
│   ├── Home/                   # Головний екран: список мереж, поради
│   ├── Platform/               # PlatformSession (WKWebView) + PlatformScreen
│   ├── Settings/               # Налаштування, налаштування платформи
│   ├── Guides/                 # Інструкції (оригінальні застосунки, Chrome, Команди…)
│   ├── Intents/                # App Intents для Команд
│   └── Resources/
│       ├── {en,uk,ru}.lproj/   # Localizable.strings, AppShortcuts.strings
│       └── Assets.xcassets
├── Extension/                  # Таргет Safari Web Extension
│   ├── SafariWebExtensionHandler.swift
│   └── Resources/
│       ├── manifest.json, background.js   # копіюються в корінь .appex
│       ├── content/            # i18n.js, core.js, instagram.js, facebook.js, youtube.js
├── ContentBlocker/             # Таргет Content Blocker «Unreel: посилання»
├── Shared/                     # Лише Foundation: Platform, FilterSettings, ShortFormLink, SharedStore, ProtectionLock
├── tools/fixtures/links.json   # Посилання, що мають і не мають блокуватися (Swift і JS)
│       ├── popup/
│       ├── images/
│       └── _locales/
├── Shared/                     # Swift для обох таргетів (лише Foundation)
├── branding/  tools/  docs/
```

## Вікно соцмережі (PlatformSession)

| Що | Як |
|---|---|
| Без браузерних елементів | Лише «Закрити», назва мережі, «Оновити». Назад — свайпом |
| Прив'язка до домену | `decidePolicyFor`: головний фрейм поза `Platform.allowedDomains` → `UIApplication.open` (браузер за замовчуванням) і `.cancel` |
| Не стрибати в нативні застосунки | Схеми `instagram://`, `youtube://`, `intent://` скасовуються; дозвіл без universal links (`allow + 2`) |
| Сесія | Один `WKWebView` на мережу; `WKWebsiteDataStore.default()` зберігає вхід |
| Вхід Google | User agent мобільного Safari |
| Посилання на рілси | `ShortFormLink.platform(of:)` для повних завантажень сторінок. Відкрите ззовні, перенаправленням чи в порожньому вікні: `loadHTMLString` з порожнім документом під адресою рілса, на якому `core.js` малює екран блокування (лічильник збільшує JS). Натискання на сторінці, що вже відкрита: `.cancel` і сповіщення |

Дозволені домени: Instagram — `instagram.com`, `instagr.am`, `facebook.com` (вхід через FB); Facebook — `facebook.com`, `fb.com`, `messenger.com`; YouTube — `youtube.com`, `youtu.be`, `google.com` (вхід і згода на cookies).

## Модель налаштувань

`FilterSettings` (Swift, `Codable`) ⇄ JSON для JS. Для скриптів додається поле `language`:

```json
{
  "language": "uk",
  "instagram": { "enabled": true, "hideTab": true, "hideInFeed": true, "blockPages": true, "hideExplore": false, "shortsAsRegularVideo": false },
  "facebook":  { "...": "..." },
  "youtube":   { "...": "..." }
}
```

Нові поля додаємо з дефолтом у `init(from:)`. Невідомі поля (як-от `language`) декодер ігнорує.

## Блокування вимкнення (v1.2)

```
          startLock(until:)                      settings.didSet
 UI ───────────────► AppModel ──────────────────► tightened(toAtLeast: old)   (лише суворіше)
                       │  persist(lock:)
                       ├──► Keychain (LockKeychain)   ← переживає перевстановлення
                       └──► App Group (SharedStore.lock) ──► SafariWebExtensionHandler (теж tightened)

 LockStatus.of(lock, clock: TrustedClock)
   TrustedClock.now():
     anchor{date, monotonicNanos, bootSession} + (CLOCK_MONOTONIC − anchor) → verified
     інша сесія завантаження → max(wall, anchor.date), unverified → замок не знімається
   NetworkTime.fetch() (HEAD apple.com / google.com, заголовок Date) → anchor(at:)
```

- `FilterSettings.tightened(toAtLeast:)` — єдина точка правил «що суворіше». Для кожного поля визначено, яке значення суворіше (`true` для всіх, крім `shortsAsRegularVideo`).
- `AppModel.settings.didSet` під `@Observable` повторно входить у себе при присвоєнні, тому присвоєння відбувається лише якщо значення змінюється.
- Замок можна лише подовжити (`ProtectionLock.merged`).
- Тести: `tools/run_lock_tests.sh` (16 перевірок: посилення, міграція, годинник, перезавантаження, злиття).

## Повідомлення та стрічка (v1.2)

- Платформа описує `messages: { isMessagePath, reelSelector }`. `core.js → blockReelsInMessages()` позначає посилання на рілси атрибутом `data-unreel-reel-blocked`; CSS ховає вміст, вимикає дотики й показує `::after` з локалізованим «Рілс заблоковано».
- `css(rules, path)` отримує шлях: у повідомленнях рілси не ховаються, а замінюються плашкою.
- `redirect(url, rules)`: Instagram `/` → `/?variant=following`, `/explore/` → `/explore/search/`; для Facebook перенаправлення немає (сайт його відкочує). Захист від циклів: якщо сайт повернув назад протягом 10 с, ціль вважається непідтримуваною до кінця сесії (`sessionStorage`).
- Початкова сторінка у Swift: `Platform.homeURL(rules:filtering:)`.
- Тести фільтра: `swift tools/test_filters.swift` (11 сценаріїв у WKWebView на фікстурах під реальними адресами).

## Приховати, згорнути чи закрити

| Дія | Атрибут | Де | Чому |
|---|---|---|---|
| Приховати (`display:none`) | `data-unreel-hidden` | Кнопки, полиці, Instagram-пости | Звичайний випадок |
| Закрити плашкою «Приховано Unreel» **без зміни висоти** | `data-unreel-collapsed` | Пости в стрічці Facebook | m.facebook.com розкладає стрічку й вирішує, коли вантажити нові пости, за висотою постів. І видалення, і згортання до рядка зупиняли підвантаження (перевірено знімками 24.10.2026) |
| (усі мітки) | `data-unreel-signature` | Будь-який прихований/згорнутий елемент | Віртуальні стрічки підставляють новий пост у старий елемент; `releaseRecycled()` знімає мітку, якщо відбиток вмісту змінився |
| Закрити відео плашкою | `data-unreel-video-covered` + `[data-unreel-cover]` | Вбудовані плеєри рілсів у Direct і профілі; допис, відкритий «без відео» | `<video>` не підтримує `::after`, тому плашка — сусідній елемент |

Сторіс не фільтруються: Instagram пропускає `/stories/…` у CSS і `sweep` (сторіс з музикою містять посилання `/reels/audio/…`, яке раніше закривало відео), Facebook пропускає `/stories/…` повністю і не згортає стрічку сторіс на головній.

## Мова та оформлення

- `AppLanguage`: `system | en | uk | ru`. `Localizer` бере рядки з відповідного `*.lproj`-бандла, тож мова змінюється без перезапуску. `RootView` має `.id(model.language)`, тому все дерево перебудовується. Обраний код (`en/uk/ru`) пишеться в App Group, щоб розширення й екран блокування в JS говорили тією самою мовою (`content/i18n.js`).
- App Intents і фрази Команд локалізуються системою за мовою iOS (`Localizable.strings`, `AppShortcuts.strings`).
- `AppAppearance`: `system | light | dark` → `.preferredColorScheme`. Кольори — системні (`systemGroupedBackground`, `secondarySystemGroupedBackground`, `.primary/.secondary`), бренд — лише акцент і градієнт.

## Як працює фільтр (content/core.js)

| Шар | Що робить | Коли |
|---|---|---|
| CSS | Ховає кнопки й блоки (`display:none !important`, `:has()`) | `document_start`, до відмальовування |
| Мітки | Ховає пункти навігації з текстом/`aria-label` «Reels», «Shorts» | `MutationObserver` з тротлінгом |
| URL-guard | Перевіряє `location.pathname` (polling 400 мс + `popstate`) | SPA-навігація |
| Перехоплення кліків | `click` у capture-фазі на посиланнях `/reel/`, `/shorts/` | До переходу |
| Екран блокування | Shadow DOM, світла/темна тема за `prefers-color-scheme`, локалізований, ставить `<video>` на паузу. Для рілса чи шортса: «Рілс заблоковано», «Назад» і «Відкрити допис без відео» (`alternativeFor`) або «На головну». Стан дублюється в атрибутах хоста (`data-kind`, `data-alternative`) для тестів | Відкрито заблокований URL |
| «Без відео» | ID з `alternativeFor` зберігається в `sessionStorage` (`unreelNoVideo`); на сторінках з цим ID відео закриваються, екран блокування не показується | Після кнопки «Відкрити допис без відео» |

Платформа реєструється через `Unreel.register({ id, hosts, linkHosts, shortFormName, itemKind, css(rules, path), isShortFormPath(path), isExtraBlockedPath?(path, rules), alternativeFor?(path), labels, messages?, redirect?, sweep? })`. `Unreel.classifyLink(href)` класифікує будь-яке посилання незалежно від поточної сторінки (тести).

## Швидкі дії та Команди

- `QuickActions.update` виставляє динамічні `UIApplicationShortcutItem` для ввімкнених мереж. Обробку виконують `AppDelegate` (холодний старт) і `SceneDelegate`.
- `OpenPlatformIntent` («Відкрити без рілсів») і URL-схема `unreel://open/<platform>` відкривають `PlatformScreen` через `AppModel.open`.
- `OpenLinkIntent` («Відкрити посилання в Unreel») і `unreel://open?url=<посилання>` викликають `AppModel.openLink`: вікно потрібної мережі з цим посиланням (рілс одразу заблокований), інші сайти — у браузері за замовчуванням.
- Зміни налаштувань (`AppModel.settings.didSet`, `SafariWebExtensionHandler` для popup) викликають `SFContentBlockerManager.reloadContentBlocker`.

## Обмеження підпису (Personal Team)
- Профіль діє 7 днів.
- App Group працює з безкоштовною командою (перевірено).
- FamilyControls недоступний.
