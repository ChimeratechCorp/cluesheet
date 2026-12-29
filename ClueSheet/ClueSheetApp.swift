import ClueEngine
import SwiftUI

@main
struct ClueSheetApp: App {
    @State private var store = GameStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .tint(Theme.accent)
        }
    }
}

struct ContentView: View {
    /// The app opens on the title screen; everything else is a step on from it.
    @State private var path: [Route] = DemoGame.startingPath

    var body: some View {
        NavigationStack(path: $path) {
            TitleView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .setup(let name):
                        SetupView(edition: Edition.all.first { $0.name == name } ?? .classic, path: $path)
                    case .sheet:
                        SheetView(path: $path)
                    }
                }
        }
    }
}
