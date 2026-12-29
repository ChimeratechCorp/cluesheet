import Foundation

extension Game {
    /// The 2-3 rule. A player showed one of three cards, and another number
    /// says they have one of just two of those. The second fact is narrower
    /// and explains the first turn too, so the first turn's number says
    /// nothing about the third card and can be erased there. The card isn't
    /// ruled out: they may still have it.
    ///
    /// For each square, the turns to erase, each with the number that covers
    /// it. Numbers written by hand can cover a turn but are never erased.
    public func coveredNumbers(sheet: Sheet) -> [CellKey: [UUID: Int]] {
        guard sheet.contradiction == nil else { return [:] }
        struct Group {
            let id: UUID
            let number: Int
            let owner: Int
            let cards: Set<String>
            let isHandwritten: Bool
        }
        let turns = turnNumbers()
        let crossed = crossedOutCards()
        var groups: [Group] = []
        func add(_ id: UUID, _ number: Int, _ owner: Int, _ cards: [String], isHandwritten: Bool) {
            // Once they're known to have one of the cards, nothing is open.
            guard !cards.contains(where: { sheet.mark(card: $0, owner: owner) == .has }) else { return }
            let open = cards.filter { sheet.mark(card: $0, owner: owner) == .unknown }
            groups.append(Group(id: id, number: number, owner: owner, cards: Set(open), isHandwritten: isHandwritten))
        }
        for event in events {
            switch event {
            case .suggestion(let s):
                guard let shower = s.shower, s.shownCard == nil else { continue }
                add(s.id, turns[s.id] ?? 0, shower, s.cards.filter { crossed[s.id]?.contains($0) != true },
                    isHandwritten: false)
            case .numbered(let id, let number, let player, let cards) where cards.count > 1:
                add(id, number, player, cards, isHandwritten: true)
            default:
                break
            }
        }
        var covered: [CellKey: [UUID: Int]] = [:]
        for group in groups where !group.isHandwritten {
            // Only one other number may cover it. Going by two could erase
            // all but one of its squares, which would look like proof.
            guard let cover = groups
                .filter({ $0.owner == group.owner && !$0.cards.isEmpty && $0.cards.isStrictSubset(of: group.cards) })
                .min(by: { ($0.cards.count, $0.number) < ($1.cards.count, $1.number) }) else { continue }
            for card in group.cards.subtracting(cover.cards) {
                covered[CellKey(card: card, owner: group.owner), default: [:]][group.id] = cover.number
            }
        }
        return covered
    }
}
