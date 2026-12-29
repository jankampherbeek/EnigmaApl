// SynastryMidpointsOrchestrator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Calculates cross-chart midpoints for a synastry comparison: midpoints formed by
/// one chart's own factor pairs, occupied by the other chart's factors. Mirrors
/// `MidpointsOrchestrator.radixMidpointsOccupiedByProgressive` / `progressiveMidpointsOccupiedByRadix`,
/// generalized to two full charts.
struct SynastryMidpointsOrchestrator {

    private init() {}

    /// Returns midpoint matches where `midpointChart`'s own factor pairs form the midpoint
    /// and `occupantChart`'s factors are checked against it, sorted by orb (most exact first).
    static func midpoints(
        occupiedBy occupantChart: FullChart,
        formedBy midpointChart: FullChart,
        factorConfig: FactorConfig,
        orbConfig: OrbConfig,
        dialType: MidpointDialType
    ) -> [MidpointMatch] {
        let midpointPositions = activePositions(chart: midpointChart, factorConfig: factorConfig)
        guard midpointPositions.count >= 2 else { return [] }
        let occupantPositions = activePositions(chart: occupantChart, factorConfig: factorConfig)
        guard !occupantPositions.isEmpty else { return [] }

        let mids = MidpointsCalculator.calculate(positions: midpointPositions)
        return MidpointMatchFinder.find(
            baseMidpoints: mids,
            positions: occupantPositions,
            dialType: dialType,
            orb: orb(for: dialType, orbConfig: orbConfig)
        )
    }

    /// Returns the matches in the standard order of the factors: by the two factors that form the midpoint,
    /// then by the factor of the other chart. Within a pair the factors are in standard order as well.
    static func inStandardOrder(_ matches: [MidpointMatch]) -> [MidpointMatch] {
        matches
            .map { match in
                guard match.factor1.standardIndex > match.factor2.standardIndex else { return match }
                return MidpointMatch(
                    factor1: match.factor2,
                    factor2: match.factor1,
                    midpointPosition: match.midpointPosition,
                    matchingFactor: match.matchingFactor,
                    matchingPosition: match.matchingPosition,
                    actualOrb: match.actualOrb,
                    maxOrb: match.maxOrb
                )
            }
            .sorted {
                ($0.factor1.standardIndex, $0.factor2.standardIndex, $0.matchingFactor.standardIndex)
                    < ($1.factor1.standardIndex, $1.factor2.standardIndex, $1.matchingFactor.standardIndex)
            }
    }

    // MARK: - Private helpers

    /// Returns (factor, ecliptic longitude) for all used factors. Ascendant, MC, East Point and Vertex are taken
    /// from the house positions, so they are included even if they were not part of the chart's calculation.
    private static func activePositions(
        chart: FullChart,
        factorConfig: FactorConfig
    ) -> [(Factors, Double)] {
        factorConfig.factorSettings.filter { $0.isUsed }.compactMap { setting in
            guard let longitude = longitude(of: setting.factor, in: chart) else { return nil }
            return (setting.factor, longitude)
        }
    }

    private static func longitude(of factor: Factors, in chart: FullChart) -> Double? {
        switch factor {
        case .ascendant: return chart.HousePositions.ascendant.longitude
        case .mc:        return chart.HousePositions.midheaven.longitude
        case .eastPoint: return chart.HousePositions.eastpoint.longitude
        case .vertex:    return chart.HousePositions.vertex.longitude
        default:         return chart.Coordinates[factor]?.ecliptical.first?.mainPos
        }
    }

    private static func orb(for dialType: MidpointDialType, orbConfig: OrbConfig) -> Double {
        switch dialType {
        case .dial360: return orbConfig.midpoint360DialOrb
        case .dial90:  return orbConfig.midpoint90DialOrb
        case .dial45:  return orbConfig.midpoint45DialOrb
        }
    }
}
