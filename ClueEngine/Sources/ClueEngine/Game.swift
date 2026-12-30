import Foundation

public struct Player: Sendable, Hashable, Codable, Identifiable {
    public var id: UUID
    public var name: String
    public var handSize: Int

    public init(id: UUID = UUID(), name: String, handSize: Int) {
        self.id = id
        self.name = name
        self.handSize = handSize
    }
}

/// One turn's suggestion and how the table answered it.
///
/// Players are asked in turn order, starting after the suggester, until one
/// of them shows a card. Everyone asked before that player had none of the
/// three cards, so only the shower needs to be entered.
public struct Suggestion: Sendable, Hashable, Codable, Identifiable {
    public var id: UUID
    /// Index into `Game.players`.
    public var suggester: Int
    /// Card names: one suspect, one weapon, one room.
    public var cards: [String]
    /// Who showed a card, or nil when nobody could.
    public var shower: Int?
    /// The card shown, when the person tracking saw it (they made the suggestion).
    public var shownCard: String?

    public init(id: UUID = UUID(), suggester: Int, cards: [String], shower: Int?, shownCard: String? = nil) {
        self.id = id
        self.suggester = suggester
        self.cards = cards
        self.shower = shower
        self.shownCard = shownCard
    }

    /// Players asked who could not show any of the three cards.
    public func passers(playerCount: Int) -> [Int] {
        var result: [Int] = []
        var p = (suggester + 1) % playerCount
        while p != suggester && p != shower {
            result.append(p)
            p = (p + 1) % playerCount
        }
        return result
    }
}

/// Everything entered during a game. The sheet is always recomputed from
/// this log, so deleting an event is a full undo.
public enum Event: Sendable, Hashable, Codable, Identifiable {
    /// A player is known to hold a card (dealt to you, or seen some other way).
    case hasCard(id: UUID = UUID(), player: Int, card: String)
    /// A player is known not to hold a card.
    case lacksCard(id: UUID = UUID(), player: Int, card: String)
    case suggestion(Suggestion)
    /// A player accused these three cards and was wrong, so the envelope
    /// does not hold all three of them.
    case wrongAccusation(id: UUID = UUID(), player: Int, cards: [String])
    /// A turn number crossed out of a square: on that turn, the player who
    /// showed a card didn't show this one.
    case crossedOut(id: UUID = UUID(), suggestion: UUID, card: String)
    /// A number the player wrote by hand next to several cards in one
    /// player's column: that player holds at least one of them.
    case numbered(id: UUID = UUID(), number: Int, player: Int, cards: [String])

    public var id: UUID {
        switch self {
        case .hasCard(let id, _, _), .lacksCard(let id, _, _), .wrongAccusation(let id, _, _),
             .crossedOut(let id, _, _), .numbered(let id, _, _, _):
            return id
        case .suggestion(let s):
            return s.id
        }
    }
}

public struct Game: Sendable, Hashable, Codable {
    public var edition: Edition
    public var players: [Player]
    /// Index of the person using the app.
    public var me: Int
    public var events: [Event]
    /// Cards put aside because they didn't divide evenly. Nil in games saved
    /// before this existed, which had none.
    var asideCount: Int?

    /// `aside` is how many cards were left over and put aside, and
    /// `asideCards` the ones you can see.
    public init(edition: Edition = .classic, players: [Player], me: Int, myCards: [String],
                aside: Int = 0, asideCards: [String] = []) {
        self.edition = edition
        self.players = players
        self.me = me
        self.events = myCards.map { .hasCard(player: me, card: $0) }
        self.asideCount = aside
        if let pile { events += asideCards.map { .hasCard(player: pile, card: $0) } }
    }

    /// How many cards were put aside rather than dealt.
    public var aside: Int { asideCount ?? 0 }
    /// Owner index of the envelope, after all players.
    public var envelope: Int { players.count }
    /// Owner index of the cards put aside, or nil when there are none.
    public var pile: Int? { aside > 0 ? players.count + 1 : nil }
    /// Everyone and everything with a column on the sheet: the players,
    /// then the cards put aside.
    public var columns: [Int] { Array(players.indices) + (pile.map { [$0] } ?? []) }

