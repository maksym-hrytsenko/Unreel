import AppIntents

extension Platform: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(name: "intent.platform.type")

    static let caseDisplayRepresentations: [Platform: DisplayRepresentation] = [
        .instagram: "Instagram",
        .facebook: "Facebook",
        .youtube: "YouTube",
    ]
}

/// Opens a platform view without Reels/Shorts. Used by Shortcuts automations.
struct OpenPlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.open.title"
    static let description = IntentDescription("intent.open.description")
    static let openAppWhenRun = true

    @Parameter(title: "intent.platform.type", default: .instagram)
    var platform: Platform

    init() {}

    init(platform: Platform) {
        self.platform = platform
    }

    static var parameterSummary: some ParameterSummary {
        Summary("intent.open.summary \(\.$platform)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppModel.shared.open(platform)
        return .result()
    }
}

struct UnreelShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenPlatformIntent(),
            phrases: [
                "Open \(\.$platform) in \(.applicationName)",
                "\(.applicationName) \(\.$platform)",
            ],
            shortTitle: "intent.shortTitle",
            systemImageName: "play.slash"
        )
    }
}
