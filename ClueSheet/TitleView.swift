import SwiftUI

/// The title screen: the name, Continue, New Game, About, help, and a cog
/// for settings.
/// A giant fingerprint fills the dark behind them. Unfolded, nothing sits on
/// the fold: the name goes on one side and the buttons on the other.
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
            if typeSize.isAccessibilitySize && !(sizeClass == .regular && isWide) {
                // The largest text needs more room than there is.
                ScrollView {
                    VStack(alignment: .leading, spacing: 32) {
                        name(110)
                        buttons
                    }
                    .padding(28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if sizeClass == .regular && isWide {
                FoldSplit(showsDivider: false) {
                    name(150)
                        .padding(.leading, 48)
                        .padding(.bottom, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                } trailing: {
                    centered { buttons }
                }
            } else if isWide {
                // Folded and on its side: too short to stack.
                HStack(spacing: 0) {
                    name(120)
                        .padding(.leading, 32)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    centered { buttons }
                }
            } else {
                // Upright. Unfolded, the fold runs across the middle.
                let isLarge = sizeClass == .regular
                VStack(spacing: 0) {
                    name(isLarge ? 180 : 132)
                        .padding(.leading, isLarge ? 48 : 28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    centered { buttons }
                        .frame(height: isLarge ? proxy.size.height / 2 : 264)
                }
            }
        }
        .background { backdrop.ignoresSafeArea() }
        .containerBackground(Theme.night, for: .navigation)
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
            PopUp { SettingsView() }
        }
        .sheet(isPresented: $showingHelp) {
            PopUp { HelpView() }
        }
        .sheet(isPresented: $showingAbout) {
            PopUp {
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

    /// The print runs off the edges, behind the name.
    private var backdrop: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if size.width > size.height {
                FingerprintBackdrop(center: CGPoint(x: size.width * 0.242, y: size.height * 0.374),
                                    scale: size.height * 1.25 / 669)
            } else {
                FingerprintBackdrop(center: CGPoint(x: size.width * 0.6, y: size.height * 0.44),
                                    scale: size.width * 1.2 / 466)
            }
        }
    }

    /// The name, on two lines set close together.
    private func name(_ size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: -size * 0.34) {
            Text("Clue")
            Text("Sheet")
        }
        .font(Theme.title(size))
        .foregroundStyle(Theme.primaryText)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clue Sheet")
        .accessibilityAddTraits(.isHeader)
        .opacity(arrived ? 1 : 0)
        .offset(y: arrived ? 0 : 12)
    }

    private var buttons: some View {
        VStack(spacing: 14) {
            if let game = store.game {
                Button(action: resume) {
                    VStack(spacing: 2) {
                        Text("Continue").font(Theme.heading(.title3))
                        Text("\(game.edition.name), \(game.players.count) players")
                            .font(Theme.text(.subheadline))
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

/// The app's mark, a fingerprint under a brass magnifying glass. The app
/// icon is the same drawing.
struct LogoMark: View {
    var body: some View {
        Image("Logo").resizable().scaledToFit()
    }
}
