import SwiftUI

extension View {
    /// Slides a pop-up over the rest, wider than the system's own, which
    /// stops at two thirds of the unfolded screen. Folded, it looks the same
    /// as the others.
    func widePopUp(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> some View) -> some View {
        modifier(WidePopUp(isPresented: isPresented, popUp: content))
    }
}

/// A clear cover with a card on it. It stays one and the same card while the
/// phone folds, so what's open in it stays open.
private struct WidePopUp<PopUp: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let popUp: () -> PopUp

    /// The clear cover is there, and the card is up on it.
    @State private var isCovered = false
    @State private var isUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: Binding { isCovered } set: { if !$0 { isPresented = false } }) {
                WideCard(isUp: isUp, close: { isPresented = false }, content: popUp)
                    .presentationBackground(.clear)
                    .task {
                        // Laid out first, or its words would stretch into
                        // place on the way up.
                        try? await Task.sleep(for: .milliseconds(20))
                        if isPresented { withAnimation(motion) { isUp = true } }
                    }
            }
            .onChange(of: isPresented, initial: true) { _, isPresented in
                if isPresented {
                    // Back up, if it was still on its way out.
                    if isCovered { withAnimation(motion) { isUp = true } } else { cover(true) }
                } else if isCovered {
                    withAnimation(motion) { isUp = false } completion: {
                        if !self.isPresented { cover(false) }
                    }
                }
            }
    }

    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.38) }

    /// Without the system's slide, which would bring the dimming along.
    private func cover(_ isCovered: Bool) {
        var now = Transaction()
        now.disablesAnimations = true
        withTransaction(now) { self.isCovered = isCovered }
    }
}

private struct WideCard<Content: View>: View {
    let isUp: Bool
    let close: () -> Void
    @ViewBuilder let content: () -> Content

    /// How far a finger has pulled it down by its title.
    @State private var pulled: CGFloat = 0
    @GestureState private var isPulling = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { safe in
            let margins = margins(clearOf: safe.safeAreaInsets)
            let shape = UnevenRoundedRectangle(cornerRadii: corners(isSideways: safe.size.width > safe.size.height), style: .continuous)
            ZStack {
                Color.black.opacity(isUp ? 0.22 : 0)
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
                screens
                    .transaction(value: isUp) { $0.animation = nil }
                    .background(Theme.background)
                    .clipShape(shape)
                    // On black the edge would be lost.
                    .overlay { shape.stroke(Theme.primaryText.opacity(colorScheme == .dark ? 0.14 : 0), lineWidth: 1) }
                    .shadow(color: .black.opacity(isUp ? 0.18 : 0), radius: 24, y: 8)
                    .padding(margins)
                    .visualEffect { [isUp, reduceMotion, pulled] card, proxy in
                        card
                            .offset(y: isUp || reduceMotion ? pulled : proxy.size.height)
                            .opacity(isUp || !reduceMotion ? 1 : 0)
                    }
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .accessibilityAction(.escape, close)
        // Also when something interrupts the pull.
        .onChange(of: isPulling) {
            if !isPulling { withAnimation(.smooth(duration: 0.3)) { pulled = 0 } }
        }
    }

    private var isWide: Bool { sizeClass == .regular }

    private var screens: some View {
        NavigationStack {
            content()
                .toolbar {
                    if !isWide {
                        ToolbarItem(placement: .confirmationAction) {
                            ConfirmButton("Done", action: close)
                        }
                    }
                }
        }
        .font(Theme.text(.body))
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 64)
                .contentShape(Rectangle())
                // Clear of the buttons in the corners.
                .padding(.horizontal, 76)
                .gesture(pull)
                .accessibilityHidden(true)
        }
        .environment(\.closeCard, isWide ? CloseCard(action: close) : nil)
    }

    /// Pulling the title down closes it, like the system's.
    private var pull: some Gesture {
        DragGesture(coordinateSpace: .global)
            .updating($isPulling) { _, isPulling, _ in isPulling = true }
            .onChanged { pulled = max(0, $0.translation.height) }
            .onEnded { drag in
                if drag.predictedEndTranslation.height > 200 { close() }
            }
    }

    /// Folded, it follows the phone: nearly square along the hinge, round on
    /// the other side.
    private func corners(isSideways: Bool) -> RectangleCornerRadii {
        isWide
            ? RectangleCornerRadii(topLeading: 28, bottomLeading: 28, bottomTrailing: 28, topTrailing: 28)
            : RectangleCornerRadii(topLeading: isSideways ? 44 : 12, topTrailing: 44)
    }

    /// Unfolded, the same on both sides, and clear of the clock.
    private func margins(clearOf insets: EdgeInsets) -> EdgeInsets {
        guard isWide else { return EdgeInsets(top: 11, leading: 11, bottom: 0, trailing: 11) }
        let side = max(insets.leading, insets.trailing, 24)
        return EdgeInsets(top: max(insets.top, 24), leading: side, bottom: 24, trailing: side)
    }
}

/// Closes the wide card it was made for. That never changes while the card is
/// open, so any two count as equal and don't redraw what's on the card.
struct CloseCard: Equatable {
    let action: () -> Void

    static func == (_: CloseCard, _: CloseCard) -> Bool { true }
}

extension EnvironmentValues {
    /// Closes the wide card this is on, if it's on one.
    @Entry var closeCard: CloseCard?
    /// Opened from a card's first screen, so it goes back rather than closes.
    @Entry var isPushedInCard = false
}

/// The title of a screen on a wide card, with its button. The system would put
/// them along the edges of the phone instead, outside the card.
struct CardHeader: ViewModifier {
    let title: String
    @Environment(\.closeCard) private var closeCard
    @Environment(\.isPushedInCard) private var isPushed
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .toolbarVisibility(closeCard == nil ? .automatic : .hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let closeCard {
                    ZStack {
                        Text(title)
                            .font(Theme.heading(.headline))
                            .foregroundStyle(Theme.primaryText)
                            .accessibilityAddTraits(.isHeader)
                            .allowsHitTesting(false)
                        HStack {
                            if isPushed {
                                Button("Back", systemImage: "chevron.backward") { dismiss() }
                                    .buttonStyle(.glass)
                                Spacer()
                            } else {
                                Spacer()
                                ConfirmButton("Done", action: closeCard.action)
                                    .buttonStyle(.glassProminent)
                            }
                        }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .font(.title3.weight(.medium))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 76)
                    .background(Theme.background)
                }
            }
    }
}
