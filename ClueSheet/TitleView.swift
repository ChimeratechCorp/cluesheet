import SwiftUI

/// The title screen: the name, Continue, New Game, About, help, and a cog
/// for settings.
/// Unfolded, nothing sits on the fold: the name goes on one side and the
/// buttons on the other.
struct TitleView: View {
    let resume: () -> Void
    let startNew: () -> Void

    @Environment(GameStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showingSettings = DemoGame.screen == "settings"
    @State private var showingHelp = DemoGame.screen == "help"
    @State private var showingAbout = DemoGame.screen == "about"
    @State private var arrived = false

    var body: some View {
        GeometryReader { proxy in
            let isWide = proxy.size.width > proxy.size.height
            if sizeClass == .regular && isWide {
                FoldSplit(showsDivider: false) {
                    centered { name }
                } trailing: {
                    centered { buttons }
                }
            } else if typeSize.isAccessibilitySize {
                // The largest text needs more room than there is.
                ScrollView {
                    VStack(spacing: 32) {
                        name
                        buttons
                    }
                    .padding(28)
                    .frame(maxWidth: .infinity)
                }
            } else if isWide {
                // Folded and on its side: too short to stack.
                HStack(spacing: 0) {
                    centered { name }
                    centered { buttons }
                }
            } else {
                // Upright. Unfolded, the fold runs across the middle.
                VStack(spacing: 0) {
                    centered { name }
                    centered { buttons }
                        .frame(height: sizeClass == .regular ? proxy.size.height / 2 : 264)
                }
            }
        }
        .background { BlindsBackdrop().ignoresSafeArea() }
        // Always night here, whatever the rest of the app is set to.
        .toolbarColorScheme(.dark, for: .navigationBar)
        .environment(\.colorScheme, .dark)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Help and tips", systemImage: "questionmark") { showingHelp = true }
                Button("Settings", systemImage: "gearshape") { showingSettings = true }
            }
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack { SettingsView() }
        }
        .sheet(isPresented: $showingHelp) {
            NavigationStack { HelpView() }
        }
        .sheet(isPresented: $showingAbout) {
            NavigationStack {
                AboutView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            ConfirmButton("Done") { showingAbout = false }
                        }
                    }
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.2)) { arrived = true }
        }
    }

    private func centered(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var name: some View {
        VStack(spacing: 14) {
            LogoMark()
                .frame(width: 150, height: 150)
                .shadow(color: .black.opacity(0.6), radius: 18, y: 10)
                .scaleEffect(arrived ? 1 : 0.86)
                .accessibilityHidden(true)
            Text("Clue Sheet")
                .font(.system(size: 42, weight: .bold, design: .serif))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
        .opacity(arrived ? 1 : 0)
    }

    private var buttons: some View {
        VStack(spacing: 14) {
            if let game = store.game {
                Button(action: resume) {
                    VStack(spacing: 2) {
                        Text("Continue").font(Theme.heading(.title3))
                        Text("\(game.edition.name), \(game.players.count) players")
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 10)
                }
                .buttonStyle(NoirButtonStyle())
                Button(action: startNew) { newGameLabel }
                    .buttonStyle(NoirButtonStyle(isPrimary: false))
            } else {
                Button(action: startNew) { newGameLabel }
                    .buttonStyle(NoirButtonStyle())
            }
            // Quieter than the two buttons that start a game.
            Button { showingAbout = true } label: {
                Text("About")
                    .font(Theme.heading(.body))
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.horizontal, 24)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: 320)
        .opacity(arrived ? 1 : 0)
    }

    private var newGameLabel: some View {
        Text("New Game")
            .font(Theme.heading(.title3))
    }
}

/// The app's mark: a fedora on a magnifying glass. The app icon is the same
/// drawing.
struct LogoMark: View {
    var body: some View {
        Image("Logo").resizable().scaledToFit()
    }
}
