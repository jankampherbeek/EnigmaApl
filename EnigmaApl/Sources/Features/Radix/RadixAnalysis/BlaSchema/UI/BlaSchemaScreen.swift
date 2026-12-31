// BlaSchemaScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// The 6 sub-screens the BLA schema is split into (the Windows version is one ~900-line
/// window; this splits it so it fits an iPhone/iPad screen).
enum BlaSchemaSection: CaseIterable, Identifiable {
    case configPositions, counts, dispositors, detailsCycles, reinforcements, receptions
    var id: Self { self }

    var titleKey: String {
        switch self {
        case .configPositions: return BlaSchemaKeys.sectionConfigPositions
        case .counts: return BlaSchemaKeys.sectionCounts
        case .dispositors: return BlaSchemaKeys.sectionDispositors
        case .detailsCycles: return BlaSchemaKeys.sectionDetailsCycles
        case .reinforcements: return BlaSchemaKeys.sectionReinforcements
        case .receptions: return BlaSchemaKeys.sectionReceptions
        }
    }

    var helpKey: String {
        switch self {
        case .configPositions: return BlaSchemaKeys.helpConfigPositions
        case .counts: return BlaSchemaKeys.helpCounts
        case .dispositors: return BlaSchemaKeys.helpDispositors
        case .detailsCycles: return BlaSchemaKeys.helpDetailsCycles
        case .reinforcements: return BlaSchemaKeys.helpReinforcements
        case .receptions: return BlaSchemaKeys.helpReceptions
        }
    }
}

struct BlaSchemaScreen: View {
    @EnvironmentObject private var chartSession: ChartSession
    @StateObject private var model = BlaSchemaModel()
    @State private var selectedSection: BlaSchemaSection = .configPositions
    @State private var showHelp = false

    private static let compactWidthThreshold: CGFloat = 700

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "BlaSchema", bundle: .main, comment: "")
    }

    private struct RecalcTrigger: Equatable {
        let chartId: UUID?
        let chartVersion: UUID?
        let houseSystem: HouseSystems
        let useChiron: Bool
        let useCeres: Bool
        let useDecanates: Bool
        let useTrueNode: Bool
        let blackMoonCorrectionType: BlackMoonCorrectionType
    }

    private var trigger: RecalcTrigger {
        RecalcTrigger(
            chartId: chartSession.selected?.id, chartVersion: chartSession.selected?.version,
            houseSystem: model.houseSystem, useChiron: model.useChiron, useCeres: model.useCeres,
            useDecanates: model.useDecanates, useTrueNode: model.useTrueNode,
            blackMoonCorrectionType: model.blackMoonCorrectionType
        )
    }

    var body: some View {
        GeometryReader { geometry in
            let isCompact = geometry.size.width < Self.compactWidthThreshold
            Group {
                if chartSession.selected != nil, model.hasChart {
                    if isCompact {
                        VStack(spacing: 0) {
                            headerTitle
                            sectionPicker
                            AdaptiveScrollView {
                                sectionContent
                                    .padding()
                            }
                        }
                    } else {
                        VStack(spacing: 0) {
                            headerTitle
                                .padding(.top)
                            sectionPicker
                                .padding(.top)
                            AdaptiveScrollView {
                                sectionContent
                                    .frame(maxWidth: .infinity, alignment: .topLeading)
                                    .padding()
                            }
                        }
                    }
                } else {
                    Text(t(BlaSchemaKeys.noChart))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding()
                }
            }
            .columnToolbar {
                AnalysisExportButton(analysisKey: RadixAnalysisKeys.btnBlaSchema, part: t(selectedSection.titleKey),
                                     title: "\(t(BlaSchemaKeys.headerTitle)) - \(t(selectedSection.titleKey))",
                                     details: exportDetails, houseSystem: model.houseSystem, basis: .tropicalGeocentric,
                                     isEmpty: !model.hasChart) {
                    sectionContent
                        .groupBoxStyle(ExportGroupBoxStyle(isCompact: false))
                        .frame(width: selectedSection == .dispositors ? AnalysisExportLayout.wideContentWidth
                                                                      : AnalysisExportLayout.contentWidth,
                               alignment: .leading)
                }
                Button { showHelp = true } label: {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel(SharedText.help)
                FactsheetButton(baseName: "bla")
            }
            .sheet(isPresented: $showHelp) {
                NavigationStack {
                    AdaptiveScrollView {
                        Text(t(selectedSection.helpKey))
                            .padding()
                    }
                    .navigationTitle(t(selectedSection.titleKey))
                    #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                    #endif
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(SharedText.ok) { showHelp = false }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
        .task(id: trigger) {
            guard let named = chartSession.selected else {
                model.clear()
                return
            }
            model.recalculate(baseRequest: named.baseRequest, chartName: named.name)
        }
    }

    /// The settings that are switched on, for above the export.
    private var exportDetails: String {
        [
            model.useChiron ? t(BlaSchemaKeys.configUseChiron) : nil,
            model.useCeres ? t(BlaSchemaKeys.configUseCeres) : nil,
            model.useDecanates ? t(BlaSchemaKeys.configUseDecanates) : nil,
            model.useTrueNode ? t(BlaSchemaKeys.configUseTrueNode) : nil,
            "\(t(BlaSchemaKeys.configBlackMoonCorrectionType)): "
                + NSLocalizedString(model.blackMoonCorrectionType.rbKey, comment: "")
        ].compactMap { $0 }.joined(separator: ChartConfigSummary.separator)
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t(BlaSchemaKeys.headerTitle))
                .font(.title2.weight(.semibold))
            ChartNameHeader(model.chartName, showsConfig: true, houseSystem: model.houseSystem, basis: .tropicalGeocentric)
        }
        .padding(.horizontal)
    }

    private var sectionPicker: some View {
        WrappingSegmentedPicker(selection: $selectedSection) {
            ForEach(BlaSchemaSection.allCases) { section in
                Text(t(section.titleKey)).tag(section)
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch selectedSection {
        case .configPositions:
            BlaConfigPositionsView(model: model)
        case .counts:
            BlaCountsView(model: model)
        case .dispositors:
            BlaDispositorsView(model: model)
        case .detailsCycles:
            BlaDetailsCyclesView(model: model)
        case .reinforcements:
            BlaReinforcementsView(model: model)
        case .receptions:
            BlaReceptionsView(model: model)
        }
    }
}
