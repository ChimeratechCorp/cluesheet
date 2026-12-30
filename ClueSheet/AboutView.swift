import SwiftUI

/// Who made the app and why, from Settings. The words are in About.txt.
struct AboutView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if sizeClass == .regular {
                // Unfolded: the name on one side of the fold, the story on the other.
                FoldSplit(showsDivider: false) {
                    VStack(spacing: 22) {
                        name
                        disclaimer
                    }
                    .padding(28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } trailing: {
                    ScrollView {
                        why
                            .padding(.horizontal, SheetLayout.margin)
                            .padding(.vertical, 12)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .cleanTop()
                }
            } else {
                ScrollView {
                    VStack(spacing: 22) {
                        name
                        why
                        disclaimer
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
                .cleanTop()
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle("About")
    }

    private var name: some View {
        VStack(spacing: 6) {
            LogoMark()
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.bottom, 8)
                .accessibilityHidden(true)
            Text("Clue Sheet")
                .font(Theme.heading(.title))
                .foregroundStyle(Theme.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text("Version \(Feedback.appVersion)")
                .font(Theme.text(.subheadline))
                .foregroundStyle(Theme.secondaryText)
        }
    }

    @ViewBuilder
    private var why: some View {
        if let story = Self.story {
            VStack(alignment: .leading, spacing: 10) {
                Text("Why I made this")
                    .font(Theme.heading(.headline))
                    .accessibilityAddTraits(.isHeader)
                Text(story)
                    .font(Theme.text(.body))
                    .lineSpacing(4)
            }
            .foregroundStyle(Theme.primaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .cardBackground()
        }
    }

    private var disclaimer: some View {
        Text("An unofficial companion for the board game. Not made or endorsed by the makers of Clue, Cluedo or any version listed.")
            .font(Theme.text(.footnote))
            .foregroundStyle(Theme.secondaryText)
            .multilineTextAlignment(.center)
    }

    /// Nil until About.txt says something: it starts as a note in brackets.
    private static let story: String? = {
        guard let url = Bundle.main.url(forResource: "About", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty || words.hasPrefix("[") ? nil : words
    }()
}
