import ClueEngine
import SwiftUI

/// Write a number by hand next to the cards a player might have shown, as
/// on the paper pad. The solver treats it like a logged turn: the player
/// has at least one of the cards that share the number.
struct NumberView: View {
    let game: Game
    let player: Int

    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var number: Int
    /// The card picked in each category; empty means none.
    @State private var picks: [ClueEngine.Category: String]

    init(game: Game, player: Int, card: String) {
        self.game = game
        self.player = player
        _number = State(initialValue: game.numberToOffer(player: player, card: card))
        var picks: [ClueEngine.Category: String] = [:]
        if let start = game.edition.cards.first(where: { $0.name == card }) { picks[start.category] = card }
        _picks = State(initialValue: picks)
    }

    /// Games seldom pass ten turns. One that does gets more numbers, so the
    /// next free one can always be written.
    private var highest: Int { max(10, game.nextNumber(for: player)) }

    /// A logged turn already put this number in their column.
    private var isLogged: Bool {
        let numbers = game.shownNumbers()
        return game.events.contains { event in
            if case .suggestion(let turn) = event { return turn.shower == player && numbers[turn.id] == number }
            return false
        }
    }

    /// Where this player already has the number.
    private var alreadyWritten: [String] {
        for case .numbered(_, number, player, let cards) in game.events { return cards }
        return []
    }

    private var cards: [String] {
        ClueEngine.Category.allCases.compactMap { picks[$0] }.filter { !$0.isEmpty }
    }

    var body: some View {
        NoirForm {
            Section {
                CountStepper("Number \(number)", value: $number, in: 1...highest)
            } footer: {
                if isLogged {
                    Text("A turn you logged already uses the \(number). For the next card they show, use \(game.nextNumber(for: player)).")
                } else if !alreadyWritten.isEmpty {
                    Text("Adds to the \(number) on \(alreadyWritten.formatted(.list(type: .and))). For the next card they show, use \(game.nextNumber(for: player)).")
                }
            }
            Section {
                picker(.suspect)
                picker(.weapon)
                picker(.room)
            } header: {
                Text("Cards \(player == game.me ? "you" : game.players[player].name) may have shown")
            } footer: {
                Text(Set(cards + alreadyWritten).count > 1
                     ? "\(player == game.me ? "You have" : "\(game.players[player].name) has") at least one of these."
                     : "Pick two or three cards. A number on one card is only a note.")
            }
        }
        .noirTitle("Write a number")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                ConfirmButton("Save") {
                    store.write(number: number, player: player, cards: cards)
                    dismiss()
                }
                .disabled(cards.isEmpty || store.isHidden)
            }
        }
    }

    private func picker(_ category: ClueEngine.Category) -> some View {
        let picked = picks[category] ?? ""
        return PickRow(game.edition.word(for: category).one, value: picked.isEmpty ? "None" : picked,
                       selection: Binding(get: { picks[category] ?? "" }, set: { picks[category] = $0 })) {
            Text("None").tag("")
            ForEach(game.edition.cards(in: category)) { Text($0.name).tag($0.name) }
        }
    }
}
