// SynastryModelTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import SwiftData
import Foundation
@testable import EnigmaApl

/// The search results in the input screen are removed as soon as a second chart is selected.
@MainActor
struct SynastryModelTests {

    private func makeContext() throws -> ModelContext {
        let schema = Schema([HoroscopeModel.self, HoroscopeDateTimeModel.self, EventModel.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let context = ModelContext(try ModelContainer(for: schema, configurations: config))
        context.insert(HoroscopeModel(name: "Anna", latitude: 52.0, longitude: 6.0))
        context.insert(HoroscopeModel(name: "Hanna", latitude: 52.0, longitude: 6.0))
        try context.save()
        return context
    }

    private func makeChart(_ name: String) -> NamedChart {
        let cusp = FullCuspPosition(longitude: 0, rightAscension: 0, declination: 0,
                                    horizontal: HorizontalPosition(azimuth: 0, altitude: 0))
        let houses = HousePositions(cusps: [], ascendant: cusp, midheaven: cusp, eastpoint: cusp, vertex: cusp)
        let chart = FullChart(Coordinates: [:], HousePositions: houses, SiderealTime: 0, JulianDay: 2434406.8, Obliquity: 23.4)
        let request = CalcRequest(JulianDay: 2434406.8, FactorsToUse: [], HouseSystem: 80, Latitude: 52.0,
                                  Longitude: 6.0, Height: 0.0, calculationConfig: CalculationConfig())
        return NamedChart(name: name, chart: chart, baseRequest: request)
    }

    @Test("The first selected chart keeps the search results, the second removes them")
    func secondChartRemovesResults() throws {
        let context = try makeContext()
        let model = SynastryModel()
        model.search(query: "anna", context: context)
        #expect(model.searchResults.count == 2)

        model.addFromSession(makeChart("Anna"))
        #expect(model.searchResults.count == 2)

        model.addFromSession(makeChart("Anna"))   // duplicate, ignored
        #expect(model.searchResults.count == 2)

        model.addFromSession(makeChart("Hanna"))
        #expect(model.searchResults.isEmpty)
        #expect(model.selectedCharts.count == 2)
    }
}
