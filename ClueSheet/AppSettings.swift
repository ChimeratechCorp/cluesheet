import SwiftUI
import UIKit

/// The player's choices on the settings screen, kept between launches.
/// (The Helper switch lives in `GameStore`, next to the solver it controls.)
@MainActor
@Observable
final class AppSettings {
    /// One set for the whole app.
    static let shared = AppSettings()

    enum Appearance: String, CaseIterable {
        case system, light, dark

        var title: String {
            switch self {
            case .system: return "Match System"
            case .light: return "Light"
            case .dark: return "Dark"
            }
        }
    }

    /// What to call you in new games.
    var name: String { didSet { save(name, "yourName") } }
    /// Whether squares show a "?" for a card a player probably has.
    var showsLikely: Bool { didSet { save(showsLikely, "showsLikely") } }
    /// Whether squares show the small numbers.
    var showsNumbers: Bool { didSet { save(showsNumbers, "showsNumbers") } }
    /// Whether the phone stays lit while the sheet is open.
    var keepsAwake: Bool { didSet { save(keepsAwake, "keepsAwake") } }
    /// Whether Notes, History and Tips sit beside the sheet on the unfolded
    /// screen. Without them the sheet has the whole width.
    var showsPanel: Bool { didSet { save(showsPanel, "showsPanel") } }
    /// The colors picked for players, by name (see PlayerColor.swift).
    var playerColors: [String: String] { didSet { save(playerColors, "playerColors") } }
    var haptics: Bool { didSet { save(haptics, "haptics") } }
    var appearance: Appearance {
        didSet {
            save(appearance.rawValue, "appearance")
            applyAppearance()
        }
    }

    private init() {
        let saved = UserDefaults.standard
        name = saved.string(forKey: "yourName") ?? "Me"
        showsLikely = saved.object(forKey: "showsLikely") as? Bool ?? true
        showsNumbers = saved.object(forKey: "showsNumbers") as? Bool ?? true
        keepsAwake = saved.bool(forKey: "keepsAwake")
        showsPanel = saved.object(forKey: "showsPanel") as? Bool ?? true
        playerColors = saved.dictionary(forKey: "playerColors") as? [String: String] ?? [:]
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
