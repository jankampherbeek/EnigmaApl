// VspModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Combine

/// Shared state for the Venus Star Point feature — cached so both the diagram
/// (ContentColumn) and the positions table (DetailColumn) compute only once.
@MainActor
final class VspModel: ObservableObject {
    @Published var positions: [PresentableVspPosition] = []

    private var cachedJd: Double?
    private var cachedAyanamsha: Ayanamshas?

    /// Recomputes positions only when the JD or the zodiac (tropical or sidereal) of the chart has changed.
    func refresh(chart: NamedChart?) {
        guard let chart else { return }
        let jd = chart.chart.JulianDay
        let ayanamsha = chart.baseRequest.calculationConfig.ayanamsha
        guard jd != cachedJd || ayanamsha != cachedAyanamsha else { return }
        cachedJd = jd
        cachedAyanamsha = ayanamsha
        positions = VspOrchestrator.calculate(birthJd: jd, ayanamsha: ayanamsha)
    }
}
