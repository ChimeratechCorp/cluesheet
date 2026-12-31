import SwiftUI
import UIKit

/// Covers the game at once. The keyboard goes too, or the word being typed
/// would still show. Only holding the cover brings the game back.
struct HideButton: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        Button("Hide sheet", systemImage: "eye.slash") {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            store.isHidden = true
        }
        .disabled(store.isHidden)
    }
}

/// Over the sheet, the notes and their pop-ups while they're hidden. Hold it anywhere to go
/// back: a tap is too easy to do by accident.
private struct SheetCover: View {
    let show: () -> Void

    /// Seconds.
    private static let hold = 0.5
    @State private var pressedAt: Date?
    private var isHolding: Bool { pressedAt != nil }
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            PrintBackdrop()
            VStack(spacing: 14) {
                ring
                VStack(spacing: 4) {
                    Text("Sheet hidden").font(Theme.heading(.title2))
                    Text("Hold to show it")
                        .font(Theme.text(.subheadline))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .foregroundStyle(Theme.primaryText)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(Theme.night, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous).strokeBorder(Theme.separator, lineWidth: 1)
            }
        }
        .contentShape(Rectangle())
        // However far the thumb wanders, only lifting it starts over.
        .gesture(PressGesture(pressedAt: $pressedAt))
        .task(id: pressedAt) {
            guard pressedAt != nil else { return }
            try? await Task.sleep(for: .seconds(Self.hold))
            if !Task.isCancelled { show() }
        }
        .onChange(of: scenePhase) { pressedAt = nil }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sheet hidden")
        // VoiceOver's double tap isn't an accident, so there's no wait.
        .accessibilityHint("Shows the sheet")
        .accessibilityAction(.default, show)
        // VoiceOver stays out of what's underneath too.
        .accessibilityAddTraits([.isButton, .isModal])
    }

    /// Fills while the finger is down, and empties when it lets go early.
    private var ring: some View {
        ZStack {
            Circle().stroke(Theme.separator, lineWidth: 5)
            // By the clock, so it keeps pace with the hold even right after
            // a tap: an animation would still be finishing the last one.
            if let pressedAt {
                TimelineView(.animation) { context in
                    let filled = min(1, max(0, context.date.timeIntervalSince(pressedAt) / Self.hold))
                    Circle()
                        .trim(from: 0, to: filled)
                        .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        // A round end would show as a dot before it starts.
                        .opacity(filled > 0 ? 1 : 0)
                }
                // A new ring for every press, while the last one fades. In
                // front, or it would fade behind the gray one.
                .id(pressedAt)
                .transition(.asymmetric(insertion: .identity, removal: .opacity))
                .zIndex(1)
            }
            Image(systemName: "eye")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(isHolding ? Theme.accent : Theme.secondaryText)
        }
        .frame(width: 76, height: 76)
        .animation(.easeOut(duration: 0.25), value: isHolding)
    }
}

/// When a finger went down, until it lifts. It has the touch from the start, or
/// a pop-up would take a thumb sliding down for a swipe to close it.
private struct PressGesture: UIGestureRecognizerRepresentable {
    @Binding var pressedAt: Date?

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.allowableMovement = .infinity
        return press
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        switch press.state {
        case .began: pressedAt = .now
        case .ended, .cancelled, .failed: pressedAt = nil
        default: break
        }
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
