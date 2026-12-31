import ClueEngine
import SwiftUI
import UIKit

/// The clue sheet: a row per card, a column per player.
struct SheetView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dismiss) private var dismiss
    /// Goes to the new-game screens. This game stays until another starts.
    let startNew: () -> Void

    @State private var showingSuggestion = DemoGame.has(DemoGame.logTurnArgument)
    @State private var showingHistory = false
    @State private var showingNotes = false
    @State private var showingTips = false
    @State private var showingSettings = false
    @State private var showingHelp = false
    @State private var numbering: Cell?
    @State private var panelTab = DemoGame.has(DemoGame.tipsArgument) ? SidePanel.Tab.tips : .notes
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Cell: Identifiable {
        let card: String
        let owner: Int
        var id: String { "\(card)#\(owner)" }
    }

    var body: some View {
        @Bindable var store = store
        if let game = store.game, let sheet = store.sheet {
            // Regular width (the iPhone Duo unfolded, either way up) splits
            // the screen at the fold: notes on the left, the sheet on the
            // right. Folded, the outer screen is compact like any iPhone and
            // shows the sheet alone. Apple's guidance is to go by size class,
            // not by screen size.
            let wide = sizeClass == .regular
            Group {
                if wide {
                    let showsPanel = settings.showsPanel
                    FoldSplit(collapsedWidth: showsPanel ? nil : PanelRail.width) {
                        SidePanel(tab: $panelTab)
                    } trailing: {
                        SheetGrid(game: game, sheet: sheet, isRoomy: !showsPanel, numbering: $numbering, draft: $store.draft)
                    }
                    .overlay(alignment: .topLeading) {
                        PanelRail(isOpen: showsPanel, toggle: { showPanel(!showsPanel) }) { tab in
                            panelTab = tab
                            showPanel(true)
                        }
                    }
                } else {
                    SheetGrid(game: game, sheet: sheet, numbering: $numbering, draft: $store.draft)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .coveredWhenHidden()
            .tapFeedback(isHidden, enabled: settings.haptics)
            .noirTitle(isHidden ? "Hidden" : game.edition.name)
            // Home does this, from where the thumb is.
            .navigationBarBackButtonHidden()
            .toolbar {
                // Every item has a title and a symbol, so the system can
                // show it in the vertical bar on the right edge (the outer
                // screen, and the inner screen opened wide). There, top items
                // sit at the top and bottom items down by the thumb.
                ToolbarItem(placement: .primaryAction) {
                    Button("Undo", systemImage: "arrow.uturn.backward") { store.undo() }
                        .disabled(isHidden || !store.canUndo)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("Home", systemImage: "house") { dismiss() }
                    if !wide {
                        // Unfolded, these are already on the left half.
                        Button("Notes", systemImage: "note.text") { showingNotes = true }
                            .disabled(isHidden)
                        Button("History", systemImage: "clock.arrow.circlepath") { showingHistory = true }
                            .disabled(isHidden)
                    }
                    HideButton()
                }
                // The bar runs out of room when the folded phone is on its
                // side, and drops items from the bottom up. Undo goes into
                // the ⋯ menu instead of these.
                .visibilityPriority(.high)
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Log turn", systemImage: "plus") { showingSuggestion = true }
                        // The one button that matters most here. The plus is
                        // white, so it's on the deeper brass.
                        .buttonStyle(.glassProminent)
                        .tint(Theme.deepAccent)
                        .disabled(isHidden)
                }
                .visibilityPriority(.high)
                // The system's own overflow menu, as Apple asks for on the
                // Duo, rather than an ellipsis menu of our own.
                ToolbarOverflowMenu {
                    // Nothing in here may show the game while it's hidden.
                    if isHidden {
                        Button("Hold the screen to show the sheet") {}
                            .disabled(true)
                    } else {
                        Toggle(isOn: helperOn) {
                            Label("Helper", systemImage: "wand.and.stars")
                        }
                        if !wide {
                            Button("Tips", systemImage: "lightbulb") { showingTips = true }
                        }
                        Picker(selection: appearance) {
                            ForEach(AppSettings.Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                        } label: {
                            Label("Appearance", systemImage: "circle.lefthalf.filled")
                        }
                        .pickerStyle(.menu)
                        Button("New Game", systemImage: "plus.square.on.square", action: startNew)
                        Button("Help", systemImage: "questionmark.circle") { showingHelp = true }
                        Button("Settings", systemImage: "gearshape") { showingSettings = true }
                    }
                }
            }
            .sheet(isPresented: $showingSuggestion) {
                PopUp(canHide: true) { SuggestionView(game: game) }
            }
            .sheet(isPresented: $showingHistory) {
                PopUp(canHide: true) { HistoryView() }
            }
            .sheet(isPresented: $showingNotes) {
                PopUp(canHide: true) { NotesView() }
            }
            .sheet(item: $numbering) { cell in
                PopUp(canHide: true) { NumberView(game: game, player: cell.owner, card: cell.card) }
            }
            .sheet(isPresented: $showingTips) {
                PopUp(canHide: true) { TipsView() }
            }
            .widePopUp(isPresented: $showingSettings) { SettingsView() }
            .widePopUp(isPresented: $showingHelp) { HelpView() }
            .onAppear { UIApplication.shared.isIdleTimerDisabled = settings.keepsAwake }
            .onChange(of: settings.keepsAwake) { _, on in UIApplication.shared.isIdleTimerDisabled = on }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        }
    }

    private var isHidden: Bool { store.isHidden }

    private func showPanel(_ shows: Bool) {
        // The keyboard would stay up for notes that are gone.
        if !shows { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.35)) { settings.showsPanel = shows }
    }

    private var helperOn: Binding<Bool> {
        Binding(get: { store.helperOn }, set: { store.helperOn = $0 })
    }

    private var appearance: Binding<AppSettings.Appearance> {
        Binding(get: { settings.appearance }, set: { settings.appearance = $0 })
    }
}

