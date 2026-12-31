// AllHarmonicsView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

struct AllHarmonicsView: View {
    let harmonicNumber: Double
    @Binding var harmonicText: String

    @EnvironmentObject private var chartSession: ChartSession
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    @State private var showHelp      = false

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "RadixAnalysis", bundle: .main, comment: "")
    }

    private var harmonicPositions: [HarmonicPosition] {
        guard let chart = chartSession.selectedChart,
              let config = activeConfigs.first else { return [] }
        let positions = HarmonicsOrchestrator.harmonicPositions(
            chart: chart,
            factorConfig: config.factorConfig,
            harmonic: harmonicNumber
        )
        // Show the factors in the order of the Factors enum (same as EnigmaWin).
        return positions.sorted { $0.factor.standardIndex < $1.factor.standardIndex }
    }

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(t(RadixAnalysisKeys.allHarmonicsTitle))
                    .font(.title2.weight(.semibold))
                ChartNameHeader(showsConfig: true)

                harmonicInput

                if harmonicPositions.isEmpty {
                    Text(t(RadixAnalysisKeys.allHarmonicsNoData))
                        .foregroundStyle(.secondary)
                        .font(.callout)
                } else {
                    HarmonicPositionsTable(positions: harmonicPositions)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .columnToolbar {
            AnalysisExportButton(analysisKey: RadixAnalysisKeys.btnHarmonics, part: t(RadixAnalysisKeys.btnAllHarmonics),
                                 title: t(RadixAnalysisKeys.allHarmonicsTitle),
                                 details: harmonicDetails(harmonicNumber), isEmpty: harmonicPositions.isEmpty) {
                HarmonicPositionsTable(positions: harmonicPositions)
            }
            Button { showHelp = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel(SharedText.help)
            FactsheetButton(baseName: "harmonics")
        }
        .sheet(isPresented: $showHelp) {
            NavigationStack {
                AdaptiveScrollView {
                    Text(t(RadixAnalysisKeys.allHarmonicsHelp))
                        .padding()
                }
                .navigationTitle(SharedText.help)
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

    // MARK: - Input field

    @ViewBuilder
    private var harmonicInput: some View {
        HStack(spacing: 8) {
            Text(t(RadixAnalysisKeys.inputLabel))
                .font(.callout)
            TextField("", text: $harmonicText)
                .textFieldStyle(.roundedBorder)
                #if os(iOS)
                .keyboardType(.decimalPad)
                #endif
                .frame(width: 80)
        }
    }
}

/// Table with the harmonic positions, in the order in which they are given.
struct HarmonicPositionsTable: View {
    let positions: [HarmonicPosition]

    private let glyphW: CGFloat = 28
    private let posW:   CGFloat = 140

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "RadixAnalysis", bundle: .main, comment: "")
    }

    var body: some View {
        GroupBox {
            VStack(spacing: 0) {
                // Header
                HStack(spacing: 4) {
                    Text(t(RadixAnalysisKeys.colFactor))
                        .frame(width: glyphW, alignment: .center)
                    Text(t(RadixAnalysisKeys.colPosition))
                        .frame(width: posW, alignment: .trailing)
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)

                Divider()

                ForEach(Array(positions.enumerated()), id: \.offset) { index, item in
                    positionRow(item, index: index)
                }
            }
        }
    }

    @ViewBuilder
    private func positionRow(_ item: HarmonicPosition, index: Int) -> some View {
        HStack(spacing: 4) {
            Text(GlyphSelector.getGlyphForFactor(item.factor))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(item.factor.localizedName, comment: ""))

            positionText(item.longitude)
                .frame(width: posW, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    // MARK: - Helpers

    @ViewBuilder
    private func positionText(_ longitude: Double) -> some View {
        let (dmsString, sign, success) = PositionInDegreesConversion.DoubleToDmsSign(longitude)
        if success, let sign {
            Text(positionAttributedString(dms: dmsString, sign: sign))
        } else {
            Text(PositionInDegreesConversion.DoubleToDms(longitude))
        }
    }

    private func positionAttributedString(dms: String, sign: Signs) -> AttributedString {
        var dmsAttr = AttributedString(dms + " ")
        dmsAttr.font = .body
        var glyphAttr = AttributedString(GlyphSelector.getGlyphForSign(sign))
        glyphAttr.font = .custom("EnigmaAstrology3", size: 18)
        return dmsAttr + glyphAttr
    }
}

/// The number of the harmonic, for above an export.
func harmonicDetails(_ harmonic: Double) -> String {
    let label = NSLocalizedString(RadixAnalysisKeys.inputLabel, tableName: "RadixAnalysis", bundle: .main, comment: "")
    return "\(label): \(harmonic.formatted(.number.grouping(.never)))"
}
