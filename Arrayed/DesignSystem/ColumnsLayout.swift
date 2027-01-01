import SwiftUI

/// Places views in as many columns as fit, each view at the top of the shortest column.
///
/// Unlike a grid, it leaves no gaps below a short view next to a tall one.
struct ColumnsLayout: Layout {
    var minimumWidth: CGFloat = 320
    var spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = width(for: proposal)
        let bottom = frames(of: subviews, in: width).map(\.maxY).max()
        return CGSize(width: width, height: bottom ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (subview, frame) in zip(subviews, frames(of: subviews, in: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    func columnCount(in width: CGFloat) -> Int {
        max(1, Int((width + spacing) / (minimumWidth + spacing)))
    }

    private func width(for proposal: ProposedViewSize) -> CGFloat {
        guard let width = proposal.width, width.isFinite else { return minimumWidth }
        return max(0, width)
    }

    private func frames(of subviews: Subviews, in width: CGFloat) -> [CGRect] {
        let count = columnCount(in: width)
        let columnWidth = max(0, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
        var bottoms = Array(repeating: CGFloat.zero, count: count)
        return subviews.map { subview in
            let height = subview.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height
            let column = bottoms.indices.min { bottoms[$0] < bottoms[$1] } ?? 0
            let frame = CGRect(
                x: CGFloat(column) * (columnWidth + spacing),
                y: bottoms[column],
                width: columnWidth,
                height: height
            )
            bottoms[column] = frame.maxY + spacing
            return frame
        }
    }
}
