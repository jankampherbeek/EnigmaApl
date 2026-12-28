// SiderealAndPeriodTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// Sidereal positions, speeds and calculable periods for all factors in a chart.
@MainActor
@Suite(.tags(.integration))
struct SiderealAndPeriodTests {

    private let jd = 2461041.5 // 2026/1/1 0:00 UT
    private let all = Factors.allCases.filter {
        $0.calculationType != .Mundane && $0.calculationType != .ZodiacFixed && $0 != .logTimeScale && $0 != .agePoint && $0 != .earth
    }

    private var seWrapper: SEWrapper { SEWrapperTestCoordinator.shared.getSEWrapper() }

    private func chart(_ jd: Double, ayanamsha: Ayanamshas = .tropical, projection: ProjectionTypes = .twoDimensional,
                       observer: ObserverPositions = .geoCentric) -> FullChart {
        AstronCalcOrchestrator.PerformCalculation(CalcRequest(
            JulianDay: jd, FactorsToUse: all, HouseSystem: Int(HouseSystems.placidus.seId.asciiValue ?? 80),
            Latitude: 52.0, Longitude: 7.0, Height: 0.0,
            calculationConfig: CalculationConfig(ayanamsha: ayanamsha, observerPosition: observer, projectionType: projection)
        ), seWrapper: seWrapper)
    }

    /// Other tests run at the same time and can change the ayanamsha, so set and read it while holding the lock.
    private func lahiriOffset() -> Double {
        SEWrapper.locked {
            seWrapper.setAyanamsha(idAyanamsha: Ayanamshas.lahiri.seId)
            return seWrapper.getAyanamshaOffset(jdUt: jd)
        }
    }

    private func difference(_ a: Double, _ b: Double) -> Double {
        RangeUtil.valueToRange(a - b, lowerLimit: -180.0, upperLimit: 180.0)
    }

    @Test(arguments: [(ProjectionTypes.twoDimensional, ObserverPositions.geoCentric),
                      (.obliqueLongitude, .geoCentric), (.twoDimensional, .topoCentric)])
    func siderealChartSubtractsTheAyanamshaOnceFromLongitudeOnly(projection: ProjectionTypes, observer: ObserverPositions) throws {
        let tropical = chart(jd, projection: projection, observer: observer)
        let sidereal = chart(jd, ayanamsha: .lahiri, projection: projection, observer: observer)
        let offset = lahiriOffset()
        #expect(Set(sidereal.Coordinates.keys) == Set(tropical.Coordinates.keys))
        for (factor, t) in tropical.Coordinates {
            let s = try #require(sidereal.Coordinates[factor])
            let long = difference(t.ecliptical[0].mainPos, s.ecliptical[0].mainPos)
            let ra = difference(t.equatorial[0].mainPos, s.equatorial[0].mainPos)
            let decl = t.equatorial[0].deviation - s.equatorial[0].deviation
            #expect(abs(long - offset) < 0.01, "\(factor) longitude")
            #expect(abs(ra) < 0.01, "\(factor) right ascension")
            #expect(abs(decl) < 0.01, "\(factor) declination")
        }
    }

    @Test func oppositePointsHaveTheRightDeclinationAndLatitudeSpeed() throws {
        let (before, now, after) = (chart(jd - 0.05), chart(jd), chart(jd + 0.05))
        for factor in [Factors.southNode, .priapus, .priapusKoch, .priapusInterpolated] {
            let first = try #require(before.Coordinates[factor]).equatorial[0].deviation
            let last = try #require(after.Coordinates[factor]).equatorial[0].deviation
            let speed = try #require(now.Coordinates[factor]).equatorial[0].deviationSpeed
            #expect(abs(speed - (last - first) / 0.1) < 0.005, "\(factor)")
            let firstLat = try #require(before.Coordinates[factor]).ecliptical[0].deviation
            let lastLat = try #require(after.Coordinates[factor]).ecliptical[0].deviation
            let latSpeed = try #require(now.Coordinates[factor]).ecliptical[0].deviationSpeed
            #expect(abs(latSpeed - (lastLat - firstLat) / 0.1) < 0.005, "\(factor) latitude")
        }
    }