    /// A player, the envelope, or the pile, as the start of a sentence.
    public func ownerName(_ owner: Int) -> String {
        if players.indices.contains(owner) { return players[owner].name }
        return owner == envelope ? "The envelope" : "The leftover pile"
    }

    /// How many cards an owner holds.
    public func handSize(_ owner: Int) -> Int {
        if players.indices.contains(owner) { return players[owner].handSize }
        return owner == envelope ? Category.allCases.count : aside
    }

    /// Cards that don't divide evenly between `count` players.
    public static func leftoverCount(playerCount count: Int, edition: Edition) -> Int {
        count > 0 ? edition.dealtCount % count : 0
    }

    /// Hand sizes for `count` players: cards are dealt round-robin, so the
    /// first players dealt to get one extra when the deck doesn't split evenly,
    /// unless the extra cards are put aside.
    public static func defaultHandSizes(playerCount count: Int, edition: Edition = .classic,
                                        leftovers: Leftovers = .dealt) -> [Int] {
        guard count > 0 else { return [] }
        let base = edition.dealtCount / count
        let extra = leftovers == .dealt ? edition.dealtCount % count : 0
        return (0..<count).map { base + ($0 < extra ? 1 : 0) }
    }

    /// Problems that stop a game from being started, if any.
    public static func setupProblems(edition: Edition = .classic, players: [Player], me: Int, myCards: [String],
                                     leftovers: Leftovers = .dealt, asideCards: [String] = []) -> [String] {
        var problems: [String] = []
        if players.count < 2 { problems.append("Add at least two players.") }
        let aside = leftovers == .dealt ? 0 : leftoverCount(playerCount: players.count, edition: edition)
        let total = players.reduce(0) { $0 + $1.handSize } + aside
        if total != edition.dealtCount {
            problems.append("Hand sizes add up to \(total); they should add up to \(edition.dealtCount).")
        }
        if players.indices.contains(me), myCards.count != players[me].handSize {
            problems.append("Pick exactly \(players[me].handSize) cards for your hand (\(myCards.count) picked).")
        }
        if leftovers == .faceUp, asideCards.count != aside {
            problems.append("Pick the \(aside) face-up cards (\(asideCards.count) picked).")
        }
        if let both = myCards.first(where: { asideCards.contains($0) }) {
            problems.append("\(both) can't be in your hand and face up.")
        }
        if players.contains(where: { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }) {
            problems.append("Every player needs a name.")
        }
        return problems
    }
}

/// One square on the sheet.
public struct CellKey: Sendable, Hashable {
    public let card: String
    public let owner: Int

    public init(card: String, owner: Int) {
        self.card = card
        self.owner = owner
    }
}

extension Game {
    /// Where each suggestion comes in the log, counting from 1. The history
    /// and the reasons go by these; the numbers in the squares don't.
    public func turnNumbers() -> [UUID: Int] {
        var numbers: [UUID: Int] = [:]
        for case .suggestion(let s) in events { numbers[s.id] = numbers.count + 1 }
        return numbers
    }

    /// The small number for each suggestion someone showed a card for. Every
    /// player's column has its own count: a 2 is the second time that player
    /// showed a card, however many turns went by in between. Showing one to
    /// you counts too. The count carries on after any higher number written
    /// by hand in that column.
    public func shownNumbers() -> [UUID: Int] {
        var numbers: [UUID: Int] = [:]
        var highest: [Int: Int] = [:]
        for event in events {
            switch event {
            case .suggestion(let s):
                guard let shower = s.shower else { continue }
                let next = highest[shower, default: 0] + 1
                highest[shower] = next
                numbers[s.id] = next
            case .numbered(_, let number, let player, _):
                highest[player] = max(highest[player, default: 0], number)
            default:
                break
            }
        }
        return numbers
    }

    /// The next unused number in a player's column, for writing one by hand.
    public func nextNumber(for player: Int) -> Int {
        let logged = shownNumbers()
        return events.reduce(0) { highest, event in
            switch event {
            case .suggestion(let s) where s.shower == player: return max(highest, logged[s.id] ?? 0)
            case .numbered(_, let number, player, _): return max(highest, number)
            default: return highest
            }
        } + 1
    }

