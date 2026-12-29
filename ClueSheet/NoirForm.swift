import SwiftUI

/// A form in the app's own shapes. The system's Form rounds its cards far
/// more than the rest of the app, with no way to change it, so this lays out
/// the same `Section`s as square-cut cards with serif headings.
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
                                .font(.footnote)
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

/// A choice with its name on the left and a menu on the right.
struct PickRow<Value: Hashable, Options: View>: View {
    let title: String
    @Binding var selection: Value
    @ViewBuilder var options: Options

    init(_ title: String, selection: Binding<Value>, @ViewBuilder options: () -> Options) {
        self.title = title
        _selection = selection
        self.options = options()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Picker(title, selection: $selection) { options }
                .pickerStyle(.menu)
                .labelsHidden()
                .tint(Theme.accent)
                // The menu button's own padding would push it off the edge.
                .padding(.trailing, -12)
                .padding(.vertical, -6)
        }
    }
}

/// A name on the left and something to read or type on the right.
struct ValueRow<Value: View>: View {
    let title: String
    @ViewBuilder var value: Value

    init(_ title: String, @ViewBuilder value: () -> Value) {
        self.title = title
        self.value = value()
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
            Spacer(minLength: 0)
            value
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
    /// A screen's title, in the same serif as the headings.
    func noirTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .title) {
                    Text(title)
                        .font(Theme.heading(.headline))
                        .foregroundStyle(Theme.primaryText)
                        .lineLimit(1)
                }
            }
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