/// Sizes for the grid, worked out from the width it has.
enum SheetLayout {
    /// Space between the grid and the edge of its pane.
    static let margin: CGFloat = 12
    /// Tall enough for a mark plus a line of small numbers.
    static let rowHeight: CGFloat = 44
    static let headerHeight: CGFloat = 54
    /// Space before a card name, inside the grid.
    static let nameLeading: CGFloat = 14
    /// Space after a card name, wide enough for the circle drawn around it,
    /// so the circle never touches the first square.
    static var nameTrailing: CGFloat { ScribbledLoop.overshoot + 1 }

    /// Squares aim for 44 points (Apple's smallest comfortable tap target),
    /// grow to 64 on a roomy screen, and only drop below 44 when there are
    /// too many players to fit, never below 30.
    static let comfortableSquare: CGFloat = 44
    static let largestSquare: CGFloat = 64
    static let smallestSquare: CGFloat = 30
    /// The name column takes what the squares leave, within these limits.
    static let narrowestNames: CGFloat = 112
    static let widestNames: CGFloat = 170

    struct Metrics {
        let nameColumn: CGFloat
        let square: CGFloat
        /// One size for every name, so the column reads evenly.
        let nameSize: CGFloat
        /// How much larger rows, marks and numbers are than usual.
        var scale: CGFloat = 1

        var rowHeight: CGFloat { SheetLayout.rowHeight * scale }
        var headerHeight: CGFloat { SheetLayout.headerHeight * scale }
    }

    /// `isRoomy` is for the sheet alone on the unfolded screen: everything on
    /// it is larger, and the squares share all the width there is.
    static func metrics(width: CGFloat, owners: Int, isRoomy: Bool = false) -> Metrics {
        let inner = max(0, width - 2 * margin)
        let count = CGFloat(max(owners, 1))
        if isRoomy {
            let names = min(240, max(min(widestNames, inner * 0.36), inner - count * 72))
            // Whole points, or the line beside a square can round away to nothing.
            let square = max(smallestSquare, ((inner - names) / count).rounded(.down))
            return Metrics(nameColumn: max(narrowestNames, inner - square * count), square: square, nameSize: 20, scale: roomyScale)
        }
        let names = min(widestNames, max(narrowestNames, inner - count * comfortableSquare))
        let square = min(largestSquare, max(smallestSquare, (inner - names) / count))
        // Whatever the squares don't use goes to the names.
        let nameColumn = max(narrowestNames, inner - square * count)
        return Metrics(nameColumn: nameColumn, square: square, nameSize: nameColumn >= 150 ? 17 : 15)
    }

