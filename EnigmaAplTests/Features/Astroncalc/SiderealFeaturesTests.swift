// SiderealFeaturesTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// Eclipses and Venus Star Points use the zodiac (tropical or sidereal) of the configuration; the BLA schema is always tropical.
@MainActor
struct SiderealFeaturesTests {

    private let natalJD = 2455197.5
    /// Lahiri ayanamsha for the dates in these tests, in degrees; it changes about 0.014 degrees per year.
    private let lahiri = 24.0

    private func difference(_ tropical: Double, _ sidereal: Double) -> Double {
        RangeUtil.valueToRange(tropical - sidereal, lowerLimit: 0.0, upperLimit: 360.0)
    }

    private func request(_ ayanamsha: Ayanamshas) -> CalcRequest {
        CalcRequest(JulianDay: natalJD, FactorsToUse: [.sun], HouseSystem: 80, Latitude: 52.2, Longitude: 6.9, Height: 0.0,
                    calculationConfig: CalculationConfig(ayanamsha: ayanamsha))
    }

    // MARK: - Eclipses

    @Test("Eclipses: same eclipses, longitudes shifted by the ayanamsha")
    func eclipses() {
        let se = SEWrapperTestCoordinator.shared.getSEWrapper()
        let orchestrator = EclipsesOrchestrator(seWrapper: se)
        func find(_ ayanamsha: Ayanamshas) -> [EclipseEvent] {
            orchestrator.findEclipses(startJD: natalJD, endJD: natalJD + 730.0, type: .all,
                                      geoLon: 6.9, geoLat: 52.2, ayanamsha: ayanamsha)
        }
        let tropical = find(.tropical)
        let sidereal = find(.lahiri)
        #expect(!tropical.isEmpty)
        #expect(tropical.map(\.displayJD) == sidereal.map(\.displayJD))
        for (t, s) in zip(tropical, sidereal) {
            #expect(abs(difference(t.longitude, s.longitude) - lahiri) < 0.1)
        }
    }

    // MARK: - Venus Star Point

    @Test("Venus Star Point: same conjunctions, longitudes shifted by the ayanamsha")
    func venusStarPoint() {
        let se = SEWrapperTestCoordinator.shared.getSEWrapper()
        let tropical = VspOrchestrator.calculate(birthJd: natalJD, ayanamsha: .tropical, seWrapper: se)
        let sidereal = VspOrchestrator.calculate(birthJd: natalJD, ayanamsha: .lahiri, seWrapper: se)
        #expect(tropical.count == 5)
        #expect(tropical.map(\.jd) == sidereal.map(\.jd))
        for (t, s) in zip(tropical, sidereal) {
            #expect(abs(difference(t.longitude, s.longitude) - lahiri) < 0.1)
        }
    }

    @Test("Venus Star Point: the model recalculates when only the zodiac of the chart changes")
    func venusStarPointModel() {
        let se = SEWrapperTestCoordinator.shared.getSEWrapper()
        func named(_ ayanamsha: Ayanamshas) -> NamedChart {
            let base = request(ayanamsha)
            return NamedChart(name: "Test", chart: AstronCalcOrchestrator.PerformCalculation(base, seWrapper: se), baseRequest: base)
        }
        let model = VspModel()
        model.refresh(chart: named(.tropical))
        let tropical = model.positions
        model.refresh(chart: named(.lahiri))
        #expect(tropical.count == 5)
        #expect(model.positions.count == 5)
        for (t, s) in zip(tropical, model.positions) {
            #expect(abs(difference(t.longitude, s.longitude) - lahiri) < 0.1)
        }
        model.refresh(chart: named(.tropical))
        #expect(model.positions.map(\.longitude) == tropical.map(\.longitude))
    }

    // MARK: - BLA schema

    @Test("BLA schema: always tropical, also for a sidereal chart", arguments: [Ayanamshas.tropical, .lahiri])
    func blaModel(ayanamsha: Ayanamshas) throws {
        let se = SEWrapperTestCoordinator.shared.getSEWrapper()
        let chart = AstronCalcOrchestrator.PerformCalculation(request(.tropical), seWrapper: se)
        let model = BlaSchemaModel()
        model.recalculate(baseRequest: request(ayanamsha), chartName: "Test")

        let sun = PositionInDegreesConversion.DoubleToDmsSign(try #require(chart.Coordinates[.sun]?.ecliptical.first?.mainPos))
        let cusp = PositionInDegreesConversion.DoubleToDmsSign(chart.HousePositions.cusps[0].longitude)
        let blaSun = try #require(model.blaPositions.first)
        let blaCusp = try #require(model.housePositions.first)
        #expect(blaSun.position == sun.0)
        let sunSign = try #require(sun.1)
        let cuspSign = try #require(cusp.1)
        #expect(blaSun.sign == GlyphSelector.getGlyphForSign(sunSign))
        #expect(blaCusp.position == cusp.0)
        #expect(blaCusp.sign == GlyphSelector.getGlyphForSign(cuspSign))
    }
}
