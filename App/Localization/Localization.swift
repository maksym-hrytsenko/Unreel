import SwiftUI

/// Interface language selectable in Settings.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case uk
    case ru

    static let supportedCodes = ["en", "uk", "ru"]

    var id: String { rawValue }

    /// Language code actually used for strings (`en`, `uk` or `ru`).
    var resolvedCode: String {
        guard self == .system else { return rawValue }
        for preferred in Locale.preferredLanguages {
            let code = String(preferred.prefix(2)).lowercased()
            if Self.supportedCodes.contains(code) { return code }
        }
        return "en"
    }

    /// Languages are always shown in their own script so they can be found in any UI language.
    var displayName: String {
        switch self {
        case .system: L("language.system")
        case .en: "English"
        case .uk: "Українська"
        case .ru: "Русский"
        }
    }
}

/// Color scheme selectable in Settings. `system` follows iOS.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var displayName: String { L("appearance.\(rawValue)") }
}

/// Looks up strings in the `.lproj` of the language chosen in the app rather than the system one.
enum Localizer {
    private(set) static var bundle: Bundle = .main
    private(set) static var locale = Locale(identifier: "en")

    static func setLanguage(code: String) {
        locale = Locale(identifier: code)
        if let path = Bundle.main.path(forResource: code, ofType: "lproj"), let languageBundle = Bundle(path: path) {
            bundle = languageBundle
        } else {
            bundle = .main
        }
    }
}

/// Localized string for `key` in the app's current language.
func L(_ key: String) -> String {
    Localizer.bundle.localizedString(forKey: key, value: nil, table: nil)
}

/// Localized format string for `key` filled with `arguments`.
func L(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: L(key), locale: Localizer.locale, arguments: arguments)
}

/// Renders a localized string that may contain Markdown (`**bold**`).
struct MarkdownText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
    }
}
