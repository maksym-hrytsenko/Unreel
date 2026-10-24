import SwiftUI

/// Unreel design tokens. Built on iOS system colors so the app follows light and dark mode.
enum Theme {
    static let background = Color(.systemGroupedBackground)
    static let surface = Color(.secondarySystemGroupedBackground)
    static let surfaceElevated = Color(.tertiarySystemGroupedBackground)

    static let textSecondary = Color.secondary
    static let textTertiary = Color(.tertiaryLabel)

    static let coral = Color(hex: 0xFF5F6D)
    static let violet = Color(hex: 0x8C5CF5)
    static let success = Color.green
    static let warning = Color.orange

    static let brandGradient = LinearGradient(colors: [coral, violet], startPoint: .topLeading, endPoint: .bottomTrailing)

    static let cornerRadius: CGFloat = 16
    static let spacing: CGFloat = 16
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension Platform {
    /// Brand-inspired gradient for the platform badge.
    var gradient: LinearGradient {
        switch self {
        case .instagram:
            LinearGradient(colors: [Color(hex: 0xFEDA75), Color(hex: 0xFA7E1E), Color(hex: 0xD62976), Color(hex: 0x962FBF)],
                           startPoint: .bottomLeading, endPoint: .topTrailing)
        case .facebook:
            LinearGradient(colors: [Color(hex: 0x18ACFE), Color(hex: 0x0163E0)], startPoint: .top, endPoint: .bottom)
        case .youtube:
            LinearGradient(colors: [Color(hex: 0xFF3B30), Color(hex: 0xCC0000)], startPoint: .top, endPoint: .bottom)
        }
    }

    var symbolName: String {
        switch self {
        case .instagram: "camera"
        case .facebook: "f.cursive"
        case .youtube: "play.fill"
        }
    }

    /// What stays available, shown under settings.
    var keepsWorkingText: String { L("platform.\(rawValue).keeps") }
}
