// ChartConfigSummary.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// The most important calculation settings as one line of text, for the result screens:
/// house system, observer position, zodiac (with the ayanamsha if sidereal) and, only if selected, oblique longitude.
struct ChartConfigSummary {

    /// Settings that a result screen really uses.
    enum Basis {
        /// As in the configuration.
        case configured
        /// Always geocentric and without oblique longitude, in the zodiac of the configuration.
        case geocentric
        /// Always geocentric, tropical and without oblique longitude.
        case tropicalGeocentric
    }

    static let separator = " · "

    /// - Parameters:
    ///   - houseSystem: house system selected in the screen itself; nil uses the one of the configuration.
    static func text(for config: CalculationConfig, houseSystem: HouseSystems? = nil, basis: Basis = .configured) -> String {
        let houses     = houseSystem ?? config.houseSystem
        let observer   = basis == .configured ? config.observerPosition : .geoCentric
        let projection = basis == .configured ? config.projectionType : .twoDimensional
        let ayanamsha  = basis == .tropicalGeocentric ? .tropical : config.ayanamsha

        var parts = [
            houses == .noHouses
                ? localized(houses.localizedName)
                : String(format: shared(SharedKeys.configHouses), localized(houses.localizedName)),
            localized(observer.rbKey),
            ayanamsha == .tropical
                ? shared(SharedKeys.configTropical)
                : String(format: shared(SharedKeys.configSidereal), localized(ayanamsha.rbKey))
        ]
        if projection == .obliqueLongitude { parts.append(localized(projection.rbKey)) }
        return parts.joined(separator: separator)
    }

    /// Text for several charts: one line for each different set of settings.
    static func text(for configs: [CalculationConfig], houseSystem: HouseSystems? = nil, basis: Basis = .configured) -> String {
        var lines: [String] = []
        for config in configs {
            let line = text(for: config, houseSystem: houseSystem, basis: basis)
            if !lines.contains(line) { lines.append(line) }
        }
        return lines.joined(separator: "\n")
    }

    private static func localized(_ key: String) -> String {
        NSLocalizedString(key, bundle: .main, comment: "")
    }

    private static func shared(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Shared", bundle: .main, comment: "")
    }
}
