import SwiftUI

/// Two panes side by side, split at the iPhone Duo's fold: the leading pane
/// ends where the fold begins and the trailing pane starts where it ends,
/// so nothing sits in the crease, whether the phone is flat or bent like a
/// book. It asks for the fold even while it's inactive (phone fully open),
/// so the panes don't jump when the phone starts to fold.
///
/// The Duo opens wide, like a book, with the fold running down the middle.
/// Its bar sits on the right edge then, so the middle of the space left for
/// content is NOT the fold; the split goes by the fold itself. Turned tall,
/// the fold runs across the screen instead, and the panes split down the
/// middle of the screen with a hairline.
///
/// Apple's ArrangementView would stack the panes one above the other when
/// the screen is tall; notes left and sheet right is the layout we want
/// both ways, so this follows Apple's "split your content at a division"
/// pattern instead.
struct FoldSplit<Leading: View, Trailing: View>: View {
    /// A hairline along the fold.
    var showsDivider = true
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    /// The most room the gap between the panes takes, even if the fold
    /// region reported is wider.
    private static var maxGap: CGFloat { 24 }

    var body: some View {
        GeometryReader { proxy in
            let gap = Self.gap(in: proxy)
            HStack(spacing: 0) {
                leading
                    .frame(width: max(0, gap.minX))
                ZStack {
                    Rectangle()
                        .fill(Theme.separator)
                        .frame(width: 0.5)
                        .opacity(showsDivider ? 1 : 0)
                        // Down to the bottom edge, but not up through the title.
                        .ignoresSafeArea(edges: .bottom)
                }
                .frame(width: gap.width)
                trailing
                    .frame(width: max(0, proxy.size.width - gap.maxX))
            }
        }
    }

    /// Where the gap between the panes goes, across the view's width.
    private static func gap(in proxy: GeometryProxy) -> (minX: CGFloat, width: CGFloat, maxX: CGFloat) {
        let width = proxy.size.width
        let fold = proxy.reservedRegions(kind: .division, options: .includeInactive)
            .map(\.frame)
            // Upright, and actually crossing this view.
            .first { $0.height > $0.width && $0.maxX > 0 && $0.minX < width }
        guard let fold else {
            // The middle of the whole screen, bars included.
            let insets = proxy.safeAreaInsets
            let middle = (width + insets.leading + insets.trailing) / 2 - insets.leading
            return (middle - 0.5, 1, middle + 0.5)
        }
        let gapWidth = min(max(fold.width, 1), maxGap)
        let center = min(max(fold.midX, gapWidth / 2), width - gapWidth / 2)
        return (center - gapWidth / 2, gapWidth, center + gapWidth / 2)
    }
}
