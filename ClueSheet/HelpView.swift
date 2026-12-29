import SwiftUI

/// Help, from the title screen or the game's ⋯ menu: the deductions
/// that solve the sheet, tips on playing, and what every mark means.
struct HelpView: View {
    private enum Page: String, CaseIterable {
        case advanced = "Advanced", tips = "Tips", sheet = "The Sheet"
    }

    @Environment(\.dismiss) private var dismiss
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
            NoirForm {
                switch page {
                case .advanced: techniques
                case .tips: tips
                case .sheet: marks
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

    /// What Solver.swift does, in words. Keep the two in step.
    @ViewBuilder
    private var techniques: some View {
        Section("Count the hand") {
            row("person.fill.checkmark", Theme.accent, "Close out a full hand",
                "If a player holds 3 cards and you know all 3, every other square in their column is an X.")
            row("square.grid.3x1.below.line.grid.1x2", Theme.accent, "Fill the last open squares",
                "If a player holds 3 cards and only 3 squares in their column aren't X'd, they have all 3.")
            row("rectangle.split.3x1.fill", Theme.accent, "Use up the hand with separate turns",
                "Say a player has 2 cards left to find, and they showed a card on two turns with no cards in common. If you don't already know they have any of those six, one came from each turn, and the rest of their open squares are X's.")
        }
        Section("One card, one place") {
            row("arrow.left.and.right", Theme.accent, "X out the row",
                "Once you know who has a card, it's an X for everyone else, and it can't be the answer.")
            row("envelope.fill", Theme.accent, "X'd all the way across",
                "If a card is an X in every column, nobody has it. It's the answer.")
            row("person.fill.questionmark", Theme.accent, "Last one standing",
                "If every suspect but one is ruled out as the answer, the one left is the answer, even with blanks in its row. The blanks become X's. The same goes for weapons and rooms.")
            row("arrow.uturn.down", Theme.accent, "Work back from the answer",
                "Once you know the murder weapon, every other weapon belongs to someone. If the Rope is an X in every column but one, that's who has it.")
        }
        Section("Narrow down what was shown") {
            row("number", Theme.accent, "Two out, one left",
                "When a player shows one of three cards and two of them turn out to be X's, they have the third. This is what the small numbers are for.")
            row("circle.lefthalf.filled", Theme.accent, "The 2-3 rule",
                "Say a player showed one of three cards, and you also know they have one of just two of those. The second fact already explains the first turn, so its number on the third card doesn't matter anymore. Don't put an X there, because they could still have it. The Helper fades that number but never erases it.")
            row("circle.grid.cross.fill", Theme.accent, "Find the overlap",
                "If a player has 1 card left to find but showed a card on two different turns, it's the card both turns share. This only works if you don't already know they have one of the cards from either turn.")
            row("person.2.fill", Theme.accent, "The 2x2 rule: two players, two cards",
                "If two players each showed a card that can only be Plum or the Rope, they hold both between them. Put X's for everyone else and cross out both names, because neither is the answer. First make sure neither player could have shown the third card from their turn, and don't guess who has which. It works with three players and three cards too.")
            row("arrow.left.arrow.right", Theme.accent, "Reflection: follow a good guess",
                "Say you think a player probably has the Rope. If another player showed either the Rope or Plum, they probably have Plum. It's still a guess, so mark it with a ? and never an X. If the first guess turns out wrong, drop the second one too.")
            row("hand.raised.fill", Theme.accent, "When nobody answers someone else",
                "If another player asks and nobody shows a card, each of the three is either in their own hand or the answer. If you know they don't have one of them, it's the answer, unless your version sets leftover cards face down.")
        }
        Section {
            row("arrow.triangle.branch", Theme.accent, "Try it both ways",
                "Pretend a player has the Rope and follow it through. If someone ends up with too many cards, or there's no weapon left to be the answer, they can't have it.")
            row("xmark.seal.fill", Theme.accent, "Learn from a wrong accusation",
                "At least one of those three cards isn't the answer. If you're sure two of them are, rule out the third.")
        } header: {
            Text("Put it all together")
        } footer: {
            Text("These all work on a paper sheet too. The Helper does them for you; turn it off in Settings to work them out yourself.")
        }
    }

    @ViewBuilder
    private var tips: some View {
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
            row("checkmark.circle.fill", Theme.has, "Has the card", "Tap any square to enter what you know.")
            row("xmark", Theme.secondaryText, "Doesn't have it", "Tap the square to see why.")
            row("questionmark", Theme.likely, "Probably has it", "A good guess, not proof.")
            row("number", Theme.accent, "Small numbers",
                "On that turn, the player showed one of the cards with the number. Tap a square to write your own.")
        }
        Section("During the game") {
            row("plus", Theme.accent, "Log each turn", "Pick the three cards and who showed one. The rest is worked out for you.")
            row("lightbulb.fill", Theme.likely, "Tips", "What to ask next in this game, and why.")
            row("clock", Theme.accent, "History", "Swipe an entry to delete a mistake.")
            row("arrow.uturn.backward", Theme.accent, "Undo", "Take back your last entry from the ⋯ menu.")
            row("scribble", Theme.primaryText, "Card names", "The Helper circles a name once it must be the answer and crosses it out once it can't be. Tap any other name to mark it yourself: cross out, circle, then clear.")
        }
    }

    private func row(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                // As large as fits the frame, so it can't crowd the words.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(width: 26, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
