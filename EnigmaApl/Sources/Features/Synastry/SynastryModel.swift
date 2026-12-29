// SynastryModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import SwiftData
import Combine

@MainActor
final class SynastryModel: ObservableObject {

    @Published private(set) var selectedCharts: [NamedChart] = []
    @Published private(set) var searchResults: [HoroscopeModel] = []
    @Published private(set) var searchError: String? = nil

    private let seWrapper = SEWrapper()

    /// Compare, Aspect/Midpoint/Declination Comparison require exactly two charts.
    var canCompare: Bool { selectedCharts.count == 2 }

    /// Combine (Davison) and Composite also accept more than two charts.
    var canCombine: Bool { selectedCharts.count >= 2 }
    var canComposite: Bool { selectedCharts.count >= 2 }

    /// Fetches all horoscopes and filters in memory (case- and diacritic-insensitive contains).
    func search(query: String, context: ModelContext) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            searchResults = []
            return
        }
        do {
            let descriptor = FetchDescriptor<HoroscopeModel>(sortBy: [SortDescriptor(\.name)])
            let all = try context.fetch(descriptor)
            searchResults = all.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            searchError = nil
        } catch {
            searchResults = []
            searchError = error.localizedDescription
        }
    }

    /// Calculates the FullChart for the preferred (or first) datetime of the given horoscope,
    /// adds it to the chart session (the overview) and to the selection. A chart that is already in
    /// the session (same name and Julian Day) is reused, so it stays available after removal from
    /// the selection. The chart that is selected in the session does not change.
    /// Does nothing when the horoscope has no datetime/location.
    func addChart(from horoscope: HoroscopeModel, factorsToUse: [Factors], calculationConfig: CalculationConfig,
                  chartSession: ChartSession) {
        guard let dateTime = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first,
              let latitude = horoscope.latitude,
              let longitude = horoscope.longitude else { return }

        let request = CalcRequest(
            JulianDay: dateTime.julianDate,
            FactorsToUse: factorsToUse,
            HouseSystem: Int(calculationConfig.houseSystem.seId.asciiValue ?? 80),
            Latitude: latitude,
            Longitude: longitude,
            Height: 0.0,
            calculationConfig: calculationConfig
        )
        if let existing = chartSession.charts.first(where: { $0.name == horoscope.name && $0.chart.JulianDay == request.JulianDay }) {
            addFromSession(existing)
            return
        }
        let chart = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        let previousSelection = chartSession.selected
        chartSession.add(name: horoscope.name, chart: chart, baseRequest: request,
                         timeZoneOffsetHours: RadixSearchModel.timeZoneOffsetHours(for: horoscope),
                         horoscopeId: horoscope.id,
                         gregorian: NamedChart.isGregorian(originalInput: dateTime.originalInput))
        if let previousSelection { chartSession.select(previousSelection) }
        if let added = chartSession.charts.last { addFromSession(added) }
    }

    /// Adds an already-calculated chart (e.g. from the current ChartSession) to the selection.
    /// A new selection never replaces an existing one; duplicates (by name + JulianDay) are ignored.
    /// The search is finished as soon as a second (or later) chart is selected, so the search results are removed.
    func addFromSession(_ named: NamedChart) {
        guard !selectedCharts.contains(where: { $0.name == named.name && $0.chart.JulianDay == named.chart.JulianDay }) else { return }
        selectedCharts.append(named)
        if canCombine {
            searchResults = []
            searchError = nil
        }
    }

    func removeChart(id: UUID) {
        selectedCharts.removeAll { $0.id == id }
    }

    func isSelected(_ named: NamedChart) -> Bool {
        selectedCharts.contains { $0.name == named.name && $0.chart.JulianDay == named.chart.JulianDay }
    }
}
