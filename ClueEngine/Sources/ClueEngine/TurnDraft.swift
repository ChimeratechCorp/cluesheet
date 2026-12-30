/// A turn being logged right on the sheet: first who is asking, then the
/// three cards, tapped in the column of whoever showed one. Nothing is
/// entered until all three are picked, so half a turn never counts.
public struct TurnDraft: Sendable, Hashable {
    /// Index into `Game.players`.
    public private(set) var asker: Int
    public private(set) var shower: Int?
    /// One of each kind at most, in the order suspect, weapon, room.
    public private(set) var cards: [String] = []

    public init(asker: Int) {
        self.asker = asker
    }

    /// Someone else was asking. The cards stay picked, unless they're in that
    /// player's own column.
    public mutating func change(asker: Int) {
        self.asker = asker
        if shower == asker { self = TurnDraft(asker: asker) }
    }

    /// Pick a card in a column, or take it back. Another card of the same
    /// kind takes its place, and another column starts the turn over.
    public mutating func tap(card: String, owner: Int, in game: Game) {
        // You can't show a card to yourself, and cards put aside aren't shown.
        guard owner != asker, game.players.indices.contains(owner),
              let kind = game.edition.cards.first(where: { $0.name == card })?.category else { return }
        var picked: [Category: String] = [:]
        if owner == shower {
            for old in game.edition.cards where cards.contains(old.name) { picked[old.category] = old.name }
        }
        picked[kind] = picked[kind] == card ? nil : card
        cards = Category.allCases.compactMap { picked[$0] }
        shower = cards.isEmpty ? nil : owner
    }

    /// The kinds of card still to pick.
    public func missing(in game: Game) -> [Category] {
        let kinds = game.edition.cards.filter { cards.contains($0.name) }.map(\.category)
        return Category.allCases.filter { !kinds.contains($0) }
    }

    public var isComplete: Bool { cards.count == Category.allCases.count }

    /// Players between the two, who couldn't show any of the cards.
    public func passers(in game: Game) -> [Int] {
        guard let shower else { return [] }
        return Suggestion(suggester: asker, cards: cards, shower: shower).passers(playerCount: game.players.count)
    }

    /// The finished turn, once all three cards are picked.
    public func suggestion(shownCard: String? = nil) -> Suggestion? {
        guard isComplete, let shower else { return nil }
        return Suggestion(suggester: asker, cards: cards, shower: shower, shownCard: shownCard)
    }
}
