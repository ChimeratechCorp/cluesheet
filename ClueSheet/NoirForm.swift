import SwiftUI

/// A form in the app's own shapes. The system's Form rounds its cards far
/// more than the rest of the app, with no way to change it, so this lays out
/// the same `Section`s as cards that match the sheet.
struct NoirForm<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(sections: content) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        if !section.header.isEmpty {
                            section.header
                                .font(Theme.heading(.subheadline))
                                .foregroundStyle(Theme.secondaryText)
                                .padding(.leading, 6)
                                .accessibilityAddTraits(.isHeader)
                        }
                        if !section.content.isEmpty { rows(section.content) }
                        if !section.footer.isEmpty {
                            section.footer
                                .font(Theme.text(.footnote))
                                .foregroundStyle(Theme.secondaryText)
                                .padding(.horizontal, 6)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SheetLayout.margin)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .cleanTop()
    }

    private func rows(_ rows: SubviewsCollection) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                row
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                if row.id != rows.last?.id {
                    Hairline()
                        .padding(.leading, 16)
                }
            }
        }
        .foregroundStyle(Theme.primaryText)
        .cardBackground()
    }
}

/// A choice with its name on the left and a menu on the right. `value` is the
/// choice in words.
struct PickRow<Value: Hashable, Options: View>: View {
    let title: String
    let value: String
    @Binding var selection: Value
    @ViewBuilder var options: Options
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ title: String, value: String, selection: Binding<Value>, @ViewBuilder options: () -> Options) {
        self.title = title
        self.value = value
        _selection = selection
        self.options = options()
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            // The largest text needs a line for each.
            VStack(alignment: .leading, spacing: 4) {
                label
                menu(alignment: .leading)
            }
        } else {
            HStack(spacing: 12) {
                label
                    .layoutPriority(2)
                Spacer(minLength: 0)
                menu(alignment: .trailing)
                    // Ahead of the spacer, so it wraps only when it must.
                    .layoutPriority(1)
                    .padding(.vertical, -6)
            }
        }
    }

    private var label: some View {
        Text(title).accessibilityHidden(true)
    }

    /// The system's own menu button always uses the system font, and cuts
    /// off a second line.
    private func menu(alignment: Alignment) -> some View {
        Menu {
            Picker(title, selection: $selection) { options }
                .pickerStyle(.inline)
                .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                Text(value)
                    .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote)
                    .accessibilityHidden(true)
            }
            .font(Theme.text(.body))
            .foregroundStyle(Theme.accent)
            // On the right it stays as narrow as its words, so the menu
            // opens beside them.
            .frame(maxWidth: alignment == .leading ? .infinity : nil, minHeight: 44, alignment: alignment)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

/// A name on the left and something to read or type on the right.
struct ValueRow<Value: View>: View {
    let title: String
    @ViewBuilder var value: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ title: String, @ViewBuilder value: () -> Value) {
        self.title = title
        self.value = value()
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                value.multilineTextAlignment(.leading)
            }
        } else {
            HStack(spacing: 12) {
                Text(title)
                Spacer(minLength: 0)
                value.multilineTextAlignment(.trailing)
            }
        }
    }
}

/// A stepper whose label is in the app's text color. The color isn't set on
/// the stepper itself, because it would darken the buttons too.
struct CountStepper: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>

    init(_ title: LocalizedStringKey, value: Binding<Int>, in range: ClosedRange<Int>) {
        self.title = title
        _value = value
        self.range = range
    }

    var body: some View {
        Stepper(value: $value, in: range) {
            Text(title).foregroundStyle(Theme.primaryText)
        }
        .foregroundStyle(Color.primary)
    }
}

/// A screen that slides up over the rest. The color goes on the pop-up itself,
/// so no white shows at its edges while the phone folds or turns.
struct PopUp<Content: View>: View {
    /// It shows part of the game, so it can be hidden like the sheet. What
    /// was typed or picked is still there afterwards.
    var canHide = false
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .coveredWhenHidden(canHide)
                .modifier(HideInBar(isOn: canHide))
        }
            .font(Theme.text(.body))
            .presentationBackground(Theme.background)
    }
}

/// The eye on a pop-up: low in the bar on the right edge, by the thumb, or on
/// top where the bar runs across.
private struct HideInBar: ViewModifier {
    let isOn: Bool
    @Environment(\.toolbarVerticalEdge) private var barEdge

    func body(content: Content) -> some View {
        content.toolbar {
            if isOn {
                ToolbarItem(placement: barEdge == nil ? .primaryAction : .bottomBar) { HideButton() }
                    .visibilityPriority(.high)
            }
        }
    }
}

/// The check mark that closes or saves a pop-up. White has to stand out on
/// it, so in dark mode it's a deeper brass than the rest.
struct ConfirmButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(title, systemImage: "checkmark", action: action)
            .tint(Theme.deepAccent)
    }
}

extension View {
    /// A screen's title, in the same letters as the headings.
    func noirTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            // Scrolling one pane would hide the title and move the other pane.
            .toolbarMinimizationBehavior(.never, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title)
                        .font(Theme.heading(.headline))
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(1)
                }
            }
            .modifier(CardHeader(title: title))
    }

    /// Keeps what scrolls away from showing above the top of its pane.
    func cleanTop() -> some View {
        scrollEdgeEffectHidden(true, for: .top)
            .overlay(alignment: .top) {
                Color.clear
                    .frame(height: 1)
                    .background(Theme.background, ignoresSafeAreaEdges: .top)
                    .allowsHitTesting(false)
            }
    }
}
