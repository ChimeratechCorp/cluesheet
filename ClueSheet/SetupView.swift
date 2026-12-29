import ClueEngine
import SwiftUI

/// Set up a new game. The version decides every card on the page: pick
/// another and the lists change with it.
struct SetupView: View {
    @Environment(GameStore.self) private var store
    @Binding private var path: [Route]

    @State private var edition: Edition
    @State private var players: [Player]
    @State private var me = 0
    @State private var myCards: Set<String> = []
    @State private var leftovers: Leftovers
    @State private var faceUp: Set<String> = []
    @State private var confirmingReplace = false

    init(edition: Edition, path: Binding<[Route]>) {
        _path = path
        _edition = State(initialValue: edition)
        _leftovers = State(initialValue: edition.leftovers)
        _players = State(initialValue: Self.players(count: 4, edition: edition, leftovers: edition.leftovers, names: []))
    }

    private var leftoverCount: Int {
        Game.leftoverCount(playerCount: players.count, edition: edition)
    }

    /// Cards put aside rather than dealt.
    private var aside: Int { leftovers == .dealt ? 0 : leftoverCount }

    var body: some View {
        Form {
            Section {
                Picker("Version", selection: version) {
                    ForEach(Edition.all) { Text($0.name).tag($0.name) }
                }
                Stepper("\(players.count) players", value: playerCount, in: 3...6)
            } footer: {
                Text("\(edition.summary). List players in turn order, going clockwise.")
            }

            Section("Players and hand sizes") {
                ForEach($players) { $player in
                    HStack {
                        TextField("Name", text: $player.name)
                        if leftovers == .dealt {
                            Stepper("\(player.handSize) cards", value: $player.handSize, in: 0...edition.dealtCount)
                                .fixedSize()
                        } else {
                            // Everyone gets the same, so there's nothing to set.
                            Text("\(player.handSize) cards").foregroundStyle(.secondary)
                        }
                    }
                }
                Picker("I am", selection: $me) {
                    ForEach(players.indices, id: \.self) { i in
                        Text(players[i].name).tag(i)
                    }
                }
            }

            if leftoverCount > 0 {
                Section {
                    Picker("Leftover cards", selection: leftoverChoice) {
                        Text("Dealt out").tag(Leftovers.dealt)
                        Text("Face up").tag(Leftovers.faceUp)
                        Text("Face down").tag(Leftovers.faceDown)
                    }
                } footer: {
                    Text(leftoverNote)
                }
            }

            ForEach(ClueEngine.Category.allCases, id: \.self) { category in
                Section {
                    ForEach(edition.cards(in: category)) { card in
                        Toggle(card.name, isOn: binding(for: card.name, in: $myCards, not: $faceUp))
                            .tint(Theme.has)
                    }
                } header: {
                    header("My \(edition.word(for: category).many.lowercased())", category)
                }
            }

            if leftovers == .faceUp && aside > 0 {
                Section {
                    ForEach(edition.cards) { card in
                        Toggle(card.name, isOn: binding(for: card.name, in: $faceUp, not: $myCards))
                            .tint(Theme.accent)
                    }
                } header: {
                    Text("Face-up cards")
                } footer: {
                    Text("Pick the \(aside) cards everyone can see.")
                }
            }

            Section {
                ForEach(problems, id: \.self) { problem in
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                Button {
                    if store.game == nil { start() } else { confirmingReplace = true }
                } label: {
                    Label("Start game", systemImage: "magnifyingglass")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!problems.isEmpty)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .confirmationDialog("Start this game? Your saved game will be cleared.",
                                    isPresented: $confirmingReplace, titleVisibility: .visible) {
                    Button("Start game", role: .destructive) { start() }
                }
            }
        }
        .navigationTitle("New game")
    }

    private func header(_ title: String, _ category: ClueEngine.Category) -> some View {
        Label(title, systemImage: Theme.icon(for: category, in: edition))
            .foregroundStyle(Theme.tint(for: category))
    }

    private var leftoverNote: String {
        let cards = leftoverCount == 1 ? "1 card doesn't" : "\(leftoverCount) cards don't"
        switch leftovers {
        case .dealt: return "\(cards) divide evenly, so some players get one more. Set who has what above."
        case .faceUp: return "\(cards) divide evenly. Everyone can see them, so pick them below."
        case .faceDown: return "\(cards) divide evenly. They get their own column on the sheet. When you see one, tap its square there."
        }
    }

    private func start() {
        store.newGame()
        store.game = Game(edition: edition, players: players, me: me, myCards: edition.cards.map(\.name).filter(myCards.contains),
                          aside: aside, asideCards: leftovers == .faceUp ? faceUp.sorted() : [])
        path = [.sheet]
    }

    private var problems: [String] {
        Game.setupProblems(edition: edition, players: players, me: me, myCards: Array(myCards),
                           leftovers: leftovers, asideCards: aside > 0 ? Array(faceUp) : [])
    }

    /// Another version: its cards replace the ones listed, so nothing
    /// picked from the old ones may stay.
    private var version: Binding<String> {
        Binding(
            get: { edition.name },
            set: { name in
                guard name != edition.name, let picked = Edition.all.first(where: { $0.name == name }) else { return }
                edition = picked
                leftovers = picked.leftovers
                myCards = []
                redeal(count: players.count)
            }
        )
    }

    private var playerCount: Binding<Int> {
        Binding(get: { players.count }, set: { redeal(count: $0) })
    }

    private var leftoverChoice: Binding<Leftovers> {
        Binding(
            get: { leftovers },
            set: {
                leftovers = $0
                redeal(count: players.count)
            }
        )
    }

    private func redeal(count: Int) {
        players = Self.players(count: count, edition: edition, leftovers: leftovers, names: players.map(\.name))
        me = min(me, count - 1)
        faceUp = []
    }

    /// On in one set takes the card out of the other: a card can't be both
    /// in your hand and face up.
    private func binding(for card: String, in set: Binding<Set<String>>, not other: Binding<Set<String>>) -> Binding<Bool> {
        Binding(
            get: { set.wrappedValue.contains(card) },
            set: { on in
                if on {
                    set.wrappedValue.insert(card)
                    other.wrappedValue.remove(card)
                } else {
                    set.wrappedValue.remove(card)
                }
            }
        )
    }

    private static func players(count: Int, edition: Edition, leftovers: Leftovers, names: [String]) -> [Player] {
        Game.defaultHandSizes(playerCount: count, edition: edition, leftovers: leftovers).enumerated().map { i, size in
            Player(name: i < names.count ? names[i] : (i == 0 ? "Me" : "Player \(i + 1)"), handSize: size)
        }
    }
}
