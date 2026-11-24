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

/// Opens a link (e.g. from the Share sheet in Chrome or Messages) in the matching platform view:
/// reels and Shorts show the block screen, posts and profiles open without Reels. Other sites go to the browser.
struct OpenLinkIntent: AppIntent {
    static let title: LocalizedStringResource = "intent.link.title"
    static let description = IntentDescription("intent.link.description")
    static let openAppWhenRun = true

    @Parameter(title: "intent.link.url")
    var url: URL

    init() {}

    static var parameterSummary: some ParameterSummary {
        Summary("intent.link.summary \(\.$url)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppModel.shared.openLink(url)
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
