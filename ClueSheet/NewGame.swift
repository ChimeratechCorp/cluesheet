import ClueEngine
import Observation

/// A game being set up, shared by the new-game screens: pick a version,
/// then the players, then your cards.
@Observable
final class NewGame {
    private(set) var edition: Edition = .classic
    var players: [Player] = []
    /// Index of the person using the app.
    private(set) var me = 0
    private(set) var leftovers = Edition.classic.leftovers
    private(set) var hand: Set<String> = []
    private(set) var faceUp: Set<String> = []

    /// Starts with as many players as the last game, and you in the same
    /// seat. You go by `name`, the one in Settings; the others are always
    /// P2, P3 and so on until they're named.
    ///
    /// The setup screens hold on to this object, so a new game starts over
    /// in the same one. Swapping in another left them showing the old one.
    func start(name: String, last: Game? = nil, edition: Edition = .classic) {
        self.edition = edition
        leftovers = edition.leftovers
        hand = []
        me = last?.me ?? 0
        players = (0..<(last?.players.count ?? 4)).map { Player(name: Self.standIn($0), handSize: 0) }
        players[me].name = name.allSatisfy(\.isWhitespace) ? "Me" : name
        redeal()
    }

    init(name: String, edition: Edition = .classic) { start(name: name, edition: edition) }

    private static func standIn(_ index: Int) -> String { "P\(index + 1)" }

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
            while players.count < newValue {
                players.append(Player(name: Self.standIn(players.count), handSize: 0))
            }
            // You stay at the table, whoever else leaves.
            while players.count > newValue {
                let leaving = players.count - 1 == me ? me - 1 : players.count - 1
                players.remove(at: leaving)
                if leaving < me { me -= 1 }
            }
            redeal()
        }
    }

    /// Say which player you are. Your name moves along to a seat that
    /// hasn't been named yet.
    func sit(at seat: Int) {
        if players[seat].name == Self.standIn(seat) {
            players[seat].name = players[me].name
            players[me].name = Self.standIn(me)
        }
        me = seat
    }

    func handle(leftovers choice: Leftovers) {
        leftovers = choice
        redeal()
    }

    private func redeal() {
        let sizes = Game.defaultHandSizes(playerCount: players.count, edition: edition, leftovers: leftovers)
        for (i, size) in sizes.enumerated() { players[i].handSize = size }
        faceUp = []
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
    /// still room for it and it isn't in the other pile. One card of each
    /// kind is the answer, so nobody can ever see a whole kind.
    func canToggle(_ card: String, in pile: Pile) -> Bool {
        if picked(pile).contains(card) { return true }
        let seen = hand.union(faceUp)
        let kind = ClueEngine.Category.allCases.map { edition.cards(in: $0).map(\.name) }.first { $0.contains(card) } ?? []
        return picked(pile).count < size(pile) && !seen.contains(card)
            && kind.filter { seen.contains($0) }.count < kind.count - 1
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
