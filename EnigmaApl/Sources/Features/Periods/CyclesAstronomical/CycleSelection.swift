// CycleSelection.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

/// The factors and coordinates that can be selected for astronomical cycles.
struct CycleSelection {
    private init() {}

    /// All factors that can be calculated for a cycle, in the standard order, whether or not they
    /// apply to the selected observer position.
    static let factors: [Factors] = Factors.selectableCases.filter {
        let ct = $0.calculationType
        return ct != .Mundane && ct != .Lots && ct != .ZodiacFixed && ct != .Unknown
    }

    /// Factors to disable for the observer position: Sun, Moon, lunar nodes etc. for heliocentric,
    /// Earth for geocentric.
    static func disabledFactors(for observerPosition: ObserverPositions) -> Set<Factors> {
        AstronCalcOrchestrator.notApplicableFactors(for: observerPosition).intersection(factors)
    }

    /// Right ascension and declination are not available for heliocentric positions.
    static func coordinates(for observerPosition: ObserverPositions) -> [Coordinates] {
        guard observerPosition == .helioCentric else { return Coordinates.allCases }
        return Coordinates.allCases.filter { $0 != .rightAscension && $0 != .declination }
    }
}
