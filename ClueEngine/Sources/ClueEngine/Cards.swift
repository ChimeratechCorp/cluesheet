import Foundation

/// The three kinds of card in Clue. The envelope holds exactly one of each.
/// Themed versions call them something else (Star Wars has planets and
/// vehicles), so ask the `Edition` for the words to show.
public enum Category: String, Sendable, Codable, CaseIterable, Hashable {
    case suspect, weapon, room
}

public struct Card: Sendable, Hashable, Codable, Identifiable {
    public let name: String
    public let category: Category

    public var id: String { name }

    public init(_ name: String, _ category: Category) {
        self.name = name
        self.category = category
    }
}

/// What happens to the cards left over when they don't divide evenly.
public enum Leftovers: String, Sendable, Codable, CaseIterable, Hashable {
    /// Dealt out anyway, so some players hold one card more.
    case dealt
    /// Put face up for everyone to see.
    case faceUp
    /// Put aside face down; you may get to look at them during the game.
    case faceDown
}

/// The set of cards in play. Different versions of Clue rename cards,
/// so the list is data rather than hard-coded cases.
public struct Edition: Sendable, Hashable, Codable, Identifiable {
    /// What a version calls one kind of card, such as "Planet" and "Planets".
    public struct Word: Sendable, Hashable, Codable {
        public var one: String
        public var many: String

        public init(_ one: String, _ many: String) {
            self.one = one
            self.many = many
        }
    }

    public var name: String
    public var suspects: [String]
    public var weapons: [String]
    public var rooms: [String]
    // Optional, so games saved before these existed still open.
    var words: [Word]?
    var leftoverRule: Leftovers?

    public var id: String { name }

    public init(name: String, suspects: [String], weapons: [String], rooms: [String],
                words: [Word]? = nil, leftovers: Leftovers = .dealt) {
        self.name = name
        self.suspects = suspects
        self.weapons = weapons
        self.rooms = rooms
        self.words = words
        self.leftoverRule = leftovers
    }

    /// What this version's rules do with cards that don't divide evenly.
    public var leftovers: Leftovers { leftoverRule ?? .dealt }

    public func word(for category: Category) -> Word {
        let index = Category.allCases.firstIndex(of: category)!
        if let words, words.indices.contains(index) { return words[index] }
        switch category {
        case .suspect: return Word("Suspect", "Suspects")
        case .weapon: return Word("Weapon", "Weapons")
        case .room: return Word("Room", "Rooms")
        }
    }

    public var cards: [Card] {
        suspects.map { Card($0, .suspect) } + weapons.map { Card($0, .weapon) } + rooms.map { Card($0, .room) }
    }

    public func cards(in category: Category) -> [Card] {
        cards.filter { $0.category == category }
    }

    /// Cards dealt to players: everything except the three in the envelope.
    public var dealtCount: Int { cards.count - Category.allCases.count }
}

/// The versions to choose from. The names are the ones printed on each
/// game's cards.
extension Edition {
    public static let all: [Edition] = [
        .classic, .refresh2023, .starWars, .harryPotter, .theOffice, .simpsons, .cluedo, .masterDetective,
    ]

    private static let mansion = ["Kitchen", "Ballroom", "Conservatory", "Dining Room", "Billiard Room",
                                  "Library", "Lounge", "Hall", "Study"]

    /// The classic North American set: 6 suspects, 6 weapons, 9 rooms.
    public static let classic = Edition(
        name: "Classic Clue",
        suspects: ["Miss Scarlet", "Col. Mustard", "Mrs. White", "Mr. Green", "Mrs. Peacock", "Prof. Plum"],
        weapons: ["Candlestick", "Knife", "Lead Pipe", "Revolver", "Rope", "Wrench"],
        rooms: mansion
    )

    /// The current North American game, redesigned in 2023.
    public static let refresh2023 = Edition(
        name: "Clue (2023)",
        suspects: ["Miss Scarlett", "Colonel Mustard", "Chef White", "Mayor Green", "Solicitor Peacock", "Professor Plum"],
        weapons: ["Candlestick", "Dagger", "Lead Pipe", "Revolver", "Rope", "Wrench"],
        rooms: mansion
    )

