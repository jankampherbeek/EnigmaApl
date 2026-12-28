// FormulaFactorPositions.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Geocentric positions and speeds of factors that are not supported by the Swiss Ephemeris but have their own
/// calculation: hypothetical planets, points derived from the lunar orbit, Black Sun and Diamond.
/// The positions are the same as in a chart. Used by Prenatal and the Progressive Calendar.
nonisolated struct FormulaFactorPositions {

    /// Half of the interval, in days, for the numerical speeds.
    private static let SPEED_INTERVAL = 0.05

    /// Factors with a formula for the longitude only: the declination is unknown.
    private static let WITHOUT_DECLINATION: Set<Factors> = [
        .persephoneCarteret, .vulcanusCarteret, .apogeeDuval, .priapusDuval
    ]

    /// The factors that can be selected as moving factors, in the standard order: everything that has its own
    /// geocentric motion. Mundane points, lots and zero Aries have not, and the Earth is heliocentric only.
    static let selectableFactors: [Factors] = Factors.selectableCases.filter {
        let type = $0.calculationType
        return type != .Mundane && type != .Lots && type != .ZodiacFixed && type != .Unknown
            && !AstronCalcOrchestrator.notApplicableFactors(for: .geoCentric).contains($0)
    }

    /// True if the factor has its own calculation and must not be requested from the Swiss Ephemeris.
    static func applies(to factor: Factors) -> Bool { factor.calculationType != .CommonSe }

    /// False if the declination is unknown, so the factor cannot take part in parallels and declination events.
    static func hasDeclination(_ factor: Factors) -> Bool { !WITHOUT_DECLINATION.contains(factor) }

    /// False for the mean apsides (Black Sun, Diamond): these are hardly faster than the nutation, which would
    /// result in meaningless stations.
    static func hasStations(_ factor: Factors) -> Bool { factor.calculationType != .Apsides }

    private let seWrapper: SEWrapper
    private let zodiacConfig: CalculationConfig
    private let tropicalConfig: CalculationConfig

    init(seWrapper: SEWrapper, lunarNodeType: LunarNodeTypes, ayanamsha: Ayanamshas = .tropical) {
        self.seWrapper = seWrapper
        zodiacConfig = CalculationConfig(ayanamsha: ayanamsha, observerPosition: .geoCentric, lunarNodeType: lunarNodeType)
        tropicalConfig = CalculationConfig(ayanamsha: .tropical, observerPosition: .geoCentric, lunarNodeType: lunarNodeType)
    }

    /// Longitude in the given zodiac.
    func longitude(_ factor: Factors, _ jd: Double) -> Double {
        position(factor, jd, .longitude, zodiacConfig)
    }

    /// Speed in longitude per day, always tropical: the moment of a station does not depend on the zodiac.
    func longitudeSpeed(_ factor: Factors, _ jd: Double) -> Double {
        speed(factor, jd, .longitude)
    }

    func declination(_ factor: Factors, _ jd: Double) -> Double {
        position(factor, jd, .declination, tropicalConfig)
    }

    func declinationSpeed(_ factor: Factors, _ jd: Double) -> Double {
        speed(factor, jd, .declination)
    }

    private func speed(_ factor: Factors, _ jd: Double, _ coordinate: Coordinates) -> Double {
        let before = position(factor, jd - Self.SPEED_INTERVAL, coordinate, tropicalConfig)
        let after = position(factor, jd + Self.SPEED_INTERVAL, coordinate, tropicalConfig)
        return RangeUtil.valueToRange(after - before, lowerLimit: -180.0, upperLimit: 180.0) / (2.0 * Self.SPEED_INTERVAL)
    }

    private func position(_ factor: Factors, _ jd: Double, _ coordinate: Coordinates, _ config: CalculationConfig) -> Double {
        let request = CalcRequest(JulianDay: jd, FactorsToUse: [factor], HouseSystem: 80, Latitude: 0.0, Longitude: 0.0,
                                  Height: 0.0, calculationConfig: config)
        return AstronCalcOrchestrator.PerformSingleCoordinateCalculation(request, coordinate: coordinate, seWrapper: seWrapper).position
    }
}
