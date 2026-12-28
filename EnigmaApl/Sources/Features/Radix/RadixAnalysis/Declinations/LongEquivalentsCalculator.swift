// LongEquivalentsCalculator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// The longitude equivalent for a single chart factor.
///
/// `longitudeEquivalent` is the ecliptic longitude (0–360°) that corresponds to
/// the factor's declination, taking obliquity and out-of-bounds status into account.
struct LongEquivalentResult {
    /// The factor this result belongs to.
    let factor: Factors
    /// Computed longitude equivalent in degrees (0–360°).
    let longitudeEquivalent: Double
    /// `true` when the factor's declination exceeds the obliquity (out of bounds).
    let isOutOfBounds: Bool
    /// Co-declination: the declination reflected with respect to the maximum declination of the Sun.
    /// Only set for out-of-bounds factors; `nil` otherwise.
    let coDeclination: Double?
}

/// Calculates the longitude equivalent for every active factor in a chart.
///
/// The algorithm mirrors `LongitudeEquivalentHandler` from Enigma Suite:
///
/// 1. For each active factor collect its ecliptic longitude and equatorial declination.
/// 2. If `|declination| > obliquity` the factor is **out of bounds (OOB)**:
///    reflect its declination back inside the ecliptic band:
///    `reflected = sign(decl) × (obliquity − (|decl| − obliquity))`
/// 3. Convert the (possibly reflected) declination to a longitude candidate:
///    `candidate1 = asin(sin(decl) / sin(obliquity))` (degrees, normalised to 0–360).
/// 4. Compute the second longitude with the same declination:
///    `candidate2 = 180 − c1` (normalised to 0–360).
/// 5. Return the candidate whose shortest distance on the circle to the actual longitude is smaller.
///
/// The relation between declination and longitude only holds in the tropical zodiac. For a sidereal chart
/// the longitudes are first converted to tropical, and the resulting equivalent is converted back to sidereal.
struct LongEquivalentsCalculator {

    private init() {}

    /// Compute longitude equivalents for all active factors in a chart.
    ///
    /// - Parameters:
    ///   - chart: The calculated chart; supplies ecliptic longitude, equatorial
    ///     declination, and `Obliquity`.
    ///   - factorConfig: Determines which factors are active (`isUsed == true`).
    ///   - siderealOffset: Tropical minus sidereal longitude for the chart; 0.0 for a tropical chart.
    /// - Returns: One `LongEquivalentResult` per active factor that has both
    ///   ecliptic and equatorial data in the chart.
    static func equivalents(
        chart: FullChart,
        factorConfig: FactorConfig,
        siderealOffset: Double = 0.0
    ) -> [LongEquivalentResult] {
        let obliquity = chart.Obliquity

        return factorConfig.factorSettings
            .filter { $0.isUsed }
            .compactMap { settings -> LongEquivalentResult? in
                guard let (chartLongitude, rawDecl) = DeclMidpointsCalculator.longAndDeclination(
                    for: settings.factor, in: chart
                ) else { return nil }
                let longitude = shifted(chartLongitude, by: siderealOffset)

                // OOB check and reflection
                var declination = rawDecl
                var oob         = false
                if abs(rawDecl) > obliquity {
                    let oobPart = abs(rawDecl) - obliquity
                    declination = rawDecl > 0 ? obliquity - oobPart : oobPart - obliquity
                    oob = true
                }

                // Convert declination → longitude (asin, degrees)
                let sinDecl = sin(declination * .pi / 180.0)
                let sinObl  = sin(obliquity   * .pi / 180.0)
                guard sinObl != 0.0 else { return nil }
                var candidate1 = asin(sinDecl / sinObl) * 180.0 / .pi
                if candidate1 < 0.0 { candidate1 += 360.0 }

                let candidate2 = RangeUtil.valueToRange(180.0 - candidate1, lowerLimit: 0.0, upperLimit: 360.0)

                let equivalent = shortestDistance(candidate1, longitude) <= shortestDistance(candidate2, longitude)
                    ? candidate1
                    : candidate2

                return LongEquivalentResult(
                    factor:              settings.factor,
                    longitudeEquivalent: shifted(equivalent, by: -siderealOffset),
                    isOutOfBounds:       oob,
                    coDeclination:       oob ? declination : nil
                )
            }
    }

    /// Shortest distance between two longitudes, in the range 0–180°.
    private static func shortestDistance(_ long1: Double, _ long2: Double) -> Double {
        let diff = abs(long1 - long2)
        return diff > 180.0 ? 360.0 - diff : diff
    }

    private static func shifted(_ longitude: Double, by offset: Double) -> Double {
        guard offset != 0.0 else { return longitude }
        return RangeUtil.valueToRange(longitude + offset, lowerLimit: 0.0, upperLimit: 360.0)
    }
}
