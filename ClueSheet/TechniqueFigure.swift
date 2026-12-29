import ClueEngine
import SwiftUI

/// One technique in Help. The ones that take several steps loop by
/// themselves; the simple ones are a still before and after. Tap for a
/// larger one with every step.
struct TechniqueRow: View {
    let technique: Technique
    let zoom: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityPlayAnimatedImages) private var playsAnimatedImages

    var body: some View {
        NavigationLink {
            TechniqueView(technique: technique)
                .navigationTransition(.zoom(sourceID: technique.id, in: zoom))
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HelpRow(icon: technique.icon, title: technique.title, detail: technique.detail)
                Group {
                    if technique.isBestInMotion && !reduceMotion && playsAnimatedImages {
                        LoopingExample(technique: technique)
                    } else {
                        BeforeAndAfter(technique: technique)
                    }
                }
                .matchedTransitionSource(id: technique.id, in: zoom)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(technique.title). \(technique.detail)")
        .accessibilityHint("Shows an example, step by step")
        .accessibilityAddTraits(.isButton)
    }
}

/// Where a looping example is, and how long it stays there: about five
/// seconds of steps, then a pause on the answer before it starts over.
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

    /// Goes on from the current step, over and over, until the task is cancelled.
    func loop(animated: Bool) async {
        while frames.count > 1 {
            do {
                try await Task.sleep(for: .seconds(isAtEnd ? 2.8 : index == 0 ? 0.6 : 1.1))
            } catch { return }
            show(isAtEnd ? 0 : index + 1, animated: animated)
        }
    }
}

/// A small sheet that plays the example on a loop, with the step it's on
/// written underneath. It only runs while it can be seen.
private struct LoopingExample: View {
    let technique: Technique

    @State private var clip = Clip()
    @State private var isVisible = false
    @State private var width: CGFloat = 0

    var body: some View {
        let size = TechniqueFigure.size(of: technique)
        let scale = min(1, max(0.3, width / size.width))
        VStack(spacing: 10) {
            ZStack {
                if let picture = clip.picture {
                    TechniqueFigure(technique: technique, picture: picture).scaled(from: size, by: scale)
                }
            }
            .frame(width: size.width * scale, height: size.height * scale)
            StepCaption(technique: technique, index: clip.index)
                .font(.footnote)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onScrollVisibilityChange(threshold: 0.5) { isVisible = $0 }
        .task(id: isVisible) {
            await clip.load(technique)
            if isVisible { await clip.loop(animated: true) }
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
    @State private var clip = Clip()
    @State private var isPlaying = false
    @State private var width: CGFloat = 0

    private var size: CGSize { TechniqueFigure.size(of: technique) }
    /// Room for the steps beside the sheet.
    private var isWide: Bool { width > size.width + 260 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(technique.title)
                    .font(Theme.heading(.title2))
                    .foregroundStyle(Theme.primaryText)
                    .accessibilityAddTraits(.isHeader)
                let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
                    : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    VStack(spacing: 12) {
                        // Under a tall sheet the list can be off the screen,
                        // so the words for this step go on top.
                        if !isWide {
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .padding(20)
        }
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
        // As large as fits, up to a third over the size on the real sheet.
        let room = isWide ? width - 260 : width
        let scale = min(1.35, max(0.5, room / size.width))
        return ZStack {
            if let picture = clip.picture {
                TechniqueFigure(technique: technique, picture: picture).scaled(from: size, by: scale)
            }
        }
        .frame(width: size.width * scale, height: size.height * scale)
        .frame(maxWidth: isWide ? nil : .infinity)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(technique.frameTexts.enumerated().dropFirst()), id: \.offset) { i, text in
                let isCurrent = i == clip.index
                Button {
                    isPlaying = false
                    clip.show(i, animated: !reduceMotion)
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
            }
            Button {
                if !isPlaying && clip.isAtEnd { clip.show(0, animated: !reduceMotion) }
                isPlaying.toggle()
            } label: {
                Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Before and after, side by side and small.
private struct BeforeAndAfter: View {
    let technique: Technique

    @State private var pictures: (before: Technique.Picture, after: Technique.Picture)?
    @State private var width: CGFloat = 0

    private static let gap: CGFloat = 26

    var body: some View {
        let size = TechniqueFigure.size(of: technique)
        let scale = min(1, max(0.3, (width - Self.gap) / 2 / size.width))
        VStack(spacing: 5) {
            HStack(spacing: Self.gap) {
                Text("Before").frame(width: size.width * scale)
                Text("After").frame(width: size.width * scale)
            }
            .font(.system(size: 12, weight: .semibold, design: .serif))
            .foregroundStyle(Theme.secondaryText)
            HStack(spacing: 0) {
                if let pictures {
                    TechniqueFigure(technique: technique, picture: pictures.before).scaled(from: size, by: scale)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: Self.gap)
                    TechniqueFigure(technique: technique, picture: pictures.after).scaled(from: size, by: scale)
                }
            }
            .frame(height: size.height * scale)
            Text(technique.caption)
                .font(.footnote)
                .foregroundStyle(Theme.primaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task { pictures = await TechniqueCache.pictures(of: technique) }
    }
}

/// Examples already solved, so Help opens quickly the next time. Solving is
/// done away from the main thread.
@MainActor
private enum TechniqueCache {
    private static var pictures: [String: (before: Technique.Picture, after: Technique.Picture)] = [:]
    private static var frames: [String: [Technique.Frame]] = [:]

    static func pictures(of technique: Technique) async -> (before: Technique.Picture, after: Technique.Picture) {
        if let known = pictures[technique.id] { return known }
        let solved = await Task.detached { technique.pictures() }.value
        pictures[technique.id] = solved
        return solved
    }

    static func frames(of technique: Technique) async -> [Technique.Frame] {
        if let known = frames[technique.id] { return known }
        let solved = await Task.detached { technique.frames() }.value
        frames[technique.id] = solved
        return solved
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
            .padding(2)
            .allowsHitTesting(false)
            .transition(.asymmetric(insertion: .scale(scale: 1.5).combined(with: .opacity), removal: .opacity))
    }
}
