import SwiftUI

/// The title screen: the name, Continue, New Game, help, and a cog for
/// settings.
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
                        .frame(height: sizeClass == .regular ? proxy.size.height / 2 : 220)
                }
            }
        }
        .background { backdrop }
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
        VStack(spacing: 22) {
            LogoMark()
                .frame(width: 112, height: 112)
                .shadow(color: Theme.accent.opacity(0.35), radius: 24, y: 12)
                .scaleEffect(arrived ? 1 : 0.86)
                .accessibilityHidden(true)
            Text("Clue Sheet")
                .font(.system(size: 42, weight: .bold, design: .rounded))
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
                        Text("Continue").font(.title3.weight(.semibold))
                        Text("\(game.edition.name), \(game.players.count) players")
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.glassProminent)
                Button(action: startNew) { newGameLabel }
                    .buttonStyle(.glass)
            } else {
                Button(action: startNew) { newGameLabel.foregroundStyle(Theme.onAccent) }
                    .buttonStyle(.glassProminent)
            }
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .frame(maxWidth: 320)
        .opacity(arrived ? 1 : 0)
    }

    private var newGameLabel: some View {
        Text("New Game")
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 36)
    }

    private var backdrop: some View {
        LinearGradient(colors: [Theme.accent.opacity(0.16), Theme.accent.opacity(0.02)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .background(Theme.background)
            .ignoresSafeArea()
    }
}

/// The app's mark: a magnifying glass that has found the answer. The app
/// icon is the same drawing.
struct LogoMark: View {
    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height)
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            let tile = Path(roundedRect: CGRect(x: 0, y: 0, width: s, height: s),
                            cornerRadius: s * 0.24, style: .continuous)
            context.fill(tile, with: .linearGradient(
                Gradient(colors: [Color(red: 0.47, green: 0.44, blue: 0.98), Color(red: 0.25, green: 0.20, blue: 0.78)]),
                startPoint: p(0.1, 0), endPoint: p(0.9, 1)))
            var handle = Path()
            handle.move(to: p(0.625, 0.625))
            handle.addLine(to: p(0.775, 0.775))
            context.stroke(handle, with: .color(.white), style: StrokeStyle(lineWidth: s * 0.095, lineCap: .round))
            let lens = Path(ellipseIn: CGRect(x: 0.2 * s, y: 0.2 * s, width: 0.48 * s, height: 0.48 * s))
            context.stroke(lens, with: .color(.white), lineWidth: s * 0.065)
            var check = Path()
            check.move(to: p(0.345, 0.445))
            check.addLine(to: p(0.415, 0.515))
            check.addLine(to: p(0.54, 0.375))
            context.stroke(check, with: .color(.white),
                           style: StrokeStyle(lineWidth: s * 0.06, lineCap: .round, lineJoin: .round))
        }
    }
}
