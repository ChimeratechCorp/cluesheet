import ClueEngine
import SwiftUI

@main
struct ClueSheetApp: App {
    @State private var store = GameStore()
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(settings)
                .tint(Theme.accent)
                .onAppear { settings.applyAppearance() }
        }
    }
}

/// The screens after the title screen.
enum Route: String, Hashable {
    case versions, players, hand, sheet
}

struct ContentView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings

    /// The app opens on the title screen; everything else is a step on from it.
    @State private var path: [Route] = DemoGame.startingPath
    @State private var newGame = NewGame(name: "Me", edition: DemoGame.startingEdition)

    var body: some View {
        NavigationStack(path: $path) {
            TitleView(resume: { path = [.sheet] }, startNew: startNew)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .versions:
                        VersionsView(selected: newGame.edition) { edition in
                            newGame.choose(edition)
                            path.append(.players)
                        }
                    case .players:
                        PlayersView(newGame: newGame) { path.append(.hand) }
                    case .hand:
                        HandView(newGame: newGame) {
                            settings.name = newGame.players[newGame.me].name
                            store.start(newGame.game)
                            path = [.sheet]
                        }
                    case .sheet:
                        SheetView(startNew: startNew)
                    }
                }
        }
    }

    /// The game in progress stays until the new one starts.
    private func startNew() {
        newGame = NewGame(name: settings.name, last: store.game, edition: store.game?.edition ?? .classic)
        path.append(.versions)
    }
}
