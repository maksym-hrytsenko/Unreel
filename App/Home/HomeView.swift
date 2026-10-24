import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    header
                    protectionCard
                    extensionCard
                    sectionTitle("Відкрити без рілсів")
                    platformGrid
                    tipCard
                }
                .padding(.horizontal, Theme.spacing)
                .padding(.bottom, 32)
            }
            .background(ScreenBackground())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Guide.self) { GuideView(guide: $0) }
        }
    }

    private var header: some View {
        HStack {
            LogoView(size: 34)
            Spacer()
        }
        .padding(.top, 8)
    }

    private var protectionCard: some View {
        let enabled = model.settings.enabledPlatforms
        return Card(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(enabled.isEmpty ? "Захист вимкнено" : "Захист увімкнено")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(enabled.isEmpty
                             ? "Обери хоча б одну платформу в налаштуваннях."
                             : enabled.map(\.displayName).formatted(.list(type: .and)))
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: enabled.isEmpty ? "shield.slash" : "checkmark.shield.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(enabled.isEmpty ? AnyShapeStyle(Theme.textTertiary) : AnyShapeStyle(Theme.brandGradient))
                }
                HStack(spacing: 12) {
                    statTile(value: model.stats.today, title: "Сьогодні")
                    statTile(value: model.stats.total, title: "Усього")
                }
            }
        }
    }

    private func statTile(value: Int, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .contentTransition(.numericText())
            Text("\(title) заблоковано")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var extensionCard: some View {
        NavigationLink(value: Guide.safariExtension) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "safari.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Theme.brandGradient)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Розширення Safari")
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        if model.isExtensionActive, let seen = model.extensionLastSeen {
                            StatusPill(text: "Працює · \(seen.formatted(.relative(presentation: .named)))", color: Theme.success)
                        } else {
                            StatusPill(text: "Ще не ввімкнено", color: Theme.warning)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var platformGrid: some View {
        HStack(spacing: 12) {
            ForEach(Platform.allCases) { platform in
                Button { model.open(platform) } label: {
                    VStack(spacing: 10) {
                        PlatformIcon(platform: platform, size: 48)
                        Text(platform.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(model.settings[platform].enabled ? "без \(platform.shortFormName)" : "вимкнено")
                            .font(.caption)
                            .foregroundStyle(model.settings[platform].enabled ? Theme.textSecondary : Theme.warning)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous).strokeBorder(Theme.stroke))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var tipCard: some View {
        NavigationLink(value: Guide.shortcuts) {
            Card {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.coral)
                        .frame(width: 30)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Порада: перенаправлення")
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Налаштуй «Команди», щоб відкриття Instagram, Facebook чи YouTube одразу вело в Unreel.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(Theme.textSecondary)
            .padding(.top, 8)
    }
}
