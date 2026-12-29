import SwiftUI

/// Who made the app and why, from Settings. The words are in About.txt.
struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 6) {
                    LogoMark()
                        .frame(width: 96, height: 96)
                        .accessibilityHidden(true)
                    Text("Clue Sheet")
                        .font(.system(.title, design: .serif, weight: .bold))
                        .foregroundStyle(Theme.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Text("Version \(Feedback.appVersion)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            if let story = Self.story {
                Section("Why I made this") {
                    Text(story)
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.primaryText)
                        .lineSpacing(4)
                        .padding(.vertical, 6)
                }
                .listRowBackground(Theme.card)
            }
            Section {
            } footer: {
                Text("An unofficial companion for the board game. Not made or endorsed by the makers of Clue, Cluedo or any version listed.")
            }
        }
        .noirList()
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Nil until About.txt says something: it starts as a note in brackets.
    private static let story: String? = {
        guard let url = Bundle.main.url(forResource: "About", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty || words.hasPrefix("[") ? nil : words
    }()
}
