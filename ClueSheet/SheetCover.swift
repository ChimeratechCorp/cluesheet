import SwiftUI
import UIKit

/// Covers the game at once, and brings it back. The keyboard goes too, or the
/// word being typed would still show.
struct HideButton: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        Button(store.isHidden ? "Show sheet" : "Hide sheet", systemImage: store.isHidden ? "eye" : "eye.slash") {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            store.isHidden.toggle()
        }
    }
}

/// Over the sheet, the notes and their pop-ups while they're hidden. Tap anywhere to go back.
private struct SheetCover: View {
    let show: () -> Void

    var body: some View {
        Button(action: show) {
            ZStack {
                NightBackdrop()
                VStack(spacing: 4) {
                    Text("Sheet hidden").font(Theme.heading(.title2))
                    Text("Tap anywhere to show it")
                        .font(Theme.text(.subheadline))
                        .foregroundStyle(Theme.secondaryText)
                }
                .foregroundStyle(Theme.primaryText)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(Theme.night, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .accessibilityLabel("Sheet hidden. Show it")
        // VoiceOver stays out of what's underneath too.
        .accessibilityAddTraits(.isModal)
    }
}

private struct CoveredWhenHidden: ViewModifier {
    let isOn: Bool
    @Environment(GameStore.self) private var store

    func body(content: Content) -> some View {
        let isHidden = isOn && store.isHidden
        content
            .allowsHitTesting(!isHidden)
            .accessibilityHidden(isHidden)
            .overlay {
                if isHidden {
                    SheetCover { store.isHidden = false }
                }
            }
            .toolbarColorScheme(isHidden ? .dark : nil, for: .navigationBar, .bottomBar)
    }
}

extension View {
    /// Covers this whenever the player has hidden the game.
    func coveredWhenHidden(_ isOn: Bool = true) -> some View {
        modifier(CoveredWhenHidden(isOn: isOn))
    }
}
