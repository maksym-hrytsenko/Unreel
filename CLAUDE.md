# CLAUDE.md: правила розробки Unreel

## Мова
- **Код англійською**: назви змінних, функцій, типів, файлів, коментарі, commit-повідомлення.
- **Документація й UI українською**: `docs/`, `README.md`, усі тексти інтерфейсу (SwiftUI, popup розширення, екран блокування в `core.js`).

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
- Фільтрація має **єдине джерело**: `Extension/Resources/content/*.js`. Ці ж файли копіюються в застосунок для вбудованого браузера. Не дублюй логіку у Swift, хіба що `Platform.isShortFormPath` як запасний guard для навігації.
- Формат JSON налаштувань однаковий для Swift (`FilterSettings`) і JS (`DEFAULT_RULES` у `core.js`). Якщо змінюєш одне, синхронно зміни й інше.
- Нові поля налаштувань задавай з дефолтом при декодуванні (`decodeIfPresent`).

## Стиль
- SwiftUI + Observation (`@Observable`), iOS 17+. Без сторонніх залежностей.
- Тема лише темна. Кольори й компоненти беремо з `App/Theme/`, а не хардкодимо.
- JS: ES2020, без збірки й залежностей, `"use strict"`, усе в namespace `globalThis.Unreel`.
- CSS-селектори для кожної платформи тримай у файлі цієї платформи й групуй за налаштуванням (`hideTab`, `hideInFeed`, …).

## Коли сайти змінюють верстку
1. Відкрий сайт у Safari на Mac з User-Agent iPhone (Develop → User Agent) або в симуляторі.
2. Знайди новий селектор, додай його **поруч** зі старим (не видаляй старий одразу).
3. Перевір, що повідомлення, пости й довгі відео не постраждали.

## Коміти
- Логічні етапи, повідомлення англійською в стилі Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`).
- Після коміту `git push` у `main`.