    /// The number to offer when writing one next to a card. Right after a
    /// number for the same player, on other kinds of card, it's that number
    /// again: people fill in a turn one square at a time, and may mark an X
    /// or a check in between.
    public func numberToOffer(player: Int, card: String) -> Int {
        func category(_ name: String) -> Category? { edition.cards.first { $0.name == name }?.category }
        let lastTurn = events.last {
            switch $0 {
            case .suggestion, .numbered: return true
            default: return false
            }
        }
        if case .numbered(_, let number, player, let cards) = lastTurn, cards.count < Category.allCases.count,
           !cards.contains(where: { category($0) == category(card) }) { return number }
        return nextNumber(for: player)
    }

    /// Write a number next to cards in a player's column. Cards given the
    /// same number for the same player join into one entry.
    public mutating func write(number: Int, player: Int, cards: [String]) {
        guard !cards.isEmpty else { return }
        for (i, event) in events.enumerated() {
            if case .numbered(let id, number, player, let existing) = event {
                let added = cards.filter { !existing.contains($0) }
                events[i] = .numbered(id: id, number: number, player: player, cards: existing + added)
                return
            }
        }
        events.append(.numbered(number: number, player: player, cards: cards))
    }

    /// Erase a handwritten number from one square.
    public mutating func erase(entry: UUID, card: String) {
        guard let i = events.firstIndex(where: { $0.id == entry }),
              case .numbered(let id, let number, let player, let cards) = events[i] else { return }
        let left = cards.filter { $0 != card }
        if left.isEmpty {
            events.remove(at: i)
        } else {
            events[i] = .numbered(id: id, number: number, player: player, cards: left)
        }
    }

    /// Cards crossed out of each suggestion's pencil marks.
    public func crossedOutCards() -> [UUID: Set<String>] {
        var result: [UUID: Set<String>] = [:]
        for event in events {
            if case .crossedOut(_, let suggestion, let card) = event { result[suggestion, default: []].insert(card) }
        }
        return result
    }

    /// The crossed-out entry for a suggestion and card, if there is one.
    public func crossOut(suggestion: UUID, card: String) -> Event? {
        events.first {
            if case .crossedOut(_, suggestion, card) = $0 { return true }
            return false
        }
    }

    /// Pencil marks, like the small numbers written on a paper sheet: for
    /// each square, which of the cards that player showed might have been this
    /// one (or, when you saw it, was this one).
    public func pencilMarks() -> [CellKey: [PencilMark]] {
        let numbers = shownNumbers()
        let crossed = crossedOutCards()
        var marks: [CellKey: [PencilMark]] = [:]
        for event in events {
            if case .numbered(let id, let number, let player, let cards) = event {
                for card in cards {
                    marks[CellKey(card: card, owner: player), default: []].append(
                        PencilMark(number: number, suggestion: id, card: card,
                                   isCrossedOut: false, isSeen: false, isHandwritten: true))
                }
                continue
            }
            guard case .suggestion(let s) = event, let shower = s.shower, let number = numbers[s.id] else { continue }
            for card in s.shownCard.map({ [$0] }) ?? s.cards {
                let mark = PencilMark(number: number, suggestion: s.id, card: card,
                                      isCrossedOut: crossed[s.id]?.contains(card) ?? false,
                                      isSeen: s.shownCard != nil, isHandwritten: false)
                marks[CellKey(card: card, owner: shower), default: []].append(mark)
            }
        }
        return marks
    }
}

/// A small number written in a square: 1 for the first card that player
/// showed, 2 for the second.
public struct PencilMark: Sendable, Hashable {
    public let number: Int
    public let suggestion: UUID
    public let card: String
    /// Crossed out by the player: this wasn't the card shown that turn.
    public let isCrossedOut: Bool
    /// You saw this card, so there's nothing to cross out.
    public let isSeen: Bool
    /// Written by the player; `suggestion` is then the entry's own id.
    public let isHandwritten: Bool
}
