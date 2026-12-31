import ClueEngine
import Foundation
import SwiftUI

/// A color for one player: the six characters' own, in the order of the pieces.
enum PlayerColor: String, CaseIterable {
    case scarlet, mustard, white, green, peacock, plum

    var name: String {
        switch self {
        case .scarlet: "Scarlet red"
        case .mustard: "Mustard yellow"
        case .white: "White"
        case .green: "Green"
        case .peacock: "Peacock blue"
        case .plum: "Plum purple"
        }
    }

    /// The color itself, for shapes.
    var fill: Color {
        switch self {
        case .scarlet: Color(Theme.rgb(0xD92B2B))
        case .mustard: Color(Theme.rgb(0xF2C200))
        case .white: .white
        case .green: Color(Theme.rgb(0x188340))
        case .peacock: Color(Theme.rgb(0x1F6FE0))
        case .plum: Color(Theme.rgb(0x8A33C4))
        }
    }

    /// On top of `fill`.
    var onFill: Color { self == .mustard || self == .white ? .black : .white }

    /// For names and numbers: as close to it as reads well on the sheet.
    var ink: Color {
        switch self {
        case .scarlet: Theme.dynamic(light: 0xC62828, dark: 0xFF6B60)
        case .mustard: Theme.dynamic(light: 0x966F00, dark: 0xF5CB2E)
        // Gray would look turned off, like the numbers beside a check.
        case .white: Theme.dynamic(light: 0x0E0F10, dark: 0xFFFFFF)
        case .green: Theme.dynamic(light: 0x1B7F3B, dark: 0x4CD07D)
        case .peacock: Theme.dynamic(light: 0x1B62CC, dark: 0x5FA5FF)
        case .plum: Theme.dynamic(light: 0x7B2BB0, dark: 0xC285FF)
        }
    }
}

extension AppSettings {
    /// Nil until one is picked, and for cards put aside.
    func color(of player: Int, in game: Game) -> PlayerColor? {
        guard player != game.pile else { return nil }
        return playerColors[key(for: player, in: game)].flatMap(PlayerColor.init)
    }

    /// Nil goes back to the usual brass.
    func setColor(_ color: PlayerColor?, of player: Int, in game: Game) {
        playerColors[key(for: player, in: game)] = color?.rawValue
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
        let picked = settings.color(of: player, in: game)
        Button { isOpen = true } label: {
            Circle()
                .fill(picked?.fill ?? Theme.accent)
                .stroke(Theme.separator, lineWidth: picked == .white ? 1 : 0)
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
        .accessibilityValue(picked?.name ?? "Not picked")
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
    private static let wheel = [PlayerColor.scarlet, .mustard, .green, .peacock, .plum, .scarlet].map(\.fill)
}

private struct ColorRing: View {
    let name: String
    let picked: PlayerColor?
    let pick: (PlayerColor?) -> Void

    private static let radius: CGFloat = 66

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                Text(name)
                    .font(Theme.fixed(15, .semibold))
                    .foregroundStyle(picked?.ink ?? Theme.primaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityHidden(true)
                if picked != nil {
                    Button { pick(nil) } label: {
                        Text("Clear")
                            .font(Theme.fixed(13, .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: 56, height: 32)
                            // Easier to hit, without reaching the dots.
                            .padding(.bottom, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, -12)
                    .accessibilityLabel("Clear the color")
                }
            }
            .frame(width: 74)
            ForEach(Array(PlayerColor.allCases.enumerated()), id: \.element) { index, color in
                let angle = Double(index) / Double(PlayerColor.allCases.count) * 2 * .pi - .pi / 2
                Button { pick(color) } label: {
                    Circle()
                        .fill(color.fill)
                        // White would be lost on the card.
                        .strokeBorder(Theme.tertiaryText, lineWidth: color == .white ? 1 : 0)
                        .frame(width: 34, height: 34)
                        .overlay {
                            if color == picked {
                                Circle().strokeBorder(color == .white ? Theme.tertiaryText : color.fill, lineWidth: 2.5)
                                    .padding(-6)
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
