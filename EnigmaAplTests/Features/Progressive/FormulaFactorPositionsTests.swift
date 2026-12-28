// FormulaFactorPositionsTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// Factors with their own calculation (not the Swiss Ephemeris) in Prenatal and the Progressive Calendar.
@MainActor
struct FormulaFactorPositionsTests {

    private let natalJD: Double = 2455197.5
    private let formulaFactors: [Factors] = [
        .persephoneRam, .hermesRam, .demeterRam, .persephoneCarteret, .vulcanusCarteret,
        .priapus, .priapusKoch, .dragon, .beast, .southNode, .blackSun, .diamond,
        .apogeeDuval, .priapusDuval, .priapusInterpolated
    ]

    private var seWrapper: SEWrapper { SEWrapperTestCoordinator.shared.getSEWrapper() }

    private func request(_ jd: Double, _ ayanamsha: Ayanamshas) -> CalcRequest {
        CalcRequest(JulianDay: jd, FactorsToUse: formulaFactors + [.sun], HouseSystem: 80, Latitude: 52.0, Longitude: 7.0,
                    Height: 0.0, calculationConfig: CalculationConfig(ayanamsha: ayanamsha, lunarNodeType: .trueNode))
    }

    private func chart(_ jd: Double, _ ayanamsha: Ayanamshas = .tropical) -> FullChart {
        AstronCalcOrchestrator.PerformCalculation(request(jd, ayanamsha), seWrapper: seWrapper)
    }

    private func distance(_ a: Double, _ b: Double) -> Double {
        abs(RangeUtil.valueToRange(a - b, lowerLimit: -180.0, upperLimit: 180.0))
    }

    @Test("All factors with a geocentric motion can be selected, in the standard order")
    func testSelectableFactors() {
        let excluded: Set<Factors> = [.earth, .ascendant, .mc, .eastPoint, .vertex, .zeroAries, .parsfortuna, .logTimeScale, .agePoint]
        #expect(PreNatalOrchestrator.selectableFactors == Factors.allCases.filter { !excluded.contains($0) })
        #expect(ProgressiveCalendarModel.selectableFactors == PreNatalOrchestrator.selectableFactors)
        #expect(PreNatalOrchestrator.selectableFactors.filter(FormulaFactorPositions.applies) .count == formulaFactors.count)
    }

    @Test("Positions are the same as in a chart", arguments: [Ayanamshas.tropical, .lahiri])
    func testPositions(ayanamsha: Ayanamshas) throws {
        let positions = FormulaFactorPositions(seWrapper: seWrapper, lunarNodeType: .trueNode, ayanamsha: ayanamsha)
        for jd in [natalJD, 2433282.5, 2470000.25] {
            let chart = chart(jd, ayanamsha)
            for factor in formulaFactors {
                let expected = try #require(chart.Coordinates[factor])
                #expect(distance(positions.longitude(factor, jd), expected.ecliptical[0].mainPos) < 1e-6, "\(factor)")
                #expect(abs(positions.declination(factor, jd) - expected.equatorial[0].deviation) < 1e-6, "\(factor)")
                if FormulaFactorPositions.hasStations(factor) {
                    #expect(abs(positions.longitudeSpeed(factor, jd) - expected.ecliptical[0].mainPosSpeed) < 0.01, "\(factor)")
                }
            }
        }
    }

    @Test("Prenatal: planets of the School of Ram have stations and aspects, fixed pairs have no aspects")
    func testPrenatal() throws {
        let (moments, _) = PreNatalOrchestrator(lunarNodeType: .trueNode).calculate(
            natalJD: natalJD, conceptionJD: natalJD - 273.217,
            selectedFactors: [.sun] + formulaFactors, selectedAspects: [.conjunction, .square, .opposition],
            useAspects: true, useEclipses: false, useIngresses: true, useRetroDirect: true)
        var stationFactors: Set<Factors> = []
        var aspectFactors: Set<Factors> = []
        for moment in moments {
            switch moment.kind {
            case .direct(let factor), .retrograde(let factor):
                stationFactors.insert(factor)
                let expected = try #require(chart(moment.prenatalJD).Coordinates[factor]).ecliptical[0]
                #expect(distance(moment.longitude1, expected.mainPos) < 1e-4, "\(factor)")
            case .aspect(_, let factor1, let factor2):
                aspectFactors.formUnion([factor1, factor2])
                #expect(!ImplicitAspects.isImplicit(factor1, factor2))
            default: break
            }
        }
        #expect(stationFactors.isSuperset(of: [.persephoneRam, .hermesRam, .demeterRam]))
        #expect(stationFactors.isDisjoint(with: [.blackSun, .diamond, .persephoneCarteret, .vulcanusCarteret]))
        #expect(aspectFactors.isSuperset(of: formulaFactors))
    }

