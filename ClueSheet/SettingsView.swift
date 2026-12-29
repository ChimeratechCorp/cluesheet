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
            Section {
                Toggle("Helper", isOn: $store.helperOn)
                Toggle("Show likely cards", isOn: $settings.showsLikely)
                    .disabled(!store.helperOn)
            } header: {
                Text("Solver")
            } footer: {
                Text("The Helper fills in everything your entries prove. Likely cards show as an orange ? and are only a good guess.")
            }
            Section("You") {
                LabeledContent("Your name") {
                    TextField("Me", text: $settings.name)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                }
            }
            Section("Look and feel") {
                Picker("Appearance", selection: $settings.appearance) {
                    ForEach(AppSettings.Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("Haptics", isOn: $settings.haptics)
            }
            Section {
                NavigationLink("How to use the sheet") { HelpView() }
                LabeledContent("App version", value: Self.appVersion)
            } footer: {
                Text("An unofficial companion for the board game. Not made or endorsed by the makers of Clue, Cluedo or any version listed.")
            }
        }
        .tint(Theme.accent)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", systemImage: "checkmark") { dismiss() }
            }
        }
    }

    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}

/// What every mark means and how to make it.
struct HelpView: View {
    var body: some View {
        List {
            Section("On the sheet") {
                row("checkmark.circle.fill", Theme.has, "Has the card", "Tap any square to enter what you know.")
                row("xmark", Theme.secondaryText, "Doesn't have it", "Tap the square to see why.")
                row("questionmark", Color(uiColor: .systemOrange), "Probably has it", "A good guess, not proof.")
                row("number", Theme.accent, "Small numbers",
                    "On that turn, the player showed one of the cards with the number. Tap a square to write your own.")
            }
            Section("During the game") {
                row("plus", Theme.accent, "Log each turn", "Pick the three cards and who showed one. The rest is worked out for you.")
                row("lightbulb.fill", Color(uiColor: .systemOrange), "Tips", "What to ask next, and why.")
                row("clock", Theme.accent, "History", "Swipe an entry to delete a mistake.")
                row("scribble", Theme.primaryText, "Card names", "Tap a name to cross it out, again to circle it, again to clear it.")
            }
        }
        .navigationTitle("How to Use the Sheet")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ icon: String, _ color: Color, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 26, height: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