    static let roomyScale: CGFloat = 1.2
    /// Space above the first card, and after each one.
    static let topPadding: CGFloat = 8
    static let sectionGap: CGFloat = 16

    /// How far to scroll at one scale to have the same row under the pinned
    /// header as `offset` has at another. Headers and rows scale, gaps don't.
    static func offset(_ offset: CGFloat, rows: [Int], from old: CGFloat, to new: CGFloat) -> CGFloat {
        guard offset > 0 else { return offset }
        // Just under the header, from the top of the first card.
        var left = offset + headerHeight * old - topPadding
        var result = topPadding - headerHeight * new
        for count in rows {
            let height = headerHeight + CGFloat(count) * rowHeight
            result += min(left, height * old) / old * new
            left -= height * old
            guard left > 0 else { break }
            result += min(left, sectionGap)
            left -= sectionGap
            guard left > 0 else { break }
        }
        return max(0, result + max(0, left))
    }
}

/// Where the sheet is scrolled to. A class, so scrolling doesn't redraw it.
private final class SheetPlace {
    var offset: CGFloat = 0
    /// Where it was before its size last changed, unless it's been scrolled
    /// since. The smaller sheet may end before it gets to the same row.
    var before: CGFloat?
}

/// The grid itself: a card per category, a row per card, a column per player.
struct SheetGrid: View {
    let game: Game
    let sheet: Sheet
    /// It has the unfolded screen to itself.
    var isRoomy = false
    /// Opens the form for writing a number.
    @Binding var numbering: SheetView.Cell?

    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    /// The card whose automatic mark is being explained.
    @State private var explaining: Card?
    /// The turn being logged on the sheet, if any.
    @Binding var draft: TurnDraft?
    @State private var scroll = ScrollPosition()
    @State private var place = SheetPlace()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let pencilMarks = game.pencilMarks()
        GeometryReader { proxy in
            let metrics = SheetLayout.metrics(width: proxy.size.width, owners: game.columns.count, isRoomy: isRoomy)
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    if let problem = sheet.contradiction {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Something doesn't add up: \(problem) Only your own entries are marked until it's fixed. Undo the last one, or delete the wrong one in the history.",
                                  systemImage: "exclamationmark.triangle.fill")
                            if store.canUndoLastEntry {
                                Button("Undo Last Entry") { store.undoLastEntry() }
                                    .font(Theme.text(.subheadline, .semibold))
                                    .buttonStyle(.plain)
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                        }
                            .font(Theme.text(.subheadline))
                            .foregroundStyle(Theme.warning)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.warning.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                            .padding(.bottom, 16)
                    }
                    ForEach(ClueEngine.Category.allCases, id: \.self) { category in
                        let cards = game.edition.cards(in: category)
                        Section {
                            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                                row(card: card, pencilMarks: pencilMarks, metrics: metrics,
                                    isFirst: index == 0, isLast: index == cards.count - 1)
                            }
                            Color.clear.frame(height: SheetLayout.sectionGap)
                        } header: {
                            header(category: category, metrics: metrics)
                        }
                    }
                }
                .padding(.horizontal, SheetLayout.margin)
                .padding(.vertical, SheetLayout.topPadding)
            }
            .scrollPosition($scroll)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
                place.offset = offset
            }
            .onScrollPhaseChange { _, phase in
                if phase != .idle { place.before = nil }
            }
            .onChange(of: isRoomy) { keepPlace() }
        }
        .cleanTop()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let draft {
                TurnBar(game: game, sheet: sheet, draft: draft, finish: finish) { self.draft = nil }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: draft == nil)
        .tapFeedback(draft, enabled: settings.haptics)
        .tapFeedback(sheet, enabled: settings.haptics)
        .tapFeedback(store.nameMarks, enabled: settings.haptics)
        .alert(explaining?.name ?? "", isPresented: isExplaining, presenting: explaining) { _ in
            Button("OK") {}
        } message: { card in
            Text(verdict(on: card))
        }
    }

    /// The same card stays at the top when the sheet changes size.
    private func keepPlace() {
        let rows = ClueEngine.Category.allCases.map { game.edition.cards(in: $0).count }
        let old = isRoomy ? 1 : SheetLayout.roomyScale, new = isRoomy ? SheetLayout.roomyScale : 1
        let from = place.offset
        let target = place.before ?? SheetLayout.offset(from, rows: rows, from: old, to: new)
        place.before = from
        scroll.scrollTo(y: target)
    }

    private var isExplaining: Binding<Bool> {
        Binding(get: { explaining != nil }, set: { if !$0 { explaining = nil } })
    }

    /// Tapping a name says who is asking; tapping it again calls it off.
    private func ask(_ player: Int) {
        guard player != game.pile else { return }
        if draft == nil {
            draft = TurnDraft(asker: player)
        } else if draft?.asker == player {
            draft = nil
        } else {
            draft?.change(asker: player)
            finishIfDone()
        }
    }

    private func pick(_ card: Card, _ owner: Int) {
        draft?.tap(card: card.name, owner: owner, in: game)
        finishIfDone()
    }

    /// Your own question isn't done until you say which card you saw.
    private func finishIfDone() {
        if let draft, draft.isComplete, draft.asker != game.me { finish(nil) }
    }

    private func finish(_ shownCard: String?) {
        if let turn = draft?.suggestion(shownCard: shownCard) { store.add(.suggestion(turn)) }
        draft = nil
    }

    /// Why a name was circled or crossed out for the player.
    private func verdict(on card: Card) -> String {
        let why = sheet.reason(card: card.name, owner: sheet.envelope) ?? ""
        return sheet.mark(card: card.name, owner: sheet.envelope) == .has
            ? "This is the answer. \(why)" : "This can't be the answer. \(why)"
    }

    /// Lightly over the whole column of whoever is asking, in their color.
    private func highlight(of player: Int) -> some View {
        let color = settings.color(of: player, in: game)
        // White wouldn't show on the light sheet, and on the dark one, brass and
        // yellow are far brighter than the rest.
        let tint = color == .white ? Theme.primaryText.opacity(colorScheme == .dark ? 0.08 : 0.1)
            : (color?.fill ?? Theme.accent)
                .opacity(colorScheme == .light ? 0.13 : color == nil || color == .mustard ? 0.12 : 0.2)
        return tint
            .transition(.opacity)
    }

    private func header(category: ClueEngine.Category, metrics: SheetLayout.Metrics) -> some View {
        HStack(spacing: 0) {
            Text(game.edition.word(for: category).many)
                .font(Theme.heading(isRoomy ? .title3 : .headline))
                // The column's width is fixed, so past this it's cut off.
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .foregroundStyle(Theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            .padding(.leading, SheetLayout.nameLeading)
            .padding(.trailing, 6)
            .frame(width: metrics.nameColumn, alignment: .leading)
            ForEach(game.columns, id: \.self) { i in
                let isMe = i == game.me
                let known = sheet.knownCount(owner: i)
                VStack(spacing: 2) {
                    PlayerHeading(name: i == game.pile ? nil : initials(game.ownerName(i)), isMe: isMe,
                                  isAsking: draft?.asker == i, color: settings.color(of: i, in: game),
                                  scale: metrics.scale)
                    // Cards known out of cards held. When they match, the
                    // rest of the column is X'd.
                    Text("\(known)/\(game.handSize(i))")
                        .font(Theme.fixed(11 * metrics.scale, .medium).monospacedDigit())
                        .foregroundStyle(known == game.handSize(i) ? Theme.primaryText : Theme.secondaryText)
                        .lineLimit(1)
                }
                    .frame(width: metrics.square, height: metrics.headerHeight)
                    .background { if draft?.asker == i { highlight(of: i) } }
                    // The color in full along the top: a yellow or white name
                    // has to be darker than that to read. The highlight of whoever
                    // is asking already has it, and would touch the bar.
                    .overlay(alignment: .top) {
                        if draft?.asker != i, let color = settings.color(of: i, in: game) {
                            Capsule()
                                .fill(color.fill)
                                .strokeBorder(Theme.tertiaryText, lineWidth: color == .white ? 0.5 : 0)
                                .frame(width: min(40, metrics.square - 12), height: 4 * metrics.scale)
                                .padding(.top, 4)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { ask(i) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(game.ownerName(i)), \(known) of \(game.handSize(i)) cards known")
                    .accessibilityHint(i == game.pile ? "" : "Logs a turn they're asking on")
                    .accessibilityAddTraits(i == game.pile ? [] : draft?.asker == i ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { ask(i) }
            }
        }
        .frame(height: metrics.headerHeight)
        .background(Theme.card)
        .overlay(alignment: .bottom) {
            Hairline(color: Theme.accent)
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: Theme.cornerRadius,
                                          topTrailingRadius: Theme.cornerRadius,
                                          style: .continuous))
        // Behind the round corners, so rows don't show there either.
        .background(Theme.background)
    }

    private func row(card: Card, pencilMarks: [CellKey: [PencilMark]], metrics: SheetLayout.Metrics,
                     isFirst: Bool, isLast: Bool) -> some View {
        let proven = store.provenMark(for: card.name)
        let mark = store.nameMark(for: card.name)
        // The cards picked so far, and everyone who couldn't show them.
        let isPicked = draft?.cards.contains(card.name) == true
        let passers = isPicked ? draft?.passers(in: game) ?? [] : []
        return HStack(spacing: 0) {
            // Tap the name to cross it out or circle it, like on the paper
            // pad. Once the sheet proves it either way the mark is drawn for
            // you, and tapping says why instead.
            // Themed versions have long names, such as "Tractor Beam
            // Generator": one line if it fits, a little smaller if need be,
            // and only then two lines.
            ViewThatFits(in: .horizontal) {
                Text(card.name).lineLimit(1).font(Theme.fixed(metrics.nameSize))
                Text(card.name).lineLimit(1).font(Theme.fixed(metrics.nameSize * 0.87))
                Text(card.name).lineLimit(2).font(Theme.fixed(metrics.nameSize * 0.93))
                    .minimumScaleFactor(0.8)
            }
                .foregroundStyle(mark == .crossedOut ? Theme.secondaryText : Theme.primaryText)
                .overlay {
                    if let mark {
                        NameMarkView(mark: mark, seed: card.name)
                            .id(mark)
                    }
                }
                .padding(.leading, SheetLayout.nameLeading)
                .padding(.trailing, SheetLayout.nameTrailing)
                .frame(width: metrics.nameColumn, height: metrics.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    // While a turn is being logged, taps are for squares.
                    guard draft == nil else { return }
                    if proven == nil { store.cycleMark(for: card.name) } else { explaining = card }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityValue(nameMarkDescription(mark))
            ForEach(game.columns, id: \.self) { owner in
                let marks = pencilMarks[CellKey(card: card.name, owner: owner)] ?? []
                let covered = store.coveredNumbers[CellKey(card: card.name, owner: owner)] ?? [:]
                let turns = marks.filter { !$0.isCrossedOut }
                    .map { TurnNumber(number: $0.number, isFaded: covered[$0.suggestion] != nil) }
                let isShown = isPicked && draft?.shower == owner
                let color = settings.color(of: owner, in: game)?.ink ?? Theme.accent
                let known = sheet.mark(card: card.name, owner: owner)
                SquareView(mark: known == .unknown && passers.contains(owner) ? .lacks : known,
                           turns: (settings.showsNumbers ? turns : [])
                               + (isShown ? [TurnNumber(number: game.nextNumber(for: owner), isFaded: false)] : []),
                           isLikely: isLikely(card, owner),
                           color: color, scale: metrics.scale)
                    .overlay {
                        if isShown {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(color.opacity(0.14))
                                .strokeBorder(color, lineWidth: 2)
                                .padding(0.5)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width: metrics.square, height: metrics.rowHeight)
                    .background { if draft?.asker == owner { highlight(of: owner) } }
                    .contentShape(Rectangle())
                    .modifier(SquareMenu(game: game, sheet: sheet,
                                         cell: SheetView.Cell(card: card.name, owner: owner),
                                         marks: marks, pick: draft == nil ? nil : { pick(card, owner) },
                                         numbering: $numbering))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(game.ownerName(owner)), \(card.name)")
                    .accessibilityValue((isLikely(card, owner)
                        ? "Probably has it" : markDescription(sheet.mark(card: card.name, owner: owner)))
                        + (turns.isEmpty ? "" : ", numbered " + turns.map { $0.isFaded ? "\($0.number) faded" : "\($0.number)" }.joined(separator: ", ")))
                    .accessibilityAddTraits(isShown ? [.isButton, .isSelected] : .isButton)
            }
        }
        .frame(height: metrics.rowHeight)
        .background(Theme.card)
        .overlay(alignment: .top) {
            if !isFirst {
                Hairline()
                    .padding(.leading, SheetLayout.nameLeading)
            }
        }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: isLast ? Theme.cornerRadius : 0,
                                          bottomTrailingRadius: isLast ? Theme.cornerRadius : 0,
                                          style: .continuous))
    }

    private func nameMarkDescription(_ mark: NameMark?) -> String {
        switch mark {
        case .crossedOut: return "Crossed out"
        case .circled: return "Circled"
        case nil: return ""
        }
    }

    private func isLikely(_ card: Card, _ owner: Int) -> Bool {
        settings.showsLikely && store.advice?.likely[CellKey(card: card.name, owner: owner)] != nil
    }

    private func markDescription(_ mark: Mark) -> String {
        switch mark {
        case .has: return "Has it"
        case .lacks: return "Doesn't have it"
        case .unknown: return "Unknown"
        }
    }

    private func initials(_ name: String) -> String {
        let words = name.split(separator: " ")
        if words.count > 1 { return words.prefix(2).compactMap(\.first).map(String.init).joined() }
        return String(name.prefix(2))
    }
}

/// What to tap next while a turn is being logged on the sheet.
private struct TurnBar: View {
    let game: Game
    let sheet: Sheet
    let draft: TurnDraft
    /// Saves the turn, with the card you were shown if you asked.
    let finish: (String?) -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.heading(.headline))
                    Text(detail)
                        .font(Theme.text(.subheadline))
                        .foregroundStyle(Theme.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                ColorWheelButton(game: game, player: draft.asker)
                    .padding(.trailing, -12)
                Button("Cancel", systemImage: "xmark", action: cancel)
                    .labelStyle(.iconOnly)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
            }
            if draft.isComplete {
                ForEach(shownChoices, id: \.self) { card in
                    Button { finish(card) } label: {
                        Text(card).font(Theme.text(.body, .medium))
                    }
                    .buttonStyle(NoirButtonStyle(isPrimary: false))
                }
                // The bar leaves less room on the right, for the cancel button.
                .padding(.trailing, 10)
            }
        }
        .foregroundStyle(Theme.primaryText)
        // The bar mustn't cover the squares it's talking about.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .padding(.vertical, 10)
        .cardBackground()
        .padding(.horizontal, SheetLayout.margin)
        .padding(.bottom, 8)
    }

    private var shower: String {
        draft.shower.map { $0 == game.me ? "you" : game.ownerName($0) } ?? ""
    }

    private var title: String {
        if draft.isComplete { return "Which card did \(shower) show you?" }
        return draft.asker == game.me ? "You're asking" : "\(game.ownerName(draft.asker)) is asking"
    }

    private var detail: String {
        if draft.isComplete { return draft.cards.joined(separator: ", ") }
        guard draft.shower != nil else { return "Tap the three cards in the column of whoever showed one." }
        let left = draft.missing(in: game).map { game.edition.word(for: $0).one.lowercased() }
        return "\(draft.cards.joined(separator: ", ")). Now tap the \(left.joined(separator: " and the "))."
    }

    /// Not the ones you already know they don't have.
    private var shownChoices: [String] {
        guard let owner = draft.shower else { return [] }
        let possible = draft.cards.filter { sheet.mark(card: $0, owner: owner) != .lacks }
        return possible.isEmpty ? draft.cards : possible
    }
}