    @Test("Progressive Calendar: radix factors that are not in the chart are calculated, zero Aries only in the tropical zodiac",
          arguments: [Ayanamshas.tropical, .lahiri])
    func testRadixPoints(ayanamsha: Ayanamshas) throws {
        let isTropical = ayanamsha == .tropical
        let selected: [Factors] = [.moon, .persephoneRam, .hermesRam, .demeterRam, .apogeeDuval, .chiron,
                                   .ascendant, .mc, .eastPoint, .vertex, .zeroAries, .parsfortuna]
        let points = selected.filter { isTropical || $0 != .zeroAries }
        let excluded: Set<Factors> = isTropical ? [.earth, .logTimeScale, .agePoint] : [.earth, .logTimeScale, .agePoint, .zeroAries]
        #expect(ProgressiveCalendarModel.selectableRadixFactors(for: ayanamsha) == Factors.allCases.filter { !excluded.contains($0) })

        let base = request(natalJD, ayanamsha)
        let withPoints = AstronCalcOrchestrator.PerformCalculation(
            CalcRequest(JulianDay: natalJD, FactorsToUse: [.sun] + points, HouseSystem: 80, Latitude: 52.0, Longitude: 7.0,
                        Height: 0.0, calculationConfig: base.calculationConfig), seWrapper: seWrapper)
        let sunChart = AstronCalcOrchestrator.PerformCalculation(
            CalcRequest(JulianDay: natalJD, FactorsToUse: [.sun], HouseSystem: 80, Latitude: 52.0, Longitude: 7.0,
                        Height: 0.0, calculationConfig: base.calculationConfig), seWrapper: seWrapper)
        var toggles = ProgressiveCalendarOrchestrator.EventKindToggles()
        toggles.cuspConjunctions = false
        let result = ProgressiveCalendarOrchestrator(natalJD: natalJD, radixChart: sunChart, seWrapper: seWrapper,
                                                     lunarNodeType: .trueNode, radixRequest: base)
            .findEvents(startJD: natalJD, endJD: natalJD + 366.0, selections: [.init(technique: .transit, factors: [.sun])],
                        radixFactors: selected, aspects: [.square], aspectOrb: 1.0, parallelOrb: 0.5, cuspOrb: 1.0, toggles: toggles)
        for point in points {
            let exact = result.episodes.filter { $0.factor2 == point && $0.kind == .aspectToRadix(.square) && $0.becomesExact }
            #expect(exact.count >= 2, "\(point)")
            let radixLongitude = try #require(withPoints.Coordinates[point]).ecliptical[0].mainPos
            for episode in exact {
                let sun = try #require(chart(episode.exactJD, ayanamsha).Coordinates[.sun]).ecliptical[0].mainPos
                #expect(abs(distance(sun, radixLongitude) - 90.0) < 0.001, "\(point)")
            }
        }
        #expect(result.episodes.contains { $0.factor2 == .ascendant && ($0.kind == .parallelToRadix || $0.kind == .contraParallelToRadix) })
        #expect(result.episodes.contains { $0.factor2 == .zeroAries } == isTropical)
        #expect(!result.episodes.contains { $0.factor2 == .zeroAries && ($0.kind == .parallelToRadix || $0.kind == .contraParallelToRadix) })
    }

    @Test("Progressive Calendar: events match a chart, fixed pairs and unknown declinations are left out",
          arguments: [Ayanamshas.tropical, .lahiri])
    func testCalendar(ayanamsha: Ayanamshas) throws {
        let noDeclination: Set<Factors> = [.persephoneCarteret, .vulcanusCarteret, .apogeeDuval, .priapusDuval]
        let result = ProgressiveCalendarOrchestrator(
            natalJD: natalJD, radixChart: chart(natalJD, ayanamsha), seWrapper: seWrapper, lunarNodeType: .trueNode,
            radixRequest: request(natalJD, ayanamsha))
            .findEvents(startJD: natalJD, endJD: natalJD + 400.0,
                        selections: [.init(technique: .transit, factors: formulaFactors)],
                        radixFactors: [.sun, .persephoneRam, .apogeeDuval], aspects: [.conjunction, .opposition],
                        aspectOrb: 1.0, parallelOrb: 0.5, cuspOrb: 1.0, toggles: .init())
        var stationFactors: Set<Factors> = []
        for event in result.events {
            let factor: Factors
            switch event.kind {
            case .retrogradeStation(let f), .directStation(let f): stationFactors.insert(f); factor = f
            case .zeroDeclination(let f), .oobEnter(let f), .oobExit(let f): #expect(!noDeclination.contains(f)); factor = f
            case .maxDeclination(let f, _): #expect(!noDeclination.contains(f)); factor = f
            case .cuspConjunction(let f, _): factor = f
            }
            let expected = try #require(chart(event.jd, ayanamsha).Coordinates[factor]).ecliptical[0]
            #expect(distance(event.longitude, expected.mainPos) < 1e-4, "\(event.kind)")
        }
        #expect(stationFactors.isSuperset(of: [.persephoneRam, .hermesRam, .demeterRam]))
        #expect(stationFactors.isDisjoint(with: [.blackSun, .diamond]))
        #expect(result.episodes.contains { $0.factor1 == .persephoneRam && $0.factor2 == .persephoneRam })
        for episode in result.episodes {
            switch episode.kind {
            case .aspectProgToProg:
                #expect(!ImplicitAspects.isImplicit(episode.factor1, episode.factor2))
            case .parallelProgToProg, .contraParallelProgToProg:
                #expect(!ImplicitAspects.isImplicit(episode.factor1, episode.factor2))
                #expect(noDeclination.isDisjoint(with: [episode.factor1, episode.factor2]))
            case .parallelToRadix, .contraParallelToRadix:
                #expect(noDeclination.isDisjoint(with: [episode.factor1, episode.factor2]))
            case .aspectToRadix: break
            }
        }
    }
}
