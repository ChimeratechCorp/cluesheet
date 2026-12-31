import ClueEngine
import SwiftUI

/// Everything entered so far. Swipe to delete a mistake; the sheet is
/// recalculated from what's left.
struct HistoryView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// True when shown beside the sheet on a wide screen rather than as a pop-up.
    var embedded = false

    var body: some View {
        if embedded {
            list
        } else {
            standalone
        }
    }

    /// A List, for swiping to delete, with its rows drawn as one of the app's cards.
    private var list: some View {
        List {
            if let game = store.game {
                if embedded && !game.events.isEmpty {
                    Text("History")
                        .font(Theme.heading(.subheadline))
                        .foregroundStyle(Theme.secondaryText)
                        .accessibilityAddTraits(.isHeader)
                        .listRowInsets(EdgeInsets(top: 0, leading: SheetLayout.margin + 6, bottom: 8, trailing: SheetLayout.margin))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                let events = Array(game.events.reversed())
                ForEach(events) { event in
                    Text(describe(event, game: game))
                        .font(Theme.text(.subheadline))
                        .foregroundStyle(Theme.primaryText)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .swipeActions {
                            Button("Delete", role: .destructive) { store.remove(event) }
                                .tint(Theme.deleteAction)
                        }
                        .listRowInsets(EdgeInsets(top: 9, leading: SheetLayout.margin + 16, bottom: 9, trailing: SheetLayout.margin + 16))
                        .listRowBackground(rowBackground(isFirst: event.id == events.first?.id,
                                                         isLast: event.id == events.last?.id))
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .contentMargins(.vertical, 12, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .cleanTop()
    }

    private func rowBackground(isFirst: Bool, isLast: Bool) -> some View {
        let top = isFirst ? Theme.cornerRadius : 0, bottom = isLast ? Theme.cornerRadius : 0
        return Theme.card
            .overlay(alignment: .bottom) {
                if !isLast { Hairline().padding(.leading, 16) }
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                              bottomTrailingRadius: bottom, topTrailingRadius: top,
                                              style: .continuous))
            .padding(.horizontal, SheetLayout.margin)
    }

    private var standalone: some View {
        list
            .noirTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton("Done") { dismiss() }
                }
            }
    }

    private func describe(_ event: Event, game: Game) -> String {
        func name(_ i: Int) -> String {
            i == game.me ? "You" : game.ownerName(i)
        }
        func has(_ i: Int) -> String {
            i == game.me ? "You have" : "\(game.ownerName(i)) has"
        }
        switch event {
        case .hasCard(_, let p, let card):
            return "\(has(p)) \(card)"
        case .lacksCard(_, let p, let card):
            return "\(name(p)) \(p == game.me ? "don't" : "doesn't") have \(card)"
        case .suggestion(let s):
            let cards = s.cards.joined(separator: ", ")
            let turn = game.turnNumbers()[s.id].map { "Turn \($0): " } ?? ""
            guard let shower = s.shower else {
                return "\(turn)\(name(s.suggester)) suggested \(cards). Nobody showed a card."
            }
            // The small number it put in their column.
            let number = game.shownNumbers()[s.id].map { ", number \($0) in \(shower == game.me ? "your" : "their") column" } ?? ""
            let shown = s.shownCard.map { " (\($0))" } ?? ""
            return "\(turn)\(name(s.suggester)) suggested \(cards). \(name(shower)) showed a card\(shown)\(number)."
        case .wrongAccusation(_, let p, let cards):
            return "\(name(p)) wrongly accused \(cards.joined(separator: ", "))."
        case .numbered(_, let number, let p, let cards):
            let list = cards.joined(separator: ", ")
            let whom = p == game.me ? "yourself" : game.ownerName(p)
            return cards.count > 1
                ? "You wrote \(number) for \(whom): \(list). \(has(p)) at least one of these."
                : "You wrote \(number) for \(whom): \(list). Give another card the same number to make it count."
        case .crossedOut(_, let suggestion, let card):
            guard let number = game.shownNumbers()[suggestion],
                  case .suggestion(let s)? = game.events.first(where: { $0.id == suggestion }), let shower = s.shower else {
                return "Crossed out a number on \(card) for a deleted turn."
            }
            return "Crossed out \(shower == game.me ? "your" : "\(game.ownerName(shower))'s") \(number) on \(card)."
        }
    }
}
