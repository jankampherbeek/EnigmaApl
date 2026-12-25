// SynastryMidpointsOrchestratorTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
@testable import EnigmaApl

@MainActor
struct SynastryMidpointsOrchestratorTests {

    private func cusp(_ longitude: Double) -> FullCuspPosition {
        FullCuspPosition(longitude: longitude, rightAscension: 0.0, declination: 0.0,
                         horizontal: HorizontalPosition(azimuth: 0.0, altitude: 0.0))
    }

    /// Chart with the Sun only in its coordinates; Ascendant and MC are only present in the house positions.
    private func chart(sun: Double, ascendant: Double, mc: Double) -> FullChart {
        let ecliptical = MainAstronomicalPosition(mainPos: sun, deviation: 0.0, distance: 1.0)
        let position = FullFactorPosition(ecliptical: [ecliptical], equatorial: [ecliptical],
                                          horizontal: [HorizontalPosition(azimuth: 0.0, altitude: 0.0)])
        return FullChart(
            Coordinates: [.sun: position],
            HousePositions: HousePositions(cusps: [], ascendant: cusp(ascendant), midheaven: cusp(mc),
                                           eastpoint: cusp(0.0), vertex: cusp(0.0)),
            SiderealTime: 0.0, JulianDay: 0.0, Obliquity: 23.5
        )
    }

    private func matches(used: [Factors]) -> [MidpointMatch] {
        // Midpoint Sun/Ascendant of the first chart is 20 degrees, which is the MC of the second chart.
        SynastryMidpointsOrchestrator.midpoints(
            occupiedBy: chart(sun: 100.0, ascendant: 150.0, mc: 20.0),
            formedBy: chart(sun: 10.0, ascendant: 30.0, mc: 300.0),
            factorConfig: FactorConfig(factorSettings: used.map { FactorSettings(factor: $0, isUsed: true, isDrawn: true) }),
            orbConfig: OrbConfig(),
            dialType: .dial360
        )
    }

    @Test func usedAscendantAndMcAreIncluded() {
        let found = matches(used: [.sun, .ascendant, .mc])
        #expect(found.contains { $0.factor1 == .sun && $0.factor2 == .ascendant && $0.matchingFactor == .mc })
    }

    @Test func unusedMcIsNotIncluded() {
        #expect(matches(used: [.sun, .ascendant]).isEmpty)
    }

    @Test func matchesAreInStandardOrderOfFactors() {
        func match(_ factor1: Factors, _ factor2: Factors, _ occupant: Factors) -> MidpointMatch {
            MidpointMatch(factor1: factor1, factor2: factor2, midpointPosition: 0.0, matchingFactor: occupant,
                          matchingPosition: 0.0, actualOrb: 0.0, maxOrb: 1.0)
        }
        let ordered = SynastryMidpointsOrchestrator.inStandardOrder([
            match(.moon, .mars, .sun), match(.mars, .sun, .pluto), match(.sun, .mars, .venus), match(.sun, .moon, .pluto)
        ])
        #expect(ordered.map(\.factor1) == [.sun, .sun, .sun, .moon])
        #expect(ordered.map(\.factor2) == [.moon, .mars, .mars, .mars])
        #expect(ordered.map(\.matchingFactor) == [.pluto, .venus, .pluto, .sun])
    }
}
