// PreNatalApogeeDuvalTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// The apogee according to Duval is not supported by the SE; Prenatal must use its formula, always tropical.
@MainActor
struct PreNatalApogeeDuvalTests {

    private let natalJD: Double = 2455197.5
    private let conceptionJD: Double = 2455197.5 - 273.217

    @Test("Moments for the apogee according to Duval match the positions in a tropical chart")
    func testApogeeDuval() throws {
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        let (moments, _) = PreNatalOrchestrator().calculate(
            natalJD: natalJD, conceptionJD: conceptionJD,
            selectedFactors: [.sun, .apogeeDuval], selectedAspects: [.conjunction, .square],
            useAspects: true, useEclipses: false, useIngresses: true, useRetroDirect: true)

        var (ingresses, stations, aspects) = (0, 0, 0)
        for moment in moments {
            let chart = AstronCalcOrchestrator.PerformCalculation(
                CalcRequest(JulianDay: moment.prenatalJD, FactorsToUse: [.sun, .apogeeDuval], HouseSystem: 80,
                            Latitude: 52.0, Longitude: 7.0, Height: 0.0, calculationConfig: CalculationConfig()),
                seWrapper: seWrapper)
            func position(_ factor: Factors) throws -> MainAstronomicalPosition {
                try #require(chart.Coordinates[factor]).ecliptical[0]
            }
            func expectSame(_ a: Double, _ b: Double) {
                #expect(abs(RangeUtil.valueToRange(a - b, lowerLimit: -180.0, upperLimit: 180.0)) < 0.001)
            }
            switch moment.kind {
            case .ingress(let factor, _):
                expectSame(moment.longitude1, try position(factor).mainPos)
                if factor == .apogeeDuval { ingresses += 1 }
            case .direct(let factor), .retrograde(let factor):
                #expect(factor == .apogeeDuval)
                expectSame(moment.longitude1, try position(factor).mainPos)
                #expect(abs(try position(factor).mainPosSpeed) < 0.001)
                stations += 1
            case .aspect(_, let factor1, let factor2):
                expectSame(moment.longitude1, try position(factor1).mainPos)
                expectSame(try #require(moment.longitude2), try position(factor2).mainPos)
                aspects += 1
            default:
                Issue.record("Unexpected moment \(moment.kind)")
            }
        }
        #expect(ingresses > 0)
        #expect(stations > 0)
        #expect(aspects > 0)
    }
}
