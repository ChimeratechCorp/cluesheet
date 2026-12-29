import Foundation

/// A deduction the solver makes, explained for the player, with a small game
/// that shows it. The picture isn't drawn by hand: the entries go through the
/// real solver, so it always shows what the app itself would show.
public struct Technique: Sendable, Identifiable, Hashable {
    public let id: String
    public let section: String
    public let title: String
    public let detail: String
    /// What to look at in the picture.
    public let caption: String
    /// An SF Symbol.
    public let icon: String
    public let game: Game
    /// The entries, in the order you'd make them, each in a few words.
    let steps: [Step]
    /// Said when what's found appears, and when what follows from it does.
    let foundText: String
    let followsText: String?
    /// The players and cards in the picture.
    public let owners: [Int]
    public let cards: [String]
    /// What the technique finds: squares, and names to circle or cross out.
    /// Left blank in the first picture and pointed out in the second.
    let found: Set<CellKey>
    let foundNames: Set<String>
    /// What follows right after. Also left blank in the first picture.
    let follows: Set<CellKey>
    let followingNames: Set<String>

    public struct Picture: Sendable, Hashable {
        public struct Row: Sendable, Hashable {
            public let card: Card
            /// The card as the answer: `has` is circled, `lacks` crossed out.
            public let name: Mark
            public let isNameFound: Bool
            public let squares: [Square]
        }

        public struct Square: Sendable, Hashable {
            public let owner: Int
            public let mark: Mark
            public let turns: [Turn]
            public let isLikely: Bool
            public let isFound: Bool
        }

        public struct Turn: Sendable, Hashable {
            public let number: Int
            public let isFaded: Bool
        }

        public let rows: [Row]
        /// Cards known for each player in `owners`.
        public let known: [Int]
    }

    struct Step: Sendable, Hashable {
        let text: String
        let events: [Event]

        init(_ text: String, _ events: [Event]) {
            self.text = text
            self.events = events
        }
    }

    /// One moment of the example.
    public struct Frame: Sendable, Hashable {
        public let text: String
        public let picture: Picture
    }

    /// How much of the technique's result to show.
    private enum Reveal: Int {
        case nothing, found, everything
    }

    /// The sheet before the technique is used, and after.
    public func pictures() -> (before: Picture, after: Picture) {
        let solved = solve(game)
        return (picture(solved, .nothing), picture(solved, .everything))
    }

    /// The example from the start: the entries one at a time, then what the
    /// technique finds, then what follows from that. The first frame is the
    /// sheet before any entries and has no words.
    public func frames() -> [Frame] {
        var game = self.game
        game.events.removeLast(steps.reduce(0) { $0 + $1.events.count })
        var frames = [Frame(text: "", picture: picture(solve(game), .nothing))]
        for step in steps {
            game.events += step.events
            frames.append(Frame(text: step.text, picture: picture(solve(game), .nothing)))
        }
        let solved = solve(game)
        frames.append(Frame(text: foundText, picture: picture(solved, .found)))
        if let followsText { frames.append(Frame(text: followsText, picture: picture(solved, .everything))) }
        return frames
    }

    /// The words of each frame, ready without solving anything.
    public var frameTexts: [String] {
        [""] + steps.map(\.text) + [foundText] + (followsText.map { [$0] } ?? [])
    }

    /// The ones that take several turns or clues to follow, so Help plays
    /// them. The rest are clear from a before and after.
    public var isBestInMotion: Bool {
        ["separateTurns", "twoOut", "twoThree", "overlap", "twoByTwo", "reflection",
         "nobodyAnswers", "bothWays", "wrongAccusation"].contains(id)
    }

    /// Everything the app would show for a game.
    private struct Solved {
        let sheet: Sheet
        let likely: [CellKey: String]
        let covered: [CellKey: [UUID: Cover]]
        let numbers: [CellKey: [PencilMark]]
    }

