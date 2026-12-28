// SolarReturnOrchestrator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

private let TROPICAL_YEAR_IN_DAYS: Double = ProgressiveConstants.TROPICAL_YEAR
private let SE_SUN: Int = 0
private let SE_FLAGS: Int = 2 + 256                    // SEFLG_SWIEPH + SEFLG_SPEED
private let SE_FLAG_TOPOCENTRIC: Int = 32768           // SEFLG_TOPOCTR
private let MAX_ITERATIONS: Int = 1000
private let TARGET_PRECISION: Double = 1e-8   // ~0.01 arc-second
private let MIN_INTERVAL: Double = 1e-12

/// Calculates a solar return: the Julian Day when the Sun returns to its natal longitude,
/// then provides all planet positions at that moment.
struct SolarReturnOrchestrator {

    private init() {}

    struct Result {
        let solarJd: Double
        let dateText: String
        let positions: [Factors: ProgressivePosition]
        let solarFullChart: FullChart
        let radixSunLongitude: Double
        let solarSunLongitude: Double
        /// Zodiac of the Sun for the moment of the return; `.tropical` for a tropical return.
        let returnAyanamsha: Ayanamshas
    }

    /// The zodiac used to find the moment of the return. With a sidereal configuration the return is always
    /// sidereal, in the zodiac of the configuration. With a tropical configuration `useSidereal` decides;
    /// a sidereal return then uses the Fagan ayanamsha.
    static func returnAyanamsha(useSidereal: Bool, calculationConfig: CalculationConfig) -> Ayanamshas {
        if calculationConfig.ayanamsha != .tropical { return calculationConfig.ayanamsha }
        return useSidereal ? .fagan : .tropical
    }

    /// Calculates the solar return.
    /// - Parameters:
    ///   - birthJd: Julian Day of birth.
    ///   - age: The year of life for which the solar return is calculated.
    ///   - useSidereal: If true, the moment of the return is searched with the sidereal Sun, both at birth and at
    ///     the return. The positions at that moment still follow the calculation config. Has no effect if the
    ///     configuration is sidereal: the return is then always sidereal (see `returnAyanamsha`).
    ///   - useParallax: If true, the return is searched with the topocentric Sun (corrected for parallax):
    ///     the Sun at birth as seen from the birth location, the Sun at the return as seen from the solar location.
    ///   - birthLong: Longitude of the birth location (negative = West), used for the parallax of the radix Sun.
    ///   - birthLat: Latitude of the birth location (negative = South), used for the parallax of the radix Sun.
    ///   - birthHeight: Height of the birth location in metres, used for the parallax of the radix Sun.
    ///   - geoLong: Longitude of the location of the solar return (negative = West).
    ///   - geoLat: Latitude of the location of the solar return (negative = South).
    ///   - factors: Factors (planets, etc.) to calculate at the solar return.
    ///   - calculationConfig: The active calculation config.
    static func calculate(
        birthJd: Double,
        age: Int,
        useSidereal: Bool,
        useParallax: Bool = false,
        birthLong: Double = 0.0,
        birthLat: Double = 0.0,
        birthHeight: Double = 0.0,
        geoLong: Double,
        geoLat: Double,
        factors: [Factors],
        calculationConfig: CalculationConfig
    ) -> Result {
        // The observer position is a global setting of the Swiss Ephemeris. The lock is held for the whole
        // calculation, so that a simultaneous calculation cannot change it halfway.
        SEWrapper.locked {
            let seWrapper = SEWrapper()

            let ayanamsha = returnAyanamsha(useSidereal: useSidereal, calculationConfig: calculationConfig)

            var flags = SE_FLAGS
            if useParallax {
                flags |= SE_FLAG_TOPOCENTRIC
                seWrapper.setTopocentric(geoLon: birthLong, geoLat: birthLat, height: birthHeight)
            }
            let radixSunLong = seWrapper.calculateFactorPosition(
                julianDay: birthJd, factor: SE_SUN, flags: flags, ayanamsha: ayanamsha)?.mainPos ?? 0.0

            if useParallax {
                seWrapper.setTopocentric(geoLon: geoLong, geoLat: geoLat, height: 0.0)
            }

            let estimatedJd = birthJd + Double(age) * TROPICAL_YEAR_IN_DAYS
            let solarJd = findSolarReturnJd(
                estimated: estimatedJd,
                targetLongitude: radixSunLong,
                flags: flags,
                ayanamsha: ayanamsha,
                seWrapper: seWrapper
            )

            let solarSunLong = seWrapper.calculateFactorPosition(
                julianDay: solarJd, factor: SE_SUN, flags: flags, ayanamsha: ayanamsha)?.mainPos ?? 0.0

            let (solarPositions, solarFullChart) = calculatePositions(
                jd: solarJd,
                geoLong: geoLong,
                geoLat: geoLat,
                factors: factors,
                calculationConfig: calculationConfig,
                seWrapper: seWrapper
            )

            let dt = seWrapper.dateFromJulianDay(solarJd)
            let dateText = String(format: "%04d/%02d/%02d %02d:%02d:%02d UT",
                                  dt.Date.Year, dt.Date.Month, dt.Date.Day,
                                  dt.Time.Hour, dt.Time.Minute, dt.Time.Second)

            return Result(
                solarJd: solarJd,
                dateText: dateText,
                positions: solarPositions,
                solarFullChart: solarFullChart,
                radixSunLongitude: radixSunLong,
                solarSunLongitude: solarSunLong,
                returnAyanamsha: ayanamsha
            )
        }
    }

