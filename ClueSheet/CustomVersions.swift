import ClueEngine
import Foundation
import Observation

/// Versions the player typed in, kept on the phone.
@Observable
final class CustomVersions {
    private(set) var all: [Edition] = []

    private let url = URL.documentsDirectory.appending(path: "customVersions.json")
    /// Off when the file is there but can't be read, so it isn't replaced.
    private var canSave = true

    init() {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode([Edition].self, from: data) {
            all = saved
        } else {
            canSave = false
        }
    }

    /// Adds a version, or puts it where the one called `old` was.
    func save(_ edition: Edition, replacing old: String?) {
        if let index = all.firstIndex(where: { $0.name == old }) {
            all[index] = edition
        } else {
            all.append(edition)
        }
        write()
    }

    func delete(named name: String) {
        all.removeAll { $0.name == name }
        write()
    }

    private func write() {
        guard canSave, let data = try? JSONEncoder().encode(all) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// A version being typed in.
@Observable
final class CustomDraft {
    struct Line: Identifiable {
        let id = UUID()
        var text = ""
    }

    /// One kind of card: what it's called and the names on the cards.
    struct Group: Identifiable {
        let category: ClueEngine.Category
        var word: String
        var lines: [Line]
        var id: String { category.rawValue }
    }

    var name = ""
    var groups = CustomDraft.groups(from: nil)
    /// The saved version this changes; nil for a new one.
    private(set) var original: String?

    /// Starts over, blank or with a saved version to change. The form is
    /// already watching this draft, so it changes in place.
    func start(editing edition: Edition?) {
        name = edition?.name ?? ""
        original = edition?.name
        groups = Self.groups(from: edition)
    }

    /// Fills in another version's cards, to change only what's different.
    func copyCards(from edition: Edition) {
        groups = Self.groups(from: edition)
    }

    /// Blank lines to start with: as many as Classic Clue has cards.
    private static func groups(from edition: Edition?) -> [Group] {
        ClueEngine.Category.allCases.map { category in
            let names = edition?.cards(in: category).map(\.name)
                ?? Array(repeating: "", count: Edition.classic.cards(in: category).count)
            return Group(category: category, word: (edition ?? .classic).word(for: category).one,
                         lines: names.map { Line(text: $0) })
        }
    }

    var hasCards: Bool { groups.contains { $0.lines.contains { !$0.text.isEmpty } } }

    var edition: Edition {
        Edition.custom(name: name, words: groups.map(\.word), cards: groups.map { $0.lines.map(\.text) })
    }

    func problem(among custom: [Edition]) -> String? {
        edition.problem(taken: (Edition.all + custom).map(\.name).filter { $0 != original })
    }

    /// From here on, saving again changes the same version.
    func didSave() { original = edition.name }
}
