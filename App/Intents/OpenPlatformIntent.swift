import AppIntents

extension Platform: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Платформа"

    static let caseDisplayRepresentations: [Platform: DisplayRepresentation] = [
        .instagram: "Instagram",
        .facebook: "Facebook",
        .youtube: "YouTube",
    ]
}

/// Opens a platform in the filtered in-app browser. Used by Shortcuts automations.
struct OpenPlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "Відкрити без рілсів"
    static let description = IntentDescription("Відкриває Instagram, Facebook або YouTube у вбудованому браузері Unreel без Reels і Shorts.")
    static let openAppWhenRun = true

    @Parameter(title: "Платформа", default: .instagram)
    var platform: Platform

    init() {}

    init(platform: Platform) {
        self.platform = platform
    }

    static var parameterSummary: some ParameterSummary {
        Summary("Відкрити \(\.$platform) без рілсів")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppModel.shared.hasCompletedOnboarding = true
        AppModel.shared.open(platform)
        return .result()
    }
}

struct UnreelShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenPlatformIntent(),
            phrases: [
                "Відкрити \(\.$platform) в \(.applicationName)",
                "\(.applicationName) \(\.$platform)",
            ],
            shortTitle: "Без рілсів",
            systemImageName: "play.slash"
        )
    }
}
