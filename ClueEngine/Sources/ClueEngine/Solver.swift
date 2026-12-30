import Foundation

public enum Mark: Sendable, Hashable {
    case unknown, has, lacks
}

/// The deduced clue sheet: for every card and every owner (each player, then
/// the envelope, then any cards put aside), whether that owner has it, lacks it, or is still unknown.
public struct Sheet: Sendable, Hashable {
    public let cards: [Card]
    public let playerCount: Int
    /// Whether cards were put aside. They count as one more owner.
    public let hasPile: Bool
    fileprivate var marks: [Mark]
    /// Why each square is marked, in words for the player.
    fileprivate var reasons: [String]
    /// Set when the entries can't all be true, e.g. a typo in a suggestion.
    public fileprivate(set) var contradiction: String?

    /// Owner index of the envelope (after all players).
    public var envelope: Int { playerCount }
    public var ownerCount: Int { playerCount + (hasPile ? 2 : 1) }

    public func mark(card: String, owner: Int) -> Mark {
        guard let c = cards.firstIndex(where: { $0.name == card }) else { return .unknown }
        return marks[c * ownerCount + owner]
    }

    /// Why a square is marked, such as "P3 couldn't show it on turn 2."
    /// Nil while it's unknown.
    public func reason(card: String, owner: Int) -> String? {
        guard let c = cards.firstIndex(where: { $0.name == card }) else { return nil }
        let i = c * ownerCount + owner
        return marks[i] == .unknown || reasons[i].isEmpty ? nil : reasons[i]
    }

    /// How many cards an owner is known to hold.
    public func knownCount(owner: Int) -> Int {
        cards.indices.filter { marks[$0 * ownerCount + owner] == .has }.count
    }

    /// The envelope card for a category, once it is certain.
    public func solution(for category: Category) -> Card? {
        cards.first { $0.category == category && mark(card: $0.name, owner: envelope) == .has }
    }

    /// Cards in a category that could still be in the envelope.
    public func candidates(for category: Category) -> [Card] {
        cards.filter { $0.category == category && mark(card: $0.name, owner: envelope) != .lacks }
    }

    public var isSolved: Bool {
        contradiction == nil && Category.allCases.allSatisfy { solution(for: $0) != nil }
    }

    /// Who holds a card, once known (nil for unknown; `envelope` for the answer).
    public func holder(of card: String) -> Int? {
        (0..<ownerCount).first { mark(card: card, owner: $0) == .has }
    }
}

public enum Solver {
    struct Contradiction: Error {
        let reason: String
    }

    /// Deduce everything that follows from the game's entries.
    ///
    /// Rules are applied until nothing changes. With `lookahead`, each square
    /// still unknown is then settled by search: if no complete deal of the
    /// cards that fits every entry has the player holding (or lacking) the
    /// card, the opposite is certain. That finds everything that can be
    /// proved, however many clues it takes together.
    ///
    /// With `deduce` off, only facts entered directly are marked: cards
    /// known to be held, players who passed, and cards you were shown.
    ///
    /// When the entries can't all be true, one of them is a mistake, and
    /// anything worked out from it could be wrong too. So the deductions are
    /// dropped and only the entries themselves are marked, as with `deduce` off.
    public static func solve(_ game: Game, deduce: Bool = true, lookahead: Bool = true) -> Sheet {
        let cards = game.edition.cards
        let squares = cards.count * (game.players.count + (game.pile == nil ? 1 : 2))
        var sheet = Sheet(cards: cards, playerCount: game.players.count, hasPile: game.pile != nil,
                          marks: Array(repeating: .unknown, count: squares),
                          reasons: Array(repeating: "", count: squares))
        var engine = Engine(sheet: sheet, game: game)
        do {
            try engine.applyEvents()
            if deduce {
                try engine.propagate()
                if lookahead { try engine.settleBySearch() }
            }
            sheet = engine.sheet
        } catch let error as Contradiction {
            var entriesOnly = Engine(sheet: sheet, game: game)
            entriesOnly.keepsGoing = true
            try? entriesOnly.applyEvents()
            sheet = entriesOnly.sheet
            sheet.contradiction = error.reason
        } catch {
            sheet.contradiction = "\(error)"
        }
        return sheet
    }
}

