import ClueEngine
import SwiftUI

/// Step 1 of a new game: which version of Clue is on the table.
struct VersionsView: View {
    let selected: Edition
    let choose: (Edition) -> Void
    /// Opens the form for typing in a version: a new one, or one to change.
    let customize: (Edition?) -> Void

    @Environment(CustomVersions.self) private var custom
    @Environment(Shop.self) private var shop

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var typed = ""
    @State private var showingPurchase = false

    var body: some View {
        let found = Edition.search(typed, in: all)
        Group {
            if sizeClass == .regular {
                let half = (found.count + 1) / 2
                FoldSplit(showsDivider: false) {
                    list(Array(found.prefix(half)), saysNoneFound: found.isEmpty)
                } trailing: {
                    list(Array(found.dropFirst(half)), endsWithCustom: true)
                }
            } else {
                list(found, saysNoneFound: found.isEmpty, endsWithCustom: true)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle("Choose a Version")
        .searchable(text: $typed, prompt: "Name or card")
        .searchToolbarBehavior(.minimize)
        .autocorrectionDisabled()
        .toolbar {
            // A magnifying glass, low by the thumb, that opens the field.
            DefaultToolbarItem(kind: .search, placement: .bottomBar)
        }
        .sheet(isPresented: $showingPurchase) {
            // Bought, so on to what they tapped.
            if shop.hasCustomGame { customize(nil) }
        } content: {
            PurchaseView()
        }
    }

    /// Your own first: they're the ones you play.
    private var all: [Edition] { custom.all + Edition.all }

    private func list(_ found: [EditionMatch], saysNoneFound: Bool = false, endsWithCustom: Bool = false) -> some View {
        ScrollView {
            // Lazy, so a long list stays quick.
            LazyVStack(spacing: 12) {
                if saysNoneFound {
                    VStack(spacing: 4) {
                        Text("No versions found").font(Theme.heading(.headline)).foregroundStyle(Theme.primaryText)
                        Text("Check the spelling, or type the cards in yourself with Custom Game.")
                            .font(Theme.text(.subheadline))
                            .foregroundStyle(Theme.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .accessibilityElement(children: .combine)
                }
                ForEach(found) { match in
                    let edition = match.edition
                    Button { choose(edition) } label: { row(match) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(edition.name == selected.name ? .isSelected : [])
                        .overlay(alignment: .trailing) {
                            if custom.all.contains(edition) { editButton(edition) }
                        }
                }
                if endsWithCustom {
                    // Versions already typed in stay free to play and change.
                    Button {
                        if shop.hasCustomGame { customize(nil) } else { showingPurchase = true }
                    } label: {
                        row(icon: "plus", title: "Custom Game", detail: "Type in the cards from any version",
                            isLocked: !shop.hasCustomGame)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, SheetLayout.margin)
            .padding(.vertical, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.immediately)
        .cleanTop()
    }

    private func editButton(_ edition: Edition) -> some View {
        Button("Edit \(edition.name)", systemImage: "pencil") { customize(edition) }
            .labelStyle(.iconOnly)
            .font(Theme.text(.body, .semibold))
            .foregroundStyle(Theme.accent)
            .frame(width: 56, height: 56)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .padding(.trailing, 6)
    }

    private func row(_ match: EditionMatch) -> some View {
        let edition = match.edition
        return row(icon: Theme.icon(for: edition), title: edition.name,
            // Found by a card: say which, so it's clear why it's here.
            detail: match.card.map { "Includes \($0)" } ?? edition.summary,
            showsChevron: !custom.all.contains(edition))
    }

    private func row(icon: String, title: String, detail: String, showsChevron: Bool = true, isLocked: Bool = false) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 46, height: 46)
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.heading(.headline)).foregroundStyle(Theme.primaryText)
                Text(detail)
                    .font(Theme.text(.subheadline))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
            }
            // Room for the pencil, where there is one.
            Spacer(minLength: showsChevron ? 0 : 44)
            if isLocked {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("Locked")
            } else if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.tertiaryText)
                    .accessibilityHidden(true)
            }
        }
        .padding(16)
        .contentShape(Rectangle())
        .cardBackground()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: who's playing, in turn order, and how many cards each holds.
struct PlayersView: View {
    @Bindable var newGame: NewGame
    let next: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Group {
            if sizeClass == .regular {
                FoldSplit(showsDivider: false) {
                    NoirForm { table }
                } trailing: {
                    NoirForm { names }
                        .safeAreaInset(edge: .bottom) { nextButton }
                }
            } else {
                NoirForm {
                    table
                    names
                }
                .safeAreaInset(edge: .bottom) { nextButton }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle("Players")
    }

    private var nextButton: some View {
        StepButton(title: "Next", hint: newGame.playerProblems.first, action: next)
    }

    @ViewBuilder
    private var table: some View {
        Section {
            ValueRow("Version") { Text(newGame.edition.name).foregroundStyle(Theme.secondaryText) }
            CountStepper("\(newGame.players.count) players", value: $newGame.playerCount, in: 3...6)
            PickRow("I am", value: newGame.players[newGame.me].name, selection: Binding(get: { newGame.me }, set: { newGame.sit(at: $0) })) {
                ForEach(newGame.players.indices, id: \.self) { i in
                    Text(newGame.players[i].name).tag(i)
                }
            }
        } header: {
            Text("Game")
        }
        if newGame.leftoverCount > 0 {
            Section {
                PickRow("Leftover cards", value: leftoverName,
                        selection: Binding(get: { newGame.leftovers },
                                           set: { newGame.handle(leftovers: $0) })) {
                    Text("Dealt out").tag(Leftovers.dealt)
                    Text("Face up").tag(Leftovers.faceUp)
                    Text("Face down").tag(Leftovers.faceDown)
                }
            } footer: {
                Text(leftoverNote)
            }
        }
    }

    private var names: some View {
        // The largest text needs a line for the name and one for the cards.
        let isLarge = typeSize.isAccessibilitySize
        let row = isLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        return Section {
            ForEach($newGame.players) { $player in
                row {
                    TextField("Name", text: $player.name)
                        .submitLabel(.done)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                    if newGame.leftovers == .dealt {
                        CountStepper("^[\(player.handSize) card](inflect: true)", value: $player.handSize, in: 0...newGame.edition.dealtCount)
                            .fixedSize(horizontal: !isLarge, vertical: true)
                            .accessibilityLabel("Cards for \(player.name)")
                            .accessibilityValue("\(player.handSize)")
                    } else {
                        // Everyone gets the same, so there's nothing to set.
                        Text("^[\(player.handSize) card](inflect: true)").foregroundStyle(Theme.secondaryText)
                    }
                }
            }
        } header: {
            Text("Turn order")
        } footer: {
            Text("Go around the table clockwise.")
        }
    }

    private var leftoverName: String {
        switch newGame.leftovers {
        case .dealt: return "Dealt out"
        case .faceUp: return "Face up"
        case .faceDown: return "Face down"
        }
    }

    private var leftoverNote: String {
        let cards = newGame.leftoverCount == 1 ? "1 card doesn't" : "\(newGame.leftoverCount) cards don't"
        switch newGame.leftovers {
        case .dealt: return "\(cards) divide evenly, so some players get one more. Set who has what."
        case .faceUp: return "\(cards) divide evenly. Everyone can see them, so you pick them next."
        case .faceDown: return "\(cards) divide evenly. They get their own column on the sheet. When you see one, tap its square there."
        }
    }
}

/// Step 3: tap the cards you were dealt, and any that lie face up.
struct HandView: View {
    let newGame: NewGame
    let start: () -> Void

    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.horizontalSizeClass) private var sizeClass

    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var pile = NewGame.Pile.hand
    @State private var confirming = false

    var body: some View {
        Group {
            if sizeClass == .regular {
                FoldSplit(showsDivider: false) {
                    cards([.suspect, .weapon])
                } trailing: {
                    cards([.room])
                        .safeAreaInset(edge: .bottom) { startButton }
                }
            } else {
                cards(ClueEngine.Category.allCases)
                    .safeAreaInset(edge: .bottom) { startButton }
            }
        }
        .safeAreaBar(edge: .top) { pilePicker }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle("Your Cards")
        .tapFeedback(newGame.hand.union(newGame.faceUp), enabled: settings.haptics)
    }

    @ViewBuilder
    private var pilePicker: some View {
        if newGame.faceUpCount > 0 {
            Picker("Picking", selection: $pile) {
                Text("My hand \(newGame.hand.count)/\(newGame.handSize)").tag(NewGame.Pile.hand)
                Text("Face up \(newGame.faceUp.count)/\(newGame.faceUpCount)").tag(NewGame.Pile.faceUp)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 420)
            .padding(.horizontal, SheetLayout.margin)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var startButton: some View {
        StepButton(title: "Start Game", hint: newGame.nextStep) {
            if store.game == nil { start() } else { confirming = true }
        }
        .confirmationDialog("Start this game? Your current game will be cleared.",
                            isPresented: $confirming, titleVisibility: .visible) {
            Button("Start Game", role: .destructive, action: start)
        }
    }

    private func cards(_ categories: [ClueEngine.Category]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(categories, id: \.self) { category in
                    Label {
                        Text(newGame.edition.word(for: category).many)
                    } icon: {
                        Image(systemName: Theme.icon(for: category, in: newGame.edition))
                            .foregroundStyle(Theme.accent)
                    }
                        .font(Theme.heading(.headline))
                        .foregroundStyle(Theme.primaryText)
                        .padding(.leading, 6)
                        .padding(.top, 6)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 260 : 140), spacing: 8)], spacing: 8) {
                        ForEach(newGame.edition.cards(in: category)) { card in tile(card.name) }
                    }
                    .padding(.bottom, 8)
                }
            }
            .padding(.horizontal, SheetLayout.margin)
        }
    }

    private func tile(_ card: String) -> some View {
        let isPicked = newGame.picked(pile).contains(card)
        let isElsewhere = !isPicked && newGame.hand.union(newGame.faceUp).contains(card)
        return Button {
            newGame.toggle(card, in: pile)
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(card)
                        .font(Theme.text(.subheadline, isPicked ? .semibold : .regular))
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .minimumScaleFactor(0.8)
                        .multilineTextAlignment(.leading)
                    if isElsewhere {
                        Text(pile == .hand ? "Face up" : "In your hand").font(Theme.text(.caption2)).foregroundStyle(Theme.secondaryText)
                    }
                }
                Spacer(minLength: 0)
                if isPicked {
                    Image(systemName: "checkmark").font(.footnote.weight(.bold))
                }
            }
            .foregroundStyle(isPicked ? AnyShapeStyle(Theme.onAccent) : AnyShapeStyle(Theme.primaryText))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isPicked ? Theme.accent : Theme.card,
                        in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!newGame.canToggle(card, in: pile))
        .opacity(newGame.canToggle(card, in: pile) ? 1 : 0.45)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

/// The button that moves setup along. While something's missing, it says
/// what instead.
struct StepButton: View {
    let title: String
    let hint: String?
    let action: () -> Void

    var body: some View {
        Group {
            if let hint {
                Text(hint)
                    .font(Theme.text(.headline, .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
            } else {
                Button(action: action) {
                    Text(title).font(Theme.heading(.headline))
                }
                .buttonStyle(NoirButtonStyle())
            }
        }
        // As wide as the cards above it.
        .padding(.horizontal, SheetLayout.margin)
        .padding(.top, 24)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        // What scrolls behind fades out before it reaches the button.
        .background {
            LinearGradient(stops: [.init(color: Theme.background.opacity(0), location: 0),
                                   .init(color: Theme.background, location: 0.3)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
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
