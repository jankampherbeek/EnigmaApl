// ProgressiveCalendarSiderealTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// The Progressive Calendar uses the zodiac of the radix (tropical or sidereal) for progressive longitudes.
@MainActor
struct ProgressiveCalendarSiderealTests {

    private let natalJD: Double = 2455197.5
    private let geoLat: Double  = 52.21805555555556
    private let geoLon: Double  = 6.895555555555555
    private let houseSystemId   = 82   // Regiomontanus
    /// Length of the sidereal year in days.
    private let siderealYear    = 365.256363

    private func makeRequest(_ ayanamsha: Ayanamshas) -> CalcRequest {
        CalcRequest(
            JulianDay: natalJD,
            FactorsToUse: [.sun],
            HouseSystem: houseSystemId,
            Latitude: geoLat,
            Longitude: geoLon,
            Height: 0.0,
            calculationConfig: CalculationConfig(
                houseSystem: .regiomontanus,
                ayanamsha: ayanamsha,
                observerPosition: .geoCentric,
                projectionType: .twoDimensional,
                lunarNodeType: .meanNode,
                lotsType: .sect
            )
        )
    }

    private func onlyAspectsToRadix() -> ProgressiveCalendarOrchestrator.EventKindToggles {
        var toggles = ProgressiveCalendarOrchestrator.EventKindToggles()
        toggles.parallelsToRadix = false
        toggles.aspectsProgToProg = false
        toggles.parallelsProgToProg = false
        toggles.cuspConjunctions = false
        toggles.retrogradeDirectStations = false
        toggles.oobEnterExit = false
        toggles.declinationExtremes = false
        return toggles
    }

    private func run(_ technique: ProgressiveCalendarTechnique, startJD: Double, endJD: Double)
        -> ProgressiveCalendarOrchestrator.Result {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let request = makeRequest(.lahiri)
        let radix = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        let orchestrator = ProgressiveCalendarOrchestrator(natalJD: natalJD, radixChart: radix, seWrapper: seWrapper,
                                                           radixRequest: request)
        return orchestrator.findEvents(
            startJD: startJD, endJD: endJD,
            selections: [.init(technique: technique, factors: [.sun])],
            radixFactors: [.sun], aspects: [.conjunction],
            aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0,
            toggles: onlyAspectsToRadix()
        )
    }

    @Test("A factor without ephemeris data for the period is left out")
    func testFactorOutsideItsCalculablePeriod() {
        let jd = 1757584.5 // 100 CE
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let request = CalcRequest(JulianDay: jd, FactorsToUse: [.sun], HouseSystem: houseSystemId, Latitude: geoLat,
                                  Longitude: geoLon, Height: 0.0, calculationConfig: CalculationConfig(ayanamsha: .lahiri))
        let radix = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        let factors: [Factors] = [.sun, .chiron]
        let result = ProgressiveCalendarOrchestrator(natalJD: jd, radixChart: radix, seWrapper: seWrapper, radixRequest: request)
            .findEvents(startJD: jd, endJD: jd + 400.0,
                        selections: [.init(technique: .transit, factors: factors),
                                     .init(technique: .secondaryDirection, factors: factors),
                                     .init(technique: .symbolicDirection, factors: factors)],
                        radixFactors: factors, aspects: [.conjunction], aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0,
                        toggles: .init())
        #expect(!result.episodes.isEmpty)
        #expect(!"\(result.episodes) \(result.events)".contains("chiron"))
    }

    @Test("Sidereal radix: the transiting Sun returns to the radix Sun after one sidereal year")
    func testSiderealSolarReturn() {
        let result = run(.transit, startJD: natalJD + 10.0, endJD: natalJD + 400.0)
        #expect(result.episodes.count == 1)
        guard let episode = result.episodes.first else { return }
        // With tropical progressive longitudes against a sidereal radix the return would be about 24 days early.
        #expect(abs(episode.exactJD - (natalJD + siderealYear)) < 0.1)
        #expect(episode.becomesExact)
    }

    @Test("Sidereal radix: the secondary Sun starts conjunct the radix Sun")
    func testSiderealSecondarySunStartsInOrb() {
        let result = run(.secondaryDirection, startJD: natalJD + 10.0,
                         endJD: natalJD + 10.0 * ProgressiveConstants.TROPICAL_YEAR)
        // With tropical progressive longitudes against a sidereal radix the secondary Sun would be
        // about 24 degrees away and never in orb.
        #expect(result.episodes.count == 1)
        guard let episode = result.episodes.first else { return }
        #expect(episode.enterJD == nil)
        #expect(episode.exitJD != nil)
    }
}
