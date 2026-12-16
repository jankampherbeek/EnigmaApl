// RadixOverviewModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import SwiftData
import Combine

@MainActor
final class RadixOverviewModel: ObservableObject {

    private let seWrapper = SEWrapper()

    /// Formats the local date and time of a session chart as "yyyy/mm/dd hh:mm:ss G" (Gregorian calendar) or
    /// "... J" (Julian calendar): the UT Julian Day corrected with the chart's offset from UT (daylight saving
    /// time included), rounded to whole seconds.
    func formattedDateTime(_ named: NamedChart) -> String {
        let localJulianDay = ((named.chart.JulianDay + named.timeZoneOffsetHours / 24.0) * 86_400.0).rounded() / 86_400.0
        let dateTime = seWrapper.dateFromJulianDay(localJulianDay, gregorian: named.gregorian)
        let date = dateTime.Date
        let totalSeconds = min(Int((dateTime.Time.HourDecimal * 3600.0).rounded()), 86_399)
        let calendar = named.gregorian ? "G" : "J"
        return String(format: "%04d/%02d/%02d %02d:%02d:%02d %@", date.Year, date.Month, date.Day,
                      totalSeconds / 3600, totalSeconds % 3600 / 60, totalSeconds % 60, calendar)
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