extension Solver {
    /// How many whole answers (a suspect, weapon and room together) still
    /// fit every entry. Nil when there are more than `limit`, or too many
    /// candidates to be worth checking.
    public static func possibleAnswers(_ game: Game, sheet: Sheet, limit: Int = 4) -> Int? {
        let options = Category.allCases.map { sheet.candidates(for: $0).map(\.name) }
        guard sheet.contradiction == nil, options.map(\.count).reduce(1, *) <= 40 else { return nil }
        var engine = Engine(sheet: sheet, game: game)
        do { try engine.applyEvents() } catch { return nil }
        let base = Board(engine)
        var count = 0
        for suspect in options[0] {
            for weapon in options[1] {
                for room in options[2] {
                    var trial = base
                    for (c, card) in sheet.cards.enumerated() where [suspect, weapon, room].contains(card.name) {
                        trial.has[sheet.envelope] |= 1 << UInt32(c)
                    }
                    var steps = Board.patience
                    if case .none = trial.findDeal(steps: &steps) { continue }
                    count += 1
                    if count > limit { return nil }
                }
            }
        }
        return count
    }
}

/// "Owner holds at least one of these cards."
private struct AtLeastOne {
    let owner: Int
    let cards: [Int]
    let reason: String
    /// Said of the card once the others are ruled out.
    let why: String
}

/// "The envelope does not hold all of these cards."
private struct NotAll {
    let cards: [Int]
    let reason: String
}

private struct Engine {
    var sheet: Sheet
    let game: Game
    var atLeastOne: [AtLeastOne] = []
    var notAll: [NotAll] = []
    /// Skip an entry that disagrees with an earlier one instead of stopping.
    var keepsGoing = false

    init(sheet: Sheet, game: Game) {
        self.sheet = sheet
        self.game = game
    }

    var cardCount: Int { sheet.cards.count }
    var owners: Int { sheet.ownerCount }

    func index(of name: String) throws -> Int {
        guard let i = sheet.cards.firstIndex(where: { $0.name == name }) else {
            throw Solver.Contradiction(reason: "Unknown card \(name).")
        }
        return i
    }

    func get(_ card: Int, _ owner: Int) -> Mark {
        sheet.marks[card * owners + owner]
    }

    /// Returns true when the cell changed.
    @discardableResult
    mutating func set(_ card: Int, _ owner: Int, _ mark: Mark, _ reason: String, why: String) throws -> Bool {
        let current = get(card, owner)
        if current == mark { return false }
        if current != .unknown {
            if keepsGoing { return false }
            throw Solver.Contradiction(reason: reason)
        }
        sheet.marks[card * owners + owner] = mark
        sheet.reasons[card * owners + owner] = why
        return true
    }

    func ownerName(_ owner: Int) -> String {
        game.ownerName(owner)
    }

    /// The owner at the start of a sentence that explains a square.
    func subject(_ owner: Int) -> String {
        owner == game.me ? "You" : ownerName(owner)
    }

    mutating func applyEvents() throws {
        let crossed = game.crossedOutCards()
        let turns = game.turnNumbers()
        let numbers = game.shownNumbers()
        for event in game.events {
            switch event {
            case .hasCard(_, let player, let card):
                let c = try index(of: card)
                try set(c, player, .has, "\(subject(player)) can't both have and lack \(card).",
                        why: "You entered this.")
            case .lacksCard(_, let player, let card):
                let c = try index(of: card)
                try set(c, player, .lacks, "\(subject(player)) can't both have and lack \(card).",
                        why: "You entered this.")
            case .suggestion(let s):
                let cs = try s.cards.map { try index(of: $0) }
                let turn = turns[s.id] ?? 0
                for p in s.passers(playerCount: game.players.count) {
                    for c in cs {
                        try set(c, p, .lacks, "\(subject(p)) passed on \(sheet.cards[c].name) but \(p == game.me ? "are" : "is") marked as having it.",
                                why: "\(subject(p)) couldn't show it on turn \(turn).")
                    }
                }
                if let shower = s.shower {
                    if let shown = s.shownCard {
                        let c = try index(of: shown)
                        try set(c, shower, .has, "\(subject(shower)) showed \(shown) but \(shower == game.me ? "are" : "is") marked as lacking it.",
                                why: "\(ownerName(shower)) showed it to you on turn \(turn).")
                    } else {
                        let remaining = try s.cards.filter { !(crossed[s.id]?.contains($0) ?? false) }
                            .map { try index(of: $0) }
                        atLeastOne.append(AtLeastOne(owner: shower, cards: remaining,
                            reason: "\(subject(shower)) showed a card for \(s.cards.joined(separator: ", ")) but can't hold any of them.",
                            why: "\(subject(shower)) showed one of the cards numbered \(numbers[s.id] ?? 0) and can't have the others."))
                    }
                }
            case .wrongAccusation(_, _, let cards):
                let cs = try cards.map { try index(of: $0) }
                notAll.append(NotAll(cards: cs,
                    reason: "A wrong accusation of \(cards.joined(separator: ", ")) conflicts with the solution."))
            case .numbered(_, let number, let player, let cards):
                // One card on its own is a note, not a clue: the rest of
                // the group may not have been written yet.
                guard cards.count > 1 else { continue }
                atLeastOne.append(AtLeastOne(owner: player, cards: try cards.map { try index(of: $0) },
                    reason: "You numbered cards \(number) for \(ownerName(player)), who can't hold any of them.",
                    why: "\(subject(player)) can't have the other cards you numbered \(number)."))
            case .crossedOut:
                break // Applied to the suggestion's clause above.
            }
        }
    }

