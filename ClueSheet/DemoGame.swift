import ClueEngine
import Foundation

/// A game partway through, for screenshots and trying the app out.
/// Launch with the `-demoGame` argument to load it instead of the saved game.
///
/// The hidden deal: the envelope is Col. Mustard, Wrench, Library.
/// Ann: Miss Scarlet, Knife, Ballroom, Dining Room, Hall.
/// Bo: Mrs. White, Lead Pipe, Rope, Billiard Room.
/// Cy: Mrs. Peacock, Prof. Plum, Lounge, Study.
enum DemoGame {
    static let launchArgument = "-demoGame"
    /// With `-demoGame`, seats six players, the most the game allows.
    static let sixPlayersArgument = "-sixPlayers"
    /// With `-demoGame`, opens the Log turn form straight away.
    static let logTurnArgument = "-logTurn"

    /// With `-demoGame`, shows the tips.
    static let tipsArgument = "-tips"

    /// With `-demoGame`, a Star Wars game with two cards face up.
    static let starWarsArgument = "-starWars"

    /// For screenshots: `-screen` opens versions, custom, players, hand, settings, help or about,
    /// and `-version "Star Wars"` picks the version being set up.
    static var screen: String? { UserDefaults.standard.string(forKey: "screen") }

    static var startingPath: [Route] {
        switch screen {
        case "versions": return [.versions]
        case "custom", "customFilled": return [.versions, .custom]
        case "players": return [.versions, .players]
        case "hand": return [.versions, .players, .hand]
        default: return has(launchArgument) && screen == nil ? [.sheet] : []
        }
    }

    /// Half typed in for `-screen customFilled`, blank otherwise.
    static var startingDraft: CustomDraft {
        let draft = CustomDraft()
        if screen == "customFilled" {
            draft.copyCards(from: .classic)
            draft.name = "Murder at Sea"
            draft.groups[2].word = "Deck"
        }
        return draft
    }

    static var startingEdition: Edition {
        let name = UserDefaults.standard.string(forKey: "version")
        return Edition.all.first { $0.name == name } ?? .classic
    }

    static var starWarsGame: Game {
        let players = ["Me", "Ann", "Bo", "Cy"].map { Player(name: $0, handSize: 4) }
        var game = Game(edition: .starWars, players: players, me: 0,
                        myCards: ["Bespin", "X-Wing", "Throne Room", "Tractor Beam Generator"],
                        aside: 2, asideCards: ["Endor", "Escape Pod"])
        game.events += [
            .suggestion(Suggestion(suggester: 0, cards: ["Tatooine", "TIE Fighter", "War Room"], shower: 2, shownCard: "War Room")),
            .suggestion(Suggestion(suggester: 1, cards: ["Dagobah", "Y-Wing", "Docking Bay"], shower: 3)),
            .suggestion(Suggestion(suggester: 2, cards: ["Alderaan", "TIE Bomber", "Overbridge"], shower: 1)),
        ]
        return game
    }

    static func has(_ argument: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// Six players, for checking the tightest grid.
    static var sixPlayerGame: Game {
        let names = ["Me", "Ann", "Bo", "Cy", "Dee", "Eli"]
        let players = zip(names, Game.defaultHandSizes(playerCount: 6)).map { Player(name: $0, handSize: $1) }
        var game = Game(players: players, me: 0, myCards: ["Mr. Green", "Candlestick", "Kitchen"])
        game.events += [
            .suggestion(Suggestion(suggester: 1, cards: ["Col. Mustard", "Rope", "Billiard Room"], shower: 4)),
            .suggestion(Suggestion(suggester: 2, cards: ["Mrs. Peacock", "Rope", "Billiard Room"], shower: 5)),
        ]
        return game
    }

    static var game: Game {
        let players = [
            Player(name: "Me", handSize: 5),
            Player(name: "Ann", handSize: 5),
            Player(name: "Bo", handSize: 4),
            Player(name: "Cy", handSize: 4),
        ]
        var game = Game(players: players, me: 0,
                        myCards: ["Mr. Green", "Candlestick", "Revolver", "Kitchen", "Conservatory"])
        let turns = [
            Suggestion(suggester: 0, cards: ["Miss Scarlet", "Wrench", "Ballroom"], shower: 1, shownCard: "Ballroom"),
            Suggestion(suggester: 1, cards: ["Col. Mustard", "Rope", "Library"], shower: 2),
            Suggestion(suggester: 2, cards: ["Prof. Plum", "Knife", "Lounge"], shower: 3),
            Suggestion(suggester: 3, cards: ["Mrs. White", "Wrench", "Hall"], shower: 1),
            Suggestion(suggester: 0, cards: ["Col. Mustard", "Rope", "Study"], shower: 2, shownCard: "Rope"),
            Suggestion(suggester: 1, cards: ["Mrs. Peacock", "Lead Pipe", "Library"], shower: 2),
            Suggestion(suggester: 0, cards: ["Col. Mustard", "Lead Pipe", "Library"], shower: 2, shownCard: "Lead Pipe"),
            Suggestion(suggester: 2, cards: ["Col. Mustard", "Wrench", "Dining Room"], shower: 1),
        ]
        game.events += turns.map { .suggestion($0) }
        return game
    }

    /// What the player has marked by hand so far.
    static let nameMarks: [String: NameMark] = [
        "Mr. Green": .crossedOut, "Candlestick": .crossedOut, "Revolver": .crossedOut,
        "Rope": .crossedOut, "Lead Pipe": .crossedOut, "Kitchen": .crossedOut,
        "Conservatory": .crossedOut, "Ballroom": .crossedOut,
        "Col. Mustard": .circled, "Library": .circled,
    ]

    static let notes = """
        Ann keeps asking about the Library. Does she need it too?

        Bo showed me Rope, then Lead Pipe.

        Nobody has shown Mustard yet.

        Next turn: Mustard, Wrench, Library?
        """
}