/// What tapping a square opens: why it's marked, and ways to change it. Each
/// square has its own, so unfolded it opens beside the square.
private struct SquareMenu: ViewModifier {
    let game: Game
    let sheet: Sheet
    let cell: SheetView.Cell
    /// The numbers in the square, crossed out ones included.
    let marks: [PencilMark]
    /// While a turn is being logged, a tap picks the card instead.
    let pick: (() -> Void)?
    @Binding var numbering: SheetView.Cell?

    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @State private var isOpen = false

    func body(content: Content) -> some View {
        content
            .onTapGesture {
                if let pick { pick() } else { isOpen = true }
            }
            .confirmationDialog("\(game.ownerName(cell.owner)) and \(cell.card)", isPresented: $isOpen,
                                titleVisibility: .visible) {
                Button("Has it") {
                    store.setEntry(player: cell.owner, card: cell.card, has: true)
                }
                Button("Doesn't have it") {
                    store.setEntry(player: cell.owner, card: cell.card, has: false)
                }
                if let entry = manualEntry {
                    Button("Clear my entry", role: .destructive) { store.remove(entry) }
                }
                if cell.owner != game.me && cell.owner != game.pile {
                    Button("Write a number") { numbering = cell }
                }
                ForEach(marks, id: \.self) { mark in
                    if mark.isHandwritten {
                        Button("Erase number \(mark.number)") {
                            store.erase(entry: mark.suggestion, card: mark.card)
                        }
                        if let entry = game.events.first(where: { $0.id == mark.suggestion }),
                           case .numbered(_, _, _, let cards) = entry, cards.count > 1 {
                            // One at a time, the last one left could look like proof.
                            Button("Erase \(mark.number) from all \(cards.count) cards") { store.remove(entry) }
                        }
                    } else if mark.isCrossedOut, let entry = game.crossOut(suggestion: mark.suggestion, card: mark.card) {
                        Button("Put back number \(mark.number)") { store.remove(entry) }
                    } else if !mark.isSeen {
                        Button("Cross out number \(mark.number)") {
                            store.add(.crossedOut(suggestion: mark.suggestion, card: mark.card))
                        }
                    }
                }
            } message: {
                // Why the square is marked, so a deduction can be checked.
                Text(explanation)
            }
    }

