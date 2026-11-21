// ProgressiveConstants.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Constants that are shared by the progressive techniques (secondary, symbolic and primary directions,
/// solar returns, prenatal charts).
public nonisolated enum ProgressiveConstants {
    /// Length of the tropical year in days.
    public static let TROPICAL_YEAR = 365.242199074
    /// Naibod key: the mean daily motion of the Sun in degrees, used as yearly arc in right ascension.
    public static let NAIBOD = 0.985647358006
}
