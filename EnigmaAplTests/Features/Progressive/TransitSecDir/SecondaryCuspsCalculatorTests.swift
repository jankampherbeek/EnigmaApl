// SecondaryCuspsCalculatorTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation

@testable import EnigmaApl

@MainActor
struct SecondaryCuspsCalculatorTests {

    private let natalJD  = 2455197.5
    private let geoLat   = 52.21805555555556
    private let geoLon   = 6.895555555555555
    private let delta    = 0.0001
    private var houseSystemId: Int { Int(HouseSystems.placidus.seId.asciiValue ?? 80) }

    private func makeRequest(_ ayanamsha: Ayanamshas = .tropical) -> CalcRequest {
        CalcRequest(
            JulianDay: natalJD,
            FactorsToUse: [.sun, .moon],
            HouseSystem: houseSystemId,
            Latitude: geoLat,
            Longitude: geoLon,
            Height: 0.0,
            calculationConfig: CalculationConfig(
                houseSystem: .placidus,
                ayanamsha: ayanamsha,
                observerPosition: .geoCentric,
                projectionType: .twoDimensional,
                lunarNodeType: .meanNode,
                lotsType: .sect
            )
        )
    }

    private func calculate(_ method: SecondaryCuspMethods, ageInYears: Double, ayanamsha: Ayanamshas = .tropical)
        throws -> (radix: FullChart, result: SecondaryCuspPositions?) {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let request = makeRequest(ayanamsha)
        let radix = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        let result = try SecondaryCuspsCalculator.calculate(
            method: method,
            radix: radix,
            radixRequest: request,
            natalJD: natalJD,
            eventJD: natalJD + ageInYears * ProgressiveConstants.TROPICAL_YEAR,
            seWrapper: seWrapper
        )
        return (radix, result)
    }

    private func angularDistance(_ a: Double, _ b: Double) -> Double {
        let diff = abs(a - b).truncatingRemainder(dividingBy: 360.0)
        return min(diff, 360.0 - diff)
    }

    @Test("No cusps returns nil")
    func testNone() throws {
        let (_, result) = try calculate(.none, ageInYears: 30.0)
        #expect(result == nil)
    }

    @Test("All methods return the radix cusps at age zero", arguments: [
        SecondaryCuspMethods.naibod, .solarArc, .quotidian
    ])
    func testAgeZero(method: SecondaryCuspMethods) throws {
        let (radix, result) = try calculate(method, ageInYears: 0.0)
        let cusps = try #require(result)
        #expect(cusps.cusps.count == 12)
        #expect(angularDistance(cusps.mc.longitude, radix.HousePositions.midheaven.longitude) < delta)
        #expect(angularDistance(cusps.ascendant.longitude, radix.HousePositions.ascendant.longitude) < delta)
        for (index, cusp) in cusps.cusps.enumerated() {
            #expect(angularDistance(cusp.longitude, radix.HousePositions.cusps[index].longitude) < delta)
        }
    }

    @Test("Sidereal: all methods return the radix cusps at age zero, so nutation is handled in the same way", arguments: [
        SecondaryCuspMethods.naibod, .solarArc, .quotidian
    ])
    func testSiderealAgeZero(method: SecondaryCuspMethods) throws {
        let (radix, result) = try calculate(method, ageInYears: 0.0, ayanamsha: .lahiri)
        let cusps = try #require(result)
        #expect(angularDistance(cusps.mc.longitude, radix.HousePositions.midheaven.longitude) < delta)
        #expect(angularDistance(cusps.ascendant.longitude, radix.HousePositions.ascendant.longitude) < delta)
        for (index, cusp) in cusps.cusps.enumerated() {
            #expect(angularDistance(cusp.longitude, radix.HousePositions.cusps[index].longitude) < delta)
        }
    }

    @Test("Naibod: RAMC moves with the Naibod key")
    func testNaibod() throws {
        let age = 30.0
        let (radix, result) = try calculate(.naibod, ageInYears: age)
        let cusps = try #require(result)
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let ramc = seWrapper.eclipticToEquatorial(eclipticCoordinates: [cusps.mc.longitude, 0.0],
                                                  obliquity: radix.Obliquity).rightAscension
        let expected = radix.HousePositions.midheaven.rightAscension + age * ProgressiveConstants.NAIBOD
        #expect(angularDistance(ramc, expected) < delta)
    }

    @Test("Solar arc: MC moves with the secondary solar arc")
    func testSolarArc() throws {
        let age = 30.0
        let (radix, result) = try calculate(.solarArc, ageInYears: age)
        let cusps = try #require(result)
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let sun = ProgressiveCalculator.performCalculation(
            ProgressiveCalcRequest(julianDay: natalJD + age, method: .secdir),
            calculationConfig: makeRequest().calculationConfig,
            factors: [.sun],
            seWrapper: seWrapper
        )[.sun]!.longitude
        let radixSun = radix.Coordinates[.sun]!.ecliptical.first!.mainPos
        let expected = radix.HousePositions.midheaven.longitude + (sun - radixSun)
        #expect(angularDistance(cusps.mc.longitude, expected) < delta)
    }

    @Test("Quotidian: cusps equal the houses for the secondary moment at the birth place")
    func testQuotidian() throws {
        let age = 30.0
        let (_, result) = try calculate(.quotidian, ageInYears: age)
        let cusps = try #require(result)
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let (raw, ascmc) = try seWrapper.calculateHouses(julianDay: natalJD + age, latitude: geoLat,
                                                         longitude: geoLon, houseSystem: houseSystemId)
        #expect(angularDistance(cusps.mc.longitude, ascmc[1]) < delta)
        #expect(angularDistance(cusps.cusps[1].longitude, raw[2]) < delta)
    }
}
