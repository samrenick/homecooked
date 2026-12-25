import PDFKit
import UIKit

/// A piece of a chart page sized for a phone: one column of a two-column chart, or the whole page.
/// segments are stacked top to bottom, each scaled to the panel's width, in page points from the top left.
struct PhonePanel: Identifiable, Hashable {
    let slotIndex: Int
    let slot: SharedSlot
    let page: Int
    let part: Int
    let partCount: Int
    let pageCount: Int
    let segments: [CGRect]
    var id: String { "\(slot.id)-\(page)-\(part)" }
    var isPlaceholder: Bool { !slot.hasChart }

    /// Splits every chart in a setlist into phone panels. urls holds each song's chart, in order.
    static func panels(for setlist: SharedSetlist, urls: [URL]) -> [PhonePanel] {
        setlist.songs.enumerated().flatMap { index, slot -> [PhonePanel] in
            let url = urls[index]
            guard slot.hasChart, let document = PDFDocument(url: url), document.pageCount > 0 else {
                return [PhonePanel(slotIndex: index, slot: slot, page: 0, part: 0, partCount: 1, pageCount: 1, segments: [])]
            }
            return (0..<document.pageCount).flatMap { pageNumber -> [PhonePanel] in
                guard let page = document.page(at: pageNumber) else { return [] }
                let parts = Columns.split(page)
                return parts.enumerated().map { part, segments in
                    PhonePanel(slotIndex: index, slot: slot, page: pageNumber, part: part, partCount: parts.count, pageCount: document.pageCount, segments: segments)
                }
            }
        }
    }
}