    // MARK: - Binary search

    private static func findSolarReturnJd(
        estimated: Double,
        targetLongitude: Double,
        flags: Int,
        ayanamsha: Ayanamshas,
        seWrapper: SEWrapper
    ) -> Double {
        let startLong = seWrapper.calculateFactorPosition(
            julianDay: estimated, factor: SE_SUN, flags: flags, ayanamsha: ayanamsha)?.mainPos ?? 0.0

        var angularDiff = targetLongitude - startLong
        if angularDiff > 180  { angularDiff -= 360 }
        if angularDiff < -180 { angularDiff += 360 }

        // The Sun can move slower than one degree per day; the margin makes sure the interval contains the return.
        let timeDiff = abs(angularDiff) * 1.1
        var jdLow: Double
        var jdHigh: Double
        if angularDiff < 0 {
            jdHigh = estimated
            jdLow  = estimated - timeDiff
        } else {
            jdLow  = estimated
            jdHigh = estimated + timeDiff
        }

        var counter = 0
        var delta: Double = Double.greatestFiniteMagnitude
        var tempJd = estimated

        repeat {
            counter += 1
            if counter > MAX_ITERATIONS { break }
            if abs(jdHigh - jdLow) < MIN_INTERVAL { break }

            tempJd = (jdLow + jdHigh) / 2.0
            let trialLong = seWrapper.calculateFactorPosition(
                julianDay: tempJd, factor: SE_SUN, flags: flags, ayanamsha: ayanamsha)?.mainPos ?? 0.0

            var diff = targetLongitude - trialLong
            if diff > 180  { diff -= 360 }
            if diff < -180 { diff += 360 }
            delta = abs(diff)

            if diff < 0 {
                jdHigh = tempJd
            } else {
                jdLow  = tempJd
            }
        } while delta > TARGET_PRECISION

        return tempJd
    }

    // MARK: - Position calculation

    private static func calculatePositions(
        jd: Double,
        geoLong: Double,
        geoLat: Double,
        factors: [Factors],
        calculationConfig: CalculationConfig,
        seWrapper: SEWrapper
    ) -> ([Factors: ProgressivePosition], FullChart) {
        // The positions follow the calculation config (tropical unless the config is sidereal),
        // also for a sidereal return: only the moment of the return is based on the sidereal Sun.
        let request = CalcRequest(
            JulianDay:         jd,
            FactorsToUse:      factors,
            HouseSystem:       Int(calculationConfig.houseSystem.seId.asciiValue ?? 80),
            Latitude:          geoLat,
            Longitude:         geoLong,
            Height:            0.0,
            calculationConfig: calculationConfig
        )

        let fullChart = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)

        var results: [Factors: ProgressivePosition] = [:]
        for (factor, position) in fullChart.Coordinates {
            let longitude    = position.ecliptical.first?.mainPos ?? 0.0
            let declination  = position.equatorial.first?.deviation ?? 0.0
            results[factor] = ProgressivePosition(longitude: longitude, declination: declination)
        }
        return (results, fullChart)
    }
}
