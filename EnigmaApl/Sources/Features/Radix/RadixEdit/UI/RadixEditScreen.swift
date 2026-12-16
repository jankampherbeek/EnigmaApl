// RadixEditScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

private func re(_ key: String) -> String {
    NSLocalizedString(key, tableName: "RadixEdit", bundle: .main, comment: "")
}

struct RadixEditScreen: View {
    @EnvironmentObject private var chartSession: ChartSession
    @EnvironmentObject private var radixNav: RadixNavigator
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    @StateObject private var editModel: RadixEditModel

    // Form state — initialized from editModel in init
    @State private var chartName: String
    @State private var chartDescription: String
    @State private var source: String
    @State private var roddenRating: RoddenRating
    @State private var locationName: String
    @State private var country: String
    @State private var latitudeDegrees: Int
    @State private var latitudeMinutes: Int
    @State private var latitudeSeconds: Int
    @State private var longitudeDegrees: Int
    @State private var longitudeMinutes: Int
    @State private var longitudeSeconds: Int
    @State private var latHemi: LatitudeHemisphere
    @State private var lonHemi: LongitudeHemisphere
    @State private var yearText: String
    @State private var month: Int
    @State private var day: Int
    @State private var hour: Int
    @State private var minute: Int
    @State private var second: Int
    @State private var offsetHour: Int
    @State private var offsetMinute: Int
    @State private var offsetSecond: Int
    @State private var calendarStyle: CalendarStyle
    @State private var yearCount: YearCount
    @State private var utOffsetDirection: UTOffsetDirection
    @State private var dstOption: DSTOption
    @State private var selectedCity: LocationCity? = nil
    @State private var showHelp = false
    @State private var showSaveWarning = false
    @State private var expandedSection: AccordionSection = .chartInfo
    @State private var chartInfoSubmitted = false
    @FocusState private var focusedHeader: AccordionSection?

    init(horoscope: HoroscopeModel) {
        let model = RadixEditModel(horoscope: horoscope)
        _editModel = StateObject(wrappedValue: model)
        _chartName = State(initialValue: model.initialChartName)
        _chartDescription = State(initialValue: model.initialChartDescription)
        _source = State(initialValue: model.initialSource)
        _roddenRating = State(initialValue: model.initialRoddenRating)
        _locationName = State(initialValue: model.initialLocationName)
        _country = State(initialValue: model.initialCountry)
        _latitudeDegrees = State(initialValue: model.initialLatDegrees)
        _latitudeMinutes = State(initialValue: model.initialLatMinutes)
        _latitudeSeconds = State(initialValue: model.initialLatSeconds)
        _longitudeDegrees = State(initialValue: model.initialLonDegrees)
        _longitudeMinutes = State(initialValue: model.initialLonMinutes)
        _longitudeSeconds = State(initialValue: model.initialLonSeconds)
        _latHemi = State(initialValue: model.initialLatHemi)
        _lonHemi = State(initialValue: model.initialLonHemi)
        _yearText = State(initialValue: model.initialYearText)
        _month = State(initialValue: model.initialMonth)
        _day = State(initialValue: model.initialDay)
        _hour = State(initialValue: model.initialHour)
        _minute = State(initialValue: model.initialMinute)
        _second = State(initialValue: model.initialSecond)
        _offsetHour = State(initialValue: model.initialOffsetHour)
        _offsetMinute = State(initialValue: model.initialOffsetMinute)
        _offsetSecond = State(initialValue: 0)
        _calendarStyle = State(initialValue: model.initialCalendarStyle)
        _yearCount = State(initialValue: model.initialYearCount)
        _utOffsetDirection = State(initialValue: model.initialUTOffsetDirection)
        _dstOption = State(initialValue: model.initialDSTOption)
    }

    private var astronomicalYearForValidation: Int? {
        guard let enteredYear = Int(yearText) else { return nil }
        switch yearCount {
        case .astronomical: return enteredYear
        case .ce: return enteredYear > 0 ? enteredYear : nil
        case .bc: return enteredYear > 0 ? 1 - enteredYear : nil
        }
    }

