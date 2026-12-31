// RadixOverviewScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

private func ro(_ key: String) -> String {
    NSLocalizedString(key, tableName: "RadixOverview", bundle: .main, comment: "")
}

struct RadixOverviewScreen: View {
    @EnvironmentObject private var chartSession: ChartSession
    @EnvironmentObject private var radixNav: RadixNavigator
    @EnvironmentObject private var progressiveSession: ProgressiveSession
    @Environment(\.modelContext) private var modelContext
    @StateObject private var model = RadixOverviewModel()
    @State private var showHelp = false
    @State private var chartToDelete: NamedChart? = nil
    @State private var horoscopeToDelete: HoroscopeModel? = nil
    @State private var eventsToDeleteCount = 0
    @State private var showDeleteConfirmation = false
    @State private var errorMessage: String? = nil

    private let nameMinWidth: CGFloat = 120
    private let dateTimeWidth: CGFloat = 170

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(ro(RadixOverviewKeys.title))
                    .font(.title2.weight(.semibold))

                actionButtons

                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                chartsTable
            }
            .frame(maxWidth: 700, alignment: .leading)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(ro(RadixOverviewKeys.title))
        .columnToolbar {
            Button { showHelp = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel(SharedText.help)
        }
        .sheet(isPresented: $showHelp) {
            WheelHelpSheet(helpText: ro(RadixOverviewKeys.help))
        }
        .alert(ro(RadixOverviewKeys.deleteTitle), isPresented: $showDeleteConfirmation, presenting: horoscopeToDelete) { horoscope in
            Button(ro(RadixOverviewKeys.deleteConfirm), role: .destructive) {
                confirmDelete(horoscope)
            }
            Button(ro(RadixOverviewKeys.deleteCancel), role: .cancel) {
                chartToDelete = nil
                horoscopeToDelete = nil
            }
        } message: { horoscope in
            Text(String(format: ro(RadixOverviewKeys.deleteMessage), horoscope.name)
                 + (eventsToDeleteCount == 0 ? "" : "\n\n" + String(format: ro(RadixOverviewKeys.deleteEvents), eventsToDeleteCount)))
        }
    }

    // MARK: - Action buttons

    private var actionButtons: some View {
        FlowLayout(spacing: 12) {
            Button(ro(RadixOverviewKeys.newChart)) {
                radixNav.setInspector(.newChart)
            }
            .buttonStyle(.borderedProminent)

            Button(ro(RadixOverviewKeys.searchChart)) {
                radixNav.setInspector(.search)
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: - Charts table

    @ViewBuilder
    private var chartsTable: some View {
        if chartSession.charts.isEmpty {
            Text(ro(RadixOverviewKeys.empty))
                .foregroundStyle(.secondary)
                .font(.callout)
        } else {
            GroupBox(ro(RadixOverviewKeys.chartsHeader)) {
                VStack(spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(ro(RadixOverviewKeys.columnName))
                            .frame(minWidth: nameMinWidth, maxWidth: .infinity, alignment: .leading)
                        Text(ro(RadixOverviewKeys.columnDateTime))
                            .frame(width: dateTimeWidth, alignment: .trailing)
                        // Invisible copy of the row buttons, so the header columns line up with the rows.
                        rowButtons(for: nil, isStored: true).hidden()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)

                    Divider()

                    ForEach(Array(chartSession.charts.enumerated()), id: \.element.id) { index, named in
                        chartRow(named, index: index)
                    }
                }
            }
        }
    }

    // MARK: - Chart row

    /// One row: the chart information may wrap onto several lines; the buttons at the end always stay visible.
    private func chartRow(_ named: NamedChart, index: Int) -> some View {
        let isSelected = chartSession.selected?.id == named.id
        return HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                            .imageScale(.small)
                    }
                    Text(named.name)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minWidth: nameMinWidth, maxWidth: .infinity, alignment: .leading)
                Text(model.formattedDateTime(named))
                    .frame(width: dateTimeWidth, alignment: .trailing)
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                chartSession.select(named)
                radixNav.setInspector(.positions)
            }

            rowButtons(for: named, isStored: model.isStored(named, context: modelContext))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    /// Stored charts get 'Edit' and 'Delete'; a chart that is not stored gets 'Save'.
    /// The space for 'Edit' and 'Delete' is always reserved, so the columns stay aligned.
    private func rowButtons(for named: NamedChart?, isStored: Bool) -> some View {
        ZStack(alignment: .trailing) {
            storedButtons(for: named)
                .opacity(isStored ? 1 : 0)
                .disabled(!isStored)
                .accessibilityHidden(!isStored)
            if !isStored {
                Button(ro(RadixOverviewKeys.save)) {
                    if let named { save(named) }
                }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .fixedSize()
        .layoutPriority(1)
    }

    private func storedButtons(for named: NamedChart?) -> some View {
        HStack(spacing: 6) {
            Button(ro(RadixOverviewKeys.edit)) {
                if let named { startEdit(named) }
            }
            Button(ro(RadixOverviewKeys.delete), role: .destructive) {
                if let named { startDelete(named) }
            }
        }
    }

    // MARK: - Actions

    private func save(_ named: NamedChart) {
        errorMessage = nil
        do {
            let horoscopeId = try model.save(named, context: modelContext)
            chartSession.markStored(named, horoscopeId: horoscopeId)
        } catch {
            errorMessage = ro(RadixOverviewKeys.saveFailed)
        }
    }

    private func startEdit(_ named: NamedChart) {
        errorMessage = nil
        guard let horoscope = model.storedHoroscope(for: named, context: modelContext) else {
            errorMessage = String(format: ro(RadixOverviewKeys.notFound), named.name)
            return
        }
        chartSession.editingHoroscope = horoscope
        chartSession.editingNamedChart = named
        radixNav.setInspector(.editChart)
    }

    private func startDelete(_ named: NamedChart) {
        errorMessage = nil
        guard let horoscope = model.storedHoroscope(for: named, context: modelContext) else {
            errorMessage = String(format: ro(RadixOverviewKeys.notFound), named.name)
            return
        }
        chartToDelete = named
        horoscopeToDelete = horoscope
        eventsToDeleteCount = HoroscopeRepository(context: modelContext).exclusiveEvents(of: horoscope).count
        showDeleteConfirmation = true
    }

    private func confirmDelete(_ horoscope: HoroscopeModel) {
        let named = chartToDelete
        chartToDelete = nil
        horoscopeToDelete = nil
        do {
            progressiveSession.prepareForHoroscopeDeletion(
                events: HoroscopeRepository(context: modelContext).exclusiveEvents(of: horoscope))
            try model.delete(horoscope, context: modelContext)
            if let named { chartSession.remove(named) }
        } catch {
            errorMessage = ro(RadixOverviewKeys.deleteFailed)
        }
    }
}
