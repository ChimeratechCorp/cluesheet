import Foundation

/// Tips on top of what's proved: which cards a player probably holds, and
/// what to ask next. Nothing here is certain, so it never marks the sheet.
public struct Advice: Sendable, Hashable {
    /// A card worth suggesting, and why.
    public struct Pick: Sendable, Hashable {
        public let card: Card
        public let why: String
    }

    /// Squares where the player probably has the card, with the reason.
    public internal(set) var likely: [CellKey: String] = [:]
    /// For the likely squares that rest on one turn, that turn.
    var evidence: [CellKey: UUID] = [:]
    /// Squares where the player probably doesn't, with the reason.
    public internal(set) var unlikely: [CellKey: String] = [:]
    /// Parts of the answer already proved.
    public internal(set) var known: [Card] = []
    /// One suspect, weapon and room to ask about next.
    public internal(set) var ask: [Pick] = []
    /// Next best rooms, for when the dice don't reach the first.
    public internal(set) var otherRooms: [Card] = []
    /// Whole answers still possible, once there are four or fewer.
    public internal(set) var answersLeft: Int?

    public var isSolved: Bool { known.count == Category.allCases.count }
}

public enum Advisor {
    /// A turn where someone showed a card you didn't see, and it's still
    /// open which one. Or the same thing noted by hand.
    private struct OpenTurn {
        /// Nil when the player wrote the number by hand.
        let suggestion: Suggestion?
        /// The small number in that player's column.
        let number: Int
        let owner: Int
        let cards: [String]
    }

    private struct Scored {
        let card: Card
        let value: Int
        let why: String
    }

    public static func advise(_ game: Game, sheet: Sheet) -> Advice {
        var advice = Advice()
        guard sheet.contradiction == nil else { return advice }
        advice.known = Category.allCases.compactMap { sheet.solution(for: $0) }
        if advice.isSolved { return advice }

        let turns = game.turnNumbers()
        let numbers = game.shownNumbers()
        let crossed = game.crossedOutCards()
        let count = game.players.count
        func name(_ p: Int) -> String { game.players[p].name }

        // What everyone at the table has seen: who couldn't show what.
        var common = Set<CellKey>()
        var openTurns: [OpenTurn] = []
        for event in game.events {
            if case .numbered(_, let number, let player, let cards) = event, cards.count > 1, player != game.me,
               !cards.contains(where: { sheet.mark(card: $0, owner: player) == .has }) {
                openTurns.append(OpenTurn(suggestion: nil, number: number, owner: player,
                                          cards: cards.filter { sheet.mark(card: $0, owner: player) == .unknown }))
            }
            guard case .suggestion(let s) = event else { continue }
            for p in s.passers(playerCount: count) {
                for card in s.cards { common.insert(CellKey(card: card, owner: p)) }
            }
            guard let shower = s.shower, shower != game.me, s.shownCard == nil,
                  !s.cards.contains(where: { sheet.mark(card: $0, owner: shower) == .has }) else { continue }
            let open = s.cards.filter {
                sheet.mark(card: $0, owner: shower) == .unknown && crossed[s.id]?.contains($0) != true
            }
            openTurns.append(OpenTurn(suggestion: s, number: numbers[s.id] ?? 0, owner: shower, cards: open))
        }

        findLikely(&advice, game: game, openTurns: openTurns)
        findUnlikely(&advice, game: game, sheet: sheet, turns: turns)
        chooseQuestion(&advice, game: game, sheet: sheet, openTurns: openTurns, common: common)
        advice.answersLeft = Solver.possibleAnswers(game, sheet: sheet)
        return advice
    }