    /// Apply the rules until nothing changes.
    mutating func propagate() throws {
        var changed = true
        while changed {
            changed = false
            changed = try cardRules() || changed
            changed = try handRules() || changed
            changed = try envelopeRules() || changed
            changed = try clauseRules() || changed
        }
    }

    /// Each card has exactly one owner.
    mutating func cardRules() throws -> Bool {
        var changed = false
        for c in 0..<cardCount {
            let name = sheet.cards[c].name
            let holders = (0..<owners).filter { get(c, $0) == .has }
            if holders.count > 1 {
                throw Solver.Contradiction(reason: "\(name) is marked as held by both \(ownerName(holders[0])) and \(ownerName(holders[1])).")
            }
            if let h = holders.first {
                for o in 0..<owners where o != h && get(c, o) == .unknown {
                    changed = try set(c, o, .lacks, "\(name) can only have one owner.",
                                      why: h == game.me ? "You have it." : "\(ownerName(h)) has it.") || changed
                }
                continue
            }
            let open = (0..<owners).filter { get(c, $0) != .lacks }
            if open.isEmpty {
                throw Solver.Contradiction(reason: "Nobody can hold \(name).")
            }
            if open.count == 1 {
                changed = try set(c, open[0], .has, "\(name) must be somewhere.",
                                  why: "Nobody else can have it.") || changed
            }
        }
        return changed
    }

    /// Each player holds exactly their hand size, and so does the pile.
    mutating func handRules() throws -> Bool {
        var changed = false
        for p in game.columns {
            let player = (name: ownerName(p), handSize: game.handSize(p))
            let has = (0..<cardCount).filter { get($0, p) == .has }.count
            let unknown = (0..<cardCount).filter { get($0, p) == .unknown }
            if has > player.handSize {
                throw Solver.Contradiction(reason: "\(player.name) is marked with more than \(player.handSize) cards.")
            }
            if has + unknown.count < player.handSize {
                throw Solver.Contradiction(reason: "\(player.name) can't hold \(player.handSize) cards.")
            }
            if unknown.isEmpty { continue }
            if has == player.handSize {
                for c in unknown {
                    try set(c, p, .lacks, "\(player.name)'s hand is full.",
                            why: p == game.me ? "All \(player.handSize) of your cards are already known."
                                : "\(player.name): all \(player.handSize) cards are already known.")
                }
                changed = true
            } else if has + unknown.count == player.handSize {
                for c in unknown {
                    try set(c, p, .has, "\(player.name)'s hand is full.",
                            why: "\(p == game.me ? "You hold" : "\(player.name) holds") \(player.handSize) cards, and everything else is ruled out.")
                }
                changed = true
            }
        }
        return changed
    }

