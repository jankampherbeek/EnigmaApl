// CycleSelectionTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing

@testable import EnigmaApl

struct CycleSelectionTests {

    @Test func geocentricOnlyDisablesEarth() {
        #expect(CycleSelection.disabledFactors(for: .geoCentric) == [.earth])
        #expect(CycleSelection.coordinates(for: .geoCentric) == Coordinates.allCases)
    }

    @Test func heliocentricDisablesGeocentricFactorsAndEnablesEarth() {
        let expected: Set<Factors> = [
            .sun, .moon, .northNode, .southNode, .apogeeMean, .apogeeKoch, .apogeeInterpolated, .apogeeDuval,
            .persephoneCarteret, .vulcanusCarteret, .priapus, .priapusKoch, .priapusDuval, .priapusInterpolated,
            .dragon, .beast, .blackSun, .diamond
        ]
        #expect(CycleSelection.disabledFactors(for: .helioCentric) == expected)
        #expect(CycleSelection.factors.contains(.earth))
    }

    @Test func heliocentricHasNoDeclinationOrRightAscension() {
        #expect(CycleSelection.coordinates(for: .helioCentric) == [.longitude, .latitude, .distance])
    }

    @Test func enabledFactorsHaveAHeliocentricPosition() {
        let disabled = CycleSelection.disabledFactors(for: .helioCentric)
        for factor in CycleSelection.factors where !disabled.contains(factor) {
            #expect(position(factor, .helioCentric) != 0.0, "\(factor)")
        }
    }

    @Test func heliocentricEarthIsOppositeTheGeocentricSun() {
        let difference = (position(.earth, .helioCentric) - position(.sun, .geoCentric) + 360.0)
            .truncatingRemainder(dividingBy: 360.0)
        // Aberration and light time give a difference of about 0.006 degrees.
        #expect(abs(difference - 180.0) < 0.02)
    }

    private func position(_ factor: Factors, _ observer: ObserverPositions) -> Double {
        let request = PeriodCalculatorRequest(
            Factor: factor, Interval: 1, JdStart: 2451545.0, JdEnd: 2451545.0,
            Coordinate: .longitude, Ayanamsha: .tropical, ObserverPosition: observer)
        let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
        return PeriodCalculator.PerformCalculation(request, seWrapper: seWrapper).first?.position ?? 0.0
    }
}
