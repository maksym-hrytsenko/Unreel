import SwiftUI
import WebKit

/// The in-app filtered browser with a platform switcher and navigation toolbar.
struct BrowserScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        let session = model.browser.session(for: model.browserPlatform)

        VStack(spacing: 0) {
            platformSwitcher
            ZStack(alignment: .top) {
                if model.settings[model.browserPlatform].enabled {
                    WebViewContainer(webView: session.webView)
                        .onAppear { session.loadIfNeeded() }
                } else {
                    disabledState
                }
                if session.isLoading {
                    ProgressView(value: session.progress)
                        .progressViewStyle(.linear)
                        .tint(Theme.violet)
                        .frame(height: 2)
                }
                if let notice = session.blockedNotice {
                    BlockedToast(text: notice)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .task(id: notice) {
                            try? await Task.sleep(for: .seconds(2))
                            withAnimation { session.blockedNotice = nil }
                        }
                }
            }
            .animation(.spring(duration: 0.35), value: session.blockedNotice)
            toolbar(session)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    private var platformSwitcher: some View {
        HStack(spacing: 8) {
            ForEach(Platform.allCases) { platform in
                let isSelected = platform == model.browserPlatform
                Button {
                    model.browserPlatform = platform
                } label: {
                    HStack(spacing: 6) {
                        PlatformIcon(platform: platform, size: 18)
                        Text(platform.displayName)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                    .background(isSelected ? Theme.surfaceElevated : .clear, in: Capsule())
                    .overlay(Capsule().strokeBorder(isSelected ? Theme.violet.opacity(0.6) : Theme.stroke))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.background)
    }

    private func toolbar(_ session: BrowserSession) -> some View {
        HStack {
            toolbarButton("chevron.left", label: "Назад", enabled: session.canGoBack) { session.webView.goBack() }
            toolbarButton("chevron.right", label: "Вперед", enabled: session.canGoForward) { session.webView.goForward() }
            toolbarButton("house", label: "Головна") { session.goHome() }
            toolbarButton(session.isLoading ? "xmark" : "arrow.clockwise", label: "Оновити") {
                if session.isLoading { session.webView.stopLoading() } else { session.webView.reload() }
            }
            toolbarButton("safari", label: "Відкрити в Safari") {
                if let url = session.safariURL { openURL(url) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Theme.surface)
        .overlay(alignment: .top) { Divider().overlay(Theme.stroke) }
    }

    private func toolbarButton(_ symbol: String, label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        .foregroundStyle(enabled ? Theme.textPrimary : Theme.textTertiary)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private var disabledState: some View {
        VStack(spacing: 16) {
            PlatformIcon(platform: model.browserPlatform, size: 64)
            Text("Фільтр для \(model.browserPlatform.displayName) вимкнено")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Увімкни платформу, щоб відкривати її тут без \(model.browserPlatform.shortFormName).")
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.textSecondary)
            Button("Увімкнути") { model.settings[model.browserPlatform].enabled = true }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 220)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct BlockedToast: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "hand.raised.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Theme.brandGradient, in: Capsule())
            .shadow(color: .black.opacity(0.4), radius: 12, y: 6)
    }
}

/// Hosts an existing `WKWebView` so it survives SwiftUI view updates.
private struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .black
        attach(to: container)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        if webView.superview !== container { attach(to: container) }
    }

    private func attach(to container: UIView) {
        container.subviews.forEach { $0.removeFromSuperview() }
        webView.removeFromSuperview()
        webView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }
}