    private var explanation: String {
        if let proved = sheet.reason(card: cell.card, owner: cell.owner) { return proved }
        let key = CellKey(card: cell.card, owner: cell.owner)
        return likelihood(key) + faded(key)
    }

    /// Which numbers in the square are faded, and why.
    private func faded(_ key: CellKey) -> String {
        guard settings.showsNumbers else { return "" }
        let covered = store.coveredNumbers[key] ?? [:]
        return marks.compactMap { mark in
            guard !mark.isCrossedOut, let by = covered[mark.suggestion] else { return nil }
            let cause = switch by {
            case .number(mark.number): "the other \(mark.number)s already explain it"
            case .number(let number): "the \(number)s already explain it"
            case .card(let card): "\(card) already explains it"
            }
            return " The \(mark.number) is faded because \(cause). They could still have this card."
        }.joined()
    }

    private func likelihood(_ key: CellKey) -> String {
        if settings.showsLikely, let why = store.advice?.likely[key] { return "Probably has it. \(why)" }
        if let why = store.advice?.unlikely[key] { return "Probably doesn't have it. \(why)" }
        return "Not known yet."
    }

    /// The entry the player typed for this square, if any, so it can be cleared.
    private var manualEntry: Event? {
        game.events.last { event in
            switch event {
            case .hasCard(_, let p, let c), .lacksCard(_, let p, let c):
                return p == cell.owner && c == cell.card
            default:
                return false
            }
        }
    }
}

