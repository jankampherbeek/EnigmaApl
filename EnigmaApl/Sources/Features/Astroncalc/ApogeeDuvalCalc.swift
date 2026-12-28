// ApogeeDuvalCalc.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

// MARK: - Apogee Duval Calculator

/// Calculate corrected apogee using Duval's formula
public nonisolated struct ApogeeDuvalCalc {
    
    /// Half of the interval, in days, for the numerical speed.
    private static let speedInterval = 0.05

    /// Speed in longitude, in degrees per day, of the corrected apogee, derived from the positions just before and after.
    /// - Parameters:
    ///   - julianDay: Julian day for UT
    ///   - seWrapper: SEWrapper instance for calculations
    ///   - calculationConfig: Active calculation configuration
    public func calcSpeed(julianDay: Double, seWrapper: SEWrapper, calculationConfig: CalculationConfig) -> Double {
        let before = calcApogeeDuval(julianDay: julianDay - Self.speedInterval, seWrapper: seWrapper, calculationConfig: calculationConfig)
        let after = calcApogeeDuval(julianDay: julianDay + Self.speedInterval, seWrapper: seWrapper, calculationConfig: calculationConfig)
        return RangeUtil.valueToRange(after - before, lowerLimit: -180.0, upperLimit: 180.0) / (2.0 * Self.speedInterval)
    }

    /// Calculate corrected apogee using Duval's formula
    /// - Parameters:
    ///   - julianDay: Julian day for UT
    ///   - seWrapper: SEWrapper instance for calculations
    ///   - calculationConfig: Active calculation configuration
    /// - Returns: Tropical longitude in degrees (0-360), or 0.0 when observer position is heliocentric
    public func calcApogeeDuval(julianDay: Double, seWrapper: SEWrapper, calculationConfig: CalculationConfig) -> Double {
        guard calculationConfig.observerPosition != .helioCentric else {
            Logger.log.warning("ApogeeDuvalCalc: heliocentric position requested for corrected apogee — not applicable, returning 0.0")
            return 0.0
        }
        let flagsEcl = SEFlags.tropicalEclipticalFlags(calculationConfig: calculationConfig)

        // Get Sun longitude
        guard let sunPosition = seWrapper.calculateFactorPosition(
            julianDay: julianDay,
            factor: Factors.sun.seId,
            flags: flagsEcl
        ) else {
            return 0.0
        }
        let longSun = sunPosition.mainPos
        
        // Get mean apogee longitude
        guard let apogeeMeanPosition = seWrapper.calculateFactorPosition(
            julianDay: julianDay,
            factor: Factors.apogeeMean.seId,
            flags: flagsEcl
        ) else {
            return 0.0
        }
        let longApogeeMean = apogeeMeanPosition.mainPos
        
        // Calculate difference and normalize to -180 to 180
        let diff = RangeUtil.valueToRange(longSun - longApogeeMean, lowerLimit: -180.0, upperLimit: 180.0)
        
        // Calculate correction factors
        let factor1 = 12.37
        let sin2Diff = sin(MathExtra.degToRad(2 * diff))
        let factor2 = sin(MathExtra.degToRad(2 * (diff - 11.726 * sin2Diff)))
        let sin6Diff = sin(MathExtra.degToRad(6 * diff))
        let factor3 = (8.8 / 60.0) * sin6Diff
        let corrFactor = factor1 * factor2 + factor3
        
        // Return corrected apogee longitude normalized to 0-360
        return RangeUtil.valueToRange(longApogeeMean + corrFactor, lowerLimit: 0.0, upperLimit: 360.0)
    }
}

