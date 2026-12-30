import SwiftUI

/// A blank notepad for anything the sheet doesn't capture: who seems to be
/// chasing which room, hunches, reminders.
struct NotesView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// True when shown on the left half of a wide screen rather than as a pop-up.
    var embedded = false

    @FocusState private var isTyping: Bool

    var body: some View {
        if embedded {
            editor
        } else {
            editor
                .padding(16)
                .background(Theme.background.ignoresSafeArea())
                .noirTitle("Notes")
                // Dragging down puts the keyboard away first, not the notes.
                .interactiveDismissDisabled(isTyping)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        ConfirmButton("Done") { dismiss() }
                    }
                }
        }
    }

    /// The text on a rounded card.
    private var editor: some View {
        @Bindable var store = store
        return TextEditor(text: $store.notes)
            .focused($isTyping)
            // Return starts a new line here, so hiding the keyboard needs
            // its own button. Dragging down over the notes works too.
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.always)
            // The last line scrolls clear of that button.
            .contentMargins(.bottom, isTyping ? 56 : 0, for: .scrollContent)
            .font(Theme.text(.body))
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .overlay(alignment: .topLeading) {
                if store.notes.isEmpty {
                    Text("Hunches, who's chasing which room…")
                        .foregroundStyle(Theme.tertiaryText)
                        .padding(.horizontal, 17)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }
            .cardBackground()
            // On the card, because the keyboard's own bar is as wide as the
            // screen and would lie over the eye that hides the sheet.
            .overlay(alignment: .bottomTrailing) {
                if isTyping {
                    Button("Hide Keyboard", systemImage: "keyboard.chevron.compact.down") { isTyping = false }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .padding(8)
                }
            }
    }
}

/// Left half of the unfolded screen: notes, with history and tips a tap away.
struct SidePanel: View {
    enum Tab: String, CaseIterable {
        case notes = "Notes"
        case history = "History"
        case tips = "Tips"

        var icon: String {
            switch self {
            case .notes: "note.text"
            case .history: "clock.arrow.circlepath"
            case .tips: "lightbulb"
            }
        }
    }

    @Binding var tab: Tab

    var body: some View {
        VStack(spacing: 12) {
            Picker("Show", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(height: 44)
            // The button that slides the panel away goes here (see PanelRail).
            .padding(.leading, PanelRail.width + 4)
            .padding(.trailing, SheetLayout.margin)
            Group {
                switch tab {
                case .notes:
                    NotesView(embedded: true)
                        .padding([.horizontal, .bottom], SheetLayout.margin)
                case .history:
                    HistoryView(embedded: true)
                case .tips:
                    TipsView(embedded: true)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(.top, PanelRail.top)
    }
}

/// The button that slides the panel away and back, which never moves, and
/// while the panel is away, one for each part of it.
struct PanelRail: View {
    /// Clear of the screen's round corner.
    static let inset: CGFloat = 8
    static let top: CGFloat = 4
    static let width: CGFloat = 44 + inset

    let isOpen: Bool
    let toggle: () -> Void
    /// Opens the panel at one of its parts.
    let open: (SidePanel.Tab) -> Void

    var body: some View {
        VStack(spacing: 4) {
            PanelButton(isOpen ? "Hide notes, history and tips" : "Show notes, history and tips",
                        icon: "sidebar.left", action: toggle)
            if !isOpen {
                ForEach(SidePanel.Tab.allCases, id: \.self) { tab in
                    PanelButton(tab.rawValue, icon: tab.icon) { open(tab) }
                }
                // Only while the panel is out of the way.
                .transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.08)),
                                        removal: .opacity.animation(.easeOut(duration: 0.08))))
            }
        }
        .padding(.leading, Self.inset)
        .padding(.top, Self.top)
    }
}

/// A quiet symbol with room for a finger.
private struct PanelButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    init(_ title: String, icon: String, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
