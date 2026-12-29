import ClueEngine
import SwiftUI
import UIKit

/// The look of the app: clean, current iOS. System backgrounds and type so
/// it matches the rest of the phone in light and dark mode, Liquid Glass
/// controls from the system bars, one indigo accent, and a colour per card
/// category.
enum Theme {
    /// Behind everything: the grouped background, like Settings.
    static let background = Color(uiColor: .systemGroupedBackground)
    /// Cards that sit on the background, like each part of the grid.
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    /// Hairlines between rows and columns.
    static let separator = Color(uiColor: .separator)
    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
    static let tertiaryText = Color(uiColor: .tertiaryLabel)

    static let accent = dynamic(light: 0x4F46E5, dark: 0x8B8CFF)
    /// "Has it".
    static let has = Color(uiColor: .systemGreen)

    /// Corner radius of the cards. Continuous corners, like the system's.
    static let cornerRadius: CGFloat = 20

    static func tint(for category: ClueEngine.Category) -> Color {
        switch category {
        case .suspect: return Color(uiColor: .systemPink)
        case .weapon: return Color(uiColor: .systemTeal)
        case .room: return Color(uiColor: .systemOrange)
        }
    }

    static func icon(for category: ClueEngine.Category) -> String {
        switch category {
        case .suspect: return "person.fill"
        case .weapon: return "hammer.fill"
        case .room: return "house.fill"
        }
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            rgb(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1)
    }
}

extension View {
    /// A rounded card on the grouped background.
    func cardBackground() -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }
}
