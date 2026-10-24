<p align="center">
  <img src="branding/AppIcon.png" width="128" alt="Unreel icon">
</p>

<h1 align="center">Unreel</h1>
<p align="center"><b>Соцмережі без рілсів.</b> Instagram, Facebook і YouTube без Reels і Shorts на iPhone.</p>

---

## Що це

Особистий iPhone-застосунок, який прибирає короткі відео з соцмереж:

- **Instagram**: без вкладки Reels і рілсів у стрічці;
- **Facebook**: без Reels і каруселей коротких відео;
- **YouTube**: без Shorts. Звичайні відео, підписки й коментарі працюють як раніше.

Повідомлення, пости, сторіс і довгі відео не зачіпаються.

## Як працює

iOS не дає жодному застосунку змінювати інші застосунки, тому **у нативних Instagram, Facebook і YouTube прибрати рілси неможливо** (деталі в [docs/RESEARCH.md](docs/RESEARCH.md)). Unreel працює з вебверсіями цих мереж двома способами:

1. **Розширення Safari**: ховає рілси й шортси на `instagram.com`, `facebook.com`, `youtube.com` прямо в Safari.
2. **Вбудований браузер Unreel**: ті самі фільтри без налаштування Safari, з окремими вкладками для кожної мережі.

> **Google Chrome** на iPhone не підтримує розширень, тому фільтр у ньому неможливий. Замість Chrome використовуй браузер Unreel або Safari (див. [docs/RESEARCH.md](docs/RESEARCH.md#37-google-chrome-та-інші-браузери-на-ios--фільтрувати-неможливо)).

Щоб рука не тяглася до оригінальних застосунків, у вбудованих інструкціях описано автоматизацію в «Командах» (відкриваєш Instagram → потрапляєш у Unreel) і ліміти «Екранного часу».

## Документація

| Документ | Про що |
|---|---|
| [docs/RESEARCH.md](docs/RESEARCH.md) | Аналоги, підходи, що можливо на iOS, а що ні |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Архітектура, потоки даних, як працює фільтр |
| [docs/FEATURES.md](docs/FEATURES.md) | Функції й налаштування |
| [docs/INSTALL.md](docs/INSTALL.md) | Встановлення на iPhone з особистим Apple ID |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Плани |
| [CLAUDE.md](CLAUDE.md) | Правила розробки |

## Швидкий старт для розробника

```sh
brew install xcodegen
xcodegen generate
open Unreel.xcodeproj
```

Або одразу зібрати й поставити на підключений iPhone:

```sh
./tools/install_on_device.sh
```

## Технології

SwiftUI · Observation · WebKit · Safari Web Extension (Manifest V3) · App Intents · App Groups · XcodeGen. Без сторонніх залежностей.
