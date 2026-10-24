<p align="center">
  <img src="branding/AppIcon.png" width="128" alt="Unreel icon">
</p>

<h1 align="center">Unreel</h1>
<p align="center"><b>Соцмережі без рілсів.</b> Instagram, Facebook і YouTube без кнопок і стрічок Reels та Shorts на iPhone.</p>

---

## Що це

Особистий iPhone-застосунок, у якому соцмережі відкриваються **без кнопки Reels/Shorts**:

- **Instagram**: без вкладки Reels і рілсів у стрічці;
- **Facebook**: без Reels і каруселей коротких відео;
- **YouTube**: без Shorts. Звичайні відео, підписки й коментарі працюють як раніше.

Повідомлення, пости, сторіс і довгі відео лишаються.

## Як працює

iOS не дозволяє змінювати інші застосунки й будь-які браузери, крім Safari. Тому Unreel відкриває **вебверсію** кожної мережі у власному повноекранному вікні з фільтром. Кнопки Reels/Shorts там просто немає. Це не браузер: немає адресного рядка, а посилання на інші сайти відкриваються в браузері за замовчуванням (наприклад, у Chrome).

| Де | Кнопка Reels/Shorts | Як |
|---|---|---|
| Instagram / Facebook / YouTube **в Unreel** | ✅ прибрана | Фільтр Unreel |
| Оригінальний **Facebook** | ❌ лишається | Вкладка Video закріплена, Facebook не дає її сховати. Користуйся Facebook в Unreel |
| Оригінальний **YouTube** | ⚠️ обмежена | «Ліміт стрічки Shorts = 0 хв» у налаштуваннях YouTube |
| Оригінальний **Instagram** | ❌ лишається | Неможливо. Видали оригінал і користуйся Unreel |
| **Google Chrome** | ❌ лишається | Chrome на iOS не підтримує розширень |
| **Safari** | ✅ прибрана | Необов'язкове розширення Unreel |

Деталі й порівняння підходів: [docs/RESEARCH.md](docs/RESEARCH.md).

## Можливості

- Вікна Instagram, Facebook, YouTube з збереженим входом в акаунти.
- Швидкі дії з іконки (довге натискання): одразу відкрити потрібну мережу.
- Дія для «Команд» «Відкрити без рілсів»: для перенаправлення з оригінальних застосунків.
- Налаштування по платформах: кнопка, стрічка, сторінки, Explore, Shorts як звичайне відео.
- Оформлення як у системі (світле/темне) або вибране вручну.
- Мова інтерфейсу: English, Українська, Русский (або як у системі).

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

Зібрати й поставити на підключений iPhone:

```sh
./tools/install_on_device.sh
```

## Технології

SwiftUI · Observation · WebKit · Safari Web Extension (Manifest V3) · App Intents · App Groups · XcodeGen. Без сторонніх залежностей.
