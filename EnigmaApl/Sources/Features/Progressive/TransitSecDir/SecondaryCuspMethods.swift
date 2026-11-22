// SecondaryCuspMethods.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Methods to calculate progressed house cusps for secondary directions.
public nonisolated enum SecondaryCuspMethods: Int, CaseIterable, Codable, Sendable {
    /// No progressed cusps.
    case none      = 0
    /// MC progressed in right ascension with the Naibod key.
    case naibod    = 1
    /// MC progressed in longitude with the secondary solar arc.
    case solarArc  = 2
    /// Cusps for the secondary moment at the birth location (more than 360 degrees per year).
    case quotidian = 3

    /// Resource bundle key for localized name.
    var rbKey: String {
        switch self {
        case .none:      return "enum.secondarycuspmethod.none"
        case .naibod:    return "enum.secondarycuspmethod.naibod"
        case .solarArc:  return "enum.secondarycuspmethod.solararc"
        case .quotidian: return "enum.secondarycuspmethod.quotidian"
        }
    }
}