    private func solve(_ game: Game) -> Solved {
        let sheet = Solver.solve(game)
        let likely = Advisor.advise(game, sheet: sheet).likely
        return Solved(sheet: sheet, likely: likely,
                      covered: game.coveredNumbers(sheet: sheet).filter { likely[$0.key] == nil },
                      numbers: game.pencilMarks())
    }

    private func picture(_ solved: Solved, _ reveal: Reveal) -> Picture {
        let sheet = solved.sheet
        func isBlank(_ key: CellKey) -> Bool {
            (reveal == .nothing && found.contains(key)) || (reveal != .everything && follows.contains(key))
        }
        func isNameBlank(_ card: String) -> Bool {
            (reveal == .nothing && foundNames.contains(card)) || (reveal != .everything && followingNames.contains(card))
        }
        let rows = game.edition.cards.filter { cards.contains($0.name) }.map { card in
            Picture.Row(
                card: card,
                name: isNameBlank(card.name) ? .unknown : sheet.mark(card: card.name, owner: sheet.envelope),
                isNameFound: reveal != .nothing && foundNames.contains(card.name),
                squares: owners.map { square(card.name, $0, solved, isBlank: isBlank(CellKey(card: card.name, owner: $0)),
                                             isRevealed: reveal != .nothing) })
        }
        let known = owners.map { owner in
            game.edition.cards.filter {
                sheet.mark(card: $0.name, owner: owner) == .has && !isBlank(CellKey(card: $0.name, owner: owner))
            }.count
        }
        return Picture(rows: rows, known: known)
    }

    private func square(_ card: String, _ owner: Int, _ solved: Solved, isBlank: Bool, isRevealed: Bool) -> Picture.Square {
        let key = CellKey(card: card, owner: owner)
        return Picture.Square(
            owner: owner,
            mark: isBlank ? .unknown : solved.sheet.mark(card: card, owner: owner),
            turns: (solved.numbers[key] ?? []).map {
                Picture.Turn(number: $0.turn, isFaded: !isBlank && solved.covered[key]?[$0.suggestion] != nil)
            },
            isLikely: !isBlank && solved.likely[key] != nil,
            isFound: isRevealed && found.contains(key))
    }

    init(_ id: String, in section: String, icon: String, _ title: String, _ detail: String, caption: String,
         players: Players, steps: [Step], finding foundText: String? = nil,
         then followsText: String? = nil, owners: [Int], cards: [String],
         found: [CellKey] = [], foundNames: Set<String> = [],
         follows: [CellKey] = [], followingNames: Set<String> = []) {
        self.id = id
        self.section = section
        self.icon = icon
        self.title = title
        self.detail = detail
        self.caption = caption
        self.steps = steps
        self.foundText = foundText ?? caption
        self.followsText = followsText
        self.owners = owners
        self.cards = cards
        self.found = Set(found)
        self.foundNames = foundNames
        self.follows = Set(follows)
        self.followingNames = followingNames
        var game = Game(edition: .classic, players: players.hands.enumerated().map {
            Player(name: $0.offset == 0 ? "Me" : "Player \($0.offset + 1)", handSize: $0.element)
        }, me: 0, myCards: players.mine)
        game.events += steps.flatMap(\.events)
        self.game = game
    }

    enum Players {
        case four, six

        var hands: [Int] { self == .four ? [5, 5, 4, 4] : [3, 3, 3, 3, 3, 3] }
        var mine: [String] {
            ["Miss Scarlet", "Knife", "Kitchen"] + (self == .four ? ["Ballroom", "Lounge"] : [])
        }
    }
}

private func has(_ player: Int, _ cards: String...) -> [Event] {
    cards.map { .hasCard(player: player, card: $0) }
}

private func lacks(_ player: Int, _ cards: String...) -> [Event] {
    cards.map { .lacksCard(player: player, card: $0) }
}

/// Someone asked about three cards, and `shower` showed one, or nobody did.
private func turn(_ asker: Int, _ cards: String..., shownBy shower: Int?) -> [Event] {
    [.suggestion(Suggestion(suggester: asker, cards: cards, shower: shower))]
}

