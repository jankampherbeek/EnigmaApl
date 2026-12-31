// RadixEditModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Combine
import SwiftData

final class RadixEditModel: ObservableObject {

    let horoscope: HoroscopeModel

    // Initial field values derived from HoroscopeModel
    let initialChartName: String
    let initialChartDescription: String
    let initialSource: String
    let initialRoddenRating: RoddenRating
    let initialLocationName: String
    let initialCountry: String
    let initialLatDegrees: Int
    let initialLatMinutes: Int
    let initialLatSeconds: Int
    let initialLatHemi: LatitudeHemisphere
    let initialLonDegrees: Int
    let initialLonMinutes: Int
    let initialLonSeconds: Int
    let initialLonHemi: LongitudeHemisphere
    let initialYearText: String
    let initialYearCount: YearCount
    let initialMonth: Int
    let initialDay: Int
    let initialHour: Int
    let initialMinute: Int
    let initialSecond: Int
    let initialOffsetHour: Int
    let initialOffsetMinute: Int
    let initialOffsetSecond: Int
    let initialCalendarStyle: CalendarStyle
    let initialUTOffsetDirection: UTOffsetDirection
    let initialDSTOption: DSTOption

    @Published private(set) var lastChart: FullChart?
    @Published private(set) var lastRequest: CalcRequest?
    @Published private(set) var lastError: String?

    private let calcModel = RadixInputModel()

    init(horoscope: HoroscopeModel) {
        self.horoscope = horoscope

        // Metadata
        initialChartName = horoscope.name
        initialChartDescription = horoscope.notes ?? ""
        initialSource = horoscope.source ?? ""
        initialRoddenRating = RoddenRating(rawValue: horoscope.roddenRating) ?? .none
        initialLocationName = horoscope.placeName ?? ""
        initialCountry = horoscope.country ?? ""

        // Lat/Lon DMS
        let (latDeg, latMin, latSec, latNeg) = Self.decimalToDMS(horoscope.latitude ?? 0)
        initialLatDegrees = latDeg
        initialLatMinutes = latMin
        initialLatSeconds = latSec
        initialLatHemi = latNeg ? .south : .north

        let (lonDeg, lonMin, lonSec, lonNeg) = Self.decimalToDMS(horoscope.longitude ?? 0)
        initialLonDegrees = lonDeg
        initialLonMinutes = lonMin
        initialLonSeconds = lonSec
        initialLonHemi = lonNeg ? .west : .east

        // Date/time from preferred dateTime's originalInput
        let preferredDT = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first
        if var parsed = Self.parsedInput(for: preferredDT) {
            if let julianDate = preferredDT?.julianDate {
                Self.applyOffset(to: &parsed, julianDay: julianDate)
            }
            initialYearText = parsed.yearText
            initialYearCount = parsed.yearCount
            initialMonth = parsed.month
            initialDay = parsed.day
            initialHour = parsed.hour
            initialMinute = parsed.minute
            initialSecond = parsed.second
            initialOffsetHour = parsed.offsetHour
            initialOffsetMinute = parsed.offsetMinute
            initialOffsetSecond = parsed.offsetSecond
            initialCalendarStyle = parsed.calendarStyle
            initialUTOffsetDirection = parsed.utOffsetDirection
            initialDSTOption = parsed.dstOption
        } else {
            initialYearText = "2026"
            initialYearCount = .ce
            initialMonth = 1
            initialDay = 1
            initialHour = 12
            initialMinute = 0
            initialSecond = 0
            initialOffsetHour = 0
            initialOffsetMinute = 0
            initialOffsetSecond = 0
            initialCalendarStyle = .gregorian
            initialUTOffsetDirection = .later
            initialDSTOption = .noDST
        }
    }

    func calculate(from input: RadixInputModel.Input) {
        calcModel.calculate(from: input)
        lastChart = calcModel.lastChart
        lastRequest = calcModel.lastRequest
        lastError = calcModel.lastError
    }

    func update(
        chartName: String,
        chartDescription: String,
        source: String,
        roddenRating: RoddenRating,
        locationName: String,
        country: String,
        latitude: Double,
        longitude: Double,
        julianDate: Double,
        timeZoneIdentifier: String,
        originalInput: String,
        repository: HoroscopeRepository
    ) throws {
        horoscope.name = chartName
        horoscope.notes = chartDescription.isEmpty ? nil : chartDescription
        horoscope.source = source.isEmpty ? nil : source
        horoscope.roddenRating = roddenRating.rawValue
        horoscope.placeName = locationName.isEmpty ? nil : locationName
        horoscope.country = country.isEmpty ? nil : country
        horoscope.latitude = latitude
        horoscope.longitude = longitude

        if let preferred = horoscope.dateTimes.first(where: { $0.isPreferred }) {
            preferred.julianDate = julianDate
            preferred.timeZoneIdentifier = timeZoneIdentifier
            preferred.originalInput = originalInput
        }

        try repository.update(horoscope)
    }

