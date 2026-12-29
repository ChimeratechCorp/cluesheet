import Foundation

/// Making a version by hand, for games the app doesn't know.
extension Edition {
    /// The fewest cards of one kind that make a game.
    public static let fewestPerKind = 3
    /// As many as Master Detective, the biggest version there is.
    public static let mostCards = 30

    /// A version from what someone typed: extra spaces go, and so do lines
    /// left blank. A word left blank keeps the usual one.
    public static func custom(name: String, words: [String], cards: [[String]]) -> Edition {
        let lists = cards.map { $0.map(tidy).filter { !$0.isEmpty } }
        let usual = Edition.classic
        let named = Category.allCases.enumerated().map { index, category in
            let word = words.indices.contains(index) ? tidy(words[index]) : ""
            return word.isEmpty ? usual.word(for: category) : Word(word, plural(of: word))
        }
        return Edition(name: tidy(name),
                       suspects: lists.first ?? [],
                       weapons: lists.count > 1 ? lists[1] : [],
                       rooms: lists.count > 2 ? lists[2] : [],
                       words: named)
    }

    /// What still has to be fixed before it can be played, or nil.
    /// `taken` holds the names of the other versions.
    public func problem(taken: [String]) -> String? {
        if name.isEmpty { return "Give this version a name" }
        if taken.contains(where: { Self.same($0, name) }) { return "\(name) is already in the list" }
        for category in Category.allCases {
            let missing = Self.fewestPerKind - cards(in: category).count
            if missing > 0 {
                let word = word(for: category)
                return "Add \(missing) more \((missing == 1 ? word.one : word.many).lowercased())"
            }
        }
        let names = cards.map(\.name)
        for (index, card) in names.enumerated() where names[..<index].contains(where: { Self.same($0, card) }) {
            return "\(card) is there twice"
        }
        if cards.count > Self.mostCards {
            return "Take out \(cards.count - Self.mostCards): \(Self.mostCards) cards is the most"
        }
        return nil
    }

    /// "Planet" to "Planets", "Hideaway" to "Hideaways", "City" to "Cities".
    static func plural(of word: String) -> String {
        let lower = word.lowercased()
        if lower.hasSuffix("y"), let before = lower.dropLast().last, !"aeiou".contains(before) {
            return String(word.dropLast()) + "ies"
        }
        if ["s", "x", "z", "ch", "sh"].contains(where: { lower.hasSuffix($0) }) { return word + "es" }
        return word + "s"
    }

    private static func tidy(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private static func same(_ a: String, _ b: String) -> Bool {
        a.compare(b, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
    }
}
