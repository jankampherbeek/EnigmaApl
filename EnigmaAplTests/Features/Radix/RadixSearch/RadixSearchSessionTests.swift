// RadixSearchSessionTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

@MainActor
struct RadixSearchSessionTests {

    @Test("Deleting a horoscope keeps session charts of another horoscope with the same name")
    func testRemoveFromSessionMatchesById() {
        let cusp = FullCuspPosition(longitude: 0, rightAscension: 0, declination: 0,
                                    horizontal: HorizontalPosition(azimuth: 0, altitude: 0))
        let houses = HousePositions(cusps: [], ascendant: cusp, midheaven: cusp, eastpoint: cusp, vertex: cusp)
        let chart = FullChart(Coordinates: [:], HousePositions: houses, SiderealTime: 0, JulianDay: 0, Obliquity: 23.4)
        let request = CalcRequest(JulianDay: 0, FactorsToUse: [], HouseSystem: 80, Latitude: 0,
                                  Longitude: 0, Height: 0, calculationConfig: CalculationConfig())
        let firstId = UUID()
        let secondId = UUID()
        let session = ChartSession()
        session.add(name: "Test", chart: chart, baseRequest: request, horoscopeId: firstId)
        session.add(name: "Test", chart: chart, baseRequest: request, horoscopeId: secondId)

        session.removeFromSession(horoscopeId: secondId)

        #expect(session.charts.map(\.horoscopeId) == [firstId])
        #expect(session.selected?.horoscopeId == firstId)
    }
}
