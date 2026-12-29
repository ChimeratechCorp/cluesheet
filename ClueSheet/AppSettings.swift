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
        case brass, crimson, steel, verdigris, plum, smoke

        var title: String { rawValue.capitalized }

        var light: UInt32 {
            switch self {
            case .brass: return 0x76561A
            case .crimson: return 0x9B2533
            case .steel: return 0x2F5673
            case .verdigris: return 0x22625E
            case .plum: return 0x6E3A66
            case .smoke: return 0x45454A
            }
        }

        var dark: UInt32 {
            switch self {
            case .brass: return 0xD9B56C
            case .crimson: return 0xEB8088
            case .steel: return 0x8DB4D2
            case .verdigris: return 0x7FBFB6
            case .plum: return 0xCB98C2
            case .smoke: return 0xCFCBC2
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
        accent = Accent(rawValue: saved.string(forKey: "accent") ?? "") ?? .brass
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
