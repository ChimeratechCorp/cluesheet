import SwiftUI
import UIKit

/// The player's choices on the settings screen, kept between launches.
/// (The Helper switch lives in `GameStore`, next to the solver it controls.)
@MainActor
@Observable
final class AppSettings {
    enum Appearance: String, CaseIterable {
        case system, light, dark

        var title: String {
            switch self {
            case .system: return "Automatic"
            case .light: return "Light"
            case .dark: return "Dark"
            }
        }
    }

    /// What to call you in new games.
    var name: String { didSet { save(name, "yourName") } }
    /// Whether squares show a "?" for a card a player probably has.
    var showsLikely: Bool { didSet { save(showsLikely, "showsLikely") } }
    var haptics: Bool { didSet { save(haptics, "haptics") } }
    var appearance: Appearance {
        didSet {
            save(appearance.rawValue, "appearance")
            applyAppearance()
        }
    }

    init() {
        let saved = UserDefaults.standard
        name = saved.string(forKey: "yourName") ?? "Me"
        showsLikely = saved.object(forKey: "showsLikely") as? Bool ?? true
        haptics = saved.object(forKey: "haptics") as? Bool ?? true
        appearance = Appearance(rawValue: saved.string(forKey: "appearance") ?? "") ?? .system
    }

    /// Set on the window, so pop-ups and menus change along with the rest.
    func applyAppearance() {
        let style: UIUserInterfaceStyle
        switch appearance {
        case .system: style = .unspecified
        case .light: style = .light
        case .dark: style = .dark
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }

    private func save(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }
}

extension View {
    /// A light tap when `trigger` changes, unless haptics are off.
    func tapFeedback<T: Equatable>(_ trigger: T, enabled: Bool) -> some View {
        sensoryFeedback(trigger: trigger) { _, _ in enabled ? .selection : nil }
    }
}
