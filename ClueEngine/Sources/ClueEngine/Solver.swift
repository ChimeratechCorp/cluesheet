import Foundation

public enum Mark: Hashable {
    case unknown, has, lacks
}

/// The deduced clue sheet: for every card and every owner (each player, then
/// the envelope), whether that owner has it, lacks it, or is still unknown.
public struct Sheet: Hashable {
    public let cards: [Card]
    public let playerCount: Int
    fileprivate var marks: [Mark]
    /// Why each square is marked, in words for the player.
    fileprivate var reasons: [String]
    /// Set when the entries can't all be true, e.g. a typo in a suggestion.
    public fileprivate(set) var contradiction: String?

    /// Owner index of the envelope (after all players).
    public var envelope: Int { playerCount }
    public var ownerCount: Int { playerCount + 1 }

    public func mark(card: String, owner: Int) -> Mark {
        guard let c = cards.firstIndex(where: { $0.name == card }) else { return .unknown }
        return marks[c * ownerCount + owner]
    }

    /// Why a square is marked, such as "Bo couldn't show it on turn 2."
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
    public static func solve(_ game: Game, deduce: Bool = true, lookahead: Bool = true) -> Sheet {
        let cards = game.edition.cards
        var sheet = Sheet(cards: cards, playerCount: game.players.count,
                          marks: Array(repeating: .unknown, count: cards.count * (game.players.count + 1)),
                          reasons: Array(repeating: "", count: cards.count * (game.players.count + 1)))
        var engine = Engine(sheet: sheet, game: game)
        do {
            try engine.applyEvents()
            if deduce {
                try engine.propagate()
                if lookahead { try engine.settleBySearch() }
            }
            sheet = engine.sheet
        } catch let error as Contradiction {
            sheet = engine.sheet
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
        var base = Engine(sheet: sheet, game: game)
        do { try base.applyEvents() } catch { return nil }
        var count = 0
        for suspect in options[0] {
            for weapon in options[1] {
                for room in options[2] {
                    var trial = base
                    do {
                        for name in [suspect, weapon, room] {
                            try trial.set(try trial.index(of: name), sheet.envelope, .has, "", why: "")
                        }
                    } catch { continue }
                    var steps = 400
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
            throw Solver.Contradiction(reason: reason)
        }
        sheet.marks[card * owners + owner] = mark
        sheet.reasons[card * owners + owner] = why
        return true
    }

    func ownerName(_ owner: Int) -> String {
        owner == sheet.envelope ? "The envelope" : game.players[owner].name
    }

    mutating func applyEvents() throws {
        let crossed = game.crossedOutCards()
        let turns = game.turnNumbers()
        for event in game.events {
            switch event {
            case .hasCard(_, let player, let card):
                let c = try index(of: card)
                try set(c, player, .has, "\(ownerName(player)) can't both have and lack \(card).",
                        why: "You entered this.")
            case .lacksCard(_, let player, let card):
                let c = try index(of: card)
                try set(c, player, .lacks, "\(ownerName(player)) can't both have and lack \(card).",
                        why: "You entered this.")
            case .suggestion(let s):
                let cs = try s.cards.map { try index(of: $0) }
                let turn = turns[s.id] ?? 0
                for p in s.passers(playerCount: game.players.count) {
                    for c in cs {
                        try set(c, p, .lacks, "\(ownerName(p)) passed on \(sheet.cards[c].name) but is marked as having it.",
                                why: "\(ownerName(p)) couldn't show it on turn \(turn).")
                    }
                }
                if let shower = s.shower {
                    if let shown = s.shownCard {
                        let c = try index(of: shown)
                        try set(c, shower, .has, "\(ownerName(shower)) showed \(shown) but is marked as lacking it.",
                                why: "\(ownerName(shower)) showed it to you on turn \(turn).")
                    } else {
                        let remaining = try s.cards.filter { !(crossed[s.id]?.contains($0) ?? false) }
                            .map { try index(of: $0) }
                        atLeastOne.append(AtLeastOne(owner: shower, cards: remaining,
                            reason: "\(ownerName(shower)) showed a card for \(s.cards.joined(separator: ", ")) but can't hold any of them.",
                            why: "\(ownerName(shower)) showed a card on turn \(turn) and can't have the others."))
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
                    why: "\(ownerName(player)) can't have the other cards you numbered \(number)."))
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
                                      why: "\(ownerName(h)) has it.") || changed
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

    /// Each player holds exactly their hand size.
    mutating func handRules() throws -> Bool {
        var changed = false
        for (p, player) in game.players.enumerated() {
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
                            why: "\(player.name): all \(player.handSize) cards are already known.")
                }
                changed = true
            } else if has + unknown.count == player.handSize {
                for c in unknown {
                    try set(c, p, .has, "\(player.name)'s hand is full.",
                            why: "\(player.name) holds \(player.handSize) cards, and everything else is ruled out.")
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
            let inCategory = (0..<cardCount).filter { sheet.cards[$0].category == category }
            let has = inCategory.filter { get($0, e) == .has }
            if has.count > 1 {
                throw Solver.Contradiction(reason: "The envelope can only hold one \(category.rawValue).")
            }
            if has.count == 1 {
                for c in inCategory where c != has[0] && get(c, e) == .unknown {
                    changed = try set(c, e, .lacks, "The envelope holds one \(category.rawValue).",
                                      why: "The answer is \(sheet.cards[has[0]].name).") || changed
                }
                continue
            }
            let open = inCategory.filter { get($0, e) != .lacks }
            if open.isEmpty {
                throw Solver.Contradiction(reason: "No \(category.rawValue) is left for the envelope.")
            }
            if open.count == 1 {
                changed = try set(open[0], e, .has, "Only one \(category.rawValue) is left.",
                                  why: "Every other \(category.rawValue) is ruled out.") || changed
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
        var canHave = Set<Int>()
        var canLack = Set<Int>()
        for c in 0..<cardCount {
            for o in 0..<owners {
                for guess in [Mark.has, .lacks] {
                    let cell = c * owners + o
                    guard get(c, o) == .unknown else { break }
                    if guess == .has ? canHave.contains(cell) : canLack.contains(cell) { continue }
                    var trial = self
                    try trial.set(c, o, guess, "", why: "")
                    var steps = 400
                    switch trial.findDeal(steps: &steps) {
                    case .found(let marks):
                        for (i, mark) in marks.enumerated() {
                            if mark == .has { canHave.insert(i) } else { canLack.insert(i) }
                        }
                    case .none:
                        try set(c, o, guess == .has ? .lacks : .has,
                                "\(ownerName(o)) and \(sheet.cards[c].name) can't be either way.",
                                why: "Putting all the clues together, no other way fits.")
                        try propagate()
                    case .gaveUp:
                        break // Too tangled to settle; leave it blank rather than guess.
                    }
                }
            }
        }
    }

    enum Search {
        case found([Mark])
        case none
        case gaveUp
    }

    /// A complete deal that fits everything marked so far, if there is one.
    mutating func findDeal(steps: inout Int) -> Search {
        steps -= 1
        if steps < 0 { return .gaveUp }
        do { try propagate() } catch { return .none }
        // Decide the tightest clue next: a turn whose shown card is still
        // open, or once there are none, the card with the fewest possible
        // owners. Turns first matters: several turns together can fill a
        // hand, and trying cards one by one would take ages to notice.
        var best: [(card: Int, owner: Int)] = []
        func consider(_ options: [(card: Int, owner: Int)]) {
            if !options.isEmpty && (best.isEmpty || options.count < best.count) { best = options }
        }
        for clause in atLeastOne where !clause.cards.contains(where: { get($0, clause.owner) == .has }) {
            consider(clause.cards.filter { get($0, clause.owner) == .unknown }.map { ($0, clause.owner) })
        }
        if best.isEmpty {
            for c in 0..<cardCount {
                consider((0..<owners).filter { get(c, $0) == .unknown }.map { (c, $0) })
            }
        }
        if best.isEmpty { return .found(sheet.marks) }
        for option in best {
            var trial = self
            do { try trial.set(option.card, option.owner, .has, "", why: "") } catch { continue }
            let result = trial.findDeal(steps: &steps)
            if case .none = result { continue }
            return result
        }
        return .none
    }
}
