import ClueEngine
import SwiftUI
import UIKit

@main
struct ClueSheetApp: App {
    @State private var store = GameStore()
    @State private var settings = AppSettings.shared
    @State private var versions = CustomVersions()

    init() {
        // Screen titles in the same serif as the headings.
        let size = UIFont.preferredFont(forTextStyle: .headline).pointSize
        let plain = UIFont.systemFont(ofSize: size, weight: .semibold)
        let serif = plain.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? plain
        UINavigationBar.appearance().titleTextAttributes = [.font: serif]
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(settings)
                .environment(versions)
                .onAppear { settings.applyAppearance() }
        }
    }
}

/// The screens after the title screen.
enum Route: String, Hashable {
    case versions, custom, players, hand, sheet
}

struct ContentView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(CustomVersions.self) private var versions

    /// The app opens on the title screen; everything else is a step on from it.
    @State private var path: [Route] = DemoGame.startingPath
    @State private var newGame = NewGame(name: "Me", edition: DemoGame.startingEdition)

    @State private var draft = DemoGame.startingDraft

    var body: some View {
        NavigationStack(path: $path) {
            TitleView(resume: { path = [.sheet] }, startNew: startNew)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .versions:
                        VersionsView(selected: newGame.edition) { edition in
                            newGame.choose(edition)
                            path.append(.players)
                        } customize: { edition in
                            draft = CustomDraft(editing: edition)
                            path.append(.custom)
                        }
                    case .custom:
                        CustomView(draft: draft) {
                            let edition = draft.edition
                            versions.save(edition, replacing: draft.original)
                            draft.didSave()
                            newGame.choose(edition)
                            path.append(.players)
                        } delete: {
                            if let name = draft.original { versions.delete(named: name) }
                            path.removeLast()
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
        .tint(Theme.accent)
    }

    /// The game in progress stays until the new one starts.
    private func startNew() {
        newGame = NewGame(name: settings.name, last: store.game, edition: store.game?.edition ?? .classic)
        path.append(.versions)
    }
}
