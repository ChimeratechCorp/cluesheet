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
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Hide Keyboard", systemImage: "keyboard.chevron.compact.down") { isTyping = false }
                }
            }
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
    }
}

/// Left half of the unfolded screen: notes, with history and tips a tap away.
struct SidePanel: View {
    enum Tab: String, CaseIterable {
        case notes = "Notes"
        case history = "History"
        case tips = "Tips"
    }

    @State private var tab = DemoGame.has(DemoGame.tipsArgument) ? Tab.tips : Tab.notes

    var body: some View {
        VStack(spacing: 12) {
            Picker("Show", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, SheetLayout.margin)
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
        .padding(.top, 8)
    }
}
