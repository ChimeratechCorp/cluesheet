import SwiftUI

/// Who made the app and why, from Settings. The words are in About.txt.
struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 6) {
                    // On the dark of the app icon: the glass is see-through.
                    LogoMark()
                        .padding(10)
                        .frame(width: 104, height: 104)
                        .background(Color("LaunchBackground"), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(.bottom, 8)
                        .accessibilityHidden(true)
                    Text("Clue Sheet")
                        .font(.system(.title, design: .serif, weight: .bold))
                        .foregroundStyle(Theme.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Text("Version \(Feedback.appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                if let story = Self.story {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Why I made this")
                            .font(Theme.heading(.headline))
                            .accessibilityAddTraits(.isHeader)
                        Text(story)
                            .font(.system(.body, design: .serif))
                            .lineSpacing(4)
                    }
                    .foregroundStyle(Theme.primaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .cardBackground()
                }
                Text("An unofficial companion for the board game. Not made or endorsed by the makers of Clue, Cluedo or any version listed.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: 480)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .cleanTop()
        .noirTitle("About")
    }

    /// Nil until About.txt says something: it starts as a note in brackets.
    private static let story: String? = {
        guard let url = Bundle.main.url(forResource: "About", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty || words.hasPrefix("[") ? nil : words
    }()
}