    private var dateValidationResult: DateComponentsValidationResult {
        guard let year = astronomicalYearForValidation else {
            return DateComponentsValidationResult(isValid: false, message: ri("view.radixinputscreen.validation.invalidyear"))
        }
        return AstronomicalDateValidation.validateDateComponents(year: year, month: month, day: day, gregorian: calendarStyle == .gregorian)
    }

    private var chartNameIsEmpty: Bool { chartName.trimmingCharacters(in: .whitespaces).isEmpty }
    private var canApply: Bool { !chartNameIsEmpty && dateValidationResult.isValid && astronomicalYearForValidation != nil }

    private var dstUncertain: Bool {
        guard let year = astronomicalYearForValidation else { return false }
        return DSTCertainty.isUncertain(countryCode: selectedCity?.countryCode, year: year)
    }

    private var configFactors: [Factors] {
        guard let config = activeConfigs.first else { return [] }
        return config.factorConfig.factorSettings.filter { $0.isUsed }.map { $0.factor }
    }

    private var modelInput: RadixInputModel.Input? {
        guard let year = astronomicalYearForValidation else { return nil }
        var input = RadixInputModel.Input(
            astronomicalYear: year, month: month, day: day, gregorian: calendarStyle == .gregorian,
            hour: hour, minute: minute, second: second,
            offsetHour: offsetHour, offsetMinute: offsetMinute, offsetSecond: offsetSecond,
            utOffsetEarlier: utOffsetDirection == .earlier, dstActive: dstOption == .dst,
            latitudeDegrees: latitudeDegrees, latitudeMinutes: latitudeMinutes, latitudeSeconds: latitudeSeconds, latitudeSouth: latHemi == .south,
            longitudeDegrees: longitudeDegrees, longitudeMinutes: longitudeMinutes, longitudeSeconds: longitudeSeconds, longitudeWest: lonHemi == .west
        )
        if !configFactors.isEmpty { input.factorsToUse = configFactors }
        input.calculationConfig = activeConfigs.first?.calculationConfig ?? CalculationConfig()
        return input
    }

