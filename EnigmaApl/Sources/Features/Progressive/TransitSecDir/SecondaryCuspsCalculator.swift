// SecondaryCuspsCalculator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Progressed house cusps, Ascendant and MC for secondary directions.
nonisolated struct SecondaryCuspPositions {
    let method: SecondaryCuspMethods
    /// House cusps, index 0 = cusp 1.
    let cusps: [ProgressivePosition]
    let ascendant: ProgressivePosition
    let mc: ProgressivePosition
}

/// Calculates progressed house cusps for secondary directions.
///
/// - Naibod: the RAMC of the radix is increased with the Naibod key (`ProgressiveConstants.NAIBOD`)
///   for each tropical year of age. The cusps are calculated for this RAMC and the geographic latitude of birth.
/// - Solar arc: the arc between the radix Sun and the secondary Sun is added to the longitude of the radix MC.
///   The cusps are calculated for the RAMC that corresponds with this MC and the geographic latitude of birth.
/// - Quotidian: the cusps are calculated for the secondary moment (Julian day) and the birth location.
///   The cusps move somewhat more than 360 degrees per year.
///
/// The house system and zodiac (tropical/sidereal) of the radix are used.
nonisolated struct SecondaryCuspsCalculator {

    private init() {}

    /// - Parameters:
    ///   - method: the method to use; returns nil for `.none`.
    ///   - radix: the radix chart.
    ///   - radixRequest: the request used to calculate the radix (location, house system and zodiac).
    ///   - natalJD: Julian day of birth (UT).
    ///   - eventJD: Julian day of the event (UT).
    ///   - seWrapper: Swiss Ephemeris wrapper.
    static func calculate(
        method: SecondaryCuspMethods,
        radix: FullChart,
        radixRequest: CalcRequest,
        natalJD: Double,
        eventJD: Double,
        seWrapper: SEWrapper
    ) throws -> SecondaryCuspPositions? {
        guard method != .none else { return nil }

        let ageInYears = (eventJD - natalJD) / ProgressiveConstants.TROPICAL_YEAR
        let secondaryJD = natalJD + ageInYears
        let obliquity = radix.Obliquity
        let houseSystem = radixRequest.HouseSystem
        let latitude = radixRequest.Latitude
        let ayanamsha = radixRequest.calculationConfig.ayanamsha

        // Difference tropical - sidereal; 0 for the tropical zodiac.
        var ayanamshaOffset = 0.0
        if ayanamsha != .tropical {
            ayanamshaOffset = SEWrapper.locked {
                seWrapper.setAyanamsha(idAyanamsha: ayanamsha.seId)
                return seWrapper.getAyanamshaOffset(jdUt: secondaryJD)
            }
        }

        // All house results are tropical.
        let houses: HouseCalculationResult
        switch method {
        case .none:
            return nil

        case .naibod:
            let armc = normalize(radix.HousePositions.midheaven.rightAscension + ageInYears * ProgressiveConstants.NAIBOD)
            houses = try seWrapper.calculateHouseResultArmc(armc: armc, latitude: latitude,
                                                            obliquity: obliquity, houseSystem: houseSystem)

        case .solarArc:
            let radixSun = sunLongitude(julianDay: natalJD, radixRequest: radixRequest, seWrapper: seWrapper)
            let secondarySun = sunLongitude(julianDay: secondaryJD, radixRequest: radixRequest, seWrapper: seWrapper)
            let solarArc = normalize(secondarySun - radixSun)
            let mcLongitude = normalize(radix.HousePositions.midheaven.longitude + solarArc)
            let armc = seWrapper.eclipticToEquatorial(
                eclipticCoordinates: [normalize(mcLongitude + ayanamshaOffset), 0.0],
                obliquity: obliquity
            ).rightAscension
            houses = try seWrapper.calculateHouseResultArmc(armc: armc, latitude: latitude,
                                                            obliquity: obliquity, houseSystem: houseSystem)

        case .quotidian:
            houses = try seWrapper.calculateHouseResult(julianDay: secondaryJD, latitude: latitude,
                                                        longitude: radixRequest.Longitude, houseSystem: houseSystem)
        }

        func position(_ tropicalLongitude: Double) -> ProgressivePosition {
            let declination = seWrapper.eclipticToEquatorial(
                eclipticCoordinates: [tropicalLongitude, 0.0],
                obliquity: obliquity
            ).declination
            return ProgressivePosition(longitude: normalize(tropicalLongitude - ayanamshaOffset), declination: declination)
        }

        // With house system 'No houses' only the ascendant and MC are progressed: no cusps.
        let withCusps = radixRequest.calculationConfig.houseSystem != .noHouses && houses.cusps.count > 1
        let cusps = withCusps ? houses.cusps[1...].map { position($0) } : []
        return SecondaryCuspPositions(
            method: method,
            cusps: cusps,
            ascendant: position(houses.ascmc[0]),
            mc: position(houses.ascmc[1])
        )
    }

    // MARK: - Helpers

    /// Longitude of the Sun in the zodiac of the radix.
    private static func sunLongitude(julianDay: Double, radixRequest: CalcRequest, seWrapper: SEWrapper) -> Double {
        let result = ProgressiveCalculator.performCalculation(
            ProgressiveCalcRequest(julianDay: julianDay, method: .secdir),
            calculationConfig: radixRequest.calculationConfig,
            factors: [.sun],
            seWrapper: seWrapper
        )
        return result[.sun]?.longitude ?? 0.0
    }

    private static func normalize(_ value: Double) -> Double {
        RangeUtil.valueToRange(value, lowerLimit: 0.0, upperLimit: 360.0)
    }
}
