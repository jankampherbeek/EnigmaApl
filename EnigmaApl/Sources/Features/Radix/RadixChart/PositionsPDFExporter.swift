// PositionsPDFExporter.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import AppKit
import CoreText
import UniformTypeIdentifiers

/// Exports the tables with the positions of factors and cusps as a PDF with vector text (A4 landscape).
enum PositionsPDFExporter {

    /// A cell: plain text, optionally followed by a glyph. Use an empty text for a glyph-only cell.
    struct Cell: Equatable {
        var text = ""
        var glyph = ""
    }

    /// A table. The first column is left-aligned, all other columns are right-aligned.
    struct Table {
        let columns: [(header: String, width: CGFloat)]
        let rows: [[Cell]]
        /// Warning above the table, empty if there is none.
        var warning = ""
    }

    // MARK: - Page geometry

    private static let pageW: CGFloat      = 842   // A4 landscape
    private static let pageH: CGFloat      = 595
    private static let margin: CGFloat     = 36
    private static let rowH: CGFloat       = 15
    private static let headerH: CGFloat    = 18
    private static let tableGap: CGFloat   = 18
    private static let warningH: CGFloat   = 16
    private static let glyphSlot: CGFloat  = 16
    private static let cellInset: CGFloat  = 3

    // MARK: - PDF

    static func makePDF(title: String, caption: ExportCaption, tables: [Table]) -> Data? {
        var mediaBox = CGRect(x: 0, y: 0, width: pageW, height: pageH)
        let pdfData  = NSMutableData()
        guard let consumer = CGDataConsumer(data: pdfData as CFMutableData),
              let ctx = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return nil }

        let bodyFont   = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        let headerFont = NSFont.systemFont(ofSize: 10, weight: .semibold)
        let glyphFont  = NSFont(name: "EnigmaAstrology3", size: 13) ?? bodyFont
        let fullHeight = pageH - 2 * margin
        var top: CGFloat = 0   // upper side of the next line, measured from the bottom of the page

        func beginPage() {
            ctx.beginPDFPage(nil)
            top = pageH - margin
        }

        func newPage() {
            ctx.endPDFPage()
            beginPage()
        }

        func drawHeader(_ table: Table) {
            var x = margin
            for (index, column) in table.columns.enumerated() {
                let left = index == 0 ? x + cellInset : nil
                draw(column.header, font: headerFont, ctx: ctx, left: left, right: x + column.width - cellInset, baseline: top - 12)
                x += column.width
            }
            top -= headerH
            ctx.setStrokeColor(CGColor(gray: 0.5, alpha: 1))
            ctx.setLineWidth(0.5)
            ctx.strokeLineSegments(between: [CGPoint(x: margin, y: top), CGPoint(x: x, y: top)])
        }

        func drawRow(_ row: [Cell], index: Int, table: Table) {
            if !index.isMultiple(of: 2) {
                let width = table.columns.reduce(0) { $0 + $1.width }
                ctx.setFillColor(CGColor(gray: 0.94, alpha: 1))
                ctx.fill(CGRect(x: margin, y: top - rowH, width: width, height: rowH))
            }
            let baseline = top - 11
            var x = margin
            for (columnIndex, (column, cell)) in zip(table.columns, row).enumerated() {
                let left = columnIndex == 0 ? x + cellInset : nil
                var right = x + column.width - cellInset
                if !cell.glyph.isEmpty {
                    draw(cell.glyph, font: glyphFont, ctx: ctx, left: left, right: right, baseline: baseline - 2)
                    right -= glyphSlot
                }
                if !cell.text.isEmpty {
                    draw(cell.text, font: bodyFont, ctx: ctx, left: left, right: right, baseline: baseline)
                }
                x += column.width
            }
            top -= rowH
        }

        beginPage()
        draw(title, font: .systemFont(ofSize: 14, weight: .semibold), ctx: ctx, left: margin, right: 0, baseline: top - 12)
        top -= 20
        if !caption.name.isEmpty {
            draw(caption.name, font: .systemFont(ofSize: 11), ctx: ctx, left: margin, right: 0, baseline: top - 10, gray: 0.35)
            top -= 15
        }
        for line in caption.config.split(separator: "\n") {
            draw(String(line), font: .systemFont(ofSize: 9), ctx: ctx, left: margin, right: 0, baseline: top - 9, gray: 0.35)
            top -= 12
        }
        top -= 12

        for (tableIndex, table) in tables.enumerated() {
            if tableIndex > 0 {
                top -= tableGap
                // Keep a table on one page if it fits on a page.
                let height = headerH + CGFloat(table.rows.count) * rowH + (table.warning.isEmpty ? 0 : warningH)
                if top - margin < min(height, fullHeight) { newPage() }
            }
            if !table.warning.isEmpty {
                draw(table.warning, font: .systemFont(ofSize: 9), ctx: ctx, left: margin, right: 0, baseline: top - 9)
                top -= warningH
            }
            drawHeader(table)
            for (index, row) in table.rows.enumerated() {
                if top - rowH < margin {
                    newPage()
                    drawHeader(table)
                }
                drawRow(row, index: index, table: table)
            }
        }
        ctx.endPDFPage()
        ctx.closePDF()
        return pdfData as Data
    }

    /// Draws a text that starts at `left`, or ends at `right` if `left` is nil.
    private static func draw(_ text: String, font: NSFont, ctx: CGContext, left: CGFloat?, right: CGFloat,
                             baseline: CGFloat, gray: CGFloat = 0) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: NSColor(white: gray, alpha: 1)
        ]))
        let x = left ?? right - CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        ctx.textMatrix   = .identity
        ctx.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, ctx)
    }

    // MARK: - Save

    @MainActor
    static func save(_ data: Data, filename: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [.pdf]
        panel.nameFieldStringValue = filename
        panel.canCreateDirectories = true
        let write: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: write)
        } else {
            panel.begin(completionHandler: write)
        }
    }
}
