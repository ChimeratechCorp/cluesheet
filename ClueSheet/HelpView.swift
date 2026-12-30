import ClueEngine
import SwiftUI

/// Help, from the title screen or the game's ⋯ menu: the deductions
/// that solve the sheet, tips on playing, and what every mark means.
struct HelpView: View {
    private enum Page: String, CaseIterable {
        case advanced = "Advanced", tips = "Tips", sheet = "The Sheet"
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page = Page.advanced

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
        case .advanced: techniques(Self.techniqueHalves.first, isLast: false)
        case .tips: learning
        case .sheet: marks
        }
    }

    @ViewBuilder
    private var second: some View {
        switch page {
        case .advanced: techniques(Self.techniqueHalves.second, isLast: true)
        case .tips: winning
        case .sheet: during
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

    @ViewBuilder
    private var learning: some View {
        Section("Learn more each turn") {
            row("scope", Theme.accent, "Test one card at a time",
                "Name two cards you hold and one you don't. If someone shows a card, it has to be the one you're testing.")
            row("hand.raised.fill", Theme.accent, "Watch who passes",
                "A player who can't show a card has none of the three. That's three X's, as useful as seeing a card.")
            row("arrow.trianglehead.clockwise", Theme.accent, "Think about seat order",
                "The next player answers first. To hear from someone further around, name cards the players before them don't have.")
            row("eye.fill", Theme.accent, "Listen on every turn",
                "Log other players' turns too. Who showed a card, and who couldn't, solves more squares than your own turns do.")
        }
        Section("Read the sheet") {
            row("number", Theme.accent, "Chase the small numbers",
                "One of the squares with the same number in a player's column is a card they showed. Rule out the others and you have it.")
            row("sparkle.magnifyingglass", Theme.accent, "When nobody shows a card",
                "Any of the three that you don't hold is in the envelope, unless your version sets leftover cards aside.")
        }
    }

    @ViewBuilder
    private var winning: some View {
        Section("Give away less") {
            row("rectangle.on.rectangle", Theme.accent, "Show the same card again",
                "If you have to show a card, pick one that player has already seen.")
            row("theatermasks.fill", Theme.accent, "Bluff with your own cards",
                "Name a card you hold now and then. Others may think it's in the envelope and waste turns on it.")
            row("ear.fill", Theme.accent, "Notice what others repeat",
                "A player who keeps naming a card is either hunting for it or holding it. Your sheet often tells you which.")
        }
        Section("Win the race") {
            row("house.fill", Theme.accent, "Start on the rooms early",
                "There are usually more rooms than anything else, and you have to be in a room to ask about it.")
            row("flag.checkered", Theme.accent, "Know when to guess",
                "A wrong accusation puts you out, so wait until you're sure. If someone else is about to win and only a few answers are left, a guess can be worth it.")
        }
    }

    @ViewBuilder
    private var marks: some View {
        Section("On the sheet") {
            row("checkmark.square.fill", Theme.has, "Has the card", "Tap any square to enter what you know.")
            row("xmark", Theme.secondaryText, "Doesn't have it", "Tap the square to see why.")
            row("questionmark", Theme.likely, "Probably has it", "A good guess, not proof.")
            row("number", Theme.accent, "Small numbers",
                "Each player's column has its own count: 1 for the first card they showed, 2 for the second. The card they showed is one of the squares with that number. Tap a square to write your own.")
            row("scribble", Theme.primaryText, "Card names", "The Helper circles a name once it must be the answer and crosses it out once it can't be. Tap any other name to mark it yourself: cross out, circle, then clear.")
        }
    }

    @ViewBuilder
    private var during: some View {
        Section("During the game") {
            row("plus", Theme.accent, "Log each turn", "Pick the three cards and who showed one. The rest is worked out for you.")
            row("hand.tap.fill", Theme.accent, "Or log it on the sheet",
                "Tap the name of whoever is asking. Then tap the three cards in the column of whoever showed one. Everyone in between gets X's.")
            row("lightbulb.fill", Theme.likely, "Tips", "What to ask next in this game, and why.")
            row("clock", Theme.accent, "History", "Swipe an entry to delete a mistake.")
            row("eye.slash", Theme.accent, "Hide the sheet", "Tap the eye to cover everything when someone leans over. Tap anywhere to bring it back.")
            row("arrow.uturn.backward", Theme.accent, "Undo", "Take back your last entry with the curved arrow.")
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
