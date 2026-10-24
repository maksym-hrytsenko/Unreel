import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingSignOut = false

    private let repositoryURL = URL(string: "https://github.com/maksym-hrytsenko/Unreel")!

    var body: some View {
        @Bindable var model = model

        List {
            Section(L("settings.section.platforms")) {
                ForEach(Platform.allCases) { platform in
                    NavigationLink(value: platform) {
                        HStack(spacing: 12) {
                            PlatformIcon(platform: platform, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: platform.displayName)
                                Text(model.settings[platform].enabled
                                     ? L("settings.platform.on", platform.shortFormName)
                                     : L("settings.platform.off"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section(L("settings.section.appearance")) {
                Picker(L("settings.theme"), selection: $model.appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.displayName).tag($0) }
                }
                Picker(L("settings.language"), selection: $model.language) {
                    ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                }
            }

            Section {
                NavigationLink(value: Guide.safariExtension) {
                    LabeledContent(L("settings.safari.row")) {
                        Text(L(model.isExtensionActive ? "settings.safari.active" : "settings.safari.inactive"))
                    }
                }
            } header: {
                Text(L("settings.section.safari"))
            } footer: {
                Text(L("settings.safari.footer"))
            }

            Section(L("settings.section.guides")) {
                ForEach(Guide.allCases) { guide in
                    NavigationLink(value: guide) {
                        Label(guide.title, systemImage: guide.symbolName)
                    }
                }
            }

            Section {
                Button(L("settings.onboarding")) { model.hasCompletedOnboarding = false }
                Button(L("settings.signOut"), role: .destructive) { isConfirmingSignOut = true }
            } header: {
                Text(L("settings.section.other"))
            } footer: {
                Text(L("settings.privacy"))
            }

            Section(L("settings.section.about")) {
                LabeledContent(L("settings.version"), value: Bundle.main.versionString)
                Link(destination: repositoryURL) {
                    Label(L("settings.github"), systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
        }
        .navigationTitle(L("settings.title"))
        .confirmationDialog(L("settings.signOut.confirm"), isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
            Button(L("settings.signOut.action"), role: .destructive) {
                Task { await model.platforms.clearWebsiteData() }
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
                        Text(verbatim: platform.displayName).font(.title3.weight(.bold))
                        Text(platform.keepsWorkingText).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
                strictToggle(L("rules.enabled"), $model.settings[platform].enabled)
            } footer: {
                if model.lockStatus.isLocked { Text(L("rules.lockedFooter")) }
            }

            Section {
                strictToggle(L("rules.hideTab", name), $model.settings[platform].hideTab)
                strictToggle(L("rules.hideInFeed", name), $model.settings[platform].hideInFeed)
                strictToggle(L("rules.blockPages", name), $model.settings[platform].blockPages)
                if platform != .youtube {
                    strictToggle(L("rules.blockInMessages", name), $model.settings[platform].blockInMessages)
                }
            } header: {
                Text(L("rules.section"))
            } footer: {
                Text(L("rules.footer.\(platform.rawValue)"))
            }
            .disabled(!model.settings[platform].enabled)

            if platform != .youtube {
                Section {
                    if platform == .instagram {
                        strictToggle(L("rules.followingFeedOnly"), $model.settings[platform].followingFeedOnly)
                    }
                    strictToggle(L("rules.hideAds"), $model.settings[platform].hideAds)
                    strictToggle(L("rules.hideSuggestedPages.\(platform.rawValue)"), $model.settings[platform].hideSuggestedPages)
                    if platform == .facebook {
                        strictToggle(L("rules.hideSuggestedGroups"), $model.settings[platform].hideSuggestedGroups)
                        strictToggle(L("rules.hideVerticalVideos"), $model.settings[platform].hideVerticalVideos)
                    }
                    if platform == .instagram {
                        strictToggle(L("rules.hideExplore"), $model.settings[platform].hideExplore)
                    }
                } header: {
                    Text(L("rules.section.feed"))
                } footer: {
                    Text(L("rules.feedFooter.\(platform.rawValue)"))
                }
                .disabled(!model.settings[platform].enabled)
            }

            if platform == .youtube {
                Section {
                    // Turning this on loosens the filter, so it is locked while it is off.
                    Toggle(L("rules.shortsAsRegularVideo"), isOn: $model.settings[platform].shortsAsRegularVideo)
                        .disabled(model.lockStatus.isLocked && !model.settings[platform].shortsAsRegularVideo)
                } footer: {
                    Text(L("rules.shortsFooter"))
                }
                .disabled(!model.settings[platform].enabled)
            }

            Section {
                Button {
                    model.open(platform)
                } label: {
                    Label(L("rules.open", platform.displayName), systemImage: "arrow.up.forward.app")
                }
            }
        }
        .navigationTitle(Text(verbatim: platform.displayName))
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension PlatformSettingsView {
    /// A switch where `true` is the stricter value: while locked it can be turned on but not off.
    func strictToggle(_ title: String, _ isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .disabled(model.lockStatus.isLocked && isOn.wrappedValue)
    }
}

extension Bundle {
    var versionString: String {
        let version = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
