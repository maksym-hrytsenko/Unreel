import SwiftUI

@main
struct UnreelApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                // Rebuild the whole tree when the language changes so every `L(...)` is re-read.
                .id(model.language)
                .environment(model)
                .environment(\.locale, Localizer.locale)
                .preferredColorScheme(model.appearance.colorScheme)
                .onOpenURL { model.handle(url: $0) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { model.refresh() }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model

        Group {
            if model.hasCompletedOnboarding {
                NavigationStack(path: $model.navigationPath) {
                    HomeView()
                        .navigationDestination(for: AppRoute.self) { route in
                            switch route {
                            case .settings: SettingsView()
                            }
                        }
                        .navigationDestination(for: Guide.self) { GuideView(guide: $0) }
                        .navigationDestination(for: Platform.self) { PlatformSettingsView(platform: $0) }
                }
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.hasCompletedOnboarding)
        // Presented from the outermost view: attached to the stack, the cover could not appear while a
        // screen was pushed and only showed up after going back.
        .fullScreenCover(item: $model.activePlatform) { platform in
            PlatformScreen(platform: platform)
                .environment(model)
        }
    }
}
