// SolarReturnConfig.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

public nonisolated enum SolarMethod: Int, CaseIterable, Codable, Sendable {
    case tropicalParallax = 0
    case tropicalNoParallax = 1
    case siderealParallax = 2
    case siderealNoParallax = 3

    var rbKey: String {
        switch self {
        case .tropicalParallax:    return "enum.solarmethod.tropicalparallax"
        case .tropicalNoParallax:  return "enum.solarmethod.tropicalnoparallax"
        case .siderealParallax:    return "enum.solarmethod.siderealparallax"
        case .siderealNoParallax:  return "enum.solarmethod.siderealnoparallax"
        }
    }

    /// True for a sidereal return (Fagan ayanamsha).
    var isSidereal: Bool { self == .siderealParallax || self == .siderealNoParallax }

    /// True when the return is searched with the topocentric Sun (corrected for parallax).
    var usesParallax: Bool { self == .tropicalParallax || self == .siderealParallax }
}

/// Default location for a solar return. Raw value 1 (formerly 'relocate birthday', identical to the birth location)
/// is no longer used; stored configurations with that value are read as `.birth`.
public nonisolated enum SolarLocation: Int, CaseIterable, Codable, Sendable {
    case birth = 0
    case relocateResidence = 2

    var rbKey: String {
        switch self {
        case .birth:              return "enum.solarlocation.birth"
        case .relocateResidence:  return "enum.solarlocation.relocateresidence"
        }
    }

    public init(from decoder: Decoder) throws {
        let rawValue = try decoder.singleValueContainer().decode(Int.self)
        self = SolarLocation(rawValue: rawValue) ?? .birth
    }
}

/// Configuration for solar returns.
public nonisolated struct SolarReturnConfig: Codable, Sendable {
    public let orb: Double
    public let method: SolarMethod
    public let location: SolarLocation

    public init(
        orb: Double = 1.0,
        method: SolarMethod = .tropicalParallax,
        location: SolarLocation = .birth
    ) {
        self.orb = orb
        self.method = method
        self.location = location
    }
}
