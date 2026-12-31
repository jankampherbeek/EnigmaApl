// RadixSearchScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

private func rs(_ key: String) -> String {
    NSLocalizedString(key, tableName: "RadixSearch", bundle: .main, comment: "")
}

private struct RadixSearchHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AdaptiveScrollView {
                Text(rs("view.radixsearchscreen.help.text"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle(rs("view.radixsearchscreen.help.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(rs("view.radixsearchscreen.help.close")) { dismiss() }
                }
            }
        }
    }
}

struct RadixSearchScreen: View {
    @EnvironmentObject private var chartSession: ChartSession
    @EnvironmentObject private var radixNav: RadixNavigator
    @EnvironmentObject private var progressiveSession: ProgressiveSession
    @Environment(\.modelContext) private var modelContext
    @StateObject private var searchModel = RadixSearchModel()
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    @State private var query = ""
    @State private var showHelp = false
    @State private var horoscopeToDelete: HoroscopeModel? = nil
    @State private var eventsToDeleteCount = 0
    @State private var showDeleteConfirmation = false
    @State private var showDeleteError = false

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(rs("view.radixsearchscreen.title"))
                    .font(.title2.weight(.semibold))

                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rs("view.radixsearchscreen.partofname"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("", text: $query)
                            .textFieldStyle(.roundedBorder)
                            .frame(minWidth: 200, maxWidth: 400)
                            .onSubmit { performSearch() }
                    }
                    Button(rs("view.radixsearchscreen.search")) { performSearch() }
                        .buttonStyle(.borderedProminent)
                }

                if let error = searchModel.searchError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if showDeleteError {
                    Text(rs("view.radixsearchscreen.delete.failed"))
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if !searchModel.results.isEmpty {
                    resultsTable(searchModel.results)
                } else if searchModel.searchError == nil && searchModel.hasSearched {
                    Text(rs("view.radixsearchscreen.noresults"))
                        .foregroundStyle(.secondary)
                        .font(.callout)
                }
            }
            .frame(maxWidth: 900, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(rs("view.radixsearchscreen.title"))
        .columnToolbar {
            Button {
                showHelp = true
            } label: {
                Label(rs("view.radixsearchscreen.help.title"), systemImage: "questionmark.circle")
            }
        }
        .sheet(isPresented: $showHelp) {
            RadixSearchHelpView()
        }
        .alert(rs("view.radixsearchscreen.delete.title"), isPresented: $showDeleteConfirmation, presenting: horoscopeToDelete) { horoscope in
            Button(rs("view.radixsearchscreen.delete.confirm"), role: .destructive) {
                confirmDelete(horoscope)
            }
            Button(rs("view.radixsearchscreen.delete.cancel"), role: .cancel) { }
        } message: { horoscope in
            Text(String(format: rs("view.radixsearchscreen.delete.message"), horoscope.name)
                 + (eventsToDeleteCount == 0 ? "" : "\n\n" + String(format: rs("view.radixsearchscreen.delete.events"), eventsToDeleteCount)))
        }
    }

    private let nameWidth: CGFloat = 200
    private let dateTimeWidth: CGFloat = 200
    private let locationWidth: CGFloat = 140

    @ViewBuilder
    private func resultsTable(_ results: [HoroscopeModel]) -> some View {
        GroupBox {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    FlowLayout(spacing: 12, lineSpacing: 2) {
                        Text(rs("view.radixsearchscreen.column.name")).frame(width: nameWidth, alignment: .leading)
                        Text(rs("view.radixsearchscreen.column.datetime")).frame(width: dateTimeWidth, alignment: .leading)
                        Text(rs("view.radixsearchscreen.column.location")).frame(width: locationWidth, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // Invisible copy of the row buttons, so the header columns line up with the rows.
                    rowButtons(for: nil).hidden()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)

                Divider()

                ForEach(Array(results.enumerated()), id: \.element.id) { index, horoscope in
                    resultRow(horoscope, index: index)
                }
            }
        }
    }

    /// One row: the horoscope information wraps when the column is narrow; the buttons at the end always stay visible.
    private func resultRow(_ horoscope: HoroscopeModel, index: Int) -> some View {
        HStack(spacing: 12) {
            FlowLayout(spacing: 12, lineSpacing: 2) {
                Text(horoscope.name)
                    .frame(width: nameWidth, alignment: .leading)
                    .lineLimit(1)
                Text(preferredDateTimeLabel(for: horoscope))
                    .frame(width: dateTimeWidth, alignment: .leading)
                    .foregroundStyle(.secondary)
                Text(horoscope.placeName ?? "–")
                    .frame(width: locationWidth, alignment: .leading)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { select(horoscope) }

            rowButtons(for: horoscope)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
        .contextMenu {
            Button {
                select(horoscope)
            } label: {
                Label(rs("view.radixsearchscreen.select"), systemImage: "checkmark.circle")
            }
            Button {
                editHoroscope(horoscope)
            } label: {
                Label(rs("view.radixsearchscreen.edit"), systemImage: "pencil")
            }
            Divider()
            Button(role: .destructive) {
                startDelete(horoscope)
            } label: {
                Label(rs("view.radixsearchscreen.delete"), systemImage: "trash")
            }
        }
    }

    private func rowButtons(for horoscope: HoroscopeModel?) -> some View {
        HStack(spacing: 6) {
            Button(rs("view.radixsearchscreen.edit")) {
                if let horoscope { editHoroscope(horoscope) }
            }
            Button(rs("view.radixsearchscreen.delete"), role: .destructive) {
                if let horoscope { startDelete(horoscope) }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .fixedSize()
        .layoutPriority(1)
    }

    private func preferredDateTimeLabel(for horoscope: HoroscopeModel) -> String {
        let dt = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first
        return dt?.originalInput.map(StoredDateText.localized) ?? "–"
    }

    private func performSearch() {
        showDeleteError = false
        searchModel.search(query: query, context: modelContext)
    }

    private var configFactors: [Factors] {
        guard let config = activeConfigs.first else { return [] }
        return config.factorConfig.factorSettings.filter { $0.isUsed }.map { $0.factor }
    }

    private func select(_ horoscope: HoroscopeModel) {
        let factors = configFactors.isEmpty ? [Factors.sun, .moon, .mercury, .venus, .mars, .jupiter, .saturn, .uranus, .neptune, .pluto] : configFactors
        guard let (chart, request) = searchModel.calculateChart(for: horoscope, factorsToUse: factors, calculationConfig: activeConfigs.first?.calculationConfig ?? CalculationConfig()) else { return }
        let preferredDT = horoscope.dateTimes.first(where: { $0.isPreferred }) ?? horoscope.dateTimes.first
        let tzOffset = RadixSearchModel.timeZoneOffsetHours(for: horoscope)
        chartSession.add(name: horoscope.name, chart: chart, baseRequest: request, timeZoneOffsetHours: tzOffset, horoscopeId: horoscope.id,
                         gregorian: NamedChart.isGregorian(originalInput: preferredDT?.originalInput))
        radixNav.setInspector(.positions)
    }

    private func startDelete(_ horoscope: HoroscopeModel) {
        horoscopeToDelete = horoscope
        eventsToDeleteCount = HoroscopeRepository(context: modelContext).exclusiveEvents(of: horoscope).count
        showDeleteConfirmation = true
    }

    private func confirmDelete(_ horoscope: HoroscopeModel) {
        do {
            let repository = HoroscopeRepository(context: modelContext)
            let horoscopeId = horoscope.id
            progressiveSession.prepareForHoroscopeDeletion(events: repository.exclusiveEvents(of: horoscope))
            try repository.delete(horoscope)
            chartSession.removeFromSession(horoscopeId: horoscopeId)
            performSearch()
        } catch {
            showDeleteError = true
        }
    }

    private func editHoroscope(_ horoscope: HoroscopeModel) {
        chartSession.editingHoroscope = horoscope
        // If the horoscope is also open in the session, that chart is updated when the changes are saved.
        chartSession.editingNamedChart = chartSession.charts.first { $0.horoscopeId == horoscope.id }
        radixNav.setInspector(.editChart)
    }
}
