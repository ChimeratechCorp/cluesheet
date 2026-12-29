import SwiftUI
import UIKit

/// The player's choices on the settings screen, kept between launches.
/// (The Helper switch lives in `GameStore`, next to the solver it controls.)
@MainActor
@Observable
final class AppSettings {
    /// One set for the whole app, so `Theme` can read the chosen colour.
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

    /// The colour of buttons, your column and the numbers. Each is dark enough
    /// for white text in light mode and pale enough for black in dark mode.
    /// Green and orange are left out: on the sheet they mean "has it" and "?".
    enum Accent: String, CaseIterable {
        case indigo, blue, teal, red, pink, graphite

        var title: String { rawValue.capitalized }

        var light: UInt32 {
            switch self {
            case .indigo: return 0x4F46E5
            case .blue: return 0x0062CC
            case .teal: return 0x00737D
            case .red: return 0xC62839
            case .pink: return 0xC2257A
            case .graphite: return 0x48484A
            }
        }

        var dark: UInt32 {
            switch self {
            case .indigo: return 0x8B8CFF
            case .blue: return 0x5AB0FF
            case .teal: return 0x4FD0DA
            case .red: return 0xFF7A85
            case .pink: return 0xFF85BF
            case .graphite: return 0xD1D1D6
            }
        }
    }

    /// What to call you in new games.
    var name: String { didSet { save(name, "yourName") } }
    /// Whether squares show a "?" for a card a player probably has.
    var showsLikely: Bool { didSet { save(showsLikely, "showsLikely") } }
    /// Whether squares show the small turn numbers.
    var showsNumbers: Bool { didSet { save(showsNumbers, "showsNumbers") } }
    /// Whether the phone stays lit while the sheet is open.
    var keepsAwake: Bool { didSet { save(keepsAwake, "keepsAwake") } }
    var accent: Accent { didSet { save(accent.rawValue, "accent") } }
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
        accent = Accent(rawValue: saved.string(forKey: "accent") ?? "") ?? .indigo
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