    private func recalculateOffset() {
        guard let city = selectedCity,
              let year = astronomicalYearForValidation else { return }
        let dateTime = AstronomicalDateTime(
            Date: AstronomicalDate(Year: year, Month: month, Day: day, Gregorian: calendarStyle == .gregorian),
            Time: AstronomicalTime(Hour: hour, Minute: minute, Second: second)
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

    private func applyChanges() {
        guard let input = modelInput else { return }
        editModel.calculate(from: input)
        guard let chart = editModel.lastChart, let request = editModel.lastRequest else { return }

        let lat = dmsToDecimal(deg: latitudeDegrees, min: latitudeMinutes, sec: latitudeSeconds, negative: latHemi == .south)
        let lon = dmsToDecimal(deg: longitudeDegrees, min: longitudeMinutes, sec: longitudeSeconds, negative: lonHemi == .west)

        let repository = HoroscopeRepository(context: modelContext)
        do {
            try editModel.update(
                chartName: chartName,
                chartDescription: chartDescription,
                source: source,
                roddenRating: roddenRating,
                locationName: locationName,
                country: country,
                latitude: lat,
                longitude: lon,
                julianDate: request.JulianDay,
                timeZoneIdentifier: utOffsetIdentifier(),
                originalInput: originalInputString(),
                repository: repository
            )
        } catch {
            showSaveWarning = true
            return
        }

        let tz = utOffsetDecimalHours()
        let horoscopeId = editModel.horoscope.id
        let gregorian = calendarStyle == .gregorian
        let newNamed = NamedChart(name: chartName, chart: chart, baseRequest: request, timeZoneOffsetHours: tz, horoscopeId: horoscopeId, gregorian: gregorian)
        if let editing = chartSession.editingNamedChart {
            chartSession.replace(editing, with: newNamed, timeZoneOffsetHours: tz)
        } else {
            chartSession.add(name: chartName, chart: chart, baseRequest: request, timeZoneOffsetHours: tz, horoscopeId: horoscopeId, gregorian: gregorian)
        }
        chartSession.editingHoroscope = nil
        chartSession.editingNamedChart = nil
        radixNav.setInspector(.overview)
    }

    /// The total offset from UT, daylight saving time included, e.g. "+02:00" or "-04:00".
    /// Convention: 'Later' means the local time is later than UT (east of Greenwich, "+").
    private func utOffsetIdentifier() -> String {
        let totalMinutes = Int((utOffsetDecimalHours() * 60.0).rounded())
        let sign = totalMinutes < 0 ? "-" : "+"
        let absMinutes = abs(totalMinutes)
        return String(format: "\(sign)%02d:%02d", absMinutes / 60, absMinutes % 60)
    }

    /// Offset of the local time from UT in decimal hours, daylight saving time included.
    /// Convention: 'Later' means the local time is later than UT (east of Greenwich, positive offset).
    private func utOffsetDecimalHours() -> Double {
        let standardMinutes = Double(offsetHour * 60 + offsetMinute)
        let signed = utOffsetDirection == .later ? standardMinutes : -standardMinutes
        return (signed + (dstOption == .dst ? 60.0 : 0.0)) / 60.0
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
        return String(format: "%@ %02d-%02d %02d:%02d:%02d (UT%@%@) %@", yearDisplay, month, day, hour, minute, second, offset, dst, cal)
    }

    private func dmsToDecimal(deg: Int, min: Int, sec: Int, negative: Bool) -> Double {
        let value = Double(deg) + Double(min) / 60.0 + Double(sec) / 3600.0
        return negative ? -value : value
    }

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(re("view.radixeditscreen.title"))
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
                    ChartInfoSection(chartName: $chartName, chartDescription: $chartDescription, source: $source, roddenRating: $roddenRating, chartInfoSubmitted: $chartInfoSubmitted).padding(.top, 4)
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
                    LocationSection(locationName: $locationName, latitudeDegrees: $latitudeDegrees, latitudeMinutes: $latitudeMinutes, latitudeSeconds: $latitudeSeconds, longitudeDegrees: $longitudeDegrees, longitudeMinutes: $longitudeMinutes, longitudeSeconds: $longitudeSeconds, latHemi: $latHemi, lonHemi: $lonHemi, offsetHour: $offsetHour, offsetMinute: $offsetMinute, utOffsetDirection: $utOffsetDirection, dstOption: $dstOption, selectedCity: $selectedCity, initialCountry: country, initialCity: locationName, selectedCountryName: $country).padding(.top, 4)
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
                    DateTimeSection(yearText: $yearText, month: $month, day: $day, hour: $hour, minute: $minute, second: $second, offsetHour: $offsetHour, offsetMinute: $offsetMinute, offsetSecond: $offsetSecond, calendarStyle: $calendarStyle, yearCount: $yearCount, utOffsetDirection: $utOffsetDirection, dstOption: $dstOption, dateValidationResult: dateValidationResult).padding(.top, 4)
                }

                Button(re("view.radixeditscreen.apply")) { applyChanges() }
                    .buttonStyle(.borderedProminent).controlSize(.regular).disabled(!canApply)

                if let error = editModel.lastError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
                if showSaveWarning {
                    Label(re("view.radixeditscreen.savefailed"), systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
                if dstUncertain {
                    Label(ri("view.radixinputscreen.warning.dstuncertain"), systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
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
        .navigationTitle(re("view.radixeditscreen.title"))
        .columnToolbar {
            Button(re("view.radixeditscreen.help.close")) {
                chartSession.editingHoroscope = nil
                chartSession.editingNamedChart = nil
                radixNav.setInspector(.overview)
            }
            Button { showHelp = true } label: {
                Label(re("view.radixeditscreen.help.title"), systemImage: "questionmark.circle")
            }
        }
        .sheet(isPresented: $showHelp) { RadixChartHelpView() }
    }
}