private func accused(_ player: Int, _ cards: String...) -> [Event] {
    [.wrongAccusation(player: player, cards: cards)]
}

/// Squares for some cards and players.
private func squares(_ cards: String..., of owners: Int...) -> [CellKey] {
    cards.flatMap { card in owners.map { CellKey(card: card, owner: $0) } }
}

extension Technique {
    /// Everything Solver.swift and Advisor.swift do, in the order Help shows it.
    public static let all: [Technique] = [
        Technique("fullHand", in: "Count the hand", icon: "person.fill.checkmark",
                  "Close out a full hand",
                  "If a player holds 3 cards and you know all 3, every other square in their column is an X.",
                  caption: "All 3 of Player 2's cards are known, so the rest of the column fills with X's.",
                  players: .six, steps: [
                      Step("Player 2 has Mrs. White.", has(1, "Mrs. White")),
                      Step("They have the Rope.", has(1, "Rope")),
                      Step("And the Hall. That's all 3 of their cards.", has(1, "Hall")),
                  ],
                  owners: [1, 2, 3], cards: ["Mrs. White", "Mrs. Peacock", "Rope", "Wrench", "Hall", "Study"],
                  found: squares("Mrs. Peacock", "Wrench", "Study", of: 1)),
        Technique("lastOpenSquares", in: "Count the hand", icon: "square.grid.3x1.below.line.grid.1x2",
                  "Fill the last open squares",
                  "If a player holds 3 cards and only 3 squares in their column aren't X'd, they have all 3.",
                  caption: "Player 2 holds 3 cards, and only 3 squares are left.",
                  players: .six, steps: [
                      Step("Of the suspects, Player 2 can only have White.", lacks(1, "Col. Mustard", "Mr. Green", "Mrs. Peacock", "Prof. Plum")),
                      Step("Of the weapons, only the Rope.", lacks(1, "Candlestick", "Lead Pipe", "Revolver", "Wrench")),
                      Step("And of the rooms, only the Hall.", lacks(1, "Ballroom", "Billiard Room", "Conservatory", "Dining Room", "Library", "Lounge", "Study")),
                  ],
                  then: "So nobody else has them, and none of them is the answer.",
                  owners: [1, 2, 3], cards: ["Mrs. White", "Mrs. Peacock", "Rope", "Wrench", "Hall", "Study"],
                  found: squares("Mrs. White", "Rope", "Hall", of: 1),
                  follows: squares("Mrs. White", "Rope", "Hall", of: 2, 3),
                  followingNames: ["Mrs. White", "Rope", "Hall"]),
        Technique("separateTurns", in: "Count the hand", icon: "rectangle.split.3x1.fill",
                  "Use up the hand with separate turns",
                  "Say a player has 2 cards left to find, and they showed a card on two turns with no cards in common. If you don't already know they have any of those six, one came from each turn, and the rest of their open squares are X's.",
                  caption: "Player 2 has 2 cards left: one of the 1s and one of the 2s. The rest of their open squares are X's.",
                  players: .six, steps: [
                      Step("Player 2 has the Lounge, so they have 2 cards left to find.", has(1, "Lounge")),
                      Step("Turn 1: they show Green, Rope or Hall.", turn(5, "Mr. Green", "Rope", "Hall", shownBy: 1)),
                      Step("Turn 2: they show White, Wrench or Study.", turn(5, "Mrs. White", "Wrench", "Study", shownBy: 1)),
                  ],
                  owners: [1, 2], cards: ["Mrs. White", "Mr. Green", "Mrs. Peacock", "Lead Pipe", "Rope", "Wrench", "Hall", "Library", "Lounge", "Study"],
                  found: squares("Mrs. Peacock", "Lead Pipe", "Library", of: 1)),
        Technique("rowOut", in: "One card, one place", icon: "arrow.left.and.right",
                  "X out the row",
                  "Once you know who has a card, it's an X for everyone else, and it can't be the answer.",
                  caption: "Player 3 has the Rope, so nobody else does and its name is crossed out.",
                  players: .four, steps: [
                      Step("Player 3 has the Rope.", has(2, "Rope")),
                  ],
                  owners: [0, 1, 2, 3], cards: ["Lead Pipe", "Revolver", "Rope", "Wrench"],
                  found: squares("Rope", of: 1, 3),
                  foundNames: ["Rope"]),
        Technique("allAcross", in: "One card, one place", icon: "envelope.fill",
                  "X'd all the way across",
                  "If a card is an X in every column, nobody has it. It's the answer.",
                  caption: "Nobody has the Rope, so it's the murder weapon. The other weapons can be crossed out.",
                  players: .four, steps: [
                      Step("You don't have the Rope, and Player 2 doesn't either.", lacks(1, "Rope")),
                      Step("Player 3 doesn't have it.", lacks(2, "Rope")),
                      Step("And neither does Player 4.", lacks(3, "Rope")),
                  ],
                  finding: "The Rope is an X in every column, so it's the murder weapon.",
                  then: "So every other weapon can be crossed out.",
                  owners: [0, 1, 2, 3], cards: ["Lead Pipe", "Revolver", "Rope", "Wrench"],
                  foundNames: ["Rope"],
                  followingNames: ["Lead Pipe", "Revolver", "Wrench"]),
        Technique("lastStanding", in: "One card, one place", icon: "person.fill.questionmark",
                  "Last one standing",
                  "If every suspect but one is ruled out as the answer, the one left is the answer, even with blanks in its row. The blanks become X's. The same goes for weapons and rooms.",
                  caption: "Someone has each of the other suspects, so it was Plum and nobody holds that card.",
                  players: .four, steps: [
                      Step("Player 2 has Mustard and Peacock.", has(1, "Col. Mustard", "Mrs. Peacock")),
                      Step("Player 3 has White.", has(2, "Mrs. White")),
                      Step("Player 4 has Green.", has(3, "Mr. Green")),
                  ],
                  owners: [0, 1, 2, 3], cards: ["Miss Scarlet", "Col. Mustard", "Mrs. White", "Mr. Green", "Mrs. Peacock", "Prof. Plum"],
                  found: squares("Prof. Plum", of: 1, 2, 3),
                  foundNames: ["Prof. Plum"]),
        Technique("workBack", in: "One card, one place", icon: "arrow.uturn.down",
                  "Work back from the answer",
                  "Once you know the murder weapon, every other weapon belongs to someone. If the Rope is an X in every column but one, that's who has it.",
                  caption: "The Wrench is the answer, so someone has the Rope. Only Player 3 is left.",
                  players: .four, steps: [
                      Step("Nobody has the Wrench, so it's the answer.", lacks(1, "Wrench") + lacks(2, "Wrench") + lacks(3, "Wrench")),
                      Step("Player 2 doesn't have the Rope.", lacks(1, "Rope")),
                      Step("Neither does Player 4.", lacks(3, "Rope")),
                  ],
                  owners: [0, 1, 2, 3], cards: ["Lead Pipe", "Revolver", "Rope", "Wrench"],
                  found: squares("Rope", of: 2)),
        Technique("twoOut", in: "Narrow down what was shown", icon: "number",
                  "Two out, one left",
                  "When a player shows one of three cards and two of them turn out to be X's, they have the third. This is what the small numbers are for.",
                  caption: "Player 2 showed Plum, Rope or Hall on turn 1. Plum and Hall are X's, so it was the Rope.",
                  players: .six, steps: [
                      Step("Turn 1: Player 2 shows Plum, Rope or Hall.", turn(5, "Prof. Plum", "Rope", "Hall", shownBy: 1)),
                      Step("Later, you find out they don't have Plum.", lacks(1, "Prof. Plum")),
                      Step("They don't have the Hall either.", lacks(1, "Hall")),
                  ],
                  then: "So nobody else has it, and it isn't the answer.",
                  owners: [1, 2, 3], cards: ["Prof. Plum", "Rope", "Hall"],
                  found: squares("Rope", of: 1),
                  follows: squares("Rope", of: 2, 3),
                  followingNames: ["Rope"]),
        Technique("twoThree", in: "Narrow down what was shown", icon: "circle.lefthalf.filled",
                  "The 2-3 rule",
                  "Say a player showed one of three cards, and you also know they have one of just two of those. The second fact already explains the first turn, so its number on the third card doesn't matter anymore. Don't put an X there, because they could still have it. The Helper fades that number but never erases it.",
                  caption: "Player 3 has Plum or the Study. That explains turn 1 too, so the 1 on the Wrench fades.",
                  players: .six, steps: [
                      Step("Player 3 doesn't have the Candlestick.", lacks(2, "Candlestick")),
                      Step("Turn 1: they show Plum, Wrench or Study.", turn(1, "Prof. Plum", "Wrench", "Study", shownBy: 2)),
                      Step("Turn 2: they show Plum, Candlestick or Study. It wasn't the Candlestick, so they have Plum or the Study.", turn(5, "Prof. Plum", "Candlestick", "Study", shownBy: 2)),
                  ],
                  owners: [1, 2, 3], cards: ["Prof. Plum", "Candlestick", "Wrench", "Study"],
                  found: squares("Wrench", of: 2)),
        Technique("overlap", in: "Narrow down what was shown", icon: "circle.grid.cross.fill",
                  "Find the overlap",
                  "If a player has 1 card left to find but showed a card on two different turns, it's the card both turns share. This only works if you don't already know they have one of the cards from either turn.",
                  caption: "Player 2 has 1 card left, and it has to explain turns 1 and 2. Only Green is in both.",
                  players: .six, steps: [
                      Step("Player 2 has the Library and the Lounge, so they have 1 card left to find.", has(1, "Library", "Lounge")),
                      Step("Turn 1: they show Green, Rope or Hall.", turn(5, "Mr. Green", "Rope", "Hall", shownBy: 1)),
                      Step("Turn 2: they show Green, Wrench or Study.", turn(5, "Mr. Green", "Wrench", "Study", shownBy: 1)),
                  ],
                  then: "That's all 3 of their cards, so the rest of the column is X's. Nobody else has Green.",
                  owners: [1, 2, 3], cards: ["Mr. Green", "Rope", "Wrench", "Hall", "Library", "Lounge", "Study"],
                  found: squares("Mr. Green", of: 1),
                  follows: squares("Mr. Green", of: 2, 3) + squares("Rope", "Wrench", "Hall", "Study", of: 1),
                  followingNames: ["Mr. Green"]),
        Technique("twoByTwo", in: "Narrow down what was shown", icon: "person.2.fill",
                  "The 2x2 rule: two players, two cards",
                  "If two players each showed a card that can only be Plum or the Rope, they hold both between them. Put X's for everyone else and cross out both names, because neither is the answer. First make sure neither player could have shown the third card from their turn, and don't guess who has which. It works with three players and three cards too.",
                  caption: "Players 2 and 3 have Plum and the Rope between them, so nobody else does.",
                  players: .six, steps: [
                      Step("Players 2 and 3 don't have the Hall.", lacks(1, "Hall") + lacks(2, "Hall")),
                      Step("Turn 1: Player 2 shows Plum, Rope or Hall. It has to be Plum or the Rope.", turn(5, "Prof. Plum", "Rope", "Hall", shownBy: 1)),
                      Step("Turn 2: Player 3 shows one of the same two.", turn(1, "Prof. Plum", "Rope", "Hall", shownBy: 2)),
                  ],
                  owners: [1, 2, 3, 4], cards: ["Prof. Plum", "Rope", "Hall"],
                  found: squares("Prof. Plum", "Rope", of: 3, 4),
                  foundNames: ["Prof. Plum", "Rope"]),
        Technique("reflection", in: "Narrow down what was shown", icon: "arrow.left.arrow.right",
                  "Reflection: follow a good guess",
                  "Say you think a player probably has the Rope. If another player showed either the Rope or Plum, they probably have Plum. It's still a guess, so mark it with a ? and never an X. If the first guess turns out wrong, drop the second one too.",
                  caption: "Player 3 probably has the Rope. So on turn 3, Player 4 probably showed Plum.",
                  players: .six, steps: [
                      Step("Turn 1: Player 3 shows Green, Rope or Hall.", turn(5, "Mr. Green", "Rope", "Hall", shownBy: 2)),
                      Step("Turn 2: they show White, Rope or Study. The Rope fits both turns, so it gets a ?.", turn(4, "Mrs. White", "Rope", "Study", shownBy: 2)),
                      Step("Turn 3: Player 4 shows Plum, Rope or Library, and they don't have the Library.", lacks(3, "Library") + turn(2, "Prof. Plum", "Rope", "Library", shownBy: 3)),
                  ],
                  owners: [2, 3], cards: ["Mrs. White", "Mr. Green", "Prof. Plum", "Rope", "Hall", "Library", "Study"],
                  found: squares("Prof. Plum", of: 3)),
        Technique("nobodyAnswers", in: "Narrow down what was shown", icon: "hand.raised.fill",
                  "When nobody answers someone else",
                  "If another player asks and nobody shows a card, each of the three is either in their own hand or the answer. If you know they don't have one of them, it's the answer, unless your version sets leftover cards face down.",
                  caption: "Player 3 asked and nobody could show a card. They don't have the Rope, so it's the answer.",
                  players: .four, steps: [
                      Step("Player 3 asks about Plum, Rope and Hall. Nobody shows a card.", turn(2, "Prof. Plum", "Rope", "Hall", shownBy: nil)),
                      Step("Later, you find out Player 3 doesn't have the Rope.", lacks(2, "Rope")),
                  ],
                  owners: [0, 1, 2, 3], cards: ["Prof. Plum", "Rope", "Hall"],
                  foundNames: ["Rope"]),
        Technique("bothWays", in: "Put it all together", icon: "arrow.triangle.branch",
                  "Try it both ways",
                  "Pretend a player has the Rope and follow it through. If someone ends up with too many cards, or there's no weapon left to be the answer, they can't have it.",
                  caption: "Player 2 has 1 card left, and it has to be one of the 1s. With the Rope too, they'd hold 4 cards, so the Rope is an X.",
                  players: .six, steps: [
                      Step("Player 2 has the Library and the Lounge, so they have 1 card left to find.", has(1, "Library", "Lounge")),
                      Step("Turn 1: they show Green, Wrench or Hall.", turn(5, "Mr. Green", "Wrench", "Hall", shownBy: 1)),
                  ],
                  owners: [1, 2, 3], cards: ["Mr. Green", "Rope", "Wrench", "Hall", "Library", "Lounge"],
                  found: squares("Rope", of: 1)),
        Technique("wrongAccusation", in: "Put it all together", icon: "xmark.seal.fill",
                  "Learn from a wrong accusation",
                  "At least one of those three cards isn't the answer. If you're sure two of them are, rule out the third.",
                  caption: "Someone wrongly accused Plum, Rope and Hall. Plum and the Rope are right, so it wasn't the Hall.",
                  players: .four, steps: [
                      Step("Nobody has Plum, so it's the answer.", lacks(1, "Prof. Plum") + lacks(2, "Prof. Plum") + lacks(3, "Prof. Plum")),
                      Step("Nobody has the Rope, so it's the answer too.", lacks(1, "Rope") + lacks(2, "Rope") + lacks(3, "Rope")),
                      Step("Player 4 accuses Plum, Rope and Hall, and they're wrong.", accused(3, "Prof. Plum", "Rope", "Hall")),
                  ],
                  owners: [0, 1, 2, 3], cards: ["Prof. Plum", "Rope", "Hall", "Study"],
                  foundNames: ["Hall"]),
    ]
}