/// A small number in a square. Faded when it no longer tells you anything.
struct TurnNumber: Hashable {
    let number: Int
    let isFaded: Bool
}

/// One square: the deduced mark in the middle, and in the top corner the
/// turns when this player showed a card that might have been this one.
struct SquareView: View {
    let mark: Mark
    let turns: [TurnNumber]
    /// The player probably has it, though it isn't proved: a "?".
    var isLikely = false
    /// Of the numbers.
    var color = Theme.accent
    /// Larger where there's room.
    var scale: CGFloat = 1

    @Environment(\.colorScheme) private var colorScheme

    private var showsTurns: Bool { !turns.isEmpty && mark != .lacks }

    private var numbers: AttributedString {
        let color = mark == .has ? Theme.secondaryText : self.color
        var text = AttributedString()
        for turn in turns {
            var number = AttributedString(text.characters.isEmpty ? "\(turn.number)" : " \(turn.number)")
            number.foregroundColor = turn.isFaded ? color.opacity(colorScheme == .dark ? 0.5 : 0.65) : color
            text += number
        }
        return text
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Keeps the square its full size while the mark comes and goes.
            Color.clear
            if mark != .unknown {
                MarkView(mark: mark, size: (showsTurns ? 24 : 28) * scale)
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, showsTurns ? 14 * scale : 0)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
            if mark == .unknown && isLikely {
                Text("?")
                    .font(Theme.fixed(18 * scale, .semibold))
                    .foregroundStyle(Theme.likely)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, showsTurns ? 12 * scale : 0)
            }
            if showsTurns {
                // The numbers, small, like pencil marks in the corner.
                Text(numbers)
                    .font(Theme.fixed(11.5 * scale, .semibold).monospacedDigit())
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.interpolate)
                    .padding(.horizontal, 5)
                    .padding(.top, 3)
            }
        }
        // In a very wide square, the numbers stay near the mark.
        .frame(maxWidth: 96)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) {
            Hairline(axis: .vertical)
        }
    }
}

