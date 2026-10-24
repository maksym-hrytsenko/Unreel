import SwiftUI
import WebKit

/// Full-screen view of one social network without Reels/Shorts. No browser controls.
struct PlatformScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let platform: Platform

    var body: some View {
        let session = model.platforms.session(for: platform)

        VStack(spacing: 0) {
            header(session)
            ZStack(alignment: .top) {
                if model.settings[platform].enabled {
                    WebViewContainer(webView: session.webView)
                        .ignoresSafeArea(edges: .bottom)
                        .onAppear { session.loadIfNeeded() }
                } else {
                    disabledState
                }
                if session.isLoading {
                    ProgressView(value: session.progress)
                        .progressViewStyle(.linear)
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
        }
        .background(Color(.systemBackground))
    }

    private func header(_ session: PlatformSession) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel(L("common.close"))

            Spacer()
            HStack(spacing: 8) {
                PlatformIcon(platform: platform, size: 22)
                Text(verbatim: platform.displayName).font(.headline)
            }
            Spacer()

            Button {
                session.webView.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel(L("common.reload"))
            .contextMenu {
                Button {
                    Task {
                        let saved = await session.saveSnapshot()
                        session.blockedNotice = L(saved ? "platform.snapshot.saved" : "platform.snapshot.failed")
                    }
                } label: {
                    Label(L("platform.snapshot"), systemImage: "doc.text.magnifyingglass")
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 44)
        .background(.bar)
    }

    private var disabledState: some View {
        ContentUnavailableView {
            Label {
                Text(L("platform.disabled.title", platform.displayName))
            } icon: {
                PlatformIcon(platform: platform, size: 56)
            }
        } description: {
            Text(L("platform.disabled.text", platform.shortFormName))
        } actions: {
            Button(L("common.enable")) { model.settings[platform].enabled = true }
                .buttonStyle(.borderedProminent)
        }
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
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
    }
}

/// Hosts an existing `WKWebView` so it survives SwiftUI view updates.
private struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        attach(to: container)
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        if webView.superview !== container { attach(to: container) }
    }

    private func attach(to container: UIView) {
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
