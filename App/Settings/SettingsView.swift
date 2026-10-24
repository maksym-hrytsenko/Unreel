import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingClear = false

    private let repositoryURL = URL(string: "https://github.com/maksym-hrytsenko/Unreel")!

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            List {
                Section {
                    ForEach(Platform.allCases) { platform in
                        NavigationLink(value: platform) {
                            HStack(spacing: 12) {
                                PlatformIcon(platform: platform, size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(platform.displayName).foregroundStyle(Theme.textPrimary)
                                    Text(model.settings[platform].enabled ? "\(platform.shortFormName) приховано" : "Вимкнено")
                                        .font(.caption)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                                Toggle("", isOn: $model.settings[platform].enabled)
                                    .labelsHidden()
                                    .tint(Theme.violet)
                            }
                        }
                    }
                } header: {
                    Text("Платформи")
                }

                Section("Інструкції") {
                    ForEach(Guide.allCases) { guide in
                        NavigationLink(value: guide) {
                            Label(guide.title, systemImage: guide.symbolName)
                                .foregroundStyle(Theme.textPrimary)
                        }
                    }
                }

                Section {
                    LabeledContent("Синхронізація з Safari") {
                        Text(model.isUsingAppGroup ? "Активна" : "Недоступна")
                            .foregroundStyle(model.isUsingAppGroup ? Theme.success : Theme.warning)
                    }
                    Button("Пройти знайомство ще раз") { model.hasCompletedOnboarding = false }
                    Button("Вийти з акаунтів у браузері Unreel", role: .destructive) { isConfirmingClear = true }
                } header: {
                    Text("Інше")
                } footer: {
                    Text("Unreel не збирає й не передає жодних даних. Налаштування зберігаються лише на цьому iPhone.")
                }

                Section("Про застосунок") {
                    LabeledContent("Версія", value: Bundle.main.versionString)
                    Link(destination: repositoryURL) {
                        Label("Код на GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                }
            }
            .themedList()
            .navigationTitle("Налаштування")
            .navigationDestination(for: Platform.self) { PlatformSettingsView(platform: $0) }
            .navigationDestination(for: Guide.self) { GuideView(guide: $0) }
            .confirmationDialog("Вийти з Instagram, Facebook і YouTube у вбудованому браузері?",
                                isPresented: $isConfirmingClear, titleVisibility: .visible) {
                Button("Вийти й очистити дані", role: .destructive) {
                    Task { await model.browser.clearWebsiteData() }
                }
            }
        }
    }
}

struct PlatformSettingsView: View {
    @Environment(AppModel.self) private var model
    let platform: Platform

    var body: some View {
        @Bindable var model = model
        let name = platform.shortFormName

        List {
            Section {
                HStack(spacing: 14) {
                    PlatformIcon(platform: platform, size: 52)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(platform.displayName).font(.title3.weight(.bold))
                        Text(platform.keepsWorkingText).font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(.vertical, 6)
                Toggle("Фільтр увімкнено", isOn: $model.settings[platform].enabled)
            }

            Section {
                Toggle("Ховати вкладку \(name)", isOn: $model.settings[platform].hideTab)
                Toggle("Ховати \(name) у стрічці", isOn: $model.settings[platform].hideInFeed)
                Toggle("Блокувати сторінки \(name)", isOn: $model.settings[platform].blockPages)
                if platform == .instagram {
                    Toggle("Ховати «Цікаве» (Explore)", isOn: $model.settings[platform].hideExplore)
                }
                if platform == .youtube {
                    Toggle("Відкривати Shorts як звичайне відео", isOn: $model.settings[platform].shortsAsRegularVideo)
                }
            } header: {
                Text("Що приховувати")
            } footer: {
                Text(footer)
            }
            .disabled(!model.settings[platform].enabled)

            Section {
                Button {
                    model.open(platform)
                } label: {
                    Label("Відкрити \(platform.displayName) в Unreel", systemImage: "arrow.up.forward.app")
                }
            }
        }
        .tint(Theme.violet)
        .themedList()
        .navigationTitle(platform.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var footer: String {
        switch platform {
        case .youtube:
            "«Блокувати сторінки» показує екран блокування, коли відкриваєш шортс за посиланням. «Як звичайне відео» замість цього відкриває його в стандартному плеєрі без гортання стрічки."
        case .instagram:
            "Рілси, якими з тобою поділились у Direct, теж буде приховано. «Цікаве» здебільшого складається з рілсів."
        case .facebook:
            "Каруселі «Reels і короткі відео» в стрічці ховаються за заголовком. Якщо Facebook змінить верстку, частина може з'явитися, доки не вийде оновлення фільтрів."
        }
    }
}

extension Bundle {
    var versionString: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