    private static func findLikely(_ advice: inout Advice, game: Game, openTurns: [OpenTurn]) {
        func name(_ p: Int) -> String { game.players[p].name }

        // Whoever was shown a card rarely asks about it again, so asking
        // again about the others points to the one left.
        for open in openTurns {
            guard let suggestion = open.suggestion,
                  let at = game.events.firstIndex(where: { $0.id == suggestion.id }) else { continue }
            let asker = suggestion.suggester
            var askedAgain = Set<String>()
            for event in game.events[(at + 1)...] {
                switch event {
                case .suggestion(let s) where s.suggester == asker: askedAgain.formUnion(s.cards)
                case .wrongAccusation(_, let p, let cards) where p == asker: askedAgain.formUnion(cards)
                default: break
                }
            }
            let left = open.cards.filter { !askedAgain.contains($0) }
            if left.count == 1 {
                advice.evidence[CellKey(card: left[0], owner: open.owner)] = suggestion.id
                advice.likely[CellKey(card: left[0], owner: open.owner)] =
                    "\(name(open.owner)) showed \(name(asker)) one of the cards numbered \(open.number). \(name(asker)) has asked about the others again since."
            }
        }

        // One card that fits two turns is likelier than two separate cards.
        // A turn that a narrower one already explains is no evidence here.
        let telling = openTurns.filter { turn in
            !openTurns.contains { $0.owner == turn.owner && Set($0.cards).isStrictSubset(of: turn.cards) }
        }
        for (i, a) in telling.enumerated() {
            for b in telling[(i + 1)...] where a.owner == b.owner {
                let both = a.cards.filter { b.cards.contains($0) }
                guard both.count == 1 else { continue }
                let key = CellKey(card: both[0], owner: a.owner)
                if advice.likely[key] == nil {
                    advice.likely[key] = "It fits both the \(a.number) and the \(b.number) in \(name(a.owner))'s column."
                }
            }
        }

        // If someone probably has a card, a player who showed "this or that"
        // probably has the other one. Sorted so the result never varies.
        for key in advice.likely.keys.sorted(by: { ($0.owner, $0.card) < ($1.owner, $1.card) }) {
            for open in openTurns where open.owner != key.owner && open.cards.count == 2 && open.cards.contains(key.card) {
                let other = open.cards[0] == key.card ? open.cards[1] : open.cards[0]
                let otherKey = CellKey(card: other, owner: open.owner)
                if advice.likely[otherKey] == nil {
                    advice.likely[otherKey] =
                        "\(name(key.owner)) probably has \(key.card), the only other card that could be \(name(open.owner))'s \(open.number)."
                }
            }
        }
    }

    /// Players mostly ask about cards they don't hold. A question nobody
    /// could answer is the exception: it may well have been a bluff.
    private static func findUnlikely(_ advice: inout Advice, game: Game, sheet: Sheet, turns: [UUID: Int]) {
        for event in game.events {
            let player: Int
            let cards: [String]
            let why: String
            switch event {
            case .suggestion(let s) where s.shower != nil:
                player = s.suggester
                cards = s.cards
                why = "\(game.players[player].name) asked about it on turn \(turns[s.id] ?? 0). Players usually ask about cards they don't hold."
            case .wrongAccusation(_, let p, let accused):
                player = p
                cards = accused
                why = "\(game.players[player].name) accused it, and players rarely accuse a card they hold."
            default:
                continue
            }
            if player == game.me { continue }
            for card in cards where sheet.mark(card: card, owner: player) == .unknown {
                let key = CellKey(card: card, owner: player)
                if advice.likely[key] == nil { advice.unlikely[key] = why }
            }
        }
    }

