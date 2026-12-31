// RoddenRating.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

nonisolated enum RoddenRating: String, CaseIterable, Identifiable {
    case none = "None"
    case aa = "AA"
    case a = "A"
    case b = "B"
    case c = "C"
    case dd = "DD"
    case x = "X"
    case xx = "XX"

    var id: String { rawValue }
    var rbKey: String { RoddenRatingKeys.key(for: self) }
}