/// A player's name over their column: brass for yours, or the color picked. Without a name, it's
/// the cards put aside.
struct PlayerHeading: View {
    let name: String?
    let isMe: Bool
    /// Their turn is being logged.
    var isAsking = false
    /// The one picked for them, if any.
    var color: PlayerColor?
    var scale: CGFloat = 1

    var body: some View {
        Group {
            if let name {
                Text(name)
            } else {
                Image(systemName: "rectangle.portrait.on.rectangle.portrait.fill")
            }
        }
        .font(Theme.fixed(15 * scale, .semibold))
        .foregroundStyle(isAsking ? color?.onFill ?? Theme.onAccent : color?.ink ?? (isMe ? Theme.accent : Theme.primaryText))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: 20 * scale)
        .background {
            if isAsking {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(color?.fill ?? Theme.accent)
                    .stroke(Theme.tertiaryText, lineWidth: color == .white ? 1 : 0)
                    .padding(.horizontal, -5)
            }
        }
    }
}

/// "Has it" is a solid brass square with a check, and "doesn't" a plain X.
struct MarkView: View {
    let mark: Mark
    /// How large the brass square is, where there's room for it.
    var size: CGFloat = 28

    var body: some View {
        switch mark {
        case .has:
            RoundedRectangle(cornerRadius: size / 4, style: .continuous)
                .fill(Theme.has)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: size, maxHeight: size)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                }
        case .lacks:
            Image(systemName: "xmark")
                .font(.system(size: min(18, size / 2), weight: .semibold))
                .foregroundStyle(Theme.secondaryText)
        case .unknown:
            Color.clear
        }
    }
}
