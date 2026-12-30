import Foundation

/// What already explains a turn, so its number says nothing more.
public enum Cover: Sendable, Hashable {
    /// A narrower number in the same column.
    case number(Int)
    /// One of the turn's cards, now that the player is known to have it.
    case card(String)
}

extension Game {
    /// The 2-3 rule. A player showed one of three cards, and another number
    /// says they have one of just two of those. The second fact is narrower
    /// and explains the first turn too, so the first turn's number says
    /// nothing about the third card and can be faded there. The card isn't
    /// ruled out: they may still have it.
    ///
    /// The same goes once the player is known to have one of the three: the
    /// turn is explained, and says nothing about the other two.
    ///
    /// For each square, the turns to fade, each with what covers it. Numbers
    /// written by hand count the same as logged turns. Fading never removes one.
    public func coveredNumbers(sheet: Sheet) -> [CellKey: [UUID: Cover]] {
        guard sheet.contradiction == nil else { return [:] }
        struct Group {
            let id: UUID
            let number: Int
            let owner: Int
            let cards: Set<String>
        }
        let numbers = shownNumbers()
        let crossed = crossedOutCards()
        var groups: [Group] = []
        var covered: [CellKey: [UUID: Cover]] = [:]
        func add(_ id: UUID, _ number: Int, _ owner: Int, _ cards: [String]) {
            let open = cards.filter { sheet.mark(card: $0, owner: owner) == .unknown }
            if let known = cards.first(where: { sheet.mark(card: $0, owner: owner) == .has }) {
                for card in open {
                    covered[CellKey(card: card, owner: owner), default: [:]][id] = .card(known)
                }
                return
            }
            groups.append(Group(id: id, number: number, owner: owner, cards: Set(open)))
        }
        for event in events {
            switch event {
            case .suggestion(let s):
                guard let shower = s.shower, s.shownCard == nil else { continue }
                add(s.id, numbers[s.id] ?? 0, shower, s.cards.filter { crossed[s.id]?.contains($0) != true })
            case .numbered(let id, let number, let player, let cards) where cards.count > 1:
                add(id, number, player, cards)
            default:
                break
            }
        }
        for group in groups {
            // Only one other number may cover it. Going by two could fade
            // all but one of its squares, which would look like proof.
            guard let cover = groups
                .filter({ $0.owner == group.owner && !$0.cards.isEmpty && $0.cards.isStrictSubset(of: group.cards) })
                .min(by: { ($0.cards.count, $0.number) < ($1.cards.count, $1.number) }) else { continue }
            for card in group.cards.subtracting(cover.cards) {
                covered[CellKey(card: card, owner: group.owner), default: [:]][group.id] = .number(cover.number)
            }
        }
        return covered
    }

    /// The numbers to fade on the sheet: the covered ones, except a turn that
    /// is itself the reason for a "?" in that square.
    public func fadedNumbers(sheet: Sheet, advice: Advice) -> [CellKey: [UUID: Cover]] {
        var faded = coveredNumbers(sheet: sheet)
        for (key, turn) in advice.evidence { faded[key]?[turn] = nil }
        return faded.filter { !$0.value.isEmpty }
    }
}
