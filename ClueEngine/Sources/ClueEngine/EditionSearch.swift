import Foundation

/// Finding a version by its name, or by a card it has.
public struct EditionMatch: Sendable, Hashable, Identifiable {
    public let edition: Edition
    /// The card that was found, when the name alone didn't match.
    public let card: String?

    public var id: String { edition.id }
}

extension Edition {
    /// The versions that fit what's typed, names first: those that start with
    /// it, then any other name, then versions with a card called that. Capital
    /// letters, accents and punctuation don't matter, and neither does the
    /// order of the words. Each only has to start a word, so "star" doesn't
    /// find Mustard. With nothing typed, that's all of them.
    public static func search(_ typed: String, in editions: [Edition]) -> [EditionMatch] {
        let words = Self.words(in: typed)
        guard !words.isEmpty else { return editions.map { EditionMatch(edition: $0, card: nil) } }

        var first: [EditionMatch] = [], names: [EditionMatch] = [], cards: [EditionMatch] = []
        for edition in editions {
            let name = Self.words(in: edition.name)
            let left = words.filter { !starts($0, aWordIn: edition.name) }
            if left.isEmpty {
                let match = EditionMatch(edition: edition, card: nil)
                if name.joined(separator: " ").hasPrefix(words.joined(separator: " ")) { first.append(match) } else { names.append(match) }
            } else if left.contains(where: { $0.count > 1 }), let card = edition.cards.map(\.name).first(where: { card in
                left.allSatisfy { starts($0, aWordIn: card) }
            }) {
                cards.append(EditionMatch(edition: edition, card: card))
            }
        }
        return first + names + cards
    }

    /// "x-wing" is two words, but "xwing" finds it too.
    private static func starts(_ typed: String, aWordIn text: String) -> Bool {
        (words(in: text) + words(in: text.filter { $0 != "-" })).contains { $0.hasPrefix(typed) }
    }

    /// Lower case, without accents or punctuation.
    private static func words(in text: String) -> [String] {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        let kept = folded.filter { $0.isLetter || $0.isNumber || $0.isWhitespace || $0 == "-" }
        return kept.split { $0.isWhitespace || $0 == "-" }.map(String.init)
    }
}
