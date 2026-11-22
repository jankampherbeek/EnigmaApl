// ProgressiveCalendarSecondaryCuspsTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// Secondary Ascendant and MC (secondary cusps) in the Progressive Calendar.
@MainActor
struct ProgressiveCalendarSecondaryCuspsTests {

    private let natalJD: Double = 2455197.5
    private let geoLat: Double  = 52.21805555555556
    private let geoLon: Double  = 6.895555555555555
    private let houseSystemId   = 82   // Regiomontanus

    private func makeRequest() -> CalcRequest {
        CalcRequest(
            JulianDay: natalJD,
            FactorsToUse: [.sun, .moon, .mercury, .venus, .mars],
            HouseSystem: houseSystemId,
            Latitude: geoLat,
            Longitude: geoLon,
            Height: 0.0,
            calculationConfig: CalculationConfig(
                houseSystem: HouseSystems(rawValue: houseSystemId) ?? .noHouses,
                ayanamsha: .tropical,
                observerPosition: .geoCentric,
                projectionType: .twoDimensional,
                lunarNodeType: .meanNode,
                lotsType: .sect
            )
        )
    }

    private func onlyCuspConjunctions() -> ProgressiveCalendarOrchestrator.EventKindToggles {
        var toggles = ProgressiveCalendarOrchestrator.EventKindToggles()
        toggles.aspectsToRadix = false
        toggles.parallelsToRadix = false
        toggles.aspectsProgToProg = false
        toggles.parallelsProgToProg = false
        toggles.retrogradeDirectStations = false
        toggles.oobEnterExit = false
        toggles.declinationExtremes = false
        return toggles
    }

    private func run(cuspMethod: SecondaryCuspMethods, startJD: Double, endJD: Double,
                     toggles: ProgressiveCalendarOrchestrator.EventKindToggles,
                     radixFactors: [Factors] = [])
        -> (radix: FullChart, result: ProgressiveCalendarOrchestrator.Result) {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let request = makeRequest()
        let radix = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        let orchestrator = ProgressiveCalendarOrchestrator(natalJD: natalJD, radixChart: radix, seWrapper: seWrapper,
                                                           radixRequest: request)
        let result = orchestrator.findEvents(
            startJD: startJD, endJD: endJD,
            selections: [.init(technique: .secondaryDirection, factors: [.sun], cuspMethod: cuspMethod)],
            radixFactors: radixFactors, aspects: [.conjunction, .square],
            aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0,
            toggles: toggles
        )
        return (radix, result)
    }

    private func angularDistance(_ a: Double, _ b: Double) -> Double {
        let diff = abs(a - b).truncatingRemainder(dividingBy: 360.0)
        return min(diff, 360.0 - diff)
    }

    private func angleEvents(_ events: [ProgressiveCalendarEvent]) -> [ProgressiveCalendarEvent] {
        events.filter {
            if case .cuspConjunction(let factor, _) = $0.kind { return factor == .ascendant || factor == .mc }
            return false
        }
    }

    @Test("No cusps: no events for the secondary Ascendant or MC")
    func testNoCusps() {
        let (_, result) = run(cuspMethod: .none, startJD: natalJD + 1.0,
                              endJD: natalJD + 90.0 * ProgressiveConstants.TROPICAL_YEAR,
                              toggles: onlyCuspConjunctions())
        #expect(angleEvents(result.events).isEmpty)
    }

    @Test("Naibod: the secondary MC reaches the radix cusps at their longitude")
    func testNaibodCuspConjunctions() {
        let (radix, result) = run(cuspMethod: .naibod, startJD: natalJD + 1.0,
                                  endJD: natalJD + 90.0 * ProgressiveConstants.TROPICAL_YEAR,
                                  toggles: onlyCuspConjunctions())
        let mcEvents = angleEvents(result.events).filter {
            if case .cuspConjunction(.mc, _) = $0.kind { return true }
            return false
        }
        // In 90 years the MC moves about 89 degrees: it crosses at least two radix house cusps.
        #expect(mcEvents.count >= 2)
        for event in mcEvents {
            guard case .cuspConjunction(_, let target) = event.kind, case .house(let nr) = target else { continue }
            let cusp = radix.HousePositions.cusps[nr - 1].longitude
            #expect(angularDistance(event.longitude, cusp) < 0.01)
        }
    }

    @Test("Quotidian: the secondary MC returns to the radix MC about once a year")
    func testQuotidianMcReturn() {
        let (_, result) = run(cuspMethod: .quotidian, startJD: natalJD + 30.0,
                              endJD: natalJD + 30.0 + ProgressiveConstants.TROPICAL_YEAR,
                              toggles: onlyCuspConjunctions())
        let returns = angleEvents(result.events).filter {
            if case .cuspConjunction(.mc, .midheaven) = $0.kind { return true }
            return false
        }
        #expect(returns.count == 1)
    }

    @Test("Naibod: aspects between the secondary angles and the radix are found, Asc–MC pair is skipped")
    func testNaibodAspectEpisodes() {
        var toggles = onlyCuspConjunctions()
        toggles.cuspConjunctions = false
        toggles.aspectsToRadix = true
        toggles.aspectsProgToProg = true
        let (_, result) = run(cuspMethod: .naibod, startJD: natalJD + 1.0,
                              endJD: natalJD + 90.0 * ProgressiveConstants.TROPICAL_YEAR,
                              toggles: toggles, radixFactors: [.sun, .moon, .mercury, .venus, .mars])
        let angles: Set<Factors> = [.ascendant, .mc]
        #expect(result.episodes.contains { angles.contains($0.factor1) && $0.kind == .aspectToRadix(.conjunction) ||
                                           angles.contains($0.factor1) && $0.kind == .aspectToRadix(.square) })
        #expect(!result.episodes.contains { angles.contains($0.factor1) && angles.contains($0.factor2) })
    }
}
