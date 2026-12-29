import SwiftUI

/// Two panes side by side, split at the iPhone Duo's fold: the leading pane
/// ends where the fold begins and the trailing pane starts where it ends,
/// so nothing sits in the crease, whether the phone is flat or bent like a
/// book. It asks for the fold even while it's inactive (phone fully open),
/// so the panes don't jump when the phone starts to fold.
///
/// When there's no upright fold to split at, such as the inner screen held
/// sideways (the fold then runs across the screen) or any other wide screen,
/// it splits down the middle with a hairline.
///
/// Apple's ArrangementView would stack the panes one above the other when
/// the screen is taller than it is wide, which is the Duo unfolded and
/// upright; notes left and sheet right is the layout we want there, so this
/// follows Apple's own "split your content at a division" pattern instead.
struct FoldSplit<Leading: View, Trailing: View>: View {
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
            return (width / 2 - 0.5, 1, width / 2 + 0.5)
        }
        let gapWidth = min(max(fold.width, 1), maxGap)
        let center = min(max(fold.midX, gapWidth / 2), width - gapWidth / 2)
        return (center - gapWidth / 2, gapWidth, center + gapWidth / 2)
    }
}