/// Finds the printed area of a page and, when it is laid out in two columns, each column.
enum Columns {
    /// Each result is one panel's segments. A two-column page gives two panels: the heading
    /// above the columns plus the left column, then the right column plus anything below.
    static func split(_ page: PDFPage) -> [[CGRect]] {
        let box = page.bounds(for: .cropBox)
        let size = page.rotation % 180 == 0 ? box.size : CGSize(width: box.height, height: box.width)
        let whole = CGRect(origin: .zero, size: size)
        let width = 400, height = max(1, Int(CGFloat(width) * size.height / size.width))
        guard let image = page.thumbnail(of: CGSize(width: width, height: height), for: .cropBox).cgImage,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return [[whole]] }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        // Rows run top to bottom. Skip a thin border, where scans often pick up a dark edge.
        let border = width / 100
        func dark(_ x: Int, _ y: Int) -> Bool { pixels[y * width + x] < 200 }
        // prefix[y][x]: dark pixels in row y left of x, so any band of a row is checked at once.
        var prefix = [[Int]](repeating: [Int](repeating: 0, count: width + 1), count: height)
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in border..<(height - border) {
            for x in 0..<width {
                let isDark = x >= border && x < width - border && dark(x, y)
                prefix[y][x + 1] = prefix[y][x] + (isDark ? 1 : 0)
                if isDark { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
            }
        }
        guard maxX > minX, maxY > minY else { return [[whole]] }
        let points = size.width / CGFloat(width)
        let pad = size.width * 0.015
        func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> CGRect {
            CGRect(x: CGFloat(x0) * points, y: CGFloat(y0) * points, width: CGFloat(x1 - x0 + 1) * points, height: CGFloat(y1 - y0 + 1) * points)
                .insetBy(dx: -pad, dy: -pad).intersection(whole)
        }
        /// The dark bounds within a region, or nil if it's blank.
        func ink(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) -> (Int, Int, Int, Int)? {
            var bounds: (Int, Int, Int, Int)?
            for y in max(y0, 0)...min(y1, height - 1) where prefix[y][x1 + 1] - prefix[y][x0] > 0 {
                var left = x0, right = x1
                while !dark(left, y) { left += 1 }
                while !dark(right, y) { right -= 1 }
                bounds = bounds.map { (min($0.0, left), min($0.1, y), max($0.2, right), y) } ?? (left, y, right, y)
            }
            return bounds
        }
        let printed = rect(minX, minY, maxX, maxY)

        // Look for an empty vertical band near the middle that runs most of the way down the page.
        let span = maxX - minX
        // Two columns fill most of the page. In a narrow block, a gap is just spaces that line up.
        guard span * 100 >= width * 45 else { return [[printed]] }
        let gap = max(4, span * 25 / 1000)
        var best: (x: Int, start: Int, end: Int)?
        for x in stride(from: minX + span * 3 / 10, through: minX + span * 7 / 10 - gap, by: 1) {
            var runStart = minY, longest = (start: 0, end: -1)
            for y in minY...maxY + 1 {
                let clean = y > maxY ? false : prefix[y][x + gap] - prefix[y][x] == 0
                if !clean {
                    if y - runStart > longest.end - longest.start + 1 { longest = (runStart, y - 1) }
                    runStart = y + 1
                }
            }
            if longest.end - longest.start > (best.map { $0.end - $0.start } ?? -1) { best = (x, longest.start, longest.end) }
        }
        guard let gutter = best, gutter.end - gutter.start >= (maxY - minY) * 55 / 100 else { return [[printed]] }
        let middle = gutter.x + gap / 2
        guard let left = ink(minX, gutter.start, middle, gutter.end), let right = ink(middle, gutter.start, maxX, gutter.end),
              right.2 - right.0 > span / 5, left.2 - left.0 > span / 5 else { return [[printed]] }
        // Real columns both carry lines of text all the way down; a single column with short lines
        // leaves a gap too, but little on its far side.
        func filledRows(_ x0: Int, _ x1: Int) -> Int { (gutter.start...gutter.end).filter { prefix[$0][x1 + 1] - prefix[$0][x0] > 0 }.count }
        let leftRows = filledRows(minX, middle), rightRows = filledRows(middle, maxX), rows = gutter.end - gutter.start + 1
        guard min(leftRows, rightRows) * 10 >= max(leftRows, rightRows) * 5, min(leftRows, rightRows) * 10 >= rows * 3 else { return [[printed]] }

        // Columns keep their side padding but stop where the heading and footer begin.
        let band = CGRect(x: 0, y: CGFloat(gutter.start) * points, width: size.width, height: CGFloat(gutter.end - gutter.start + 1) * points)
        func column(_ ink: (Int, Int, Int, Int)) -> CGRect { rect(ink.0, ink.1, ink.2, ink.3).intersection(band) }
        var first: [CGRect] = []
        if gutter.start > minY + 2, let head = ink(minX, minY, maxX, gutter.start - 1) { first.append(rect(head.0, head.1, head.2, head.3)) }
        first.append(column(left))
        var second = [column(right)]
        if gutter.end < maxY - 2, let foot = ink(minX, gutter.end + 1, maxX, maxY) { second.append(rect(foot.0, foot.1, foot.2, foot.3)) }
        return [first, second]
    }
}

/// Draws a panel's segments from a PDF page.
enum PanelRenderer {
    /// Renders each segment at the given width in points.
    static func render(_ panel: PhonePanel, url: URL, width: CGFloat, displayScale: CGFloat) -> [UIImage] {
        guard let document = PDFDocument(url: url), let page = document.page(at: panel.page) else { return [] }
        let box = page.bounds(for: .cropBox)
        let size = page.rotation % 180 == 0 ? box.size : CGSize(width: box.height, height: box.width)
        // One render at the sharpest scale any segment needs, then crop.
        let scale = panel.segments.map { width / $0.width }.max() ?? 1
        let pixels = CGSize(width: size.width * scale * displayScale, height: size.height * scale * displayScale)
        guard let full = page.thumbnail(of: pixels, for: .cropBox).cgImage else { return [] }
        let toPixels = CGFloat(full.width) / size.width
        return panel.segments.compactMap { segment in
            let crop = CGRect(x: segment.minX * toPixels, y: segment.minY * toPixels, width: segment.width * toPixels, height: segment.height * toPixels).integral
            return full.cropping(to: crop).map { UIImage(cgImage: $0) }
        }
    }
}
