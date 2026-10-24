import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                statusRow
            }

            ProtectionSection()

            Section {
                let enabled = model.settings.enabledPlatforms
                if enabled.isEmpty {
                    Text(L("home.noPlatforms"))
                        .foregroundStyle(.secondary)
                }
                ForEach(enabled) { platform in
                    Button {
                        model.open(platform)
                    } label: {
                        HStack(spacing: 14) {
                            PlatformIcon(platform: platform, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: platform.displayName)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(L("home.platform.subtitle", platform.shortFormName))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .tint(.primary)
                }
            } header: {
                Text(L("home.section.open"))
            } footer: {
                Text(L("home.section.open.footer"))
            }

            Section {
                guideLink(.nativeApps)
                guideLink(.redirect)
                guideLink(.chrome)
            } header: {
                Text(L("home.section.tips"))
            }
        }
        .navigationTitle(Text(verbatim: "Unreel"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(L("settings.title"))
            }
        }
    }

    private var statusRow: some View {
        let isOn = model.settings.protectionEnabled && !model.settings.enabledPlatforms.isEmpty
        return HStack(spacing: 14) {
            Image("LogoMark")
                .resizable()
                .scaledToFit()
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(L(isOn ? "home.status.on" : "home.status.off"))
                    .font(.headline)
                Text(L("home.stats", model.stats.today, model.stats.total))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
        }
        .padding(.vertical, 6)
    }

    private func guideLink(_ guide: Guide) -> some View {
        NavigationLink(value: guide) {
            Label(guide.title, systemImage: guide.symbolName)
        }
    }
}
