import Foundation

/// Safari content blocker "Unreel: links". Stops page loads of reels and Shorts links in Safari and in
/// apps' in-app browsers built on SFSafariViewController, where the web extension doesn't run.
/// Chrome and WKWebView-based in-app browsers can't be reached by any extension (see docs/LINKS.md).
///
/// Rules come from `ShortFormLink` and follow the protection switch and each platform's `blockPages`.
/// The app and the web extension reload them whenever settings change.
final class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let rules = ShortFormLink.contentBlockerRules(for: SharedStore.shared.loadSettings())
        let item = NSExtensionItem()
        if let data = try? JSONSerialization.data(withJSONObject: rules) {
            item.attachments = [NSItemProvider(item: data as NSData, typeIdentifier: "public.json")]
        }
        context.completeRequest(returningItems: [item], completionHandler: nil)
    }
}
