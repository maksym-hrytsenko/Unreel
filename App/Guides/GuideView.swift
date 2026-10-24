import SwiftUI

/// Step-by-step help screens.
enum Guide: String, CaseIterable, Identifiable, Hashable {
    case safariExtension
    case shortcuts
    case screenTime
    case chrome
    case limitations

    var id: String { rawValue }

    var title: String {
        switch self {
        case .safariExtension: "Увімкнути розширення Safari"
        case .shortcuts: "Перенаправлення з Instagram, Facebook і YouTube"
        case .screenTime: "Обмежити оригінальні застосунки"
        case .chrome: "Google Chrome"
        case .limitations: "Що Unreel може, а що ні"
        }
    }

    var symbolName: String {
        switch self {
        case .safariExtension: "safari"
        case .shortcuts: "arrow.triangle.branch"
        case .screenTime: "hourglass"
        case .chrome: "globe"
        case .limitations: "info.circle"
        }
    }

    var intro: String {
        switch self {
        case .safariExtension:
            "Розширення прибирає Reels і Shorts, коли ти відкриваєш instagram.com, facebook.com чи youtube.com у Safari."
        case .shortcuts:
            "Unreel не може змінити оригінальні застосунки, але «Команди» вміють одразу перекинути тебе з них в Unreel."
        case .screenTime:
            "Щоб не тягнутися до оригінальних застосунків, обмеж їх через «Екранний час»."
        case .chrome:
            "Chrome на iPhone не підтримує жодних розширень, тому ні Unreel, ні будь-який інший застосунок не може прибрати в ньому Reels і Shorts. Ось що можна зробити замість цього."
        case .limitations:
            "iOS не дозволяє жодному застосунку змінювати інші застосунки. Тому Unreel працює з вебверсіями соцмереж."
        }
    }

    var steps: [LocalizedStringKey] {
        switch self {
        case .safariExtension:
            [
                "Відкрий **Параметри** → **Програми** → **Safari** → **Розширення**.",
                "Вибери **Unreel** і ввімкни **Дозволити розширення**.",
                "У розділі дозволів для сайтів вибери **Дозволити** для instagram.com, facebook.com і youtube.com (або «Інші вебсайти» → **Дозволити**).",
                "Відкрий у Safari **instagram.com** або **youtube.com** і, якщо Safari попросить, натисни **аА** / 🧩 → **Unreel** → **Завжди дозволяти на цьому вебсайті**.",
                "Готово. Тут з'явиться позначка «Працює».",
            ]
        case .shortcuts:
            [
                "Відкрий застосунок **Команди** → вкладка **Автоматизація** → **+**.",
                "Вибери **Програма**, познач **Instagram** (а також Facebook, YouTube) і **Відкрито**. Увімкни **Виконувати одразу**.",
                "Натисни **Нова пуста автоматизація** → **Додати дію** → знайди **Unreel** → **Відкрити без рілсів**.",
                "У дії вибери потрібну платформу. Для кількох застосунків зроби окремі автоматизації.",
                "Тепер відкриття оригінального застосунку одразу перенаправить у Unreel.",
            ]
        case .screenTime:
            [
                "Відкрий **Параметри** → **Екранний час** → **Обмеження програм** → **Додати обмеження**.",
                "Вибери Instagram, Facebook і YouTube та встанови ліміт **1 хвилина** на день.",
                "Для суворішого варіанту задай код Екранного часу, який знає хтось інший.",
                "Або просто видали оригінальні застосунки: повідомлення Instagram і Facebook доступні у вебверсії в Unreel.",
            ]
        case .chrome:
            [
                "Відкривай Instagram, Facebook і YouTube у вкладці **Браузер** в Unreel: там є вкладки для кожної мережі, жести «назад/вперед» і збережені входи в акаунти.",
                "Або зроби **Safari** браузером за замовчуванням: **Параметри → Програми → Safari → Браузер за замовчуванням**. Тоді посилання з повідомлень відкриватимуться вже з фільтром.",
                "Щоб не відкривати соцмережі в Chrome за звичкою, додай автоматизацію в **Командах**: «Програма → Chrome → Відкрито» → **Відкрити без рілсів**. Або постав ліміт на Chrome в **Екранному часі**.",
                "Експериментально для прямих посилань на шортси: **Екранний час → Вміст і приватність → Обмеження вмісту → Вебвміст → Обмежити сайти для дорослих**, а в «Ніколи не дозволяти» додай `m.youtube.com/shorts`. Діє в усіх браузерах, але лише на пряме відкриття посилання, і вмикає фільтр сайтів для дорослих.",
            ]
        case .limitations:
            [
                "✅ Unreel ховає Reels і Shorts **у Safari** (через розширення) і **у вбудованому браузері**.",
                "❌ У **Google Chrome** та інших браузерах, крім Safari: на iPhone вони не підтримують розширень.",
                "❌ В **оригінальних застосунках** Instagram, Facebook і YouTube вкладки залишаться. Їх неможливо змінити без модифікації застосунків, що порушує правила сервісів і ризиковано для акаунта.",
                "⚠️ Соцмережі часто змінюють верстку. Якщо щось знову з'явилося, фільтр треба оновити.",
                "⚠️ Вхід через Google у вбудованому браузері може не спрацювати. Тоді увійди через Safari з розширенням.",
                "⚠️ Сповіщення від соцмереж надходять лише через оригінальні застосунки.",
            ]
        }
    }
}

struct GuideView: View {
    let guide: Guide
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.spacing) {
                Image(systemName: guide.symbolName)
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Theme.brandGradient)
                Text(guide.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(guide.intro)
                    .foregroundStyle(Theme.textSecondary)

                Card(padding: 20) {
                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(Array(guide.steps.enumerated()), id: \.offset) { index, step in
                            if guide == .limitations {
                                Text(step).foregroundStyle(Theme.textPrimary).fixedSize(horizontal: false, vertical: true)
                            } else {
                                StepRow(number: index + 1, text: step)
                            }
                        }
                    }
                }

                if let action {
                    Button(action.title) { openURL(action.url) }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 8)
                }
            }
            .padding(Theme.spacing)
        }
        .background(ScreenBackground())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var action: (title: String, url: URL)? {
        switch guide {
        case .safariExtension, .screenTime:
            ("Відкрити Параметри", URL(string: UIApplication.openSettingsURLString)!)
        case .shortcuts:
            ("Відкрити Команди", URL(string: "shortcuts://")!)
        case .chrome:
            ("Відкрити Параметри", URL(string: UIApplication.openSettingsURLString)!)
        case .limitations:
            nil
        }
    }
}
