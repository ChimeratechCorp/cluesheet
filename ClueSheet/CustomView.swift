import ClueEngine
import SwiftUI

/// Type in the cards of a version the app doesn't have.
struct CustomView: View {
    @Bindable var draft: CustomDraft
    let next: () -> Void
    let delete: () -> Void

    @Environment(CustomVersions.self) private var versions
    @Environment(\.horizontalSizeClass) private var sizeClass
    @FocusState private var focus: UUID?
    @State private var confirmingDelete = false

    var body: some View {
        Group {
            if sizeClass == .regular {
                FoldSplit(showsDivider: false) {
                    NoirForm {
                        about
                        section($draft.groups[0])
                        section($draft.groups[1])
                    }
                } trailing: {
                    NoirForm {
                        section($draft.groups[2])
                        deleteButton
                    }
                    .safeAreaInset(edge: .bottom) { saveButton }
                }
            } else {
                NoirForm {
                    about
                    ForEach($draft.groups) { $group in section($group) }
                    deleteButton
                }
                .safeAreaInset(edge: .bottom) { saveButton }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .noirTitle(draft.original == nil ? "Custom Game" : "Edit Version")
    }

    private var about: some View {
        Section {
            TextField("Name of the game", text: $draft.name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
            Menu {
                ForEach(Edition.all + versions.all) { edition in
                    Button(edition.name) { draft.copyCards(from: edition) }
                }
            } label: {
                Label("Copy cards from a version", systemImage: "doc.on.doc")
                    .foregroundStyle(Theme.accent)
            }
        } footer: {
            Text(draft.hasCards ? "Copying replaces the cards below."
                 : "Type the names on your cards, or copy a version and change what's different.")
        }
    }

    private func section(_ group: Binding<CustomDraft.Group>) -> some View {
        let word = group.wrappedValue.word.isEmpty
            ? Edition.classic.word(for: group.wrappedValue.category).one : group.wrappedValue.word
        return Section {
            ValueRow("Called") {
                TextField(word, text: group.word)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .accessibilityLabel("What these cards are called")
            }
            ForEach(group.lines) { $line in
                TextField("\(word) name", text: $line.text)
                    .focused($focus, equals: line.id)
                    .submitLabel(.next)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .onSubmit { moveOn(from: line.id, in: group) }
            }
            Button("Add another", systemImage: "plus") { addLine(to: group) }
                .foregroundStyle(Theme.accent)
        } header: {
            Text(draft.edition.word(for: group.wrappedValue.category).many)
        } footer: {
            Text("Leave spare lines blank.")
        }
    }

    /// Return goes to the next line, and makes one after the last.
    private func moveOn(from id: UUID, in group: Binding<CustomDraft.Group>) {
        let lines = group.wrappedValue.lines
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return }
        if index + 1 < lines.count {
            focus = lines[index + 1].id
        } else if !lines[index].text.isEmpty {
            addLine(to: group)
        }
    }

    private func addLine(to group: Binding<CustomDraft.Group>) {
        let line = CustomDraft.Line()
        group.wrappedValue.lines.append(line)
        // Once the new line is on screen.
        Task { focus = line.id }
    }

    private var saveButton: some View {
        StepButton(title: "Save and Continue", hint: draft.problem(among: versions.all), action: next)
    }

    @ViewBuilder
    private var deleteButton: some View {
        if draft.original != nil {
            Section {
                Button("Delete This Version", role: .destructive) { confirmingDelete = true }
                    .foregroundStyle(Theme.warning)
                    .confirmationDialog("Delete this version? A game already started keeps its cards.",
                                        isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive, action: delete)
                    }
            }
        }
    }
}
