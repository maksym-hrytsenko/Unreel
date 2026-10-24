import SwiftUI

@main
struct UnreelApp: App {
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Theme.violet)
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
                TabView(selection: $model.selectedTab) {
                    HomeView()
                        .tabItem { Label("Огляд", systemImage: "checkmark.shield") }
                        .tag(AppTab.home)
                    BrowserScreen()
                        .tabItem { Label("Браузер", systemImage: "safari") }
                        .tag(AppTab.browser)
                    SettingsView()
                        .tabItem { Label("Налаштування", systemImage: "slider.horizontal.3") }
                        .tag(AppTab.settings)
                }
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.hasCompletedOnboarding)
    }
}
