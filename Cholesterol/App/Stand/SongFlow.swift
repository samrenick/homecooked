import Foundation

/// Where a tap moves to within a song's scroll. Never skips past anything that hasn't been on screen.
struct SongFlow {
    /// Where each column begins, top to bottom.
    var starts: [CGFloat]
    var contentHeight: CGFloat
    var viewHeight: CGFloat

    private var end: CGFloat { max(0, contentHeight - viewHeight) }
    /// Less than a full screen, so the last line read stays in view.
    private var step: CGFloat { viewHeight * 0.85 }

    func isAtEnd(_ offset: CGFloat) -> Bool { offset >= end - 8 }

    /// The next stop down, or nil when the song is finished. Prefers the top of a column.
    func next(from offset: CGFloat) -> CGFloat? {
        guard !isAtEnd(offset) else { return nil }
        let column = starts.last { $0 > offset + viewHeight * 0.25 && $0 <= offset + viewHeight }
        return min(column ?? offset + step, end)
    }

    /// The previous stop up, or nil at the top.
    func previous(from offset: CGFloat) -> CGFloat? {
        guard offset > 8 else { return nil }
        let column = starts.first { $0 >= offset - viewHeight && $0 < offset - viewHeight * 0.25 }
        return max(column ?? offset - step, 0)
    }
}
