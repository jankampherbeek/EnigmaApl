// ConcurrentCalculationTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// The observer position and the ayanamsha are global in the Swiss Ephemeris. Another calculation that changes them
/// at the same time must not influence the results.
@MainActor
@Suite(.tags(.integration))
struct ConcurrentCalculationTests {

    private let jd = 2455197.5
    private let latitude = 52.218
    private let longitude = 6.8956
    private let config = CalculationConfig(ayanamsha: .lahiri, observerPosition: .topoCentric)

    private var seWrapper: SEWrapper { SEWrapperTestCoordinator.shared.getSEWrapper() }

    private func request(_ julianDay: Double, _ factors: [Factors]) -> CalcRequest {
        CalcRequest(JulianDay: julianDay, FactorsToUse: factors, HouseSystem: Int(HouseSystems.placidus.seId.asciiValue ?? 80),
                    Latitude: latitude, Longitude: longitude, Height: 0.0, calculationConfig: config)
    }

    private func chart(_ julianDay: Double) -> FullChart {
        AstronCalcOrchestrator.PerformCalculation(request(julianDay, [.sun, .moon, .persephoneRam, .apogeeDuval]), seWrapper: seWrapper)
    }

    /// Compares the undisturbed result with the results while the observer position and ayanamsha keep changing.
    private func expectUndisturbed(repeats: Int, _ calculate: () throws -> [Double]) async rethrows {
        let expected = try SEWrapper.locked { try calculate() }
        #expect(!expected.isEmpty)
        let disturber = Task.detached {
            let seWrapper = SEWrapper()
            while !Task.isCancelled {
                seWrapper.setTopocentric(geoLon: 151.2, geoLat: -33.9, height: 0.0)
                seWrapper.setAyanamsha(idAyanamsha: Ayanamshas.raman.seId)
                await Task.yield()
            }
        }
        defer { disturber.cancel() }
        var different = 0
        for _ in 0..<repeats {
            if try calculate() != expected { different += 1 }
        }
        #expect(different == 0, "\(different) of \(repeats) results are influenced by another calculation")
    }

    @Test func fullChart() async {
        await expectUndisturbed(repeats: 200) {
            let chart = chart(jd)
            let positions = chart.Coordinates.sorted { $0.key.rawValue < $1.key.rawValue }
                .flatMap { [$0.value.ecliptical[0].mainPos, $0.value.equatorial[0].mainPos] }
            return positions + [chart.HousePositions.ascendant.longitude] + chart.HousePositions.cusps.map(\.longitude)
        }
    }

    @Test func singleCoordinate() async {
        await expectUndisturbed(repeats: 500) {
            [Factors.moon, .persephoneRam].map {
                AstronCalcOrchestrator.PerformSingleCoordinateCalculation(request(jd, [$0]), coordinate: .longitude, seWrapper: seWrapper).position
            }
        }
    }

    @Test func compositeChart() async {
        let charts = [chart(jd), chart(jd + 5000.0)]
        await expectUndisturbed(repeats: 300) {
            let composite = CompositeOrchestrator.calculate(charts: charts, houseSystem: 80, method: .midpointsOnly,
                                                            ayanamsha: .lahiri, seWrapper: seWrapper)
            return composite.HousePositions.cusps.map(\.rightAscension)
        }
    }

    @Test func secondaryCusps() async throws {
        let radix = chart(jd)
        try await expectUndisturbed(repeats: 300) {
            let cusps = try SecondaryCuspsCalculator.calculate(method: .naibod, radix: radix, radixRequest: request(jd, [.sun]),
                                                               natalJD: jd, eventJD: jd + 10000.0, seWrapper: seWrapper)
            return (cusps?.cusps ?? []).map(\.longitude)
        }
    }

    @Test func fixedStar() async {
        await expectUndisturbed(repeats: 300) {
            let star = FixStarsOrchestrator.getFixStar(starName: "alLeo", jdUt: jd, obsPos: .topoCentric, ayanamsha: .lahiri,
                                                       geoLon: longitude, geoLat: latitude, height: 0.0, seWrapper: seWrapper)
            return star.map { [$0.longitude, $0.declination] } ?? []
        }
    }

    /// The topocentric position of a star belongs to the location of the chart, not to the last calculated chart.
    @Test func topocentricFixedStarUsesItsOwnLocation() throws {
        func star(_ observer: ObserverPositions, _ geoLon: Double, _ geoLat: Double) throws -> FixStarResult {
            try #require(FixStarsOrchestrator.getFixStarSet(starNames: ["alLeo"], jdUt: jd, obsPos: observer, ayanamsha: .tropical,
                                                            geoLon: geoLon, geoLat: geoLat, height: 0.0, seWrapper: seWrapper).first)
        }
        let first = try star(.topoCentric, longitude, latitude)
        let elsewhere = try star(.topoCentric, 151.2, -33.9)
        let again = try star(.topoCentric, longitude, latitude)
        #expect(first.longitude == again.longitude)
        #expect(first.longitude != elsewhere.longitude)
        #expect(abs(first.longitude - elsewhere.longitude) < 1.0 / 3600.0)
        #expect(try star(.geoCentric, longitude, latitude).longitude == star(.geoCentric, 151.2, -33.9).longitude)

        let expected = SEWrapper.locked {
            seWrapper.setTopocentric(geoLon: longitude, geoLat: latitude, height: 0.0)
            return seWrapper.calculateFixStar(jdUt: jd, starName: ",alLeo", flags: 2 + 256 + 32768)
        }
        #expect(first.longitude == expected?.mainPos)
    }

    @Test func progressiveCalendar() async {
        let radix = chart(jd)
        await expectUndisturbed(repeats: 5) {
            ProgressiveCalendarOrchestrator(natalJD: jd, radixChart: radix, seWrapper: seWrapper, radixRequest: request(jd, [.sun]))
                .findEvents(startJD: jd, endJD: jd + 400.0, selections: [.init(technique: .transit, factors: [.sun])],
                            radixFactors: [.sun], aspects: [.conjunction, .square], aspectOrb: 1.0, parallelOrb: 1.0, cuspOrb: 1.0,
                            toggles: .init()).events.map(\.jd)
        }
    }

    /// Research keeps running in the background for a long time; the rest of the application must stay usable.
    @Test func otherCalculationsAreNotBlockedByAContinuousCalculation() async {
        let background = Task.detached { [request = request(jd, [.sun, .moon, .persephoneRam])] in
            let seWrapper = SEWrapper()
            while !Task.isCancelled {
                _ = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
            }
        }
        defer { background.cancel() }
        var longest = Duration.zero
        for _ in 0..<100 {
            longest = max(longest, ContinuousClock().measure { _ = chart(jd) })
        }
        #expect(longest < .seconds(1), "longest calculation: \(longest)")
    }
}
