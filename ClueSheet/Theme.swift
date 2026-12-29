import ClueEngine
import SwiftUI
import UIKit

/// The look of the app: film noir. Charcoal and bone, one brass accent like
/// lamplight, serif headings, and square-cut shapes with hairline edges. In
/// light mode it's ink on case-file paper.
enum Theme {
    /// Behind everything.
    static let background = dynamic(light: 0xECE9E2, dark: 0x0E0F11)
    /// Cards that sit on the background, like each part of the grid.
    static let card = dynamic(light: 0xFBFAF6, dark: 0x191B1E)
    /// Small shapes on a card, such as a player's initials.
    static let fill = dynamic(light: 0xE4DFD4, dark: 0x2A2C30)
    /// Hairlines between rows and columns.
    static let separator = dynamic(light: 0xCDC7BA, dark: 0x35373B)
    static let primaryText = dynamic(light: 0x17181A, dark: 0xEDE8DC)
    static let secondaryText = dynamic(light: 0x5E5A52, dark: 0xA39E92)
    static let tertiaryText = dynamic(light: 0x857F73, dark: 0x7D786E)

    /// Brass: buttons, your column, icons and numbers.
    static let accent = dynamic(light: 0x76561A, dark: 0xD9B56C)
    /// Behind white symbols, in both modes.
    static let deepAccent = dynamic(light: 0x76561A, dark: 0x8A6824)
    /// Text on the accent colour, which is pale in dark mode.
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x000000)
    /// "Has it".
    static let has = dynamic(light: 0x2A6742, dark: 0x74B98F)
    /// "Probably has it".
    static let likely = dynamic(light: 0xA8480C, dark: 0xEE9A5A)
    /// Something that doesn't add up.
    static let warning = dynamic(light: 0xA3262E, dark: 0xF08A8A)

    /// Behind the white of a swipe's Delete button, in both modes.
    static let deleteAction = dynamic(light: 0xA3262E, dark: 0xB3363E)

    /// Corner radius of the cards.
    static let cornerRadius: CGFloat = 12
    /// Of buttons and tiles.
    static let smallRadius: CGFloat = 8

    /// Headings, in the system's serif, New York.
    static func heading(_ style: Font.TextStyle) -> Font {
        .system(style, design: .serif, weight: .semibold)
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

    /// A plain symbol for each version, and one for any typed in by hand.
    static func icon(for edition: Edition) -> String {
        switch edition.name {
        case Edition.refresh2023.name: return "sparkles"
        case Edition.starWars.name: return "moon.stars.fill"
        case Edition.harryPotter.name: return "wand.and.stars"
        case Edition.theOffice.name: return "printer.fill"
        case Edition.simpsons.name: return "tv.fill"
        case Edition.cluedo.name: return "crown.fill"
        case Edition.masterDetective.name: return "person.3.fill"
        case Edition.classic.name: return "magnifyingglass"
        default: return "book.closed.fill"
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
    /// A card on the background, with a hairline edge.
    func cardBackground() -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
        return background(Theme.card, in: shape)
            .overlay { shape.strokeBorder(Theme.separator, lineWidth: 0.5).allowsHitTesting(false) }
    }
}

/// A line one pixel thick. Half a point falls between pixels on this screen,
/// so some lines would come out darker than others.
struct Hairline: View {
    var axis = Axis.horizontal
    @Environment(\.displayScale) private var scale

    var body: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(width: axis == .vertical ? 1 / scale : nil,
                   height: axis == .horizontal ? 1 / scale : nil)
    }
}

/// A wide button: solid accent for the main one, a hairline outline for others.
struct NoirButtonStyle: ButtonStyle {
    var isPrimary = true

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous)
        configuration.label
            .foregroundStyle(isPrimary ? Theme.onAccent : Theme.primaryText)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(isPrimary ? Theme.accent : Theme.card, in: shape)
            .overlay { shape.strokeBorder(isPrimary ? Color.clear : Theme.accent.opacity(0.6), lineWidth: 1) }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// Light through window blinds, falling across a dark wall.
struct BlindsBackdrop: View {
    var body: some View {
        Canvas { context, size in
            let all = CGRect(origin: .zero, size: size)
            let reach = max(size.width, size.height)
            context.fill(Path(all), with: .radialGradient(
                Gradient(colors: [Color(red: 0.19, green: 0.195, blue: 0.21), Color(red: 0.075, green: 0.08, blue: 0.09),
                                  Color(red: 0.03, green: 0.033, blue: 0.038)]),
                center: CGPoint(x: size.width * 0.28, y: size.height * 0.3), startRadius: 0, endRadius: reach * 0.85))
            // Slats of lamplight, brightest near the window and fading out.
            let step: CGFloat = 62, rise = size.width * 0.2
            var y: CGFloat = -40
            while y < size.height + rise {
                var slat = Path()
                slat.move(to: CGPoint(x: 0, y: y))
                slat.addLine(to: CGPoint(x: size.width, y: y - rise))
                slat.addLine(to: CGPoint(x: size.width, y: y - rise + step * 0.42))
                slat.addLine(to: CGPoint(x: 0, y: y + step * 0.42))
                slat.closeSubpath()
                context.fill(slat, with: .linearGradient(
                    Gradient(colors: [Color(red: 0.94, green: 0.84, blue: 0.6).opacity(0.13),
                                      Color(red: 0.94, green: 0.84, blue: 0.6).opacity(0.01)]),
                    startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: size.width * 0.9, y: y)))
                y += step
            }
        }
        .accessibilityHidden(true)
    }
}
