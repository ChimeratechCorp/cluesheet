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

    /// The colour chosen in Settings.
    @MainActor static var accent: Color { color(of: AppSettings.shared.accent) }
    static func color(of accent: AppSettings.Accent) -> Color {
        dynamic(light: accent.light, dark: accent.dark)
    }
    /// Text on the accent colour, which is pale in dark mode.
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x000000)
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

    static func icon(for category: ClueEngine.Category, in edition: Edition) -> String {
        switch (category, edition.word(for: category).one) {
        case (_, "Planet"): return "globe.americas.fill"
        case (_, "Vehicle"): return "airplane"
        case (_, "Item"): return "wand.and.stars"
        case (.suspect, _): return "person.fill"
        case (.weapon, _): return "hammer.fill"
        case (.room, _): return "house.fill"
        }
    }

    /// A plain symbol for each version on the title screen.
    static func icon(for edition: Edition) -> String {
        switch edition.name {
        case Edition.refresh2023.name: return "sparkles"
        case Edition.starWars.name: return "moon.stars.fill"
        case Edition.harryPotter.name: return "wand.and.stars"
        case Edition.theOffice.name: return "printer.fill"
        case Edition.simpsons.name: return "tv.fill"
        case Edition.cluedo.name: return "crown.fill"
        case Edition.masterDetective.name: return "person.3.fill"
        default: return "magnifyingglass"
        }
    }

    static func tint(for edition: Edition) -> Color {
        switch edition.name {
        case Edition.refresh2023.name: return Color(uiColor: .systemPink)
        case Edition.starWars.name: return Color(uiColor: .darkGray)
        case Edition.harryPotter.name: return Color(uiColor: .systemPurple)
        case Edition.theOffice.name: return Color(uiColor: .systemTeal)
        case Edition.simpsons.name: return Color(uiColor: .systemOrange)
        case Edition.cluedo.name: return Color(uiColor: .systemGreen)
        case Edition.masterDetective.name: return Color(uiColor: .systemBrown)
        default: return color(of: .indigo)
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
