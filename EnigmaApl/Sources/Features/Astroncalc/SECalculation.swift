// SECalculation.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

public nonisolated struct SECalculation {
    
    /// Calculates the positions for all factors in the request
    /// - Parameters:
    ///   - request: The CalcRequest containing calculation parameters
    ///   - flagsEcliptical: SE flags for calculation using ecliptical coordinates
    ///   - flagsEquatorial: SE flags for calculation using equatorial coordinates
    ///   - seWrapper: The SEWrapper instance to use (must be shared across calculations to avoid thread-safety issues)
    /// - Returns: A tuple containing a dictionary of factor positions
    public static func CalculateFactors(_ request: CalcRequest, flagsEcliptical: Int, flagsEquatorial: Int, seWrapper: SEWrapper) -> (positions: [Factors: FullFactorPosition], omittedFactors: [Factors]) {
        let julianDay = request.JulianDay

        var coordinates: [Factors: FullFactorPosition] = [:]
        var omittedFactors: [Factors] = []

        for factor in request.FactorsToUse {
            let factorId = factor.seId(lunarNodeType: request.calculationConfig.lunarNodeType)

            // Calculate ecliptical position
            let eclipticalPos = seWrapper.calculateFactorPosition(
                julianDay: julianDay,
                factor: factorId,
                flags: flagsEcliptical
            )

            // Calculate equatorial position
            let equatorialPos = seWrapper.calculateFactorPosition(
                julianDay: julianDay,
                factor: factorId,
                flags: flagsEquatorial
            )

            // Without a position the factor is left out: a position of 0 degrees would look like a real one
            guard let eclipticalPos else {
                omittedFactors.append(factor)
                continue
            }

            // Create arrays for FullPosition
            // Each FullPosition contains arrays, so we wrap single positions in arrays
            let eclipticalArray = [eclipticalPos]

            let equatorialArray: [MainAstronomicalPosition]
            var horizontalArray: [HorizontalPosition]
            
            if let pos = equatorialPos {
                equatorialArray = [pos]
                
                // Calculate horizontal position using equatorial coordinates
                let (azimuth, altitude) = seWrapper.azimuthAndAltitude(
                    julianDay: julianDay,
                    rightAscension: pos.mainPos,
                    declination: pos.deviation,
                    observerLatitude: request.Latitude,
                    observerLongitude: request.Longitude,
                    height: 0.0  // Using sea level
                )
                horizontalArray = [HorizontalPosition(azimuth: azimuth, altitude: altitude)]
            } else {
                // If calculation failed, use zero values
                equatorialArray = [MainAstronomicalPosition(mainPos: 0.0, deviation: 0.0, distance: 0.0)]
                horizontalArray = [HorizontalPosition(azimuth: 0.0, altitude: 0.0)]
            }
            
            let fullPosition = FullFactorPosition(
                ecliptical: eclipticalArray,
                equatorial: equatorialArray,
                horizontal: horizontalArray
            )

            coordinates[factor] = fullPosition
        }

        return (positions: coordinates, omittedFactors: omittedFactors)
    }
    
    /// Calculates house positions (cusps, ascendant, MC, vertex, and eastpoint)
    /// - Parameters:
    ///   - request: The CalcRequest containing calculation parameters
    ///   - obliquity: The obliquity value needed for coordinate conversions
    ///   - seWrapper: The SEWrapper instance to use (must be shared across calculations to avoid thread-safety issues)
    /// - Returns: A HousePositions struct with all calculated house data
    public static func CalculateHouses(_ request: CalcRequest, obliquity: Double, seWrapper: SEWrapper) -> HousePositions {
        let julianDay = request.JulianDay
        
        // Calculate ecliptical positions of houses
        var cusps: [Int: Double] = [:]
        var mc = 0.0
        var ascendant = 0.0
        var vertex = 0.0
        var eastpoint = 0.0
        var porphyryFallback = false
        // Difference tropical - sidereal for this calculation, used to convert sidereal longitudes back to
        // tropical before calculating equatorial and horizontal positions. Taken from the house calculation
        // itself, because Swiss Ephemeris excludes nutation for sidereal houses.
        var siderealToTropical = 0.0

        let sidereal = request.calculationConfig.ayanamsha != .tropical
        do {
            let tropical = try seWrapper.calculateHouseResult(
                julianDay: julianDay,
                latitude: request.Latitude,
                longitude: request.Longitude,
                houseSystem: request.HouseSystem
            )
            var result = tropical
            if sidereal {
                result = try SEWrapper.locked {
                    seWrapper.setAyanamsha(idAyanamsha: request.calculationConfig.ayanamsha.seId)
                    return try seWrapper.calculateHouseResult(
                        julianDay: julianDay,
                        latitude: request.Latitude,
                        longitude: request.Longitude,
                        houseSystem: request.HouseSystem,
                        sidereal: true
                    )
                }
                siderealToTropical = RangeUtil.valueToRange(tropical.ascmc[0] - result.ascmc[0], lowerLimit: 0.0, upperLimit: 360.0)
            }
            porphyryFallback = result.porphyryFallback
            let (houseCusps, ascmc) = (result.cusps, result.ascmc)

            // Cusps array includes index 0, so actual houses start at index 1 (12 cusps, or 36 for Gauquelin;
            // after a Porphyry fallback always 12).
            // With 'No houses' only the ascendant and MC (and vertex/eastpoint) are used: no cusps.
            if request.calculationConfig.houseSystem != .noHouses {
                for index in 1..<houseCusps.count {
                    cusps[index] = houseCusps[index]
                }
            }

            // Extract ascendant, midheaven, vertex, and eastpoint from ascmc array
            if ascmc.count > 0 { ascendant = ascmc[0] }
            if ascmc.count > 1 { mc = ascmc[1] }
            if ascmc.count > 3 { vertex = ascmc[3] }
            if ascmc.count > 4 { eastpoint = ascmc[4] }
        } catch {
            // If house calculation fails, use default values (already set above)
            Logger.log.warning("House calculation failed: \(error)")
        }

        // Convert longitude of houses to full housepositions
        func createFullCuspPosition(eclipticLongitude: Double) -> FullCuspPosition {
            // Latitude for houses is always zero; equatorial coordinates are based on the tropical longitude.
            let tropicalLongitude = RangeUtil.valueToRange(eclipticLongitude + siderealToTropical, lowerLimit: 0.0, upperLimit: 360.0)
            let eclipticCoords = [tropicalLongitude, 0.0]
            let (ra, dec) = seWrapper.eclipticToEquatorial(eclipticCoordinates: eclipticCoords, obliquity: obliquity)
            
            // Calculate horizontal position using equatorial coordinates
            let (azimuth, altitude) = seWrapper.azimuthAndAltitude(
                julianDay: julianDay,
                rightAscension: ra,
                declination: dec,
                observerLatitude: request.Latitude,
                observerLongitude: request.Longitude,
                height: 0.0  // Using sea level for house positions
            )
            
            return FullCuspPosition(
                longitude: eclipticLongitude,
                rightAscension: ra,
                declination: dec,
                horizontal: HorizontalPosition(azimuth: azimuth, altitude: altitude)
            )
        }
        
        // Create FullCuspPosition for all cusps
        var fullCusps: [FullCuspPosition] = []
        let sortedCuspIndices = cusps.keys.sorted()
        for index in sortedCuspIndices {
            if let longitude = cusps[index] {
                fullCusps.append(createFullCuspPosition(eclipticLongitude: longitude))
            }
        }
        
        // Create FullCuspPosition for ascendant, midheaven, vertex, and eastpoint
        let fullAscendant = createFullCuspPosition(eclipticLongitude: ascendant)
        let fullMidheaven = createFullCuspPosition(eclipticLongitude: mc)
        let fullVertex = createFullCuspPosition(eclipticLongitude: vertex)
        let fullEastpoint = createFullCuspPosition(eclipticLongitude: eastpoint)
        
        // Create HousePositions struct
        return HousePositions(
            cusps: fullCusps,
            ascendant: fullAscendant,
            midheaven: fullMidheaven,
            eastpoint: fullEastpoint,
            vertex: fullVertex,
            porphyryFallback: porphyryFallback
        )
    }
    
}

