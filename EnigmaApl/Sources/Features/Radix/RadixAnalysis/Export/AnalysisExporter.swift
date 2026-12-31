// AnalysisExporter.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import ImageIO
import UniformTypeIdentifiers

/// Draws an analysis as PNG (one image) or as PDF (vector, on one or more A4 pages).
@MainActor
enum AnalysisExporter {
    private static let pageSize   = CGSize(width: 595, height: 842)   // A4 in points
    private static let pageMargin: CGFloat = 28

    /// PNG images are 2x (Retina), unless the image becomes higher than this number of pixels.
    private static let maxPixelHeight: CGFloat = 30_000

    static func data<V: View>(for view: V, format: WheelExportFormat) -> Data? {
        switch format {
        case .png: return png(view)
        case .pdf: return pdf(view)
        }
    }

    // MARK: - PNG

    private static func png<V: View>(_ view: V) -> Data? {
        var image: CGImage?
        ImageRenderer(content: view).render { size, draw in
            let scale: CGFloat = size.height * 2 <= maxPixelHeight ? 2 : 1
            image = bitmap(size: size, scale: scale, draw: draw)?.makeImage()
        }
        guard let image else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }

    private static func bitmap(size: CGSize, scale: CGFloat, draw: (CGContext) -> Void) -> CGContext? {
        guard size.width > 0, size.height > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil,
                                      width: Int((size.width * scale).rounded(.up)),
                                      height: Int((size.height * scale).rounded(.up)),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.scaleBy(x: scale, y: scale)
        draw(context)
        return context
    }

    // MARK: - PDF

    private static func pdf<V: View>(_ view: V) -> Data? {
        let data = NSMutableData()
        var succeeded = false
        ImageRenderer(content: view).render { size, draw in
            var box = CGRect(origin: .zero, size: pageSize)
            guard size.width > 0, size.height > 0,
                  let consumer = CGDataConsumer(data: data as CFMutableData),
                  let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }

            let scale      = min(1, (pageSize.width - 2 * pageMargin) / size.width)
            let pageHeight = (pageSize.height - 2 * pageMargin) / scale
            let breaks     = size.height <= pageHeight
                ? [size.height]
                : PageBreaks.find(rowTransitions: rowTransitions(size: size, draw: draw), pageHeight: Int(pageHeight))
                    .map { min(CGFloat($0), size.height) }

            var top: CGFloat = 0
            for bottom in breaks {
                context.beginPDFPage(nil)
                context.saveGState()
                let height = (bottom - top) * scale
                context.clip(to: CGRect(x: 0, y: pageSize.height - pageMargin - height,
                                        width: pageSize.width, height: height))
                // The content has its origin at the bottom, 'top' is measured from the top.
                context.translateBy(x: (pageSize.width - size.width * scale) / 2,
                                    y: pageSize.height - pageMargin - (size.height - top) * scale)
                context.scaleBy(x: scale, y: scale)
                draw(context)
                context.restoreGState()
                context.endPDFPage()
                top = bottom
            }
            context.closePDF()
            succeeded = true
        }
        return succeeded && data.length > 0 ? data as Data : nil
    }

    /// Number of clear changes in brightness in each row of the drawing, from top to bottom. Rows between lines of text
    /// have (almost) none.
    private static func rowTransitions(size: CGSize, draw: (CGContext) -> Void) -> [Int] {
        guard let context = bitmap(size: size, scale: 1, draw: draw), let pixels = context.data else { return [] }
        let bytes = pixels.assumingMemoryBound(to: UInt8.self)
        return (0..<context.height).map { row in
            let start = row * context.bytesPerRow
            var count = 0
            var previous = Int(bytes[start]) + Int(bytes[start + 1]) + Int(bytes[start + 2])
            for x in 1..<max(context.width, 2) where x < context.width {
                let offset = start + x * 4
                let current = Int(bytes[offset]) + Int(bytes[offset + 1]) + Int(bytes[offset + 2])
                if abs(current - previous) > 30 { count += 1 }
                previous = current
            }
            return count
        }
    }
}

/// Finds the places where a long drawing can be divided over pages without cutting through text or figures.
/// A page preferably ends between two blocks, otherwise between two lines of text.
nonisolated enum PageBreaks {
    /// Borders of tables cause a few transitions, also between the lines of text.
    private static let quietLimit = 6
    /// Minimum number of empty rows between two blocks (figures and tables). Smaller than the space between lines of text
    /// or between a heading and its table.
    private static let blockGap = 24

    /// - Parameters:
    ///   - rowTransitions: for each row of the drawing the number of transitions between light and dark.
    ///   - pageHeight: maximum number of rows on a page.
    /// - Returns: for each page the row after the last row on that page; the last value is the end of the last row that is not empty.
    static func find(rowTransitions: [Int], pageHeight: Int) -> [Int] {
        var breaks: [Int] = []
        var top = 0
        // The empty margin at the end does not get a page of its own.
        let end = (rowTransitions.lastIndex { $0 > 0 } ?? rowTransitions.count - 1) + 1
        while pageHeight > 0, end - top > pageHeight {
            // A page is filled for at least half; from there the lowest quiet row is used.
            let candidates = (top + pageHeight / 2)..<(top + pageHeight)
            let row = lastBlockGap(in: rowTransitions, range: (top + pageHeight * 3 / 5)..<(top + pageHeight))
                ?? candidates.last { rowTransitions[$0] <= quietLimit }
                ?? candidates.min { rowTransitions[$0] < rowTransitions[$1] }
                ?? (top + pageHeight - 1)
            top = row + 1
            breaks.append(top)
        }
        breaks.append(end)
        return breaks
    }

    /// The last row of the lowest space between two blocks that ends in the range, or nil if there is none.
    private static func lastBlockGap(in rowTransitions: [Int], range: Range<Int>) -> Int? {
        var length = 0
        for row in range.reversed() {
            if rowTransitions[row] == 0 {
                length += 1
                if length == blockGap { return row + blockGap - 1 }
            } else {
                length = 0
            }
        }
        return nil
    }
}
