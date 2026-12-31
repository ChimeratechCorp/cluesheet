import ClueEngine
import Foundation
import Observation

/// Holds the current game, keeps the deduced sheet in step with it, and
/// saves it so a game survives the app being closed.
@Observable
final class GameStore {
    var game: Game? {
        didSet {
            if game != oldValue { draft = nil }
            recompute()
            save()
        }
    }
    /// A turn being logged on the sheet, from tapping the name of whoever is
    /// asking until the third card. Kept here so it survives folding and a
    /// trip to the title screen. Any other change to the game drops it.
    var draft: TurnDraft?
    private(set) var sheet: Sheet?
    /// Tips that go with the sheet. Nil while the Helper is off.
    private(set) var advice: Advice?
    /// Numbers to fade, because something else explains the turn. Empty
    /// while the Helper is off.
    private(set) var coveredNumbers: [CellKey: [UUID: Cover]] = [:]

    /// Covered up, so nobody at the table can peek. It stays that way through
    /// folding, turning, a trip to the title screen, and the app closing.
    var isHidden = UserDefaults.standard.bool(forKey: "sheetIsHidden") {
        didSet { UserDefaults.standard.set(isHidden, forKey: "sheetIsHidden") }
    }

    /// Free-form notes for this game. Kept apart from `game` so typing
    /// doesn't re-run the solver on every keystroke.
    var notes: String = "" {
        didSet {
            if isLoaded { try? notes.write(to: notesURL, atomically: true, encoding: .utf8) }
        }
    }

    /// Card names the player has crossed out or circled by hand. Kept apart
    /// from `game` because they're the player's own notes, not evidence.
    var nameMarks: [String: NameMark] = [:] {
        didSet {
            if isLoaded, let data = try? JSONEncoder().encode(nameMarks) {
                try? data.write(to: nameMarksURL, options: .atomic)
            }
        }
    }

    /// When on, the sheet fills in everything that follows from your
    /// entries. When off, it shows only what you entered, like paper.
    var helperOn: Bool = UserDefaults.standard.object(forKey: "helperOn") == nil
        || UserDefaults.standard.bool(forKey: "helperOn") {
        didSet {
            UserDefaults.standard.set(helperOn, forKey: "helperOn")
            recompute()
        }
    }

    /// Nothing is written while the saved game is being read, so one that
    /// can't be opened is never replaced by an empty one.
    private var isLoaded = false

    private let saveURL = URL.documentsDirectory.appending(path: "game.json")
    private let notesURL = URL.documentsDirectory.appending(path: "notes.txt")
    private let nameMarksURL = URL.documentsDirectory.appending(path: "nameMarks.json")

    init() {
        if DemoGame.has(DemoGame.launchArgument) {
            if DemoGame.has(DemoGame.starWarsArgument) {
                game = DemoGame.starWarsGame
                recompute()
                return
            }
            game = DemoGame.has(DemoGame.sixPlayersArgument) ? DemoGame.sixPlayerGame : DemoGame.game
            notes = DemoGame.notes
            nameMarks = DemoGame.nameMarks
            recompute()
            return
        }
        if let data = try? Data(contentsOf: saveURL) {
            game = try? JSONDecoder().decode(Game.self, from: data)
        }
        notes = (try? String(contentsOf: notesURL, encoding: .utf8)) ?? ""
        if let data = try? Data(contentsOf: nameMarksURL) {
            nameMarks = (try? JSONDecoder().decode([String: NameMark].self, from: data)) ?? [:]
        }
        recompute()
        isLoaded = true
    }

    /// The game before each change, newest last, so a slip can be undone.
    private var past: [Game] = []
    var canUndo: Bool { draft != nil || canUndoLastEntry }
    var canUndoLastEntry: Bool { !past.isEmpty }

    /// The Undo button: drops the turn being logged, if there is one, before
    /// touching anything already saved.
    func undo() {
        if draft != nil { draft = nil } else { undoLastEntry() }
    }

    func undoLastEntry() {
        if let last = past.popLast() { game = last }
    }

    /// Every entry goes through here.
    private func change(_ edit: (inout Game) -> Void) {
        guard let old = game else { return }
        var updated = old
        edit(&updated)
        past = Array((past + [old]).suffix(50))
        game = updated
    }

    func add(_ event: Event) {
        change { $0.events.append(event) }
    }

    /// Record what the player says about one square, replacing anything they
    /// said about it before, so changing your mind isn't a contradiction.
    func setEntry(player: Int, card: String, has: Bool) {
        change { updated in
            updated.events.removeAll { event in
                switch event {
                case .hasCard(_, player, card), .lacksCard(_, player, card): return true
                default: return false
                }
            }
            updated.events.append(has ? .hasCard(player: player, card: card) : .lacksCard(player: player, card: card))
        }
    }

    func write(number: Int, player: Int, cards: [String]) {
        change { $0.write(number: number, player: player, cards: cards) }
    }

    func erase(entry: UUID, card: String) {
        change { $0.erase(entry: entry, card: card) }
    }

    func remove(_ event: Event) {
        change { $0.events.removeAll { $0.id == event.id } }
    }

    /// Replace the game in progress, its notes and its name marks.
    func start(_ newGame: Game) {
        notes = ""
        nameMarks = [:]
        isHidden = false
        past = []
        game = newGame
    }

    /// The mark a card name shows. What the sheet proves comes first: a
    /// circle once the card must be the answer (every player has an X), and
    /// a line once it can't be (someone has it). Otherwise it's whatever the
    /// player drew. With the Helper off, nothing is marked for them.
    func nameMark(for card: String) -> NameMark? {
        provenMark(for: card) ?? nameMarks[card]
    }

    /// Worked out from the sheet each time, never saved, so it goes away by
    /// itself when the entry behind it is undone.
    func provenMark(for card: String) -> NameMark? {
        guard helperOn, let sheet, sheet.contradiction == nil else { return nil }
        switch sheet.mark(card: card, owner: sheet.envelope) {
        case .has: return .circled
        case .lacks: return .crossedOut
        case .unknown: return nil
        }
    }

    /// Cross out, then circle, then clear a card name.
    func cycleMark(for card: String) {
        nameMarks[card] = NameMark.next(after: nameMarks[card])
    }

    private func recompute() {
        sheet = game.map { Solver.solve($0, deduce: helperOn) }
        if helperOn, let game, let sheet {
            let advice = Advisor.advise(game, sheet: sheet)
            self.advice = advice
            coveredNumbers = game.fadedNumbers(sheet: sheet, advice: advice)
        } else {
            advice = nil
            coveredNumbers = [:]
        }
    }

    private func save() {
        guard isLoaded else { return }
        if let game, let data = try? JSONEncoder().encode(game) {
            try? data.write(to: saveURL, options: .atomic)
        } else if game == nil {
            try? FileManager.default.removeItem(at: saveURL)
        }
    }
}
