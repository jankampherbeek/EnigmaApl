// RadixSearchModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import SwiftData
import Combine

@MainActor
final class RadixSearchModel: ObservableObject {

    @Published private(set) var results: [HoroscopeModel] = []
    @Published private(set) var searchError: String? = nil
    /// True once a search has been done, so 'no results' is only shown after searching.
    @Published private(set) var hasSearched = false

    private let seWrapper = SEWrapper()

    /// Fetches all horoscopes and filters in memory (case- and diacritic-insensitive contains).
    /// An empty search text gives all horoscopes.
    func search(query: String, context: ModelContext) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        hasSearched = true
        do {
            let descriptor = FetchDescriptor<HoroscopeModel>(sortBy: [SortDescriptor(\.name)])
            let all = try context.fetch(descriptor)
            results = trimmed.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
            searchError = nil
        } catch {
            results = []
            searchError = error.localizedDescription
        }
    }

    /// Calculates the FullChart for the preferred (or first) datetime of the given horoscope.
    /// Returns nil when the horoscope has no datetimes or no location.
    func calculateChart(for horoscope: HoroscopeModel, factorsToUse: [Factors], calculationConfig: CalculationConfig) -> (FullChart, CalcRequest)? {
        guard let dateTime = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first,
              let latitude = horoscope.latitude,
              let longitude = horoscope.longitude else { return nil }

        let request = CalcRequest(
            JulianDay: dateTime.julianDate,
            FactorsToUse: factorsToUse,
            HouseSystem: Int(calculationConfig.houseSystem.seId.asciiValue ?? 80),
            Latitude: latitude,
            Longitude: longitude,
            Height: 0.0,
            calculationConfig: calculationConfig
        )
        let chart = AstronCalcOrchestrator.PerformCalculation(request, seWrapper: seWrapper)
        return (chart, request)
    }

    /// Offset of the local time from UT in decimal hours for the preferred (or first) datetime of a horoscope.
    /// Derived from the original input; falls back to the stored timezone identifier (e.g. "+01:00").
    static func timeZoneOffsetHours(for horoscope: HoroscopeModel) -> Double {
        if let offset = RadixEditModel.timeZoneOffsetHours(for: horoscope) { return offset }
        let preferredDT = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first
        return parseTimeZoneOffset(preferredDT?.timeZoneIdentifier ?? "+00:00")
    }

    /// Parses a timezone identifier string like "+01:00" or "-05:30" into decimal hours.
    static func parseTimeZoneOffset(_ identifier: String) -> Double {
        guard identifier.count >= 6 else { return 0.0 }
        let sign: Double = identifier.first == "-" ? -1.0 : 1.0
        let parts = identifier.dropFirst().split(separator: ":")
        guard parts.count >= 2,
              let hours = Double(parts[0]),
              let minutes = Double(parts[1]) else { return 0.0 }
        return sign * (hours + minutes / 60.0)
    }
}
