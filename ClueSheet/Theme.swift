import ClueEngine
import SwiftUI
import UIKit

/// The look of the app: evidence under a lamp. Black, bone and brass, tall
/// condensed headings, and a giant fingerprint on the title screen. Brass is
/// the only color, unless the player gives someone another (PlayerColor.swift).
enum Theme {
    /// Behind everything.
    static let background = dynamic(light: 0xF1F0ED, dark: 0x08090A)
    /// Cards that sit on the background, like each part of the grid.
    static let card = dynamic(light: 0xFFFFFF, dark: 0x141517)
    /// Small shapes on a card, such as the square behind a symbol.
    static let fill = dynamic(light: 0xE6E4DF, dark: 0x242629)
    /// Hairlines between rows and columns.
    static let separator = dynamic(light: 0xDAD7D0, dark: 0x2C2E32)
    static let primaryText = dynamic(light: 0x0E0F10, dark: 0xF4F1EA)
    static let secondaryText = dynamic(light: 0x5F5D58, dark: 0xA09D96)
    static let tertiaryText = dynamic(light: 0x857F73, dark: 0x7D786E)

    /// Brass: buttons, your column, icons and numbers.
    static let accent = dynamic(light: 0x76561A, dark: 0xD9B56C)
    /// Behind white symbols, in both modes.
    static let deepAccent = dynamic(light: 0x76561A, dark: 0x8A6824)
    /// Text on the accent color, which is pale in dark mode.
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x0E0D0A)
    /// "Has it": a solid brass square, so it can't be taken for a number.
    static let has = accent
    /// "Probably has it".
    static let likely = dynamic(light: 0xA8480C, dark: 0xEE9A5A)
    /// Something that doesn't add up.
    static let warning = dynamic(light: 0xA3262E, dark: 0xF08A8A)

    /// Behind the white of a swipe's Delete button, in both modes.
    static let deleteAction = dynamic(light: 0xA3262E, dark: 0xB3363E)

    /// The ridges of the print on the title screen.
    static let ridge = dynamic(light: 0xDEDBD3, dark: 0x2B2D31)
    /// Over a hidden sheet, dark whatever the rest of the app is set to.
    static let night = Color(rgb(0x08090A))

    /// Corner radius of the cards and wide buttons.
    static let cornerRadius: CGFloat = 14
    /// Of the small shapes inside them.
    static let smallRadius: CGFloat = 10

    // MARK: Fonts

    enum Weight: String {
        case regular = "Barlow-Regular", medium = "Barlow-Medium", semibold = "Barlow-SemiBold"
    }

    /// Headings and buttons. Condensed letters look small, so they're set
    /// larger than the system would, and grow with the text size setting.
    static func heading(_ style: Font.TextStyle) -> Font {
        .custom("BarlowCondensed-SemiBold", size: (size(of: style) * 1.22).rounded(), relativeTo: style)
    }

    /// Everything else. Grows with the text size setting.
    static func text(_ style: Font.TextStyle, _ weight: Weight = .regular) -> Font {
        .custom(weight.rawValue, size: size(of: style), relativeTo: style)
    }

    /// For the grid, where a square is always the same size.
    static func fixed(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        .custom(weight.rawValue, fixedSize: size)
    }

    /// The app's name on the title screen.
    static func title(_ size: CGFloat) -> Font {
        .custom("BarlowCondensed-Bold", fixedSize: size)
    }

    /// The system's own size for each style, before the text size setting.
    private static func size(of style: Font.TextStyle) -> CGFloat {
        switch style {
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        default: 17
        }
    }

    /// Segmented controls take their font from UIKit.
    @MainActor static func styleControls() {
        guard let font = UIFont(name: Weight.medium.rawValue, size: 15) else { return }
        let scaled = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: font, maximumPointSize: 21)
        UISegmentedControl.appearance().setTitleTextAttributes([.font: scaled], for: .normal)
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

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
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
    var color = Theme.separator
    @Environment(\.displayScale) private var scale

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(width: axis == .vertical ? 1 / scale : nil,
                   height: axis == .horizontal ? 1 / scale : nil)
    }
}

/// A wide button: solid accent for the main one, a hairline outline for others.
struct NoirButtonStyle: ButtonStyle {
    var isPrimary = true

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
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

/// The fingerprint from the app icon, drawn huge.
struct FingerprintBackdrop: View {
    /// The middle of the print's arches, and how much larger than drawn.
    let center: CGPoint
    let scale: CGFloat

    /// One ridge: up, over an arch and down the other side.
    private struct Ridge {
        let half: CGFloat, left: CGFloat, top: CGFloat, arch: CGFloat, right: CGFloat
        var gaps: [CGFloat] = []
    }

    private static let ridges = [
        Ridge(half: 22, left: 330, top: 0, arch: 24, right: 330),
        Ridge(half: 68, left: 336, top: 5, arch: 73, right: 300),
        Ridge(half: 114, left: 342, top: 10, arch: 123, right: 270, gaps: [300, 26, 180, 26, 900, 0]),
        Ridge(half: 160, left: 348, top: 15, arch: 173, right: 240),
        Ridge(half: 206, left: 354, top: 20, arch: 222, right: 210, gaps: [420, 30, 900, 0]),
        Ridge(half: 252, left: 360, top: 25, arch: 272, right: 180, gaps: [150, 26, 520, 26, 900, 0]),
        Ridge(half: 298, left: 366, top: 30, arch: 322, right: 150),
        Ridge(half: 344, left: 372, top: 35, arch: 372, right: 120, gaps: [600, 28, 900, 0]),
    ]

    var body: some View {
        Canvas { context, _ in
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: .degrees(-14))
            context.scaleBy(x: scale, y: scale)
            for ridge in Self.ridges {
                var path = Path()
                path.move(to: CGPoint(x: -ridge.half, y: ridge.left))
                path.addLine(to: CGPoint(x: -ridge.half, y: ridge.top))
                path.addArc(center: .zero, radius: 1, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false,
                            transform: CGAffineTransform(a: ridge.half, b: 0, c: 0, d: ridge.arch, tx: 0, ty: ridge.top))
                path.addLine(to: CGPoint(x: ridge.half, y: ridge.right))
                context.stroke(path, with: .color(Theme.ridge),
                               style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round, dash: ridge.gaps))
            }
        }
        .background(Theme.background)
        .accessibilityHidden(true)
    }
}

/// The print running off the edges, whichever way the phone is held: behind
/// the title screen, and over a hidden sheet.
struct PrintBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if size.width > size.height {
                FingerprintBackdrop(center: CGPoint(x: size.width * 0.242, y: size.height * 0.374),
                                    scale: size.height * 1.25 / 669)
            } else {
                FingerprintBackdrop(center: CGPoint(x: size.width * 0.6, y: size.height * 0.44),
                                    scale: size.width * 1.2 / 466)
            }
        }
    }
}
