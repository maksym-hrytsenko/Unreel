import SwiftUI

/// Four-step introduction shown on first launch.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var page = 0

    private let pageCount = 4

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                welcome.tag(0)
                howItWorks.tag(1)
                choosePlatforms.tag(2)
                enableExtension.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut, value: page)

            footer
        }
        .background(ScreenBackground())
    }

    // MARK: Pages

    private var welcome: some View {
        OnboardingPage {
            Image("LogoMark")
                .resizable()
                .scaledToFit()
                .frame(width: 140, height: 140)
                .shadow(color: Theme.violet.opacity(0.5), radius: 40)
            Text("Unreel")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.brandGradient)
            Text("Соцмережі без рілсів")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Повідомлення, пости й довгі відео лишаються. Нескінченна стрічка коротких відео зникає.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var howItWorks: some View {
        OnboardingPage {
            Text("Як це працює")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            VStack(spacing: 12) {
                featureRow("safari.fill", title: "Розширення Safari", text: "Ховає Reels і Shorts на сайтах Instagram, Facebook і YouTube.")
                featureRow("square.stack.fill", title: "Вбудований браузер", text: "Ті самі фільтри прямо в Unreel, без налаштувань.")
                featureRow("arrow.triangle.branch", title: "Команди", text: "Відкриваєш Instagram, а потрапляєш в Unreel.")
            }
            Card {
                Label {
                    Text("Чесно: оригінальні застосунки Instagram, Facebook і YouTube iOS змінювати не дозволяє. Unreel працює з їхніми вебверсіями.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                } icon: {
                    Image(systemName: "info.circle.fill").foregroundStyle(Theme.warning)
                }
            }
        }
    }

    private var choosePlatforms: some View {
        @Bindable var model = model
        return OnboardingPage {
            Text("Що фільтрувати?")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            Text("Деталі можна змінити будь-коли в налаштуваннях.")
                .foregroundStyle(Theme.textSecondary)
            VStack(spacing: 12) {
                ForEach(Platform.allCases) { platform in
                    Card {
                        Toggle(isOn: $model.settings[platform].enabled) {
                            HStack(spacing: 14) {
                                PlatformIcon(platform: platform, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(platform.displayName).font(.headline).foregroundStyle(Theme.textPrimary)
                                    Text("Без \(platform.shortFormName)").font(.subheadline).foregroundStyle(Theme.textSecondary)
                                }
                            }
                        }
                        .tint(Theme.violet)
                    }
                }
            }
        }
    }

    private var enableExtension: some View {
        OnboardingPage {
            Image(systemName: "safari.fill")
                .font(.system(size: 56))
                .foregroundStyle(Theme.brandGradient)
            Text("Увімкни розширення")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            Card(padding: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    StepRow(number: 1, text: "**Параметри** → **Програми** → **Safari** → **Розширення**")
                    StepRow(number: 2, text: "**Unreel** → **Дозволити розширення**")
                    StepRow(number: 3, text: "Дозволь доступ до instagram.com, facebook.com, youtube.com")
                }
            }
            Text("Можна пропустити й користуватися вбудованим браузером.")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Parts

    private func featureRow(_ symbol: String, title: String, text: String) -> some View {
        Card {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.brandGradient)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline).foregroundStyle(Theme.textPrimary)
                    Text(text).font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? AnyShapeStyle(Theme.brandGradient) : AnyShapeStyle(Theme.surfaceElevated))
                        .frame(width: index == page ? 24 : 8, height: 8)
                }
            }
            .animation(.spring(duration: 0.3), value: page)

            if page == pageCount - 1 {
                Button("Відкрити Параметри") {
                    UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
                }
                .buttonStyle(SecondaryButtonStyle())
            }

            Button(page == pageCount - 1 ? "Почати" : "Далі") {
                if page < pageCount - 1 {
                    page += 1
                } else {
                    model.hasCompletedOnboarding = true
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }
}

private struct OnboardingPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.top, 48)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