    // MARK: - Helpers

    private struct ParsedInput {
        var yearText: String
        var yearCount: YearCount
        var month: Int
        var day: Int
        var hour: Int
        var minute: Int
        var second: Int
        var calendarStyle: CalendarStyle
        var utOffsetDirection: UTOffsetDirection
        var dstOption: DSTOption
        var offsetHour: Int
        var offsetMinute: Int
        var offsetSecond: Int
    }

    /// The entered date and time of a date/time record: from the original input in the current format, else in
    /// the legacy format, else from the Julian Day itself (as UT, offset 0). Nil only without a date/time record.
    private static func parsedInput(for dateTime: HoroscopeDateTimeModel?) -> ParsedInput? {
        guard let dateTime else { return nil }
        if let originalInput = dateTime.originalInput,
           let parsed = parseOriginalInput(originalInput) ?? parseLegacyInput(originalInput) {
            return parsed
        }
        return parsedFromJulianDay(dateTime.julianDate)
    }

    /// Parses originalInput strings in the legacy format of older Enigma versions,
    /// e.g. "[jun] 1953, 22 [g] 01:30:00 [1 No DST]": month, year, day, calendar (g/j), time, offset in hours and DST.
    /// The exact offset is derived afterwards from the Julian Day, see applyOffset(to:julianDay:).
    private static func parseLegacyInput(_ s: String) -> ParsedInput? {
        let pattern = #"^\[(\w{3})\]\s*(-?\d+),\s*(\d{1,2})\s*\[([gj])\]\s*(\d{1,2}):(\d{2}):(\d{2})\s*\[([+-]?[\d.]+)\s*([^\]]*)\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        func group(_ i: Int) -> String {
            guard let range = Range(match.range(at: i), in: s) else { return "" }
            return String(s[range])
        }
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let monthIndex = months.firstIndex(of: group(1).lowercased()),
              let year = Int(group(2)), let day = Int(group(3)),
              let hour = Int(group(5)), let minute = Int(group(6)), let second = Int(group(7)),
              let offsetHours = Double(group(8)) else { return nil }
        let dstText = group(9).lowercased()
        let dstOption: DSTOption = (dstText.contains("dst") && !dstText.contains("no")) ? .dst : .noDST
        let offsetSeconds = Int((abs(offsetHours) * 3600).rounded())
        return ParsedInput(
            yearText: String(year), yearCount: year > 0 ? .ce : .astronomical,
            month: monthIndex + 1, day: day,
            hour: hour, minute: minute, second: second,
            calendarStyle: group(4).lowercased() == "j" ? .julian : .gregorian,
            utOffsetDirection: offsetHours < 0 ? .earlier : .later,
            dstOption: dstOption,
            offsetHour: offsetSeconds / 3600, offsetMinute: offsetSeconds % 3600 / 60, offsetSecond: offsetSeconds % 60
        )
    }

    /// Date and time from the Julian Day as UT (Gregorian, offset 0), for records without a readable original input.
    private static func parsedFromJulianDay(_ julianDay: Double) -> ParsedInput {
        let dt = SEWrapper().dateFromJulianDay(julianDay, gregorian: true)
        let year = dt.Date.Year
        return ParsedInput(
            yearText: String(year), yearCount: year > 0 ? .ce : .astronomical,
            month: dt.Date.Month, day: dt.Date.Day,
            hour: dt.Time.Hour, minute: dt.Time.Minute, second: dt.Time.Second,
            calendarStyle: .gregorian, utOffsetDirection: .later, dstOption: .noDST,
            offsetHour: 0, offsetMinute: 0, offsetSecond: 0
        )
    }

    /// Parses originalInput strings formatted by RadixInputScreen.originalInputString().
    /// Format: "{year[ CE| BC]} {mm}-{dd} {HH}:{mm}:{ss} (UT{sign}{HH}:{mm}[:{ss}][ DST]) {Cal.}"
    private static func parseOriginalInput(_ s: String) -> ParsedInput? {
        let tokens = s.components(separatedBy: " ")
        guard tokens.count >= 5 else { return nil }

        // Calendar: last token
        let calToken = tokens.last ?? ""
        let calendarStyle: CalendarStyle = calToken.hasPrefix("Greg") ? .gregorian : .julian

        // Find date token: "mm-dd" (5 chars, one hyphen, digits on each side)
        guard let dateIdx = tokens.indices.first(where: {
            let t = tokens[$0]
            return t.count == 5 && t.contains("-")
                && t.prefix(2).allSatisfy(\.isNumber) && t.suffix(2).allSatisfy(\.isNumber)
        }) else { return nil }

        // Find time token: "hh:mm:ss" (8 chars, two colons)
        guard tokens.indices.contains(dateIdx + 1) else { return nil }
        let timeToken = tokens[dateIdx + 1]
        guard timeToken.count == 8, timeToken.filter({ $0 == ":" }).count == 2 else { return nil }

        // Parse date
        let dateParts = tokens[dateIdx].split(separator: "-")
        guard dateParts.count == 2,
              let month = Int(dateParts[0]), let day = Int(dateParts[1]) else { return nil }

        // Parse time
        let timeParts = timeToken.split(separator: ":")
        guard timeParts.count == 3,
              let hour = Int(timeParts[0]), let minute = Int(timeParts[1]),
              let second = Int(timeParts[2]) else { return nil }

        // Find UT token: starts with "(UT"
        guard let utIdx = tokens.indices.first(where: { tokens[$0].hasPrefix("(UT") }) else { return nil }

        // DST: check if next token contains "DST"
        var dstOption: DSTOption = .noDST
        if utIdx + 1 < tokens.count && tokens[utIdx + 1].contains("DST") {
            dstOption = .dst
        }

        // Extract offset string
        let utStr = tokens[utIdx].trimmingCharacters(in: CharacterSet(charactersIn: "()"))
        guard utStr.hasPrefix("UT") else { return nil }
        let offsetStr = String(utStr.dropFirst(2))  // e.g. "+01:00"
        guard offsetStr.count >= 6 else { return nil }

        // The stored offset is the total offset (DST included); "+" means the local time is later than UT.
        // The standard offset is corrected afterwards from the Julian Day, see applyOffset(to:julianDay:).
        guard let storedOffset = UTOffsetText.totalSeconds(offsetStr) else { return nil }
        let utOffsetDirection: UTOffsetDirection = storedOffset < 0 ? .earlier : .later
        let absOffset = abs(storedOffset)

        // Parse year info (tokens before dateIdx)
        let yearTokens = Array(tokens[0..<dateIdx])
        let yearText: String
        let yearCount: YearCount
        if yearTokens.count >= 2 {
            let era = yearTokens[1]
            if era == "CE" { yearText = yearTokens[0]; yearCount = .ce }
            else if era == "BC" { yearText = yearTokens[0]; yearCount = .bc }
            else { yearText = yearTokens[0]; yearCount = .astronomical }
        } else if yearTokens.count == 1 {
            yearText = yearTokens[0]; yearCount = .astronomical
        } else { return nil }

        return ParsedInput(
            yearText: yearText, yearCount: yearCount,
            month: month, day: day,
            hour: hour, minute: minute, second: second,
            calendarStyle: calendarStyle,
            utOffsetDirection: utOffsetDirection,
            dstOption: dstOption,
            offsetHour: absOffset / 3600, offsetMinute: absOffset % 3600 / 60, offsetSecond: absOffset % 60
        )
    }

    /// Offset of the local time from UT in decimal hours (DST included) for the preferred date/time of a
    /// horoscope, derived from the original input and the Julian Day. Nil when the original input cannot be read.
    static func timeZoneOffsetHours(for horoscope: HoroscopeModel) -> Double? {
        guard let dateTime = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first,
              let parsed = parsedInput(for: dateTime) else { return nil }
        return totalOffsetHours(parsed, julianDay: dateTime.julianDate)
    }

    /// The total offset in hours, rounded to whole seconds: local Julian Day (from the entered date and time)
    /// minus the UT Julian Day. This is exact, whatever way the offset text was written.
    private static func totalOffsetHours(_ parsed: ParsedInput, julianDay: Double) -> Double? {
        guard let year = Int(parsed.yearText) else { return nil }
        let astronomicalYear: Int
        switch parsed.yearCount {
        case .bc: astronomicalYear = 1 - year
        case .ce, .astronomical: astronomicalYear = year
        }
        let date = AstronomicalDate(Year: astronomicalYear, Month: parsed.month, Day: parsed.day,
                                    Gregorian: parsed.calendarStyle == .gregorian)
        let time = AstronomicalTime(Hour: parsed.hour, Minute: parsed.minute, Second: parsed.second)
        let localJulianDay = SEWrapper().julianDay(date: date, time: time)
        return ((localJulianDay - julianDay) * 86_400.0).rounded() / 3600.0
    }

    /// Sets the standard offset and its direction from the Julian Day, with DST taken off when active.
    private static func applyOffset(to parsed: inout ParsedInput, julianDay: Double) {
        guard let total = totalOffsetHours(parsed, julianDay: julianDay) else { return }
        let standardSeconds = Int((total * 3600.0).rounded()) - (parsed.dstOption == .dst ? 3600 : 0)
        parsed.utOffsetDirection = standardSeconds >= 0 ? .later : .earlier
        parsed.offsetHour = abs(standardSeconds) / 3600
        parsed.offsetMinute = abs(standardSeconds) % 3600 / 60
        parsed.offsetSecond = abs(standardSeconds) % 60
    }

    static func decimalToDMS(_ decimal: Double) -> (degrees: Int, minutes: Int, seconds: Int, negative: Bool) {
        let dms = GeoCoordinateConversion.components(fromDecimalDegrees: decimal)
        return (dms.degrees, dms.minutes, dms.seconds, !dms.isPositiveDirection)
    }
}
