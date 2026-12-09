// EnneagramModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Combine

@MainActor
final class EnneagramModel: ObservableObject {
    @Published var options = EnneagramOrchestrator.Options()

    private lazy var seWrapper = SEWrapper()
    private var cachedVersion: UUID?
    private var cachedChart: FullChart?

    /// Chart with all enneagram factors, independent of the configuration. Cached per chart version.
    func chart(for named: NamedChart) -> FullChart {
        if cachedVersion == named.version, let cachedChart { return cachedChart }
        let chart = EnneagramOrchestrator.chartWithEnneagramFactors(named, seWrapper: seWrapper)
        cachedVersion = named.version
        cachedChart = chart
        return chart
    }
}
