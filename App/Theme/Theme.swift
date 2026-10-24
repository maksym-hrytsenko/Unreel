import SwiftUI

/// Unreel design tokens. The app is dark-only.
enum Theme {
    static let background = Color(hex: 0x0B0912)
    static let surface = Color(hex: 0x16121F)
    static let surfaceElevated = Color(hex: 0x1E1930)
    static let stroke = Color.white.opacity(0.07)

    static let textPrimary = Color(hex: 0xF3F0FA)
    static let textSecondary = Color(hex: 0xA39CB8)
    static let textTertiary = Color(hex: 0x6E6785)

    static let coral = Color(hex: 0xFF5F6D)
    static let violet = Color(hex: 0x8C5CF5)
    static let success = Color(hex: 0x3DDC97)
    static let warning = Color(hex: 0xFFB547)

    static let brandGradient = LinearGradient(colors: [coral, violet], startPoint: .topLeading, endPoint: .bottomTrailing)

    static let cornerRadius: CGFloat = 22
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
    var keepsWorkingText: String {
        switch self {
        case .instagram: "Стрічка фото, сторіс, Direct і профілі працюють як завжди."
        case .facebook: "Стрічка, групи, сторінки й довгі відео працюють як завжди."
        case .youtube: "Усі звичайні відео, підписки, коментарі й бібліотека працюють як завжди."
        }
    }
}
