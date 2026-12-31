// PositionRowTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
@testable import EnigmaApl

@MainActor
struct PositionRowTests {

    private func chart(sunSpeed: Double) -> FullChart {
        let horizontal = HorizontalPosition(azimuth: 0, altitude: 0)
        let ecliptical = MainAstronomicalPosition(mainPos: 100, deviation: 0, distance: 1, mainPosSpeed: sunSpeed, deviationSpeed: 0, distanceSpeed: 0)
        func point(_ longitude: Double) -> FullCuspPosition {
            FullCuspPosition(longitude: longitude, rightAscension: 0, declination: 0, horizontal: horizontal)
        }
        return FullChart(
            Coordinates: [.sun: FullFactorPosition(ecliptical: [ecliptical], equatorial: [ecliptical], horizontal: [horizontal])],
            HousePositions: HousePositions(cusps: [], ascendant: point(10), midheaven: point(20), eastpoint: point(30), vertex: point(40)),
            SiderealTime: 0, JulianDay: 0, Obliquity: 23.44)
    }

    // Average speed of the Sun is 0.985555; default stationary is 10%, slow is 20%.
    @Test(arguments: [(1.0, ""), (-1.0, "R"), (0.15, "L"), (-0.15, "LR"), (0.05, "SD"), (-0.05, "SR")])
    func speedText(speed: Double, expected: String) {
        let rows = PositionRow.rows(for: chart(sunSpeed: speed), usedFactors: [.sun], config: CalculationConfig())
        #expect(rows.map(\.speedText) == [expected])
    }

    @Test(arguments: [(Factors.ascendant, 10.0), (.mc, 20.0), (.eastPoint, 30.0), (.vertex, 40.0)])
    func selectedAngularPointIsShownWithoutSpeed(factor: Factors, longitude: Double) {
        let rows = PositionRow.rows(for: chart(sunSpeed: -1), usedFactors: [factor], config: CalculationConfig())
        #expect(rows.map(\.factor) == [factor])
        #expect(rows.first?.longitude == longitude)
        #expect(rows.first?.speedText == "")
        #expect(rows.first?.latitude == nil)
        #expect(rows.first?.distance == nil)
    }

    @Test func angularPointsThatAreNotSelectedAreNotShown() {
        let rows = PositionRow.rows(for: chart(sunSpeed: 1), usedFactors: [.sun], config: CalculationConfig())
        #expect(rows.map(\.factor) == [.sun])
    }
}
