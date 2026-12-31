// RadixEditModelTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import SwiftData
import Foundation
@testable import EnigmaApl

@MainActor
struct RadixEditModelTests {

    private func makeContext() throws -> ModelContext {
        let schema = Schema([HoroscopeModel.self, HoroscopeDateTimeModel.self, EventModel.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: config)
        return ModelContext(container)
    }

    private func makeHoroscope(julianDate: Double, originalInput: String?, context: ModelContext) -> HoroscopeModel {
        _ = SEWrapperTestCoordinator.shared.getSEWrapper()
        let horoscope = HoroscopeModel(name: "Test", latitude: 52.0, longitude: 6.0)
        context.insert(horoscope)
        horoscope.dateTimes = [HoroscopeDateTimeModel(julianDate: julianDate, originalInput: originalInput)]
        return horoscope
    }

    @Test("Current format: date, time and offset are read from the original input")
    func testCurrentFormat() throws {
        let context = try makeContext()
        // 1953-01-29 08:37:30 CET = 07:37:30 UT
        let model = RadixEditModel(horoscope: makeHoroscope(
            julianDate: 2434406.8177083335, originalInput: "1953 CE 01-29 08:37:30 (UT+01:00) Greg.", context: context))
        #expect(model.initialYearText == "1953")
        #expect(model.initialMonth == 1 && model.initialDay == 29)
        #expect(model.initialHour == 8 && model.initialMinute == 37 && model.initialSecond == 30)
        #expect(model.initialOffsetHour == 1 && model.initialOffsetMinute == 0)
        #expect(model.initialUTOffsetDirection == .later)
    }

    @Test("Offset with seconds: read from the current format, also when the stored text has no seconds",
          arguments: ["1930 CE 01-15 12:00:00 (UT+00:19:32) Greg.", "1930 CE 01-15 12:00:00 (UT+00:19) Greg."])
    func testOffsetSeconds(originalInput: String) throws {
        let context = try makeContext()
        let localJD = SEWrapperTestCoordinator.shared.getSEWrapper().julianDay(
            date: AstronomicalDate(Year: 1930, Month: 1, Day: 15), time: AstronomicalTime(Hour: 12, Minute: 0, Second: 0))
        let horoscope = makeHoroscope(julianDate: localJD - 1172.0 / 86_400.0, originalInput: originalInput, context: context)
        let model = RadixEditModel(horoscope: horoscope)
        #expect(model.initialOffsetHour == 0 && model.initialOffsetMinute == 19 && model.initialOffsetSecond == 32)
        let hours = try #require(RadixEditModel.timeZoneOffsetHours(for: horoscope))
        #expect(abs(hours - 1172.0 / 3600.0) < 1e-9)
    }

    @Test("Legacy format: date, time and offset are read instead of falling back to defaults")
    func testLegacyFormat() throws {
        let context = try makeContext()
        // 1979-12-19 22:59:51 CET = 21:59:51 UT
        let model = RadixEditModel(horoscope: makeHoroscope(
            julianDate: 2444227.4165624999, originalInput: "[dec] 1979, 19 [g] 22:59:51 [1 No DST]", context: context))
        #expect(model.initialYearText == "1979")
        #expect(model.initialYearCount == .ce)
        #expect(model.initialMonth == 12 && model.initialDay == 19)
        #expect(model.initialHour == 22 && model.initialMinute == 59 && model.initialSecond == 51)
        #expect(model.initialOffsetHour == 1 && model.initialOffsetMinute == 0)
        #expect(model.initialUTOffsetDirection == .later)
        #expect(model.initialDSTOption == .noDST)
        #expect(model.initialCalendarStyle == .gregorian)
    }

    @Test("Unreadable original input: date and time come from the Julian Day as UT")
    func testFallbackToJulianDay() throws {
        let context = try makeContext()
        let model = RadixEditModel(horoscope: makeHoroscope(
            julianDate: 2434406.8177083335, originalInput: "something else", context: context))
        #expect(model.initialYearText == "1953")
        #expect(model.initialMonth == 1 && model.initialDay == 29)
        #expect(model.initialHour == 7 && model.initialMinute == 37 && model.initialSecond == 30)
        #expect(model.initialOffsetHour == 0 && model.initialOffsetMinute == 0)
    }
}
