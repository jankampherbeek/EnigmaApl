// RadixOverviewModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import SwiftData
import Combine

@MainActor
final class RadixOverviewModel: ObservableObject {

    /// Formats a Julian Day number for display.
    func formattedJulianDay(_ julianDay: Double) -> String {
        DecimalFormat.fixed(julianDay, 4)
    }

    /// Finds the stored horoscope a session chart was calculated from.
    /// Uses the stored horoscope id when known; otherwise matches on name and Julian Day.
    func storedHoroscope(for named: NamedChart, context: ModelContext) -> HoroscopeModel? {
        let repository = HoroscopeRepository(context: context)
        if let id = named.horoscopeId, let horoscope = try? repository.fetch(by: id) {
            return horoscope
        }
        guard let all = try? repository.fetchAll() else { return nil }
        let julianDay = named.chart.JulianDay
        return all.first { horoscope in
            horoscope.name == named.name &&
            horoscope.dateTimes.contains { abs($0.julianDate - julianDay) < 1e-6 }
        }
    }

    /// True when the session chart is stored in the database.
    func isStored(_ named: NamedChart, context: ModelContext) -> Bool {
        guard let id = named.horoscopeId else { return false }
        return (try? HoroscopeRepository(context: context).fetch(by: id)) != nil
    }

    /// Stores a session chart that was not saved yet and returns the id of the new horoscope.
    func save(_ named: NamedChart, context: ModelContext) throws -> UUID {
        guard let data = named.saveData else { throw HoroscopeRepositoryError.notFound }
        return try HoroscopeRepository(context: context).add(data).id
    }

    /// Deletes the stored horoscope from the database.
    func delete(_ horoscope: HoroscopeModel, context: ModelContext) throws {
        try HoroscopeRepository(context: context).delete(horoscope)
    }
}
