import Foundation
import SafariServices

/// Answers native messages from `background.js`.
///
/// Supported messages (`type`):
/// - `getSettings` → `{ settings }`
/// - `setSettings` with `settings` → `{ settings }`
/// - `recordBlocked` with `count` → `{ ok }`
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    private let store = SharedStore.shared

    func beginRequest(with context: NSExtensionContext) {
        let item = context.inputItems.first as? NSExtensionItem
        let message = item?.userInfo?[SFExtensionMessageKey] as? [String: Any] ?? [:]

        store.markExtensionSeen()
        let payload = handle(message)

        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: payload]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    private func handle(_ message: [String: Any]) -> [String: Any] {
        switch message["type"] as? String {
        case "getSettings":
            return ["settings": store.loadSettings().jsonObject(), "appGroup": store.isUsingAppGroup]
        case "setSettings":
            if let raw = message["settings"], let settings = FilterSettings.from(jsonObject: raw) {
                store.save(settings)
            }
            return ["settings": store.loadSettings().jsonObject()]
        case "recordBlocked":
            store.recordBlocked(count: message["count"] as? Int ?? 1)
            return ["ok": true]
        default:
            return ["error": "unknown message"]
        }
    }
}