    /// Dragon and Beast are at 90 degrees from the lunar node, in longitude and also in right ascension and declination.
    @Test func dragonAndBeastAreAtNinetyDegreesFromTheNode() throws {
        let (before, chart, after) = (chart(jd - 0.05), chart(jd), chart(jd + 0.05))
        let node = try #require(chart.Coordinates[.northNode]).ecliptical[0].mainPos
        for (factor, distance) in [(Factors.dragon, 90.0), (.beast, -90.0)] {
            let position = try #require(chart.Coordinates[factor])
            let (ecl, equ) = (position.ecliptical[0], position.equatorial[0])
            let (ra, decl) = seWrapper.eclipticToEquatorial(eclipticCoordinates: [node + distance, ecl.deviation],
                                                            obliquity: chart.Obliquity)
            let first = try #require(before.Coordinates[factor]).equatorial[0].deviation
            let last = try #require(after.Coordinates[factor]).equatorial[0].deviation
            #expect(abs(difference(ecl.mainPos, node) - distance) < 1e-6, "\(factor) longitude")
            #expect(abs(difference(equ.mainPos, ra)) < 1e-6, "\(factor) right ascension")
            #expect(abs(equ.deviation - decl) < 1e-6, "\(factor) declination")
            // In 2026 the node is in Pisces: Dragon is far north and Beast far south
            #expect(equ.deviation * (distance / 90.0) > 27.0, "\(factor) declination")
            #expect(abs(equ.deviationSpeed - (last - first) / 0.1) < 0.002, "\(factor) declination speed")
        }
    }

    /// On this day Persephone (Ram) passes from 360 to 0 degrees.
    @Test func speedInLongitudeHasNoJumpAtZeroDegrees() throws {
        let position = try #require(chart(2454228.5).Coordinates[.persephoneRam])
        #expect(abs(position.ecliptical[0].mainPosSpeed) < 0.1)
        #expect(abs(position.equatorial[0].mainPosSpeed) < 0.1)
    }

    /// The periods must match the ephemeris files: calculable at the limits, not calculable well outside them.
    @Test func calculablePeriodMatchesTheEphemeris() throws {
        for factor in all where factor.calculationType == .CommonSe {
            let period = try #require(factor.calculablePeriod)
            for flags in [258, 258 + 2048] {
                #expect(calculates(factor, period.lowerBound, flags), "\(factor) start")
                #expect(calculates(factor, period.upperBound, flags), "\(factor) end")
            }
            if factor == .northNode || factor == .apogeeMean { continue } // available for a somewhat longer period
            #expect(!calculates(factor, period.lowerBound - 1000.0, 258), "\(factor) before start")
            #expect(!calculates(factor, period.upperBound + 1000.0, 258), "\(factor) after end")
        }
    }

    private func calculates(_ factor: Factors, _ jd: Double, _ flags: Int) -> Bool {
        seWrapper.calculateFactorPosition(julianDay: jd, factor: factor.seId, flags: flags) != nil
    }

    @Test(arguments: [-3026600.0, 625000.0, 640648.0, 1757584.5, 2816292.0, 3419438.0, 7857120.0])
    func chartLeavesOutExactlyTheFactorsOutsideTheirPeriod(jd: Double) {
        let chart = chart(jd)
        let expected = Set(all.filter { !$0.isCalculable(at: jd) })
        #expect(Set(chart.omittedFactors) == expected)
        #expect(expected.isDisjoint(with: chart.Coordinates.keys))
        let missing = Set(all).subtracting(expected).subtracting(chart.skippedFactors).subtracting(chart.Coordinates.keys)
        #expect(missing.filter { $0.calculationType != .Lots }.isEmpty)
    }

    @Test func cyclesUseTheAyanamsha() throws {
        func position(_ factor: Factors, _ ayanamsha: Ayanamshas) throws -> Double {
            try #require(PeriodCalculator.PerformCalculation(PeriodCalculatorRequest(
                Factor: factor, Interval: 1.0, JdStart: jd, JdEnd: jd, Coordinate: .longitude,
                Ayanamsha: ayanamsha, ObserverPosition: .geoCentric), seWrapper: seWrapper).first).position
        }
        for factor in [Factors.sun, .mars, .persephoneRam] {
            let shift = difference(try position(factor, .tropical), try position(factor, .lahiri))
            #expect(abs(shift - lahiriOffset()) < 0.01, "\(factor)")
        }
    }

    @Test func cyclesStartAtTheCalculablePeriod() {
        let series = PeriodCalculator.PerformCalculation(PeriodCalculatorRequest(
            Factor: .chiron, Interval: 1.0, JdStart: 1967600.0, JdEnd: 1967605.0, Coordinate: .longitude,
            Ayanamsha: .tropical, ObserverPosition: .geoCentric), seWrapper: seWrapper)
        #expect(series.map(\.julianDay) == [1967602.0, 1967603.0, 1967604.0, 1967605.0])
    }
}
