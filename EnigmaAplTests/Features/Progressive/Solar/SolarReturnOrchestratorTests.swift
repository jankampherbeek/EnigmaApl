// SolarReturnOrchestratorTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

@MainActor
struct SolarReturnOrchestratorTests {

    private let birthJd: Double = 2455197.5
    private let birthLat: Double = 52.21805555555556
    private let birthLon: Double = 6.895555555555555
    private let topocentricFlags = 2 + 256 + 32768   // SEFLG_SWIEPH | SEFLG_SPEED | SEFLG_TOPOCTR

    private var config: CalculationConfig {
        CalculationConfig(houseSystem: .placidus, ayanamsha: .tropical, observerPosition: .geoCentric,
                          projectionType: .twoDimensional, lunarNodeType: .meanNode, lotsType: .sect)
    }

    private func calculate(parallax: Bool, geoLon: Double, geoLat: Double) -> SolarReturnOrchestrator.Result {
        _ = SEWrapperTestCoordinator.shared.getSEWrapper()
        return SolarReturnOrchestrator.calculate(
            birthJd: birthJd, age: 10, useSidereal: false, useParallax: parallax,
            birthLong: birthLon, birthLat: birthLat, birthHeight: 0.0,
            geoLong: geoLon, geoLat: geoLat, factors: [.sun, .moon], calculationConfig: config)
    }

    @Test("Without parallax the geocentric Sun returns to its radix longitude")
    func testNoParallax() {
        let result = calculate(parallax: false, geoLon: birthLon, geoLat: birthLat)
        #expect(abs(result.solarSunLongitude - result.radixSunLongitude) < 1e-6)
    }

    @Test("With parallax the topocentric Sun at the solar location returns to the topocentric radix Sun")
    func testParallaxRelocated() {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let solarLon = -74.0, solarLat = 40.7
        let result = calculate(parallax: true, geoLon: solarLon, geoLat: solarLat)

        seWrapper.setTopocentric(geoLon: birthLon, geoLat: birthLat, height: 0.0)
        let radixTopo = seWrapper.calculateFactorPosition(julianDay: birthJd, factor: 0, flags: topocentricFlags)!.mainPos
        seWrapper.setTopocentric(geoLon: solarLon, geoLat: solarLat, height: 0.0)
        let solarTopo = seWrapper.calculateFactorPosition(julianDay: result.solarJd, factor: 0, flags: topocentricFlags)!.mainPos

        #expect(abs(result.radixSunLongitude - radixTopo) < 1e-9)
        #expect(abs(solarTopo - radixTopo) < 1e-6)
    }

    @Test("Parallax changes the moment of the solar return by less than a few minutes")
    func testParallaxShiftIsSmall() {
        let without = calculate(parallax: false, geoLon: birthLon, geoLat: birthLat)
        let with = calculate(parallax: true, geoLon: birthLon, geoLat: birthLat)
        let shiftMinutes = abs(with.solarJd - without.solarJd) * 1440.0
        #expect(shiftMinutes > 0.0)
        #expect(shiftMinutes < 10.0)
    }

    @Test("Sidereal return: the moment uses the sidereal Sun, the positions stay tropical with a tropical config")
    func testSiderealReturnTropicalPositions() {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let result = SolarReturnOrchestrator.calculate(
            birthJd: birthJd, age: 10, useSidereal: true, useParallax: false,
            birthLong: birthLon, birthLat: birthLat, birthHeight: 0.0,
            geoLong: birthLon, geoLat: birthLat, factors: [.sun, .moon], calculationConfig: config)

        #expect(abs(result.solarSunLongitude - result.radixSunLongitude) < 1e-6)
        let tropicalSun = seWrapper.calculateFactorPosition(julianDay: result.solarJd, factor: 0, flags: 2 + 256)!.mainPos
        let positionSun = result.positions[.sun]!.longitude
        #expect(abs(positionSun - tropicalSun) < 1e-6)
        #expect(abs(positionSun - result.solarSunLongitude) > 20.0)
    }
}
