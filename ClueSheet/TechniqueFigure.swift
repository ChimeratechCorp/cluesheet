import ClueEngine
import SwiftUI

/// One technique in Help, with a small sheet that plays an example on a loop.
/// With motion turned off, it's a still of the result.
struct TechniqueRow: View {
    let technique: Technique

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityPlayAnimatedImages) private var playsAnimatedImages

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HelpRow(icon: technique.icon, title: technique.title, detail: technique.detail)
            ExamplePicture(technique: technique, isLooping: !reduceMotion && playsAnimatedImages)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Example. " + technique.frameTexts.dropFirst().joined(separator: " "))
        }
    }
}

/// Where an example is, and how long it stays there: long enough to read the
/// step, and a little longer on the answer before it starts over.
@MainActor
@Observable
private final class Clip {
    private(set) var frames: [Technique.Frame] = []
    private(set) var index = 0

    var picture: Technique.Picture? { frames.indices.contains(index) ? frames[index].picture : nil }
    private var isAtEnd: Bool { index == frames.count - 1 }

    func load(_ technique: Technique) async {
        if frames.isEmpty { frames = await TechniqueCache.shared.frames(of: technique) }
    }

    private var pause: Double {
        guard index > 0 else { return 1.2 }
        let words = frames[index].text.split(separator: " ").count
        return max(1.5, 0.4 + 0.2 * Double(words)) + (isAtEnd ? 1.5 : 0)
    }

    /// Goes on from the current step, over and over, until the task is cancelled.
    func loop() async {
        while frames.count > 1 {
            do {
                try await Task.sleep(for: .seconds(pause))
            } catch { return }
            withAnimation(.smooth(duration: isAtEnd ? 0.6 : 0.45)) {
                index = isAtEnd ? 0 : index + 1
            }
        }
    }
}

/// A small sheet with a few words underneath: the example on a loop, running
/// only while it can be seen, or a still of how it ends.
private struct ExamplePicture: View {
    let technique: Technique
    let isLooping: Bool

    @State private var clip = Clip()
    @State private var isVisible = false
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// The most it's enlarged. Past that, it gets wider columns instead.
    private static let largest: CGFloat = 1.15

    private struct Phase: Equatable {
        let isLooping: Bool, isVisible: Bool
    }

