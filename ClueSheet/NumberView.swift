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
        _number = State(initialValue: game.nextNumber)
        var picks: [ClueEngine.Category: String] = [:]
        if let start = game.edition.cards.first(where: { $0.name == card }) { picks[start.category] = card }
        _picks = State(initialValue: picks)
    }

    /// Games seldom pass ten turns. One that does gets more numbers, so the
    /// next free one can always be written.
    private var highest: Int { max(10, game.nextNumber) }

    private var cards: [String] {
        ClueEngine.Category.allCases.compactMap { picks[$0] }.filter { !$0.isEmpty }
    }

    var body: some View {
        Form {
            Group {
                Section {
                    Stepper("Number \(number)", value: $number, in: 1...highest)
                }
                Section {
                    picker(.suspect)
                    picker(.weapon)
                    picker(.room)
                } header: {
                    Text("Cards \(game.players[player].name) may have shown")
                } footer: {
                    Text(cards.count > 1
                         ? "\(game.players[player].name) has at least one of these."
                         : "Pick two or three cards. A number on one card is only a note.")
                }
            }
            .listRowBackground(Theme.card)
        }
        .noirList()
        .navigationTitle("Write a number")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark") {
                    store.write(number: number, player: player, cards: cards)
                    dismiss()
                }
                .disabled(cards.isEmpty)
            }
        }
    }

    private func picker(_ category: ClueEngine.Category) -> some View {
        Picker(game.edition.word(for: category).one, selection: Binding(get: { picks[category] ?? "" }, set: { picks[category] = $0 })) {
            Text("None").tag("")
            ForEach(game.edition.cards(in: category)) { Text($0.name).tag($0.name) }
        }
    }
}
