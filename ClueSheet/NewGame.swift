import ClueEngine
import Observation

/// A game being set up, shared by the new-game screens: pick a version,
/// then the players, then your cards.
@Observable
final class NewGame {
    private(set) var edition: Edition
    var players: [Player]
    /// Index of the person using the app.
    var me: Int
    private(set) var leftovers: Leftovers
    private(set) var hand: Set<String> = []
    private(set) var faceUp: Set<String> = []

    /// Starts from the last game's players, since it's usually the same table.
    init(name: String, last: Game? = nil, edition: Edition = .classic) {
        let names = last?.players.map(\.name) ?? [name, "Player 2", "Player 3", "Player 4"]
        self.edition = edition
        leftovers = edition.leftovers
        me = last?.me ?? 0
        players = Self.deal(names: names, edition: edition, leftovers: edition.leftovers)
    }

    /// Another version brings its own cards, so nothing picked from the old
    /// ones may stay.
    func choose(_ picked: Edition) {
        guard picked != edition else { return }
        edition = picked
        leftovers = picked.leftovers
        hand = []
        redeal()
    }

    var playerCount: Int {
        get { players.count }
        set {
            var names = Array(players.map(\.name).prefix(newValue))
            while names.count < newValue { names.append("Player \(names.count + 1)") }
            players = names.map { Player(name: $0, handSize: 0) }
            me = min(me, newValue - 1)
            redeal()
        }
    }

    func handle(leftovers choice: Leftovers) {
        leftovers = choice
        redeal()
    }

    private func redeal() {
        players = Self.deal(names: players.map(\.name), edition: edition, leftovers: leftovers)
        faceUp = []
    }

    private static func deal(names: [String], edition: Edition, leftovers: Leftovers) -> [Player] {
        zip(names, Game.defaultHandSizes(playerCount: names.count, edition: edition, leftovers: leftovers))
            .map { Player(name: $0, handSize: $1) }
    }

    /// Cards that don't divide evenly.
    var leftoverCount: Int { Game.leftoverCount(playerCount: players.count, edition: edition) }
    /// Cards put aside rather than dealt.
    var aside: Int { leftovers == .dealt ? 0 : leftoverCount }
    var handSize: Int { players[me].handSize }
    /// How many face-up cards there are to pick.
    var faceUpCount: Int { leftovers == .faceUp ? aside : 0 }

    enum Pile: Hashable {
        case hand, faceUp
    }

    func picked(_ pile: Pile) -> Set<String> { pile == .hand ? hand : faceUp }
    func size(_ pile: Pile) -> Int { pile == .hand ? handSize : faceUpCount }

    /// Whether tapping a card would do anything: it can come off, or there's
    /// still room for it and it isn't in the other pile.
    func canToggle(_ card: String, in pile: Pile) -> Bool {
        if picked(pile).contains(card) { return true }
        let other: Pile = pile == .hand ? .faceUp : .hand
        return picked(pile).count < size(pile) && !picked(other).contains(card)
    }

    func toggle(_ card: String, in pile: Pile) {
        guard canToggle(card, in: pile) else { return }
        switch pile {
        case .hand: hand.formSymmetricDifference([card])
        case .faceUp: faceUp.formSymmetricDifference([card])
        }
    }

    /// Problems with the players, before any cards are picked.
    var playerProblems: [String] {
        var problems: [String] = []
        if players.contains(where: { $0.name.allSatisfy(\.isWhitespace) }) {
            problems.append("Every player needs a name.")
        }
        let total = players.reduce(0) { $0 + $1.handSize }
        let wanted = edition.dealtCount - aside
        if total != wanted {
            problems.append("Hands add up to \(total) cards. They should add up to \(wanted).")
        }
        return problems
    }

    /// What's still missing before the game can start, or nil when it's ready.
    var nextStep: String? {
        if let problem = playerProblems.first { return problem }
        if hand.count != handSize { return Self.pick(handSize - hand.count, "card") }
        if faceUp.count != faceUpCount { return Self.pick(faceUpCount - faceUp.count, "face-up card") }
        return nil
    }

    private static func pick(_ count: Int, _ what: String) -> String {
        if count < 0 { return "Take out \(-count) \(what)\(count == -1 ? "" : "s")" }
        return "Pick \(count) more \(what)\(count == 1 ? "" : "s")"
    }

    var game: Game {
        Game(edition: edition, players: players, me: me,
             myCards: edition.cards.map(\.name).filter { hand.contains($0) },
             aside: aside, asideCards: faceUp.sorted())
    }
}
