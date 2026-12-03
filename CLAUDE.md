# CLAUDE.md: правила розробки Unreel

## Мова
- **Код англійською**: назви змінних, функцій, типів, файлів, коментарі, commit-повідомлення.
- **Документація українською**: `docs/`, `README.md`, цей файл.
- **Інтерфейс тримовний (en / uk / ru)**. Жодних рядків інтерфейсу в коді:
  - Swift: лише `L("key")` / `L("key", args…)` з `App/Localization/Localization.swift`. Рядки — в `App/Resources/{en,uk,ru}.lproj/Localizable.strings`. Новий ключ додавай **в усі три** файли.
  - Назви мереж (Instagram, Reels, Shorts) не перекладаються: `Text(verbatim:)`.
  - App Intents: ключі в `Localizable.strings`, фрази Команд в `AppShortcuts.strings`.
  - JS (екран блокування, тост, popup): `Extension/Resources/content/i18n.js`, усі три мови.
  - Перевірка відсутніх ключів: порівняй `L("…")` у коді з ключами в `en.lproj/Localizable.strings`.

## Збірка
- Проєкт генерується з `project.yml` через XcodeGen. `.xcodeproj` не комітимо і вручну не редагуємо.
  ```sh
  xcodegen generate
  xcodebuild -project Unreel.xcodeproj -scheme Unreel -destination 'generic/platform=iOS Simulator' build
  ```
- Встановлення на пристрій: `docs/INSTALL.md` або `./tools/install_on_device.sh`.
- Команда підпису: Personal Team `Q967A579S2` (`DEVELOPMENT_TEAM` у `project.yml`).

## Архітектура (коротко, див. docs/ARCHITECTURE.md)
- `Shared/` компілюється в обидва таргети: лише Foundation, без UIKit і SwiftUI.
- Фільтрація має **єдине джерело**: `Extension/Resources/content/*.js`. Ці ж файли копіюються в застосунок для вікон соцмереж. Не дублюй логіку у Swift.
- **Виняток — правила посилань.** Які адреси є рілсами/шортсами, описано двічі: `Shared/ShortFormLink.swift` (guard навігації й Content Blocker) і `isShortFormPath` / `linkHosts` у JS платформи. Змінюєш одне — зміни інше й додай приклади в `tools/fixtures/links.json` (і ті, що мають блокуватися, і ті, що ні). Правила тримай вузькими: пости, профілі, довгі відео й сайти ніколи не блокуються. Content Blocker не підтримує `|` у регулярних виразах. Деталі: `docs/LINKS.md`.
- **Сторіс не фільтруємо** (Instagram і Facebook): жодних правил для `/stories/…` і стрічки сторіс. Блокуємо лише рілси й шортси.
- **Вікна соцмереж — не браузер.** Не додавай адресний рядок, «вперед», «відкрити сайт» тощо. Навігація обмежена `Platform.allowedDomains`, решта відкривається в браузері за замовчуванням. Новий домен входу додавай туди свідомо.
- Головний сценарій — вікна в застосунку (користувач працює з Chrome). Розширення Safari необов'язкове.
- **Блокування (lock).** Будь-яке нове поле налаштувань обов'язково класифікуй у `PlatformRules.tightened` / `FilterSettings.tightened` (яке значення суворіше), інакше блокування можна обійти. Усі записи налаштувань ідуть через `AppModel.settings` (застосунок) або `SharedStore.saveRespectingLock` (розширення); не пиши в `SharedStore.save` в обхід них.
- Час для блокування — лише `TrustedClock.now()`, ніколи `Date()`.
- Формат JSON налаштувань однаковий для Swift (`FilterSettings`) і JS (`DEFAULT_RULES` у `core.js`). Якщо змінюєш одне, синхронно зміни й інше.
- Нові поля налаштувань задавай з дефолтом при декодуванні (`decodeIfPresent`).

## Стиль
- SwiftUI + Observation (`@Observable`), iOS 17+. Без сторонніх залежностей.
- Інтерфейс **слідує системній темі** (налаштування «Тема»: system/light/dark). Беремо системні кольори й стандартні елементи (`List`, `.borderedProminent`, `ContentUnavailableView`). Токени — в `App/Theme/`, без хардкоду кольорів, які не адаптуються.
- Екран блокування й popup у JS мають обидві теми через `prefers-color-scheme`.
- JS: ES2020, без збірки й залежностей, `"use strict"`, усе в namespace `globalThis.Unreel`.
- CSS-селектори для кожної платформи тримай у файлі цієї платформи й групуй за налаштуванням (`hideTab`, `hideInFeed`, …).

## Тести
- `swift tools/test_filters.swift`: фікстури у WKWebView під реальними адресами. Додавай кейс на кожне нове правило фільтра.
- `./tools/run_lock_tests.sh`: unit-тести блокування й налаштувань.
- `./tools/run_link_tests.sh`: `ShortFormLink` і правила Content Blocker на `tools/fixtures/links.json` + компіляція правил WebKit.
- Таргети: `Unreel`, `UnreelExtension` (Safari Web Extension), `UnreelContentBlocker` («Unreel: посилання»). `Shared/` компілюється в усі три.
- DEBUG-аргументи запуску: `-UnreelDebugOpen <platform>`, `-UnreelDebugURL <url>`, `-UnreelDebugShortsAsVideo YES|NO`, `-UnreelDebugLock <seconds>`, `-UnreelDebugTryDisable YES`.
- Перевірка ключів локалізації: усі `L("…")` мають бути в `en/uk/ru` `Localizable.strings`, а набори ключів трьох мов мають збігатися.

## Діагностика на пристрої
- У вікні соцмережі: довге натискання на «Оновити» → «Зберегти знімок сторінки». DOM після фільтра пишеться в `Documents/Snapshots/<platform>-<time>.json` (`{url, html}`).
- Забрати на Mac:
  ```sh
  xcrun devicectl device copy from --device <udid> --domain-type appDataContainer \
    --domain-identifier com.maksymhrytsenko.unreel --source Documents/Snapshots --destination /tmp/unreel-snapshots
  ```
- Знімки містять особистий вміст користувача (стрічку, переписку): нікуди не комітити й не надсилати.

## Коли сайти змінюють верстку
1. Відкрий сайт у Safari на Mac з User-Agent iPhone (Develop → User Agent) або в симуляторі.
2. Знайди новий селектор, додай його **поруч** зі старим (не видаляй старий одразу).
3. Перевір, що повідомлення, пости й довгі відео не постраждали.

## Коміти
- Логічні етапи, повідомлення англійською в стилі Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`).
- Після коміту `git push` у `main`.

## Ідеї й пропозиції

- Не записуй у документацію, roadmap чи інструкції власні ідеї й пропозиції без підтвердження користувача.
- Справді вдалі ідеї пропонуй у чаті наприкінці роботи, коротко; у документацію записуй лише після згоди користувача.
- Вимогами й планами користувача документацію можна оновлювати без додаткового запиту.
