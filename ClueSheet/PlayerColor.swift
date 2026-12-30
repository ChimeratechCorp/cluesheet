import ClueEngine
import Foundation
import SwiftUI

/// A color for one player's name and small numbers. All dark enough to read
/// on a light sheet and light enough on a dark one. Neighbors differ in
/// lightness too, for anyone who can't tell the hues apart.
enum PlayerColor: String, CaseIterable {
    case brass, pink, red, slate, green, teal, blue, purple

    var name: String { self == .brass ? "Brass, the usual color" : rawValue.capitalized }

    var color: Color {
        switch self {
        case .brass: Theme.accent
        case .pink: Theme.dynamic(light: 0xA3336F, dark: 0xEE94C2)
        case .red: Theme.dynamic(light: 0x7A1F1F, dark: 0xE5685C)
        case .slate: Theme.dynamic(light: 0x6B747D, dark: 0x8E98A4)
        case .green: Theme.dynamic(light: 0x2C6B45, dark: 0x7CC79A)
        case .teal: Theme.dynamic(light: 0x1B7F86, dark: 0x5FD6DC)
        case .blue: Theme.dynamic(light: 0x2F66C4, dark: 0x7FB0F7)
        case .purple: Theme.dynamic(light: 0x5A2A94, dark: 0xA684EE)
        }
    }
}

extension AppSettings {
    /// Nil until one is picked, and for cards put aside.
    func color(of player: Int, in game: Game) -> PlayerColor? {
        guard player != game.pile else { return nil }
        return playerColors[key(for: player, in: game)].flatMap(PlayerColor.init)
    }

    func setColor(_ color: PlayerColor, of player: Int, in game: Game) {
        playerColors[key(for: player, in: game)] = color.rawValue
    }

    /// You, or a name, so people keep their colors in the next game wherever
    /// they sit. The number tells two with the same name apart.
    private func key(for player: Int, in game: Game) -> String {
        guard player != game.me else { return "me" }
        func name(_ i: Int) -> String {
            game.players[i].name.trimmingCharacters(in: .whitespaces).lowercased()
        }
        let earlier = (0..<player).filter { $0 != game.me && name($0) == name(player) }.count
        return "\(name(player))#\(earlier)"
    }
}

/// A small color wheel beside whose turn it is. It opens a ring of colors.
struct ColorWheelButton: View {
    let game: Game
    let player: Int

    @Environment(AppSettings.self) private var settings
    @State private var isOpen = false

    var body: some View {
        let picked = settings.color(of: player, in: game) ?? .brass
        Button { isOpen = true } label: {
            Circle()
                .fill(picked.color)
                .padding(5)
                .overlay {
                    Circle().strokeBorder(AngularGradient(colors: Self.wheel, center: .center), lineWidth: 2.5)
                }
                .frame(width: 24, height: 24)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Color for \(game.ownerName(player))")
        .accessibilityValue(picked.name)
        .popover(isPresented: $isOpen) {
            ColorRing(name: game.ownerName(player), picked: picked) { color in
                settings.setColor(color, of: player, in: game)
                isOpen = false
            }
            .presentationCompactAdaptation(.popover)
            .presentationBackground(Theme.card)
        }
    }

    /// Back to the first at the end, so the ring has no seam.
    private static let wheel = (PlayerColor.allCases + [.brass]).map(\.color)
}

private struct ColorRing: View {
    let name: String
    let picked: PlayerColor
    let pick: (PlayerColor) -> Void

    private static let radius: CGFloat = 68

    var body: some View {
        ZStack {
            Text(name)
                .font(Theme.fixed(15, .semibold))
                .foregroundStyle(picked.color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 74)
                .accessibilityHidden(true)
            ForEach(Array(PlayerColor.allCases.enumerated()), id: \.element) { index, color in
                let angle = Double(index) / Double(PlayerColor.allCases.count) * 2 * .pi - .pi / 2
                Button { pick(color) } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 32, height: 32)
                        .overlay {
                            if color == picked {
                                Circle().strokeBorder(color.color, lineWidth: 2).padding(-5)
                            }
                        }
                        .frame(width: 46, height: 46)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: Self.radius * cos(angle), y: Self.radius * sin(angle))
                .accessibilityLabel(color.name)
                .accessibilityAddTraits(color == picked ? .isSelected : [])
            }
        }
        .frame(width: 2 * Self.radius + 46, height: 2 * Self.radius + 46)
        .padding(10)
    }
}
