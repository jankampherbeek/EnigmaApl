// RadixInputScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

// MARK: - Screen

struct RadixInputScreen: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var chartSession: ChartSession
    @EnvironmentObject private var radixNav: RadixNavigator
    @Environment(\.modelContext) private var modelContext
    @StateObject private var inputModel = RadixInputModel()
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]
    @State private var chartName: String = ""
    @State private var chartDescription = ""
    @State private var source = ""
    @State private var roddenRating: RoddenRating = .aa

    @State private var locationName: String = ""
    @State private var country: String = ""
    // Coordinates, date and time start empty (nil) so we can check that the user entered them.
    @State private var latitudeDegrees: Int? = nil
    @State private var latitudeMinutes: Int? = nil
    @State private var latitudeSeconds: Int? = nil
    @State private var longitudeDegrees: Int? = nil
    @State private var longitudeMinutes: Int? = nil
    @State private var longitudeSeconds: Int? = nil
    @State private var latHemi: LatitudeHemisphere = .north
    @State private var lonHemi: LongitudeHemisphere = .east

    @State private var yearText = ""
    @State private var month: Int? = nil
    @State private var day: Int? = nil
    @State private var hour: Int? = nil
    @State private var minute: Int? = nil
    @State private var second: Int? = nil
    @State private var offsetHour = 0
    @State private var offsetMinute = 0
    @State private var offsetSecond = 0
    @State private var calendarStyle: CalendarStyle = .gregorian
    @State private var yearCount: YearCount = .ce
    @State private var utOffsetDirection: UTOffsetDirection = .later
    @State private var dstOption: DSTOption = .noDST
    @State private var selectedCity: LocationCity? = nil
    @State private var showHelp = false
    @State private var showSaveWarning = false
    @State private var showOmittedWarning = false
    @State private var expandedSection: AccordionSection = .chartInfo
    @State private var chartInfoSubmitted = false
    /// True when the chart being calculated must also be stored in the database.
    @State private var saveAfterCalculation = false
    @FocusState private var focusedHeader: AccordionSection?

    private var astronomicalYearForValidation: Int? {
        guard let enteredYear = Int(yearText) else { return nil }
        switch yearCount {
        case .astronomical: return enteredYear
        case .ce: return enteredYear > 0 ? enteredYear : nil
        case .bc: return enteredYear > 0 ? 1 - enteredYear : nil
        }
    }

    private var yearIsEmpty: Bool { yearText.trimmingCharacters(in: .whitespaces).isEmpty }

    private var dateValidationResult: DateComponentsValidationResult {
        // Missing fields are reported via dateTimeIsComplete, not as an invalid date.
        if yearIsEmpty { return DateComponentsValidationResult(isValid: false) }
        guard let year = astronomicalYearForValidation else {
            return DateComponentsValidationResult(isValid: false, message: ri("view.radixinputscreen.validation.invalidyear"))
        }
        guard let month, let day else { return DateComponentsValidationResult(isValid: false) }
        return AstronomicalDateValidation.validateDateComponents(year: year, month: month, day: day, gregorian: calendarStyle == .gregorian)
    }

    // Degrees are required; empty minutes and seconds count as zero.
    private var locationIsComplete: Bool { latitudeDegrees != nil && longitudeDegrees != nil }
    // Year, month, day and hour are required; empty minutes and seconds count as zero.
    private var dateTimeIsComplete: Bool { !yearIsEmpty && month != nil && day != nil && hour != nil }

    private var chartNameIsEmpty: Bool { chartName.trimmingCharacters(in: .whitespaces).isEmpty }
    private var canCreateRequest: Bool {
        !chartNameIsEmpty && locationIsComplete && dateTimeIsComplete
            && dateValidationResult.isValid && astronomicalYearForValidation != nil
    }

    private var dstUncertain: Bool {
        guard let year = astronomicalYearForValidation else { return false }
        return DSTCertainty.isUncertain(countryCode: selectedCity?.countryCode, year: year)
    }

    private var configFactors: [Factors] {
        guard let config = activeConfigs.first else { return [] }
        return config.factorConfig.factorSettings.filter { $0.isUsed }.map { $0.factor }
    }

    private var modelInput: RadixInputModel.Input? {
        guard let year = astronomicalYearForValidation,
              let month, let day, let hour,
              let latitudeDegrees, let longitudeDegrees else { return nil }
        var input = RadixInputModel.Input(
            astronomicalYear: year, month: month, day: day, gregorian: calendarStyle == .gregorian,
            hour: hour, minute: minute ?? 0, second: second ?? 0,
            offsetHour: offsetHour, offsetMinute: offsetMinute, offsetSecond: offsetSecond,
            utOffsetEarlier: utOffsetDirection == .earlier, dstActive: dstOption == .dst,
            latitudeDegrees: latitudeDegrees, latitudeMinutes: latitudeMinutes ?? 0, latitudeSeconds: latitudeSeconds ?? 0, latitudeSouth: latHemi == .south,
            longitudeDegrees: longitudeDegrees, longitudeMinutes: longitudeMinutes ?? 0, longitudeSeconds: longitudeSeconds ?? 0, longitudeWest: lonHemi == .west
        )
        if !configFactors.isEmpty { input.factorsToUse = configFactors }
        input.calculationConfig = activeConfigs.first?.calculationConfig ?? CalculationConfig()
        return input
    }

    private func recalculateOffset() {
        guard let city = selectedCity,
              let year = astronomicalYearForValidation,
              let month, let day else { return }
        let dateTime = AstronomicalDateTime(
            Date: AstronomicalDate(Year: year, Month: month, Day: day, Gregorian: calendarStyle == .gregorian),
            Time: AstronomicalTime(Hour: hour ?? 12, Minute: minute ?? 0, Second: second ?? 0)
        )
        guard let orch = try? LocationOrchestrator(seWrapper: SEWrapper()),
              let zone = try? orch.timezoneInfo(tzName: city.timezoneName, dateTime: dateTime, longitude: city.longitude)
        else { return }
        let rawOffset = zone.dstUsed ? zone.offsetSeconds - 3600 : zone.offsetSeconds
        let standardSec = abs(rawOffset)
        offsetHour = standardSec / 3600
        offsetMinute = (standardSec % 3600) / 60
        utOffsetDirection = rawOffset >= 0 ? .later : .earlier
        dstOption = zone.dstUsed ? .dst : .noDST
    }

    private func factorNames(_ factors: [Factors]) -> String {
        factors
            .map { NSLocalizedString($0.localizedName, bundle: .main, comment: "") }
            .joined(separator: ", ")
    }

    /// Warnings about the calculated chart: omitted factors, factors skipped for a heliocentric chart
    /// and houses calculated with Porphyry because the house system fails in the polar regions.
    private func chartWarnings(for chart: FullChart) -> [String] {
        var warnings: [String] = []
        if !chart.omittedFactors.isEmpty {
            warnings.append(String(format: ri(RadixInputKeys.warningOmittedFactors), factorNames(chart.omittedFactors)))
        }
        if !chart.skippedFactors.isEmpty {
            warnings.append(String(format: ri(RadixInputKeys.warningSkippedFactorsHelio), factorNames(chart.skippedFactors)))
        }
        if chart.HousePositions.porphyryFallback {
            warnings.append(ri(RadixInputKeys.warningPorphyryFallback))
        }
        return warnings
    }

    private var chartWarningsMessage: String {
        guard let chart = inputModel.lastChart else { return "" }
        return chartWarnings(for: chart).joined(separator: "\n\n")
    }

    private func calculate(save: Bool) {
        guard let modelInput else { return }
        saveAfterCalculation = save
        inputModel.calculate(from: modelInput)
        guard let chart = inputModel.lastChart else { return }
        if !chartWarnings(for: chart).isEmpty {
            showOmittedWarning = true
        } else {
            navigateToResult()
        }
    }

    private func navigateToResult() {
        guard let chart = inputModel.lastChart, let request = inputModel.lastRequest else { return }
        let data = saveData(julianDate: request.JulianDay)
        let horoscopeId = saveAfterCalculation ? saveHoroscope(data) : nil
        // A chart that is not stored keeps its data, so it can be stored later from the overview.
        chartSession.add(name: chartName, chart: chart, baseRequest: request, timeZoneOffsetHours: utOffsetDecimalHours(),
                         horoscopeId: horoscopeId, saveData: horoscopeId == nil ? data : nil,
                         gregorian: calendarStyle == .gregorian)
        radixNav.setInspector(.positions)
    }

    /// Offset of the local time from UT in decimal hours, daylight saving time included.
    /// Convention: 'Later' means the local time is later than UT (east of Greenwich, positive offset).
    private func utOffsetDecimalHours() -> Double {
        let standardMinutes = Double(offsetHour * 60 + offsetMinute)
        let signed = utOffsetDirection == .later ? standardMinutes : -standardMinutes
        return (signed + (dstOption == .dst ? 60.0 : 0.0)) / 60.0
    }

    /// The data needed to store the horoscope, now or later from the overview.
    private func saveData(julianDate: Double) -> HoroscopeSaveData {
        let lat = dmsToDecimal(deg: latitudeDegrees ?? 0, min: latitudeMinutes ?? 0, sec: latitudeSeconds ?? 0, negative: latHemi == .south)
        let lon = dmsToDecimal(deg: longitudeDegrees ?? 0, min: longitudeMinutes ?? 0, sec: longitudeSeconds ?? 0, negative: lonHemi == .west)
        return HoroscopeSaveData(
            name: chartName,
            notes: chartDescription.isEmpty ? nil : chartDescription,
            source: source.isEmpty ? nil : source,
            roddenRating: roddenRating.rawValue,
            placeName: locationName.isEmpty ? nil : locationName,
            country: country.isEmpty ? nil : country,
            latitude: lat,
            longitude: lon,
            julianDate: julianDate,
            timeZoneIdentifier: utOffsetIdentifier(),
            originalInput: originalInputString()
        )
    }

    /// Saves the horoscope and returns its id, or nil when saving failed.
    private func saveHoroscope(_ data: HoroscopeSaveData) -> UUID? {
        do {
            let horoscope = try HoroscopeRepository(context: modelContext).add(data)
            showSaveWarning = false
            return horoscope.id
        } catch {
            showSaveWarning = true
            return nil
        }
    }

    /// The total offset from UT, daylight saving time included, e.g. "+02:00" or "-04:00".
    /// Convention: 'Later' means the local time is later than UT (east of Greenwich, "+").
    private func utOffsetIdentifier() -> String {
        let totalMinutes = Int((utOffsetDecimalHours() * 60.0).rounded())
        let sign = totalMinutes < 0 ? "-" : "+"
        let absMinutes = abs(totalMinutes)
        return String(format: "\(sign)%02d:%02d", absMinutes / 60, absMinutes % 60)
    }

    private func originalInputString() -> String {
        let yearDisplay: String
        switch yearCount {
        case .astronomical: yearDisplay = yearText
        case .ce: yearDisplay = "\(yearText) CE"
        case .bc: yearDisplay = "\(yearText) BC"
        }
        let cal = calendarStyle == .gregorian ? "Greg." : "Jul."
        let offset = utOffsetIdentifier()
        let dst = dstOption == .dst ? " DST" : ""
        return String(format: "%@ %02d-%02d %02d:%02d:%02d (UT%@%@) %@", yearDisplay, month ?? 0, day ?? 0, hour ?? 0, minute ?? 0, second ?? 0, offset, dst, cal)
    }

    private func dmsToDecimal(deg: Int, min: Int, sec: Int, negative: Bool) -> Double {
        let value = Double(deg) + Double(min) / 60.0 + Double(sec) / 3600.0
        return negative ? -value : value
    }

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(ri("view.radixinputscreen.title"))
                    .font(.title2.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: { expandedSection = .chartInfo }) {
                    HStack(spacing: 6) {
                        Image(systemName: expandedSection == .chartInfo ? "chevron.down" : "chevron.right").imageScale(.small).foregroundStyle(.secondary)
                        Text(ri("view.radixinputscreen.aboutchart")).font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.plain).focusable(true).focused($focusedHeader, equals: .chartInfo).accessibilityAddTraits(.isHeader)

                if expandedSection == .chartInfo {
                    ChartInfoSection(chartName: $chartName, chartDescription: $chartDescription, source: $source, roddenRating: $roddenRating, chartInfoSubmitted: $chartInfoSubmitted, focusFirstField: true).padding(.top, 4)
                }

                Button(action: { chartInfoSubmitted = true; if !chartNameIsEmpty { expandedSection = .location } }) {
                    HStack(spacing: 6) {
                        Image(systemName: expandedSection == .location ? "chevron.down" : "chevron.right").imageScale(.small).foregroundStyle(.secondary)
                        Text(ri("view.radixinputscreen.location")).font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.plain).focusable(true).focused($focusedHeader, equals: .location).accessibilityAddTraits(.isHeader).accessibilityHint(chartNameIsEmpty ? ri("view.radixinputscreen.accessibility.requiresname") : "")

                if expandedSection == .location {
                    LocationSection(locationName: $locationName, latitudeDegrees: $latitudeDegrees, latitudeMinutes: $latitudeMinutes, latitudeSeconds: $latitudeSeconds, longitudeDegrees: $longitudeDegrees, longitudeMinutes: $longitudeMinutes, longitudeSeconds: $longitudeSeconds, latHemi: $latHemi, lonHemi: $lonHemi, offsetHour: $offsetHour, offsetMinute: $offsetMinute, utOffsetDirection: $utOffsetDirection, dstOption: $dstOption, selectedCity: $selectedCity, initialCountry: country, initialCity: locationName, selectedCountryName: $country, focusFirstField: true).padding(.top, 4)
                }

                Button(action: { chartInfoSubmitted = true; if !chartNameIsEmpty { expandedSection = .dateTime } }) {
                    HStack(spacing: 6) {
                        Image(systemName: expandedSection == .dateTime ? "chevron.down" : "chevron.right").imageScale(.small).foregroundStyle(.secondary)
                        Text(ri("view.radixinputscreen.datetime")).font(.headline)
                        Spacer()
                    }
                }
                .buttonStyle(.plain).focusable(true).focused($focusedHeader, equals: .dateTime).accessibilityAddTraits(.isHeader).accessibilityHint(chartNameIsEmpty ? ri("view.radixinputscreen.accessibility.requiresname") : "")

                if expandedSection == .dateTime {
                    DateTimeSection(yearText: $yearText, month: $month, day: $day, hour: $hour, minute: $minute, second: $second, offsetHour: $offsetHour, offsetMinute: $offsetMinute, offsetSecond: $offsetSecond, calendarStyle: $calendarStyle, yearCount: $yearCount, utOffsetDirection: $utOffsetDirection, dstOption: $dstOption, dateValidationResult: dateValidationResult, focusFirstField: true).padding(.top, 4)
                }

                HStack(spacing: 12) {
                    Button(ri("view.radixinputscreen.calculate")) { calculate(save: false) }
                        .buttonStyle(.bordered)
                    Button(ri(RadixInputKeys.calculateAndSave)) { calculate(save: true) }
                        .buttonStyle(.borderedProminent)
                }
                .controlSize(.regular).disabled(!canCreateRequest)

                if !locationIsComplete {
                    Text(ri("view.radixinputscreen.validation.locationmissing")).font(.caption).foregroundStyle(.secondary)
                }
                if !dateTimeIsComplete {
                    Text(ri("view.radixinputscreen.validation.datetimemissing")).font(.caption).foregroundStyle(.secondary)
                }
                if let error = inputModel.lastError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
                if showSaveWarning {
                    Label(ri("view.radixinputscreen.warning.savefailed"), systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
                if let chart = inputModel.lastChart {
                    ForEach(chartWarnings(for: chart), id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                if dstUncertain {
                    Label(ri("view.radixinputscreen.warning.dstuncertain"), systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .frame(maxWidth: 900, alignment: .leading).padding().frame(maxWidth: .infinity, alignment: .leading)
            .onChange(of: focusedHeader) { _, header in
                guard let header else { return }
                switch header {
                case .chartInfo: expandedSection = .chartInfo
                case .location: chartInfoSubmitted = true; if !chartNameIsEmpty { expandedSection = .location }
                case .dateTime: chartInfoSubmitted = true; if !chartNameIsEmpty { expandedSection = .dateTime }
                }
            }
            .onChange(of: selectedCity) { _, _ in recalculateOffset() }
            .onChange(of: yearText) { _, _ in recalculateOffset() }
            .onChange(of: month)    { _, _ in recalculateOffset() }
            .onChange(of: day)      { _, _ in recalculateOffset() }
        }
        .controlSize(.small)
        .navigationTitle(ri("view.radixinputscreen.title"))
        .columnToolbar {
            Button(ri("view.radixinputscreen.help.close")) { radixNav.setInspector(.horoscope); app.setInspectorSheet(false) }
            Button { showHelp = true } label: { Label(ri("view.radixinputscreen.help.title"), systemImage: "questionmark.circle") }
            .help(ri("view.radixinputscreen.help.tooltip"))
        }
        .sheet(isPresented: $showHelp) { RadixChartHelpView(showCalculateHelp: true) }
        .alert(ri(RadixInputKeys.warningTitle), isPresented: $showOmittedWarning) {
            Button(ri(RadixInputKeys.warningConfirm)) { navigateToResult() }
            Button(ri(RadixInputKeys.warningCancel), role: .cancel) { }
        } message: {
            Text(chartWarningsMessage)
        }
    }
}
