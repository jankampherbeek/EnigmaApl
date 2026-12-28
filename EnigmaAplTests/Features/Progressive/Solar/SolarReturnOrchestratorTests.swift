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
        // Hold the lock between setting the observer position and using it: other tests run at the same time.
        SEWrapper.locked {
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
    }

    @Test("Another calculation that changes the observer position does not influence the solar return")
    func testParallaxWithConcurrentCalculations() async {
        let expected = SEWrapper.locked { calculate(parallax: true, geoLon: -74.0, geoLat: 40.7) }

        // Keeps changing the global observer position of the Swiss Ephemeris, as other calculations can do.
        let disturber = Task.detached {
            let seWrapper = SEWrapper()
            while !Task.isCancelled {
                seWrapper.setTopocentric(geoLon: 151.2, geoLat: -33.9, height: 0.0)
                await Task.yield()
            }
        }
        for _ in 0..<50 {
            let result = calculate(parallax: true, geoLon: -74.0, geoLat: 40.7)
            #expect(result.radixSunLongitude == expected.radixSunLongitude)
            #expect(result.solarJd == expected.solarJd)
        }
        disturber.cancel()
        await disturber.value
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
        #expect(result.returnAyanamsha == .fagan)
    }

    @Test("Sidereal config: the return is always sidereal, whether or not a sidereal return is chosen",
          arguments: [2433282.5, 2433465.5])   // January 1950 and July 1950: fast and slow Sun
    func testSiderealConfig(birth: Double) {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        func solar(_ useSidereal: Bool, _ ayanamsha: Ayanamshas) -> SolarReturnOrchestrator.Result {
            SolarReturnOrchestrator.calculate(
                birthJd: birth, age: 74, useSidereal: useSidereal, geoLong: birthLon, geoLat: birthLat,
                factors: [.sun, .moon], calculationConfig: CalculationConfig(ayanamsha: ayanamsha))
        }
        let without = solar(false, .lahiri)
        let with = solar(true, .lahiri)
        #expect(without.solarJd == with.solarJd)
        #expect(without.returnAyanamsha == .lahiri)
        let radixSun = seWrapper.calculateFactorPosition(julianDay: birth, factor: 0, flags: 2 + 256, ayanamsha: .lahiri)!.mainPos
        #expect(abs(without.positions[.sun]!.longitude - radixSun) < 1e-6)
        #expect(abs(without.solarSunLongitude - without.radixSunLongitude) < 1e-6)

        // With a tropical configuration the choice does matter: about one day after 74 years of precession.
        let tropical = solar(false, .tropical)
        let siderealReturn = solar(true, .tropical)
        #expect(abs(siderealReturn.solarSunLongitude - siderealReturn.radixSunLongitude) < 1e-6)
        #expect(abs(siderealReturn.solarJd - tropical.solarJd - 1.05) < 0.1)
        #expect(abs(siderealReturn.solarJd - with.solarJd) < 0.01)
    }
}