    var body: some View {
        let size = TechniqueFigure.size(of: technique)
        VStack(spacing: 10) {
            // Sized by the layout itself, so it's right from the first frame
            // and while the phone folds.
            Group {
                if sizeClass == .regular {
                    // Unfolded, it's as wide as the words above it.
                    Color.clear.frame(height: size.height * Self.largest)
                } else {
                    Color.clear
                        .aspectRatio(size.width / size.height, contentMode: .fit)
                        .frame(maxWidth: size.width * Self.largest)
                }
            }
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in
                    if let picture = isLooping ? clip.picture : clip.frames.last?.picture {
                        let scale = min(Self.largest, proxy.size.width / size.width)
                        let width = proxy.size.width / scale
                        TechniqueFigure(technique: technique, picture: picture, width: width)
                            .scaled(from: CGSize(width: width, height: size.height), by: scale)
                            .transition(.opacity)
                    }
                }
            }
            .animation(.easeOut(duration: 0.25), value: clip.frames.isEmpty)
            .onScrollVisibilityChange(threshold: 0.4) { isVisible = $0 }
            Group {
                if isLooping {
                    StepCaption(technique: technique, index: clip.index)
                } else {
                    Text(technique.resultText)
                        .foregroundStyle(Theme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(Theme.text(.footnote))
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .task(id: Phase(isLooping: isLooping, isVisible: isVisible)) {
            await clip.load(technique)
            if isLooping && isVisible { await clip.loop() }
        }
    }
}

/// The words for the step an example is on. Every step is laid out, so the
/// height never changes as it plays.
private struct StepCaption: View {
    let technique: Technique
    let index: Int

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(Array(technique.frameTexts.enumerated()), id: \.offset) { i, text in
                // The old words leave before the new ones arrive.
                Text(text)
                    .opacity(i == index ? 1 : 0)
                    .animation(i == index ? .easeOut(duration: 0.25).delay(0.18) : .easeIn(duration: 0.15), value: index)
            }
        }
        .foregroundStyle(Theme.primaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The examples, solved one at a time away from the main thread, and kept.
actor TechniqueCache {
    static let shared = TechniqueCache()
    private var solved: [String: [Technique.Frame]] = [:]

    func frames(of technique: Technique) -> [Technique.Frame] {
        if let frames = solved[technique.id] { return frames }
        let frames = technique.frames()
        solved[technique.id] = frames
        return frames
    }

    /// Solves them all ahead of time, so Help opens with nothing left to do.
    nonisolated func warmUp() async {
        for technique in Technique.all where !Task.isCancelled { _ = await frames(of: technique) }
    }
}

private extension View {
    /// Draws at a fixed size, then shrinks or enlarges the result.
    func scaled(from size: CGSize, by scale: CGFloat) -> some View {
        frame(width: size.width, height: size.height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
    }
}

/// Part of a sheet, drawn with the same squares and pen strokes as the real
/// one. What the technique finds is outlined.
struct TechniqueFigure: View {
    let technique: Technique
    let picture: Technique.Picture
    /// How wide to draw it, before scaling: at least as wide as `size(of:)`.
    let width: CGFloat

    private static let nameWidth: CGFloat = 132
    private static let square: CGFloat = 44
    private static let headerHeight: CGFloat = 48
    /// Between suspects, weapons and rooms.
    private static let gap: CGFloat = 6

    /// Room to spare goes mostly to the players' columns.
    private var spare: CGFloat { max(0, width - Self.size(of: technique).width) }
    private var nameWidth: CGFloat { Self.nameWidth + spare * 0.2 }
    private var square: CGFloat { Self.square + spare * 0.8 / CGFloat(technique.owners.count) }

    /// Its smallest size before scaling.
    static func size(of technique: Technique) -> CGSize {
        let kinds = Set(technique.game.edition.cards.filter { technique.cards.contains($0.name) }.map(\.category))
        return CGSize(width: nameWidth + square * CGFloat(technique.owners.count),
                      height: headerHeight + SheetLayout.rowHeight * CGFloat(technique.cards.count)
                          + gap * CGFloat(kinds.count - 1))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(Array(picture.rows.enumerated()), id: \.element.card.id) { index, row in
                if index > 0 && picture.rows[index - 1].card.category != row.card.category {
                    Theme.fill.frame(height: Self.gap)
                }
                self.row(row)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .cardBackground()
    }

    private var header: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: nameWidth)
            ForEach(Array(technique.owners.enumerated()), id: \.element) { index, owner in
                let isMe = owner == technique.game.me
                let known = picture.known[index], hand = technique.game.handSize(owner)
                VStack(spacing: 2) {
                    PlayerHeading(name: isMe ? "Me" : "P\(owner + 1)", isMe: isMe)
                    Text("\(known)/\(hand)")
                        .font(Theme.fixed(11, .medium).monospacedDigit())
                        .foregroundStyle(known == hand ? Theme.primaryText : Theme.secondaryText)
                        .contentTransition(.numericText(value: Double(known)))
                }
                .frame(width: square)
            }
        }
        .frame(height: Self.headerHeight)
        .overlay(alignment: .bottom) { Hairline(color: Theme.accent) }
    }

    private func row(_ row: Technique.Picture.Row) -> some View {
        HStack(spacing: 0) {
            Text(row.card.name)
                .font(Theme.fixed(15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(row.name == .lacks ? Theme.secondaryText : Theme.primaryText)
                .overlay {
                    if row.name != .unknown {
                        NameMarkView(mark: row.name == .has ? .circled : .crossedOut, seed: row.card.name)
                            // It draws itself, so it shouldn't fade in too.
                            .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 12)
                .frame(width: nameWidth, height: SheetLayout.rowHeight, alignment: .leading)
                .overlay { if row.isNameFound { outline } }
            ForEach(row.squares, id: \.owner) { square in
                SquareView(mark: square.mark,
                           turns: square.turns.map { TurnNumber(number: $0.number, isFaded: $0.isFaded) },
                           isLikely: square.isLikely)
                    .frame(width: self.square, height: SheetLayout.rowHeight)
                    .overlay { if square.isFound { outline } }
            }
        }
        .frame(height: SheetLayout.rowHeight)
        .overlay(alignment: .top) { Hairline() }
    }

    private var outline: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return shape.fill(Theme.accent.opacity(0.14))
            .overlay { shape.strokeBorder(Theme.accent, lineWidth: 2) }
            // Clear of the numbers in the corner.
            .padding(0.5)
            .allowsHitTesting(false)
            .transition(.asymmetric(insertion: .scale(scale: 1.12).combined(with: .opacity), removal: .opacity))
    }
}
