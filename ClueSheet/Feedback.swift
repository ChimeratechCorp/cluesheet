import SwiftUI
import UIKit

/// The two emails the app can start. Nothing is sent until the player
/// presses Send in their own mail app, and everything in it is in plain
/// sight there.
enum Feedback: CaseIterable, Identifiable {
    case idea, bug

    /// Where they go. The only place to change it.
    static let address = "robertclaycruz@icloud.com"

    /// The number in the app's App Store link. Nil until it's in the store;
    /// then Rate Clue Sheet opens its page, ready to write a review.
    static let appStoreID: String? = nil

    static var ratingPage: URL? {
        appStoreID.flatMap { URL(string: "https://apps.apple.com/app/id\($0)?action=write-review") }
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .idea: return "Send Feedback"
        case .bug: return "Report a Bug"
        }
    }

    var icon: String {
        switch self {
        case .idea: return "envelope"
        case .bug: return "ladybug"
        }
    }

    var subject: String {
        switch self {
        case .idea: return "Clue Sheet feedback"
        case .bug: return "Clue Sheet bug report"
        }
    }

    /// `game` says which version is being played and how many players, never
    /// anyone's name or cards.
    @MainActor
    func body(game: String?) -> String {
        let device = UIDevice.current
        var details = [
            "Clue Sheet \(Self.appVersion)",
            "\(Self.model), iOS \(device.systemVersion)",
        ]
        if self == .bug, let game { details.append(game) }
        let opening: String
        switch self {
        case .idea: opening = "\n\n"
        case .bug: opening = "What happened?\n\n\nWhat did you expect?\n\n\nHow can I make it happen again?\n\n\n"
        }
        return opening + "---\n" + details.joined(separator: "\n")
    }

    /// Opens in whichever mail app the player has chosen as their default.
    @MainActor
    func url(game: String?) -> URL? {
        // Mail apps show a "+" as typed, so spaces have to be %20, and a "&"
        // in the text would end it early.
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        func encoded(_ text: String) -> String {
            text.replacingOccurrences(of: "\n", with: "\r\n")
                .addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        }
        return URL(string: "mailto:\(Self.address)?subject=\(encoded(subject))&body=\(encoded(body(game: game)))")
    }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String
        return build.map { "\(version) (\($0))" } ?? version
    }

    /// The hardware name, such as "iPhone18,1": UIDevice only says "iPhone".
    private static var model: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

/// The Feedback section of Settings.
struct FeedbackSection: View {
    @Environment(GameStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var showingAddress = false
    @State private var showingNotInStore = false

    var body: some View {
        Section {
            ForEach(Feedback.allCases) { kind in
                row(kind.title, icon: kind.icon) { write(kind) }
            }
            row("Rate Clue Sheet", icon: "star", action: rate)
                .alert("Not in the App Store yet", isPresented: $showingNotInStore) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Once Clue Sheet is there, this opens its page so you can rate it.")
                }
        } header: {
            Text("Feedback")
        } footer: {
            Text("Feedback and bug reports open an email for you to finish and send. It includes your app, iOS and iPhone versions. A bug report adds the Clue version and number of players.")
                .alert("No mail app is set up", isPresented: $showingAddress) {
                    Button("Copy Address") { UIPasteboard.general.string = Feedback.address }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("You can write to \(Feedback.address) from any email account.")
                }
        }
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
    }

    private func rate() {
        if let page = Feedback.ratingPage { openURL(page) } else { showingNotInStore = true }
    }

    private func write(_ kind: Feedback) {
        let game = store.game.map { "\($0.edition.name), \($0.players.count) players" }
        guard let url = kind.url(game: game) else { return }
        openURL(url) { opened in
            if !opened { showingAddress = true }
        }
    }
}
