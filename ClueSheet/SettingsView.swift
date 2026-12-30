import SwiftUI

/// Settings, from the cog on the title screen or the game's ⋯ menu.
struct SettingsView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var store = store
        @Bindable var settings = settings
        NoirForm {
            Section("Appearance") {
                ForEach(AppSettings.Appearance.allCases, id: \.self) { choice in
                    let isPicked = settings.appearance == choice
                    Button { settings.appearance = choice } label: {
                        HStack {
                            Text(choice.title)
                            Spacer(minLength: 0)
                            if isPicked {
                                Image(systemName: "checkmark")
                                    .font(Theme.text(.body, .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
            }
            Section {
                Toggle("Helper", isOn: $store.helperOn)
                Toggle("Show likely cards", isOn: $settings.showsLikely)
                    .disabled(!store.helperOn)
                Toggle("Show small numbers", isOn: $settings.showsNumbers)
            } header: {
                Text("Sheet")
            } footer: {
                Text("The Helper fills in everything your entries prove, and circles or crosses out names to match. Likely cards show as an orange ? and are only a good guess. Small numbers count the cards each player has shown: 1 for their first, 2 for their second. They have at least one of the cards with the same number.")
            }
            Section("You") {
                ValueRow("Your name") {
                    TextField("Me", text: $settings.name)
                        .submitLabel(.done)
                }
            }
            Section {
                Toggle("Keep screen on", isOn: $settings.keepsAwake)
                Toggle("Haptics", isOn: $settings.haptics)
            } header: {
                Text("During a game")
            } footer: {
                Text("The screen stays lit while the sheet is open. This uses more battery.")
            }
            FeedbackSection()
            Section {
                NavigationLink { AboutView() } label: {
                    HStack {
                        Text("About Clue Sheet")
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.tertiaryText)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .tint(Theme.accent)
        .noirTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                ConfirmButton("Done") { dismiss() }
            }
        }
    }
}
