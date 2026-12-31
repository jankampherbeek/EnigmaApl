// PositionRow.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Row in the table with the positions of factors.
struct PositionRow {
    let factor: Factors
    let longitude: Double
    /// Nil for the ascendant, MC, east point and vertex: no speed is indicated for these points.
    let speedType: SpeedType?
    /// Nil for the ascendant, MC, east point and vertex.
    let latitude: Double?
    let rightAscension: Double
    let declination: Double
    /// Nil for the ascendant, MC, east point and vertex.
    let distance: Double?
    let azimuth: Double
    let altitude: Double

    /// Abbreviation of the speed type, empty for a normal direct speed or if no speed is indicated.
    var speedText: String {
        guard let speedType, speedType != .direct else { return "" }
        return speedType.abbreviation
    }

    /// Rows for the used factors in the standard order. Factors without a complete position are left out.
    static func rows(for chart: FullChart, usedFactors: Set<Factors>, config: CalculationConfig) -> [PositionRow] {
        Factors.allCases
            .filter { usedFactors.contains($0) && !chart.omittedFactors.contains($0) }
            .compactMap { factor in
                if let point = angularPosition(of: factor, in: chart.HousePositions) {
                    return PositionRow(angularPoint: factor, position: point)
                }
                guard factor.calculationType != .Mundane, factor.calculationType != .Unknown,
                      let position = chart.Coordinates[factor] else { return nil }
                return PositionRow(factor: factor, position: position, config: config)
            }
    }

    private static func angularPosition(of factor: Factors, in houses: HousePositions) -> FullCuspPosition? {
        switch factor {
        case .ascendant: return houses.ascendant
        case .mc:        return houses.midheaven
        case .eastPoint: return houses.eastpoint
        case .vertex:    return houses.vertex
        default:         return nil
        }
    }

    private init(angularPoint factor: Factors, position: FullCuspPosition) {
        self.factor = factor
        longitude = position.longitude
        speedType = nil
        latitude = nil
        rightAscension = position.rightAscension
        declination = position.declination
        distance = nil
        azimuth = position.horizontal.azimuth
        altitude = position.horizontal.altitude
    }

    private init?(factor: Factors, position: FullFactorPosition, config: CalculationConfig) {
        guard let ecliptical = position.ecliptical.first,
              let equatorial = position.equatorial.first,
              let horizontal = position.horizontal.first else { return nil }
        self.factor = factor
        longitude = ecliptical.mainPos
        speedType = SpeedOrchestrator().determine(speed: ecliptical.mainPosSpeed, for: factor, config: config)
        latitude = ecliptical.deviation
        rightAscension = equatorial.mainPos
        declination = equatorial.deviation
        distance = ecliptical.distance
        azimuth = horizontal.azimuth
        altitude = horizontal.altitude
    }
}
