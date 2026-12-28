// CaptionedExportViewTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import Testing
@testable import EnigmaApl

/// Caption above exported drawings.
@MainActor
struct CaptionedExportViewTests {

    private func image(name: String, config: String) throws -> CGImage {
        let view = CaptionedExportView(caption: ExportCaption(name: name, config: config), side: 400, content: Color.red)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    @Test func captionIsAddedAboveTheDrawing() throws {
        let image = try image(name: "Test", config: ChartConfigSummary.text(for: CalculationConfig()))
        #expect(image.width == 400)
        #expect(image.height > 440)
    }

    @Test func everySetOfSettingsGetsItsOwnLine() throws {
        #expect(try image(name: "A, B", config: "x\ny").height > image(name: "A, B", config: "x").height)
    }

    @Test func withoutCaptionOnlyTheDrawingIsExported() throws {
        #expect(try image(name: "", config: "").height == 400)
    }
}
