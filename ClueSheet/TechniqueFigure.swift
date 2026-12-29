import ClueEngine
import SwiftUI

/// One technique in Help, with a small sheet. The ones that take several
/// steps loop by themselves; the simple ones are a still of the result. Tap
/// for a larger one with every step.
struct TechniqueRow: View {
    let technique: Technique

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityPlayAnimatedImages) private var playsAnimatedImages

    var body: some View {
        NavigationLink {
            TechniqueView(technique: technique)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HelpRow(icon: technique.icon, title: technique.title, detail: technique.detail)
                ExamplePicture(technique: technique,
                               isLooping: technique.isBestInMotion && !reduceMotion && playsAnimatedImages)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows an example, step by step")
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
    var isAtEnd: Bool { index == frames.count - 1 }

    func load(_ technique: Technique) async {
        if frames.isEmpty { frames = await TechniqueCache.frames(of: technique) }
    }

    func show(_ i: Int, animated: Bool) {
        guard frames.indices.contains(i) else { return }
        withAnimation(!animated ? nil : i == 0 ? .easeInOut(duration: 0.5) : .snappy(duration: 0.35)) { index = i }
    }

    private var pause: Double {
        guard index > 0 else { return 0.6 }
        let words = frames[index].text.split(separator: " ").count
        return max(1.2, 0.3 + 0.2 * Double(words)) + (isAtEnd ? 1.5 : 0)
    }

    /// Goes on from the current step, over and over, until the task is cancelled.
    func loop(animated: Bool) async {
        while frames.count > 1 {
            do {
                try await Task.sleep(for: .seconds(pause))
            } catch { return }
            show(isAtEnd ? 0 : index + 1, animated: animated)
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
    @State private var width: CGFloat = 0

    private struct Phase: Equatable {
        let isLooping: Bool, isVisible: Bool
    }

    var body: some View {
        let size = TechniqueFigure.size(of: technique)
        let scale = min(1, max(0.3, width / size.width))
        VStack(spacing: 10) {
            ZStack {
                if let picture = isLooping ? clip.picture : clip.frames.last?.picture {
                    TechniqueFigure(technique: technique, picture: picture).scaled(from: size, by: scale)
                }
            }
            .frame(width: size.width * scale, height: size.height * scale)
            .onScrollVisibilityChange(threshold: 0.3) { isVisible = $0 }
            Group {
                if isLooping {
                    StepCaption(technique: technique, index: clip.index)
                } else {
                    Text(technique.caption)
                        .foregroundStyle(Theme.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(.footnote)
            .multilineTextAlignment(.center)
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task(id: Phase(isLooping: isLooping, isVisible: isVisible)) {
            await clip.load(technique)
            if isLooping && isVisible { await clip.loop(animated: true) }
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
                Text(text)
                    .opacity(i == index ? 1 : 0)
            }
        }
        .foregroundStyle(Theme.primaryText)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The larger example, on a loop with every step beside or under it. Tap a
/// step to stop there.
struct TechniqueView: View {
    let technique: Technique

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityPlayAnimatedImages) private var playsAnimatedImages
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var clip = Clip()
    @State private var isPlaying = false
    @State private var width: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var position = ScrollPosition(edge: .top)

    private var size: CGSize { TechniqueFigure.size(of: technique) }
    /// Room for the steps beside the sheet. The largest text needs the full width.
    private var isWide: Bool { width > size.width + 260 && !typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(technique.title)
                        .font(Theme.heading(.title2))
                        .foregroundStyle(Theme.primaryText)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    playButton
                }
                let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
                    : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    VStack(spacing: 12) {
                        // Under a tall sheet the list can be off the screen,
                        // so the words for this step go on top. At the largest
                        // text sizes they'd push the sheet off instead.
                        if !isWide && !typeSize.isAccessibilitySize {
                            StepCaption(technique: technique, index: clip.index)
                                .font(.subheadline)
                                .multilineTextAlignment(.center)
                        }
                        figure
                    }
                    .accessibilityHidden(true)
                    steps
                }
                Text(technique.detail)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .padding(20)
        }
        .scrollPosition($position)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .background(Theme.background.ignoresSafeArea())
        .cleanTop()
        .noirTitle("Example")
        .task {
            guard clip.frames.isEmpty else { return }
            await clip.load(technique)
            // With motion turned off, it opens on the answer and waits.
            if reduceMotion || !playsAnimatedImages {
                clip.show(clip.frames.count - 1, animated: false)
            } else {
                isPlaying = true
            }
        }
        .task(id: isPlaying) {
            if isPlaying { await clip.loop(animated: !reduceMotion) }
        }
    }

    private var figure: some View {
        // As large as fits without scrolling, up to a third over the size on
        // the real sheet, but not so short that it's hard to read.
        let room = isWide ? width - 260 : width
        let tall = max(0.75, (height - (isWide ? 100 : 140)) / size.height)
        let scale = max(0.5, min(1.35, room / size.width, tall))
        return ZStack {
            if let picture = clip.picture {
                TechniqueFigure(technique: technique, picture: picture).scaled(from: size, by: scale)
            }
        }
        .frame(width: size.width * scale, height: size.height * scale)
        .frame(minWidth: isWide ? nil : 0, maxWidth: isWide ? nil : .infinity)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(technique.frameTexts.enumerated().dropFirst()), id: \.offset) { i, text in
                let isCurrent = i == clip.index
                Button {
                    isPlaying = false
                    clip.show(i, animated: !reduceMotion)
                    // Back to the sheet, if the step was below it.
                    withAnimation(reduceMotion ? nil : .snappy) { position.scrollTo(edge: .top) }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i)")
                            .font(.footnote.weight(.bold).monospacedDigit())
                            .foregroundStyle(isCurrent ? Theme.accent : Theme.secondaryText)
                            .frame(minWidth: 14)
                            .accessibilityHidden(true)
                        Text(text)
                            .font(.subheadline)
                            .foregroundStyle(isCurrent ? Theme.primaryText : Theme.secondaryText)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .background(isCurrent ? Theme.accent.opacity(0.14) : .clear,
                                in: RoundedRectangle(cornerRadius: Theme.smallRadius, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
    }

    private var playButton: some View {
        Button(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill") {
            if !isPlaying && clip.isAtEnd { clip.show(0, animated: !reduceMotion) }
            isPlaying.toggle()
        }
        .labelStyle(.iconOnly)
        .font(.title3)
        .foregroundStyle(Theme.accent)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .buttonStyle(.plain)
    }
}

/// Examples already solved, so Help opens quickly the next time. Solving is
/// done away from the main thread.
@MainActor
private enum TechniqueCache {
    private static var solving: [String: Task<[Technique.Frame], Never>] = [:]

    static func frames(of technique: Technique) async -> [Technique.Frame] {
        let task = solving[technique.id] ?? Task.detached { technique.frames() }
        solving[technique.id] = task
        return await task.value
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

    private static let nameWidth: CGFloat = 132
    private static let square: CGFloat = 44
    private static let headerHeight: CGFloat = 48
    /// Between suspects, weapons and rooms.
    private static let gap: CGFloat = 6

    /// Its size before scaling. Every part has a fixed size.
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
            Color.clear.frame(width: Self.nameWidth)
            ForEach(Array(technique.owners.enumerated()), id: \.element) { index, owner in
                let isMe = owner == technique.game.me
                let known = picture.known[index], hand = technique.game.handSize(owner)
                VStack(spacing: 2) {
                    Text(isMe ? "Me" : "P\(owner + 1)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isMe ? Theme.onAccent : Theme.secondaryText)
                        .frame(width: 26, height: 24)
                        .background(isMe ? Theme.accent : Theme.fill,
                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    Text("\(known)/\(hand)")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(known == hand ? Theme.has : Theme.secondaryText)
                }
                .frame(width: Self.square)
            }
        }
        .frame(height: Self.headerHeight)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func row(_ row: Technique.Picture.Row) -> some View {
        HStack(spacing: 0) {
            Text(row.card.name)
                .font(.system(size: 15))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(row.name == .lacks ? Theme.secondaryText : Theme.primaryText)
                .overlay {
                    if row.name != .unknown {
                        NameMarkView(mark: row.name == .has ? .circled : .crossedOut, seed: row.card.name)
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, 12)
                .frame(width: Self.nameWidth, height: SheetLayout.rowHeight, alignment: .leading)
                .overlay { if row.isNameFound { outline } }
            ForEach(row.squares, id: \.owner) { square in
                SquareView(mark: square.mark,
                           turns: square.turns.map { TurnNumber(number: $0.number, isFaded: $0.isFaded) },
                           isLikely: square.isLikely)
                    .frame(width: Self.square, height: SheetLayout.rowHeight)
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
            // Clear of the turn numbers in the corner.
            .padding(0.5)
            .allowsHitTesting(false)
            .transition(.asymmetric(insertion: .scale(scale: 1.5).combined(with: .opacity), removal: .opacity))
    }
}
