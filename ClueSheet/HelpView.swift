import ClueEngine
import SwiftUI

/// Help, from the title screen or the game's ⋯ menu, from the basics up: how
/// the sheet works, tips on taking notes and playing, then the deductions
/// that solve it.
struct HelpView: View {
    private enum Page: String, CaseIterable {
        case sheet = "The Sheet", tips = "Tips", advanced = "Advanced"
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page = Page.sheet

    var body: some View {
        VStack(spacing: 0) {
            Picker("Help", selection: $page) {
                ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, SheetLayout.margin)
            .padding(.vertical, 8)
            Group {
                if sizeClass == .regular {
                    // Unfolded, it fills the screen: half on each side of the fold.
                    FoldSplit(showsDivider: false) {
                        NoirForm { first }
                    } trailing: {
                        NoirForm { second }
                    }
                } else {
                    NoirForm {
                        first
                        second
                    }
                }
            }
            // A new page, so it starts at the top.
            .id(page)
        }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle("Help")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                ConfirmButton("Done") { dismiss() }
            }
        }
    }

    /// The first half of the page, and the left side when unfolded.
    @ViewBuilder
    private var first: some View {
        switch page {
        case .sheet: basics
        case .tips: noteTaking
        case .advanced: techniques(Self.techniqueHalves.first, isLast: false)
        }
    }

    @ViewBuilder
    private var second: some View {
        switch page {
        case .sheet: extras
        case .tips: playing
        case .advanced: techniques(Self.techniqueHalves.second, isLast: true)
        }
    }

    /// The sections, split where the two halves are closest in length.
    private static let techniqueHalves: (first: [String], second: [String]) = {
        let sections = Technique.all.reduce(into: [String]()) { if $0.last != $1.section { $0.append($1.section) } }
        func count(_ names: some Sequence<String>) -> Int {
            names.reduce(0) { total, name in total + Technique.all.count { $0.section == name } }
        }
        let split = sections.indices.dropFirst().min {
            abs(count(sections[..<$0]) - count(sections[$0...])) < abs(count(sections[..<$1]) - count(sections[$1...]))
        } ?? sections.endIndex
        return (Array(sections[..<split]), Array(sections[split...]))
    }()

    /// What the solver does, in words and pictures.
    private func techniques(_ sections: [String], isLast: Bool) -> some View {
        ForEach(sections, id: \.self) { name in
            Section {
                ForEach(Technique.all.filter { $0.section == name }) { TechniqueRow(technique: $0) }
            } header: {
                Text(name)
            } footer: {
                if isLast && name == sections.last {
                    Text("These all work on a paper sheet too. The Helper does them for you; turn it off in Settings to work them out yourself.")
                }
            }
        }
    }

    /// Filling in the sheet, and reading it.
    @ViewBuilder
    private var basics: some View {
        Section("Fill it in") {
            row("plus", Theme.accent, "Log each turn",
                "Tap +, then pick who asked, the three cards and who showed one. The rest is worked out for you.")
            row("hand.tap.fill", Theme.accent, "Or log it on the sheet",
                "Tap the name of whoever is asking. Then tap the three cards in the column of whoever showed one. Everyone in between gets X's. If nobody showed one, use + instead.")
            row("square.grid.3x3.fill", Theme.accent, "Tap any square",
                "Say they have the card or don't, or write a small number. Tap it again to change it, or to see why it's marked.")
            row("scribble", Theme.primaryText, "Tap a card name",
                "Mark it up yourself: once crosses it out, twice circles it, a third time clears it.")
        }
        Section("What the marks mean") {
            row("checkmark.square.fill", Theme.has, "They have it",
                "A solid brass check means that player holds the card.")
            row("xmark", Theme.secondaryText, "They don't",
                "An X means that player can't have it.")
            row("questionmark", Theme.likely, "They probably do",
                "An orange ? is a good guess, not proof.")
            row("number", Theme.accent, "Small numbers",
                "Each player's column has its own count: 1 for the first card they showed, 2 for the second. The card is one of the squares with that number.")
            row("circle", Theme.accent, "Circled and crossed out names",
                "When the Helper circles a name, it's the answer. When it crosses one out, it can't be. Tap the name to see why.")
            row("person.fill", Theme.accent, "The count under a player",
                "2/3 means you know two of their three cards.")
        }
    }

    /// The buttons around it.
    @ViewBuilder
    private var extras: some View {
        Section("Handy during a game") {
            row("note.text", Theme.accent, "Notes",
                "A blank page for hunches. Unfolded, Notes, History and Tips all sit beside the sheet.")
            row("lightbulb.fill", Theme.likely, "Tips",
                "What to ask next, and why. When the phone is folded, it's in the ⋯ menu. It needs the Helper on.")
            row("clock", Theme.accent, "History",
                "Everything you've entered, newest first. Swipe left on a mistake to delete it.")
            row("arrow.uturn.backward", Theme.accent, "Undo",
                "The curved arrow takes back your last entry.")
            row("xmark.seal.fill", Theme.accent, "Someone guessed wrong?",
                "Tap +, then Wrong accusation. It helps narrow down the answer.")
            row("eye.slash", Theme.accent, "Hide the sheet",
                "Tap the eye to cover everything when someone leans over. Tap anywhere to bring it back.")
            row("wand.and.stars", Theme.accent, "The Helper",
                "It fills in whatever your entries prove. Turn it off in the ⋯ menu to work it all out yourself.")
        }
    }

    /// Tips on taking notes.
    @ViewBuilder
    private var noteTaking: some View {
        Section("Take better notes") {
            row("ear.fill", Theme.accent, "Write down every turn",
                "Log other players' turns too. Who showed a card, and who couldn't, solves more squares than your own turns do.")
            row("hand.raised.fill", Theme.accent, "Watch who passes",
                "A player who can't show a card has none of the three. That's three X's at once.")
            row("number", Theme.accent, "Chase the small numbers",
                "One of the squares with the same number in a player's column is a card they showed. Rule out the others and you have it.")
            row("rectangle.on.rectangle", Theme.accent, "Remember what you've shown",
                "When you show a card, write in Notes which one and who saw it. If they ask about it again, show them the same one.")
            row("note.text", Theme.accent, "Keep hunches in Notes",
                "A player who keeps naming a card is either hunting for it or holding it. Write it down, and keep the sheet for what you know.")
            row("checkmark.circle", Theme.accent, "Fix slips right away",
                "If the sheet warns that something doesn't add up, undo your last entry or delete the wrong one in History. One slip can throw off other squares.")
        }
    }

    /// Tips on playing.
    @ViewBuilder
    private var playing: some View {
        Section("Ask better questions") {
            row("scope", Theme.accent, "Test one card at a time",
                "Name two cards you hold and one you don't. Either someone has to show you that one, or nobody can and it's almost surely the answer.")
            row("arrow.trianglehead.clockwise", Theme.accent, "Think about seat order",
                "The next player answers first. To hear from someone further around, name cards the players before them don't have.")
            row("sparkle.magnifyingglass", Theme.accent, "When nobody shows a card",
                "On your own turn, any of the three you don't hold is the answer. On someone else's turn, they might hold it themselves. If your version sets cards aside, it could be there too.")
            row("theatermasks.fill", Theme.accent, "Bluff with your own cards",
                "Name a card you hold now and then. Others may think it's in the envelope and waste turns on it.")
        }
        Section("Win the race") {
            row("house.fill", Theme.accent, "Start on the rooms early",
                "There are usually more rooms than anything else, and you have to be in a room to ask about it.")
            row("flag.checkered", Theme.accent, "Know when to guess",
                "A wrong accusation puts you out, so wait until you're sure. If someone else is about to win and only a few answers are left, a guess can be worth it.")
        }
    }

    private func row(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        HelpRow(icon: icon, color: color, title: title, detail: detail)
            .accessibilityElement(children: .combine)
    }
}

/// A symbol, a heading and an explanation.
struct HelpRow: View {
    let icon: String
    var color = Theme.accent
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                // As large as fits the frame, so it can't crowd the words.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 26, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.text(.headline, .semibold))
                Text(detail).font(Theme.text(.subheadline)).foregroundStyle(Theme.secondaryText)
            }
        }
    }
}
