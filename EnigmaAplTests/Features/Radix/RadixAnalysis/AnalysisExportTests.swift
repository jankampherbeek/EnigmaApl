// AnalysisExportTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import AppKit
import PDFKit
import SwiftUI
import Testing
@testable import EnigmaApl

/// File names, page breaks and contents of the exports of analyses.
@MainActor
struct AnalysisExportTests {

    // MARK: - File name

    @Test(arguments: [
        ("Aspecten", nil, "Aspecten"),
        ("Harmonics", "Alle harmonics", "Harmonics - Alle harmonics"),
        ("Aspecten", "aspecten", "Aspecten"),
        ("Aspecten", "", "Aspecten"),
        ("A/B: test", "x\ny", "A B test - x y")
    ] as [(String, String?, String)])
    func fileNameShowsAnalysisAndPart(analysis: String, part: String?, expected: String) {
        #expect(AnalysisExportName.baseName(analysis: analysis, part: part) == expected)
    }

    // MARK: - Page breaks

    @Test func shortContentFitsOnOnePage() {
        #expect(PageBreaks.find(rowTransitions: Array(repeating: 50, count: 100), pageHeight: 100) == [100])
    }

    @Test func emptyMarginGetsNoPageOfItsOwn() {
        let rows = Array(repeating: 50, count: 95) + Array(repeating: 0, count: 20)
        #expect(PageBreaks.find(rowTransitions: rows, pageHeight: 100) == [95])
    }

    @Test func pageEndsAtTheLowestQuietRow() {
        var rows = Array(repeating: 50, count: 180)
        rows[60] = 0
        rows[80] = 2
        #expect(PageBreaks.find(rowTransitions: rows, pageHeight: 100) == [81, 180])
    }

    @Test func pageEndsBetweenTwoBlocksIfPossible() {
        var rows = Array(repeating: 50, count: 180)
        for row in 62..<90 { rows[row] = 0 }     // space between two blocks
        rows[95] = 0                              // space between two lines of text
        #expect(PageBreaks.find(rowTransitions: rows, pageHeight: 100) == [90, 180])
    }

    @Test func pageEndsAtTheQuietestRowIfNoneIsQuiet() {
        var rows = Array(repeating: 50, count: 170)
        rows[70] = 20
        #expect(PageBreaks.find(rowTransitions: rows, pageHeight: 100) == [71, 170])
    }

    // MARK: - Contents

    private func view(rows: Int) -> some View {
        AnalysisExportView(
            title: "Analysis", caption: ExportCaption(name: "Test chart", config: "Placidus"), details: "Harmonic: 5",
            content: AdaptiveScrollView {
                TableScrollView {
                    VStack(spacing: 0) {
                        Color.red.exportFigure()
                        GroupBox {
                            ForEach(0..<rows, id: \.self) { Text("Row \($0)").padding(4) }
                        }
                    }
                }
            })
    }

    private func png(rows: Int) throws -> NSBitmapImageRep {
        let data = try #require(AnalysisExporter.data(for: view(rows: rows), format: .png))
        return try #require(NSBitmapImageRep(data: data))
    }

    @Test func pngContainsFigureAndCompleteTable() throws {
        let short = try png(rows: 1)
        let long  = try png(rows: 100)
        #expect(short.pixelsWide == Int(2 * (AnalysisExportLayout.contentWidth + 2 * AnalysisExportLayout.margin)))
        #expect(CGFloat(short.pixelsHigh) > 2 * AnalysisExportLayout.contentWidth)
        #expect(long.pixelsHigh > short.pixelsHigh + 99 * 2 * 20)
    }

    @Test func pdfContainsCaptionAndAllRowsOnSeveralPages() throws {
        let data = try #require(AnalysisExporter.data(for: view(rows: 100), format: .pdf))
        let document = try #require(PDFDocument(data: data))
        #expect(document.pageCount > 1)
        #expect(document.page(at: 0)?.bounds(for: .mediaBox).size == CGSize(width: 595, height: 842))
        let text = try #require(document.string)
        for part in ["Analysis", "Test chart", "Placidus", "Harmonic: 5", "Row 0", "Row 99"] {
            #expect(text.contains(part))
        }
    }

    // MARK: - Texts

    @Test(arguments: ["nl", "en", "de", "fr"])
    func textsAreAvailableInAllLanguages(language: String) throws {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        for key in [RadixAnalysisKeys.exportButton, RadixAnalysisKeys.exportTitle, RadixAnalysisKeys.exportFailed] {
            #expect(bundle.localizedString(forKey: key, value: nil, table: "RadixAnalysis") != key)
        }
    }
}
