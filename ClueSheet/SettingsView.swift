import SwiftUI

/// Settings, from the cog on the title screen or the game's ⋯ menu.
struct SettingsView: View {
    @Environment(GameStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var store = store
        @Bindable var settings = settings
        Form {
            Group {
                Section("Appearance") {
                    Picker("Appearance", selection: $settings.appearance) {
                        ForEach(AppSettings.Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    AccentPicker(choice: $settings.accent)
                }
                Section {
                    Toggle("Helper", isOn: $store.helperOn)
                    Toggle("Show likely cards", isOn: $settings.showsLikely)
                        .disabled(!store.helperOn)
                    Toggle("Show small numbers", isOn: $settings.showsNumbers)
                } header: {
                    Text("Sheet")
                } footer: {
                    Text("The Helper fills in everything your entries prove, and circles or crosses out names to match. Likely cards show as an orange ? and are only a good guess. Small numbers are the turns when a player may have shown that card.")
                }
                Section("You") {
                    LabeledContent("Your name") {
                        TextField("Me", text: $settings.name)
                            .multilineTextAlignment(.trailing)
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
                    LabeledContent("App version", value: Feedback.appVersion)
                } footer: {
                    Text("An unofficial companion for the board game. Not made or endorsed by the makers of Clue, Cluedo or any version listed.")
                }
            }
            .listRowBackground(Theme.card)
        }
        .tint(Theme.accent)
        .noirList()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", systemImage: "checkmark") { dismiss() }
            }
        }
    }
}

/// A row of colours to pick the accent from.
private struct AccentPicker: View {
    @Binding var choice: AppSettings.Accent

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Color")
            HStack(spacing: 0) {
                ForEach(AppSettings.Accent.allCases, id: \.self) { accent in
                    let isPicked = accent == choice
                    Button { choice = accent } label: {
                        Circle()
                            .fill(Theme.color(of: accent))
                            .frame(width: 30, height: 30)
                            .overlay {
                                if isPicked {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Theme.onAccent)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    // Without this, a tap anywhere in the row presses them all.
                    .buttonStyle(.borderless)
                    .accessibilityLabel(accent.title)
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
            }
        }
    }
}
