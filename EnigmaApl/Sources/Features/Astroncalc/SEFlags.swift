// SEFlags.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Calculates the flags for a calculation via the Swiss Ephemeris
public nonisolated struct SEFlags {

    /// Flag for sidereal longitudes (SEFLG_SIDEREAL)
    private static let sidereal = 64 * 1024

    /// Flags for tropical ecliptical positions, also if the configuration uses a sidereal zodiac.
    /// For calculations that subtract the ayanamsha themselves, or that need the tropical longitude.
    public static func tropicalEclipticalFlags(calculationConfig: CalculationConfig) -> Int {
        defineFlags(calculationConfig: calculationConfig, coordSystem: .ecliptical) & ~sidereal
    }
    
    /// Define flags based on coordinate system, observer position, and zodiac type
    /// - Parameters:
    ///   - configData: Configuration data
    ///   - coordSystem: Coordinate system
    /// - Returns: The calculated flags for Swiss Ephemeris
    public static func defineFlags(calculationConfig: CalculationConfig, coordSystem: CoordinateSystems) -> Int {
        var flags = 2 + 256  // use SE + speed

        if coordSystem == .equatorial {
            flags += 2048  // use equatorial positions
        }
        if calculationConfig.observerPosition == .topoCentric {
            flags += (32 * 1024)  // use topocentric position (apply parallax)
        }
        if calculationConfig.observerPosition == .helioCentric {
            flags += 8  // use heliocentric positions
        }
        if calculationConfig.ayanamsha != .tropical && coordSystem == .ecliptical {
            flags += sidereal  // use sidereal zodiac
        }

        return flags
    }
}