    /// The envelope holds exactly one card of each category.
    mutating func envelopeRules() throws -> Bool {
        var changed = false
        let e = sheet.envelope
        for category in Category.allCases {
            let word = game.edition.word(for: category).one.lowercased()
            let inCategory = (0..<cardCount).filter { sheet.cards[$0].category == category }
            let has = inCategory.filter { get($0, e) == .has }
            if has.count > 1 {
                throw Solver.Contradiction(reason: "The envelope can only hold one \(word).")
            }
            if has.count == 1 {
                for c in inCategory where c != has[0] && get(c, e) == .unknown {
                    changed = try set(c, e, .lacks, "The envelope holds one \(word).",
                                      why: "The answer is \(sheet.cards[has[0]].name).") || changed
                }
                continue
            }
            let open = inCategory.filter { get($0, e) != .lacks }
            if open.isEmpty {
                throw Solver.Contradiction(reason: "No \(word) is left for the envelope.")
            }
            if open.count == 1 {
                changed = try set(open[0], e, .has, "Only one \(word) is left.",
                                  why: "Every other \(word) is ruled out.") || changed
            }
        }
        return changed
    }

    mutating func clauseRules() throws -> Bool {
        var changed = false
        for clause in atLeastOne {
            if clause.cards.contains(where: { get($0, clause.owner) == .has }) { continue }
            let open = clause.cards.filter { get($0, clause.owner) != .lacks }
            if open.isEmpty { throw Solver.Contradiction(reason: clause.reason) }
            if open.count == 1 {
                changed = try set(open[0], clause.owner, .has, clause.reason,
                                  why: clause.why) || changed
            }
        }
        let e = sheet.envelope
        for clause in notAll {
            if clause.cards.contains(where: { get($0, e) == .lacks }) { continue }
            let open = clause.cards.filter { get($0, e) != .has }
            if open.isEmpty { throw Solver.Contradiction(reason: clause.reason) }
            if open.count == 1 {
                changed = try set(open[0], e, .lacks, clause.reason,
                                  why: "A wrong accusation rules it out as the answer.") || changed
            }
        }
        return changed
    }

    /// Settle every square the rules left open. For each one, look for a
    /// complete deal that fits all the entries with the square one way, then
    /// the other. No such deal means the opposite is certain. Each deal
    /// found also shows what's possible for many other squares at once, so
    /// only a handful of searches are needed.
    mutating func settleBySearch() throws {
        var board = Board(self)
        var canHave = [UInt32](repeating: 0, count: owners)
        var canLack = [UInt32](repeating: 0, count: owners)
        for c in 0..<cardCount {
            let bit = UInt32(1) << UInt32(c)
            for o in 0..<owners {
                for guess in [Mark.has, .lacks] {
                    guard get(c, o) == .unknown else { break }
                    if (guess == .has ? canHave[o] : canLack[o]) & bit != 0 { continue }
                    var trial = board
                    if guess == .has { trial.has[o] |= bit } else { trial.lacks[o] |= bit }
                    var steps = Board.patience
                    switch trial.findDeal(steps: &steps) {
                    case .found(let deal):
                        for owner in 0..<owners {
                            canHave[owner] |= deal[owner]
                            canLack[owner] |= ~deal[owner]
                        }
                    case .none:
                        try set(c, o, guess == .has ? .lacks : .has,
                                "\(ownerName(o)) and \(sheet.cards[c].name) can't be either way.",
                                why: "Putting all the clues together, no other way fits.")
                        try propagate()
                        board = Board(self)
                    case .gaveUp:
                        break // Too tangled to settle; leave it blank rather than guess.
                    }
                }
            }
        }
    }
}

/// The same facts as the engine, packed for searching: one bit per card, so
/// trying thousands of deals takes no noticeable time. It has no reasons or
/// messages; the engine adds those for whatever the search proves.
private struct Board {
    /// Steps a search may take before giving up on a square.
    static let patience = 2000

    enum Search {
        /// Which cards each owner holds in a deal that fits.
        case found([UInt32])
        case none
        case gaveUp
    }

    var has: [UInt32]
    var lacks: [UInt32]
    private let allCards: UInt32
    private let hands: [(owner: Int, size: Int)]
    private let envelope: Int
    private let categories: [UInt32]
    private let showed: [(owner: Int, cards: UInt32)]
    private let wrong: [UInt32]

