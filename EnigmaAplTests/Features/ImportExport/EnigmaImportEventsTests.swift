// EnigmaImportEventsTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import SwiftData
import Foundation
@testable import EnigmaApl

@MainActor
struct EnigmaImportEventsTests {

    private func event(_ title: String, chartIds: [UUID]) -> EnigmaEventDTO {
        EnigmaEventDTO(id: UUID(), title: title, julianDate: 2460000.5, timeZoneIdentifier: "+00:00", chartIds: chartIds)
    }

    @Test("Only events with a chart in the file or in the database are imported; the others are reported")
    func testEventsWithoutChart() throws {
        let context = ModelContext(try PersistenceController.makeContainer(inMemory: true))
        let stored = try HoroscopeRepository(context: context).add(name: "Stored")
        let chart = EnigmaChartDTO(id: UUID(), name: "In file", category: "", roddenRating: RoddenRating.none.rawValue, dateTimes: [])
        let file = EnigmaExportFile(
            formatVersion: EnigmaExportFile.currentFormatVersion, exportedAt: Date(), charts: [chart],
            events: [event("File", chartIds: [chart.id]),
                     event("Database", chartIds: [stored.id, UUID()]),
                     event("Unknown chart", chartIds: [UUID()]),
                     event("No chart", chartIds: [])])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let model = EnigmaImportExportModel()
        model.setup(context: context)

        model.importData(try encoder.encode(file))

        let events = try EventRepository(context: context).fetchAll()
        #expect(Set(events.map(\.title)) == ["File", "Database"])
        #expect(events.allSatisfy { $0.horoscopes.count == 1 })
        #expect(model.statusMessage != nil)
        let lines = (model.errorMessage ?? "").split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines.first?.contains("'Unknown chart'") == true)
        #expect(lines.last?.contains("'No chart'") == true)
    }
}
