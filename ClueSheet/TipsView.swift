import ClueEngine
import SwiftUI

/// What to ask next and what's probably true. Good bets, not proof, so
/// nothing here fills in the sheet.
struct TipsView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    /// True when shown beside the sheet on a wide screen rather than as a pop-up.
    var embedded = false

    var body: some View {
        if embedded {
            list
        } else {
            list
                .navigationTitle("Tips")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { dismiss() }
                    }
                }
        }
    }

    private var list: some View {
        List {
            Group {
                if let game = store.game, let sheet = store.sheet {
                    if sheet.contradiction != nil {
                        tip("Tips are paused", "Two entries don't agree. Fix that first.")
                    } else if let advice = store.advice {
                        tips(advice, game: game)
                    } else {
                        tip("Tips are off", "Turn the Helper on in the ⋯ menu to get tips.")
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .noirList()
    }

    @ViewBuilder
    private func tips(_ advice: Advice, game: Game) -> some View {
        if advice.isSolved {
            Section("Solved") {
                tip(advice.known.map(\.name).joined(separator: ", "), "Make your accusation.")
            }
        } else {
            if let left = advice.answersLeft {
                Section {
                    tip(left == 1 ? "Only 1 possible answer left" : "Only \(left) possible answers left",
                        "With this few left, guessing can be worth it if someone else is about to win.")
                }
            }
            if !advice.known.isEmpty {
                Section("Known answer") {
                    tip(advice.known.map(\.name).joined(separator: ", "), "Worked out from your entries.")
                }
            }
            if let room = advice.ask.last {
                Section("Ask next") {
                    ForEach(advice.ask, id: \.card.name) { pick in
                        tip(pick.card.name, pick.why, icon: pick.card.category, game: game)
                    }
                    if !advice.otherRooms.isEmpty {
                        tip("Can't get to \(room.card.name)?",
                            "Try \(advice.otherRooms.map(\.name).joined(separator: " or ")).")
                    }
                }
            }
            if settings.showsLikely && !advice.likely.isEmpty {
                Section("Probably (marked ?)") {
                    ForEach(advice.likely.keys.sorted { ($0.owner, $0.card) < ($1.owner, $1.card) }, id: \.self) { key in
                        tip("\(game.ownerName(key.owner)) has \(key.card)", advice.likely[key] ?? "")
                    }
                }
            }
            Section("When you have to show a card") {
                tip("Pick one you've shown before", "It gives away the least.")
                let words = ClueEngine.Category.allCases.map { game.edition.word(for: $0).many }
                tip("Show \(words[0].lowercased()) or \(words[1].lowercased()) before \(words[2].lowercased())",
                    "\(words[2]) are the hardest to work out.")
            }
        }
    }

    private func tip(_ title: String, _ detail: String, icon category: ClueEngine.Category? = nil,
                     game: Game? = nil) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let category, let game {
                Image(systemName: Theme.icon(for: category, in: game.edition))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 20, height: 22)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
