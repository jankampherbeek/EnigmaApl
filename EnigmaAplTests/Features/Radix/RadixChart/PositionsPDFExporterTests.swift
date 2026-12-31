// PositionsPDFExporterTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import PDFKit
import Testing
@testable import EnigmaApl

@MainActor
struct PositionsPDFExporterTests {

    private func table(rowCount: Int, header: String) -> PositionsPDFExporter.Table {
        PositionsPDFExporter.Table(
            columns: [("", 30), (header, 100), ("Sp", 35)],
            rows: (0..<rowCount).map { _ in
                [.init(glyph: GlyphSelector.getGlyphForFactor(.sun)),
                 .init(text: "12°34'56\"", glyph: GlyphSelector.getGlyphForSign(.Leo)),
                 .init(text: "R")]
            })
    }

    private func document(factors: Int, cusps: Int) throws -> PDFDocument {
        let data = try #require(PositionsPDFExporter.makePDF(
            title: "Positions", caption: ExportCaption(name: "Test chart", config: "Placidus"),
            tables: [table(rowCount: factors, header: "Length"), table(rowCount: cusps, header: "Altitude")]))
        return try #require(PDFDocument(data: data))
    }

    @Test func pdfContainsCaptionAndTables() throws {
        let text = try #require(document(factors: 3, cusps: 12).string)
        for part in ["Positions", "Test chart", "Placidus", "Length", "Altitude", "12°34'56\""] {
            #expect(text.contains(part))
        }
    }

    @Test(arguments: [(14, 12, 1), (20, 12, 2), (70, 12, 3)])
    func longTablesContinueOnNextPage(factors: Int, cusps: Int, pages: Int) throws {
        #expect(try document(factors: factors, cusps: cusps).pageCount == pages)
    }
}
