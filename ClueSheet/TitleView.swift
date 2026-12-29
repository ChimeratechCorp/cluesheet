import ClueEngine
import SwiftUI

/// Where the app's screens lead, from the title screen on.
enum Route: Hashable {
    /// Set up a new game of the version with this name.
    case setup(String)
    case sheet
}

/// The title screen: carry on with the saved game, or pick a version of
/// Clue to start a new one. Unfolded, the title sits left of the fold and
/// the versions right of it.
struct TitleView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Binding var path: [Route]

    var body: some View {
        Group {
            if sizeClass == .regular {
                FoldSplit {
                    ScrollView {
                        hero.padding(24)
                    }
                    .defaultScrollAnchor(.center)
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(maxWidth: .infinity)
                } trailing: {
                    ScrollView {
                        versions.padding(SheetLayout.margin)
                    }
                }
            } else {
                ScrollView {
                    VStack(spacing: 28) {
                        hero
                        versions
                    }
                    .padding(SheetLayout.margin)
                }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var hero: some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Theme.accent.gradient, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text("Clue Sheet")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Text("Your detective notepad")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            if let game = store.game {
                Button {
                    path = [.sheet]
                } label: {
                    VStack(spacing: 2) {
                        Text("Continue game").font(.headline)
                        Text("\(game.edition.name), \(game.players.count) players")
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                    .frame(maxWidth: 280)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }

    private var versions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New game")
                .font(.title2.bold())
                .padding(.leading, 6)
                .accessibilityAddTraits(.isHeader)
            ForEach(Edition.all) { edition in
                Button {
                    path = [.setup(edition.name)]
                } label: {
                    row(edition)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func row(_ edition: Edition) -> some View {
        HStack(spacing: 14) {
            Image(systemName: Theme.icon(for: edition))
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Theme.tint(for: edition).gradient,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(edition.name).font(.headline)
                Text(edition.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.tertiaryText)
                .accessibilityHidden(true)
        }
        .padding(14)
        .contentShape(Rectangle())
        .cardBackground()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

extension Edition {
    /// Such as "6 planets, 6 vehicles, 9 rooms".
    var summary: String {
        ClueEngine.Category.allCases
            .map { "\(cards(in: $0).count) \(word(for: $0).many.lowercased())" }
            .joined(separator: ", ")
    }
}
