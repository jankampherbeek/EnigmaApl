// OccupiedMidpointsView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

struct OccupiedMidpointsView: View {
    let dialType: MidpointDialType

    @EnvironmentObject private var chartSession: ChartSession
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    @State private var showHelp = false

    // Column widths
    private let glyphW:   CGFloat = 28
    private let posW:     CGFloat = 140
    private let orbW:     CGFloat = 90
    private let exactW:   CGFloat = 100

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Midpoints", bundle: .main, comment: "")
    }

    private var matches: [MidpointMatch] {
        guard let chart = chartSession.selectedChart,
              let config = activeConfigs.first else { return [] }
        return MidpointsOrchestrator.matches(
            chart: chart,
            factorConfig: config.factorConfig,
            orbConfig: config.orbConfig,
            dialType: dialType
        )
    }

    private var dialText: String {
        switch dialType {
        case .dial360: return t(MidpointsKeys.dial360)
        case .dial90:  return t(MidpointsKeys.dial90)
        case .dial45:  return t(MidpointsKeys.dial45)
        }
    }

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(t(MidpointsKeys.occupiedTitle))
                    .font(.title2.weight(.semibold))
                ChartNameHeader(showsConfig: true)

                if matches.isEmpty {
                    Text(t(MidpointsKeys.occupiedNoMidpoints))
                        .foregroundStyle(.secondary)
                        .font(.callout)
                } else {
                    MidpointTreeCanvas(matches: matches)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)

                    Divider()

                    matchesTable
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .columnToolbar {
            AnalysisExportButton(analysisKey: RadixAnalysisKeys.btnMidpoints, part: t(MidpointsKeys.btnOccupiedMidpoints),
                                 title: t(MidpointsKeys.occupiedTitle), details: dialText, isEmpty: matches.isEmpty) {
                MidpointTreeCanvas(matches: matches)
                    .frame(width: AnalysisExportLayout.contentWidth, alignment: .leading)
                matchesTable
            }
            Button { showHelp = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel(SharedText.help)
            FactsheetButton(baseName: "midpoints")
        }
        .sheet(isPresented: $showHelp) {
            NavigationStack {
                AdaptiveScrollView {
                    Text(t(MidpointsKeys.occupiedHelp))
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

    // MARK: - Table

    @ViewBuilder
    private var matchesTable: some View {
        GroupBox {
            TableScrollView {
                VStack(spacing: 0) {
                    // Header
                    HStack(spacing: 8) {
                        Text(t(MidpointsKeys.colFactor1))
                            .frame(width: glyphW, alignment: .center)
                        Text(t(MidpointsKeys.colFactor2))
                            .frame(width: glyphW, alignment: .center)
                        Text(t(MidpointsKeys.colMidpoint))
                            .frame(width: posW, alignment: .trailing)
                        Text(t(MidpointsKeys.colPlanet))
                            .frame(width: glyphW, alignment: .center)
                        Text(t(MidpointsKeys.colOrb))
                            .frame(width: orbW, alignment: .trailing)
                        Text(t(MidpointsKeys.colExactness))
                            .frame(width: exactW, alignment: .trailing)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)

                    Divider()

                    ForEach(Array(matches.enumerated()), id: \.offset) { index, match in
                        matchRow(match, index: index)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func matchRow(_ match: MidpointMatch, index: Int) -> some View {
        HStack(spacing: 8) {
            Text(GlyphSelector.getGlyphForFactor(match.factor1))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(match.factor1.localizedName, comment: ""))

            Text(GlyphSelector.getGlyphForFactor(match.factor2))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(match.factor2.localizedName, comment: ""))

            positionText(match.midpointPosition)
                .frame(width: posW, alignment: .trailing)

            Text(GlyphSelector.getGlyphForFactor(match.matchingFactor))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(match.matchingFactor.localizedName, comment: ""))

            Text(orbText(match.actualOrb))
                .frame(width: orbW, alignment: .trailing)
                .foregroundStyle(.secondary)

            Text("\(exactness(match))%")
                .frame(width: exactW, alignment: .trailing)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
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

    private func orbText(_ orb: Double) -> String {
        let totalSec = Int(abs(orb) * 3600)
        let deg = totalSec / 3600
        let min = (totalSec % 3600) / 60
        let sec = totalSec % 60
        return "\(deg)°\(String(format: "%02d", min))'\(String(format: "%02d", sec))\""
    }

    private func exactness(_ match: MidpointMatch) -> Int {
        guard match.maxOrb > 0 else { return 100 }
        return max(0, min(100, Int((1.0 - match.actualOrb / match.maxOrb) * 100)))
    }
}
