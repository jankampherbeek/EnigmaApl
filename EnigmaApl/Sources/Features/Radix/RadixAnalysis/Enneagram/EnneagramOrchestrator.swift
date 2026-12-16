// EnneagramOrchestrator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Coordinates the enneagram calculation from a FullChart and user options.
struct EnneagramOrchestrator {

    private init() {}

    struct Options {
        var useHouses: Bool = true
        var doublePluto: Bool = false
        var useUpdatedVersion: Bool = true
        var selectedFactors: Set<Factors> = Set(EnneagramCalculator.factorToPointId.keys)
    }

    /// Returns the 9 type strengths, sorted highest-first.
    static func strengths(chart: FullChart, options: Options) -> [EnneagramTypeResult] {
        let signsData  = EnneagramDataLoader.signs(updated: options.useUpdatedVersion)
        let housesData = EnneagramDataLoader.houses(updated: options.useUpdatedVersion)
        let positions  = activePositions(chart: chart, options: options)
        let cusps      = buildCuspArray(chart: chart)
        return EnneagramCalculator.calculateStrengths(
            signs: signsData,
            houses: housesData,
            factorPositions: positions,
            cuspLongitudes: cusps,
            useHouses: options.useHouses,
            doublePluto: options.doublePluto
        )
    }

    /// Returns per-factor detail lines.
    static func details(chart: FullChart, options: Options) -> [EnneagramDetailLine] {
        let signsData  = EnneagramDataLoader.signs(updated: options.useUpdatedVersion)
        let housesData = EnneagramDataLoader.houses(updated: options.useUpdatedVersion)
        let positions  = activePositions(chart: chart, options: options)
        let cusps      = buildCuspArray(chart: chart)
        return EnneagramCalculator.calculateDetails(
            signs: signsData,
            houses: housesData,
            factorPositions: positions,
            cuspLongitudes: cusps,
            useHouses: options.useHouses,
            doublePluto: options.doublePluto
        )
    }

    /// Returns a chart that contains all factors the enneagram uses, independent of the factors that are
    /// selected in the configuration. When the chart already contains them, it is returned unchanged;
    /// otherwise the chart is recalculated with the same moment, location and calculation settings.
    static func chartWithEnneagramFactors(_ named: NamedChart, seWrapper: SEWrapper) -> FullChart {
        let chart = named.chart
        let complete = EnneagramCalculator.factorOrder.allSatisfy { chart.Coordinates[$0] != nil }
        if complete { return chart }
        let base = named.baseRequest
        let request = CalcRequest(
            JulianDay: base.JulianDay,
            FactorsToUse: EnneagramCalculator.factorOrder,
            HouseSystem: base.HouseSystem,
            Latitude: base.Latitude,
            Longitude: base.Longitude,
            Height: base.Height,
            calculationConfig: base.calculationConfig
        )
        return AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
    }

    // MARK: - Helpers

    private static func activePositions(chart: FullChart, options: Options) -> [(Factors, Double)] {
        EnneagramCalculator.factorOrder.compactMap { factor -> (Factors, Double)? in
            guard options.selectedFactors.contains(factor) else { return nil }
            guard let pos = chart.Coordinates[factor],
                  let longitude = pos.ecliptical.first?.mainPos else { return nil }
            return (factor, longitude)
        }
    }

    /// Builds a [Double] where index 0 is unused and [1..12] are the cusp longitudes.
    /// Empty when the chart has no cusps ('No houses'), so houses are not used.
    private static func buildCuspArray(chart: FullChart) -> [Double] {
        let cusps = chart.HousePositions.cusps
        guard cusps.count >= 12 else { return [] }
        var arr = [Double](repeating: 0.0, count: 13)
        for i in 0..<min(12, cusps.count) {
            arr[i + 1] = cusps[i].longitude
        }
        return arr
    }
}