    private static func chooseQuestion(_ advice: inout Advice, game: Game, sheet: Sheet,
                                       openTurns: [OpenTurn], common: Set<CellKey>) {
        let count = game.players.count
        // Everyone else, in the order they're asked when it's my turn.
        let others = (1..<count).map { (game.me + $0) % count }
        var mine: [Suggestion] = []
        for event in game.events {
            if case .suggestion(let s) = event, s.suggester == game.me { mine.append(s) }
        }
        // Early on, learn as much as possible. From the fourth turn, go for
        // the cards most likely to be the answer.
        let late = mine.count >= 3

        func score(_ card: Card) -> Scored? {
            func scored(_ value: Int, _ why: String) -> Scored { Scored(card: card, value: value, why: why) }
            let isMine = sheet.mark(card: card.name, owner: game.me) == .has
            if let answer = sheet.solution(for: card.category) {
                if card == answer {
                    let secret = others.contains { !common.contains(CellKey(card: card.name, owner: $0)) }
                    return secret ? scored(0, "You know this is the answer.")
                        : scored(60, "Everyone can tell this is the answer, so keep asking it.")
                }
                return isMine ? scored(30, "You know the answer is \(answer.name). Asking your own card keeps that secret.") : nil
            }
            if isMine {
                return scored(late ? -100 : 0,
                              "It's your own card, so nobody can show it. That leaves the other two to be answered.")
            }
            if let holder = sheet.holder(of: card.name), holder != sheet.envelope { return nil }

            if late {
                let out = others.filter { sheet.mark(card: card.name, owner: $0) == .lacks }.count
                var value = 10 * out
                if others.contains(where: { advice.likely[CellKey(card: card.name, owner: $0)] != nil }) { value -= 50 }
                for open in openTurns where open.cards.contains(card.name) { value -= open.cards.count == 2 ? 15 : 10 }
                value += 4 * others.filter { advice.unlikely[CellKey(card: card.name, owner: $0)] != nil }.count
                if out == 0 { return scored(value, "Still open for everyone.") }
                let ending = 2 * out >= others.count ? ", so it's a good bet for the answer." : " so far."
                return scored(value, "Ruled out for \(out) of the \(others.count) other players\(ending)")
            }

            // Best is a card a far-off player may have shown, with several
            // players before them who could show it to me first.
            var best = scored(4, "Nothing is known about it yet.")
            for open in openTurns where open.cards.contains(card.name) {
                guard let place = others.firstIndex(of: open.owner) else { continue }
                let before = others[..<place].filter { sheet.mark(card: card.name, owner: $0) == .unknown }.count
                let value = before == 0 ? 1 : 10 * before + (open.cards.count == 2 ? 5 : 0)
                if value > best.value {
                    let holder = game.players[open.owner].name
                    let who = before == 1 ? "1 player" : "\(before) players"
                    best = scored(value, "\(holder) may hold it, and \(who) could show it first. If one does, that narrows down \(holder)'s cards.")
                }
            }
            let asked = mine.contains { $0.cards.contains(card.name) }
            return asked ? scored(best.value - 8, best.why) : best
        }

        // Best first; ties keep the sheet's order.
        let ranked: [[Scored]] = Category.allCases.map { category in
            let options = game.edition.cards(in: category).compactMap(score)
            return options.enumerated()
                .sorted { ($1.element.value, $0.offset) < ($0.element.value, $1.offset) }
                .map(\.element)
        }

        var best: [Scored] = []
        var bestValue = Int.min
        for suspect in ranked[0] {
            for weapon in ranked[1] {
                for room in ranked[2] {
                    let trio = [suspect, weapon, room]
                    var value = suspect.value + weapon.value + room.value
                    if !late {
                        // If the table knows a player lacks two of the three,
                        // whatever they show me, everyone learns it.
                        for p in others {
                            let hidden = trio.filter { !common.contains(CellKey(card: $0.card.name, owner: p)) }
                            if hidden.count == 1, sheet.mark(card: hidden[0].card.name, owner: p) != .lacks { value -= 12 }
                        }
                    }
                    if value > bestValue {
                        bestValue = value
                        best = trio
                    }
                }
            }
        }
        guard best.count == 3 else { return }
        advice.ask = best.map { Advice.Pick(card: $0.card, why: $0.why) }
        advice.otherRooms = Array(ranked[2].filter { $0.card != best[2].card && $0.value >= 0 }.map(\.card).prefix(2))
    }
}