    /// The classic British set.
    public static let cluedo = Edition(
        name: "Cluedo (UK)",
        suspects: ["Miss Scarlett", "Col. Mustard", "Mrs. White", "Rev. Green", "Mrs. Peacock", "Prof. Plum"],
        weapons: ["Candlestick", "Dagger", "Lead Piping", "Revolver", "Rope", "Spanner"],
        rooms: mansion
    )

    /// Everyone gets the same number of cards; the rest go face up.
    public static let starWars = Edition(
        name: "Star Wars",
        suspects: ["Alderaan", "Bespin", "Dagobah", "Endor", "Tatooine", "Yavin 4"],
        weapons: ["Millennium Falcon", "X-Wing", "Y-Wing", "TIE Fighter", "TIE Bomber", "Escape Pod"],
        rooms: ["War Room", "Trash Compactor", "Throne Room", "Laser Control Room", "Docking Bay",
                "Red Control Room", "Overbridge", "Detention Block", "Tractor Beam Generator"],
        words: [Word("Planet", "Planets"), Word("Vehicle", "Vehicles"), Word("Room", "Rooms")],
        leftovers: .faceUp
    )

    /// Leftover cards go face down in Dumbledore's office.
    public static let harryPotter = Edition(
        name: "Harry Potter",
        suspects: ["Draco Malfoy", "Crabbe & Goyle", "Lucius Malfoy", "Dolores Umbridge",
                   "Peter Pettigrew", "Bellatrix Lestrange"],
        weapons: ["Sleeping Draught", "Vanishing Cabinet", "Portkey", "Impedimenta", "Petrificus Totalus", "Mandrake"],
        rooms: ["Great Hall", "Hospital Wing", "Room of Requirement", "Potions Classroom", "Trophy Room",
                "Divination Classroom", "Owlery", "Library", "Defense Against Dark Arts"],
        words: [Word("Suspect", "Suspects"), Word("Item", "Items"), Word("Location", "Locations")],
        leftovers: .faceDown
    )

    /// Nine weapons rather than six. Leftover cards go face down in Sales.
    public static let theOffice = Edition(
        name: "The Office",
        suspects: ["Jim Halpert", "Dwight Schrute", "Stanley Hudson", "Angela Martin", "Andy Bernard", "Pam Beesly"],
        weapons: ["Dundie Trophy", "Mr. A Knife", "World's Best Boss Mug", "Ream of Paper", "Bacon Grill",
                  "Rabid Bat", "Poisoned Pretzel", "Nunchucks", "Bike Chain"],
        rooms: ["Michael's Office", "Warehouse", "Conference Room", "Break Room", "Reception", "Annex",
                "Accounting", "Parking Lot", "Kitchen"],
        leftovers: .faceDown
    )

    /// The first printing. The 2002 one swaps Krusty and Smithers for others.
    public static let simpsons = Edition(
        name: "The Simpsons",
        suspects: ["Homer", "Marge", "Bart", "Lisa", "Krusty the Clown", "Waylon Smithers"],
        weapons: ["Necklace", "Poisoned Donut", "Extend-O-Glove", "Slingshot", "Saxophone", "Plutonium Rod"],
        rooms: ["Barney's Bowlarama", "Krustylu Studios", "Nuclear Power Plant", "Simpson House",
                "The Frying Dutchman", "Kwik-E-Mart", "Burns' Manor", "Retirement Castle", "The Android's Dungeon"]
    )

    /// The bigger game: 10 suspects, 8 weapons, 12 rooms.
    public static let masterDetective = Edition(
        name: "Master Detective",
        suspects: ["Miss Scarlet", "Col. Mustard", "Mrs. White", "Mr. Green", "Mrs. Peacock", "Prof. Plum",
                   "Miss Peach", "M. Brunette", "Sgt. Gray", "Mme. Rose"],
        weapons: ["Candlestick", "Knife", "Lead Pipe", "Revolver", "Rope", "Wrench", "Horseshoe", "Poison"],
        rooms: ["Courtyard", "Gazebo", "Drawing Room", "Dining Room", "Kitchen", "Carriage House",
                "Trophy Room", "Conservatory", "Studio", "Billiard Room", "Library", "Fountain"]
    )
}
