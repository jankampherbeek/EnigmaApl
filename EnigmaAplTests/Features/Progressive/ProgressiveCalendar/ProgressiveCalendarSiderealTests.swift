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

    @Test("Stations keep their date in a sidereal zodiac, only the longitude is sidereal",
          arguments: [ProgressiveCalendarTechnique.transit, .secondaryDirection])
    func testStationsDoNotDependOnZodiac(technique: ProgressiveCalendarTechnique) {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        var toggles = onlyAspectsToRadix()
        toggles.aspectsToRadix = false
        toggles.retrogradeDirectStations = true
        func stations(_ ayanamsha: Ayanamshas) -> [ProgressiveCalendarEvent] {
            let request = makeRequest(ayanamsha)
            let radix = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
            return ProgressiveCalendarOrchestrator(natalJD: natalJD, radixChart: radix, seWrapper: seWrapper, radixRequest: request)
                .findEvents(startJD: natalJD, endJD: natalJD + (technique == .transit ? 800.0 : 36500.0),
                            selections: [.init(technique: technique, factors: [.mercury, .saturn, .pluto])],
                            radixFactors: [.sun], aspects: [.conjunction], aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0,
                            toggles: toggles).events
        }
        let tropical = stations(.tropical)
        let sidereal = stations(.lahiri)
        #expect(!tropical.isEmpty)
        #expect(tropical.map(\.jd) == sidereal.map(\.jd))
        for (t, s) in zip(tropical, sidereal) {
            let shift = RangeUtil.valueToRange(t.longitude - s.longitude, lowerLimit: 0.0, upperLimit: 360.0)
            #expect(abs(shift - 24.0) < 0.1)
        }
    }

    @Test("The apogee according to Duval has the same longitude as in a chart, and no declination",
          arguments: [Ayanamshas.tropical, .lahiri])
    func testApogeeDuval(ayanamsha: Ayanamshas) throws {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let base = makeRequest(ayanamsha)
        func chart(_ jd: Double) -> FullChart {
            AstronCalcOrchestrator.PerformCalculation(
                CalcRequest(JulianDay: jd, FactorsToUse: [.sun, .apogeeDuval], HouseSystem: houseSystemId, Latitude: geoLat,
                            Longitude: geoLon, Height: 0.0, calculationConfig: base.calculationConfig), seWrapper: seWrapper)
        }
        let result = ProgressiveCalendarOrchestrator(natalJD: natalJD, radixChart: chart(natalJD), seWrapper: seWrapper, radixRequest: base)
            .findEvents(startJD: natalJD, endJD: natalJD + 800.0,
                        selections: [.init(technique: .transit, factors: [.apogeeDuval])],
                        radixFactors: [.sun, .apogeeDuval], aspects: [.conjunction, .square],
                        aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0, toggles: .init())
        let stations = result.events.filter {
            switch $0.kind {
            case .retrogradeStation, .directStation: return true
            default: return false
            }
        }
        #expect(!stations.isEmpty)
        #expect(stations.count < result.events.count) // also cusp conjunctions
        for event in result.events {
            let expected = try #require(chart(event.jd).Coordinates[.apogeeDuval]).ecliptical[0]
            #expect(abs(RangeUtil.valueToRange(event.longitude - expected.mainPos, lowerLimit: -180.0, upperLimit: 180.0)) < 0.0001)
            switch event.kind {
            case .retrogradeStation, .directStation: #expect(abs(expected.mainPosSpeed) < 0.001)
            case .cuspConjunction: break
            default: Issue.record("Unexpected event \(event.kind)")
            }
        }
        #expect(!result.episodes.isEmpty)
        for episode in result.episodes {
            guard case .aspectToRadix = episode.kind else {
                Issue.record("Unexpected episode \(episode.kind)")
                continue
            }
        }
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
