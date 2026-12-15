// ZodiacFixedCalc.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026
public nonisolated struct ZodiacFixedCalc {
    
    
    
    /// Calculate the cordinates for a predefined point on the ecliptic
    public func zodiacFixedFactors(calcRequest: CalcRequest, obliquity: Double, seWrapper: SEWrapper) -> [Factors: FullFactorPosition] {
            
        var coordinates: [Factors: FullFactorPosition] = [:]
        let julianDay = calcRequest.JulianDay
        let observerLat = calcRequest.Latitude
        let observerLong = calcRequest.Longitude
        
        for factor in calcRequest.FactorsToUse {
            var longitude = 0.0
            switch factor {
            case .zeroAries:
                longitude = 0.0
            default:
                // Only zodiac-fixed factors are handled here; skip all others so they are
                // not overwritten with a position at 0° Aries.
                continue
            }
                    
            let fullPositionCalc = FullPositionFromLongitude()
            let fullPosition = fullPositionCalc.createFullPositionFromLongitude(
                longitude: longitude,
                julianDay: julianDay,
                observerLatitude: observerLat,
                observerLongitude: observerLong,
                obliquity: obliquity,
                seWrapper: seWrapper
            )
            
            coordinates[factor] = fullPosition

        }
        return coordinates
    }
}