    init(_ engine: Engine) {
        func mask(_ cards: [Int]) -> UInt32 { cards.reduce(0) { $0 | 1 << UInt32($1) } }
        has = Array(repeating: 0, count: engine.owners)
        lacks = has
        for c in 0..<engine.cardCount {
            for o in 0..<engine.owners {
                switch engine.get(c, o) {
                case .has: has[o] |= 1 << UInt32(c)
                case .lacks: lacks[o] |= 1 << UInt32(c)
                case .unknown: break
                }
            }
        }
        allCards = mask(Array(0..<engine.cardCount))
        hands = engine.game.columns.map { ($0, engine.game.handSize($0)) }
        envelope = engine.sheet.envelope
        categories = Category.allCases.map { category in
            mask(engine.sheet.cards.indices.filter { engine.sheet.cards[$0].category == category })
        }
        showed = engine.atLeastOne.map { ($0.owner, mask($0.cards)) }
        wrong = engine.notAll.map { mask($0.cards) }
    }

    /// The engine's rules on bits. False when the facts can't all be true.
    private mutating func propagate() -> Bool {
        while true {
            let before = (has, lacks)

            // Each card has exactly one owner.
            var held: UInt32 = 0
            for o in has.indices {
                if held & has[o] != 0 { return false }
                held |= has[o]
            }
            var one: UInt32 = 0
            var several: UInt32 = 0
            for o in has.indices {
                lacks[o] |= held & ~has[o]
                if has[o] & lacks[o] != 0 { return false }
                let open = allCards & ~lacks[o]
                several |= one & open
                one |= open
            }
            if one != allCards { return false }
            for o in has.indices { has[o] |= allCards & ~lacks[o] & ~several }

            // Each hand has its size, and the envelope one of each category.
            for hand in hands where !fill(hand.owner, allCards, hand.size) { return false }
            for category in categories where !fill(envelope, category, 1) { return false }

            for clue in showed where has[clue.owner] & clue.cards == 0 {
                let open = clue.cards & ~lacks[clue.owner]
                if open == 0 { return false }
                if open & (open - 1) == 0 { has[clue.owner] |= open }
            }
            for cards in wrong where lacks[envelope] & cards == 0 {
                let open = cards & ~has[envelope]
                if open == 0 { return false }
                if open & (open - 1) == 0 { lacks[envelope] |= open }
            }

            if before.0 == has && before.1 == lacks { return true }
        }
    }

    /// Owner holds exactly `size` of these cards.
    private mutating func fill(_ owner: Int, _ cards: UInt32, _ size: Int) -> Bool {
        let holds = has[owner] & cards
        let open = cards & ~lacks[owner]
        if holds.nonzeroBitCount > size || open.nonzeroBitCount < size { return false }
        if holds.nonzeroBitCount == size {
            lacks[owner] |= cards & ~holds
        } else if open.nonzeroBitCount == size {
            has[owner] |= open
        }
        return true
    }

    /// A complete deal that fits everything marked so far, if there is one.
    mutating func findDeal(steps: inout Int) -> Search {
        steps -= 1
        if steps < 0 { return .gaveUp }
        if !propagate() { return .none }

        // Decide the tightest clue next: a turn whose shown card is still
        // open, or once there are none, the card with the fewest possible
        // owners. Turns first matters: several turns together can fill a
        // hand, and trying cards one by one would take ages to notice.
        var options: [(owner: Int, card: UInt32)] = []
        for clue in showed where has[clue.owner] & clue.cards == 0 {
            let open = clue.cards & ~lacks[clue.owner]
            if options.isEmpty || open.nonzeroBitCount < options.count {
                options = Self.bits(open).map { (clue.owner, $0) }
            }
        }
        if options.isEmpty {
            let held = has.reduce(0, |)
            for card in Self.bits(allCards & ~held) {
                let open = lacks.indices.filter { lacks[$0] & card == 0 }
                if options.isEmpty || open.count < options.count { options = open.map { ($0, card) } }
            }
        }
        if options.isEmpty { return .found(has) }
        for option in options {
            var trial = self
            trial.has[option.owner] |= option.card
            let result = trial.findDeal(steps: &steps)
            if case .none = result { continue }
            return result
        }
        return .none
    }

    private static func bits(_ mask: UInt32) -> [UInt32] {
        var left = mask
        var result: [UInt32] = []
        while left != 0 {
            let bit = left & (~left + 1)
            result.append(bit)
            left &= left - 1
        }
        return result
    }
}
