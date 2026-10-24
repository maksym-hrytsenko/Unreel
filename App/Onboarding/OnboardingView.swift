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
                finish.tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .animation(.easeInOut, value: page)

            Button {
                if page < pageCount - 1 {
                    page += 1
                } else {
                    model.hasCompletedOnboarding = true
                }
            } label: {
                Text(L(page == pageCount - 1 ? "onboarding.start" : "onboarding.next"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    // MARK: Pages

    private var welcome: some View {
        OnboardingPage {
            Image("LogoMark")
                .resizable()
                .scaledToFit()
                .frame(width: 128, height: 128)
                .padding(.top, 24)
            Text(verbatim: "Unreel")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.brandGradient)
            Text(L("app.tagline"))
                .font(.title3.weight(.semibold))
            Text(L("onboarding.welcome.text"))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
    }

    private var howItWorks: some View {
        OnboardingPage {
            Text(L("onboarding.how.title"))
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
            VStack(spacing: 12) {
                featureRow("rectangle.stack.badge.minus", title: L("onboarding.how.views.title"), text: L("onboarding.how.views.text"))
                featureRow("apps.iphone", title: L("onboarding.how.native.title"), text: L("onboarding.how.native.text"))
                featureRow("globe", title: L("onboarding.how.chrome.title"), text: L("onboarding.how.chrome.text"))
            }
        }
    }

    private var choosePlatforms: some View {
        @Bindable var model = model
        return OnboardingPage {
            Text(L("onboarding.platforms.title"))
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
            Text(L("onboarding.platforms.text"))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 12) {
                ForEach(Platform.allCases) { platform in
                    Card {
                        Toggle(isOn: $model.settings[platform].enabled) {
                            HStack(spacing: 14) {
                                PlatformIcon(platform: platform, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: platform.displayName).font(.headline)
                                    Text(L("home.platform.subtitle", platform.shortFormName))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var finish: some View {
        OnboardingPage {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.brandGradient)
                .padding(.top, 24)
            Text(L("onboarding.finish.title"))
                .font(.largeTitle.weight(.bold))
                .multilineTextAlignment(.center)
            VStack(spacing: 12) {
                featureRow("trash", title: L("onboarding.finish.delete.title"), text: L("onboarding.finish.delete.text"))
                featureRow("hand.tap", title: L("onboarding.finish.quick.title"), text: L("onboarding.finish.quick.text"))
            }
        }
    }

    private func featureRow(_ symbol: String, title: String, text: String) -> some View {
        Card {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.brandGradient)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(text).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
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
            .padding(.top, 32)
            .padding(.bottom, 48)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
