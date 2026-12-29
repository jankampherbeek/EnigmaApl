// SecondaryResults.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

private func t(_ key: String) -> String {
    NSLocalizedString(key, tableName: "Secondary", bundle: .main, comment: "")
}

// MARK: - Tab enum

private enum SecondaryResultTab: String, CaseIterable {
    case positions, matches, midpoints, dualWheel
}

// MARK: - Main view

struct SecondaryResults: View {
    @EnvironmentObject private var secondaryModel: SecondaryModel
    @EnvironmentObject private var chartSession: ChartSession
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    /// Drawing type for chart wheels, from the active configuration.
    private var drawingType: DrawingType {
        activeConfigs.first?.displayConfig.drawingType ?? .signBased
    }

    @State private var selectedTab:  SecondaryResultTab = .positions
    @State private var blackWhite:   Bool = false
    @State private var hideAspects:  Bool = false
    @State private var showExport:   Bool = false
    @State private var showHelp:     Bool = false

    // Column widths – positions tab
    private let glyphWidth: CGFloat       = 32
    private let longitudeWidth: CGFloat   = 120
    private let declinationWidth: CGFloat = 100

    // Column widths – matches tab
    private let glyphW:  CGFloat = 36
    private let orbW:    CGFloat = 70
    private let exactW:  CGFloat = 100

    var body: some View {
        AdaptiveScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(t(SecondaryKeys.resultsTitle))
                    .font(.title2.weight(.semibold))
                ChartNameHeader(showsConfig: true)

                if secondaryModel.results.isEmpty {
                    Text(t(SecondaryKeys.noResults))
                        .foregroundStyle(.secondary)
                        .font(.callout)
                } else {
                    WrappingSegmentedPicker(selection: $selectedTab) {
                        Text(t(SecondaryKeys.tabPositions)).tag(SecondaryResultTab.positions)
                        Text(t(SecondaryKeys.tabMatches)).tag(SecondaryResultTab.matches)
                        Text(t(SecondaryKeys.tabMidpoints)).tag(SecondaryResultTab.midpoints)
                        Text(t(SecondaryKeys.tabDualWheel)).tag(SecondaryResultTab.dualWheel)
                    }

                    tabContent
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(t(SecondaryKeys.resultsTitle))
        .columnToolbar {
            Button { showHelp = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel("Help")
            FactsheetButton(baseName: "secondary")
        }
        .sheet(isPresented: $showHelp) {
            WheelHelpSheet(helpText: t(SecondaryKeys.helpResults))
        }
        .sheet(isPresented: $showExport) {
            if let chart = chartSession.selectedChart,
               let config = activeConfigs.first {
                WheelExportSheet(
                    wheelView: DualWheelCanvas(
                        radixData:    ChartWheelPlotDataBuilder.build(from: chart, config: config, drawingType: drawingType),
                        transitItems: resolvedSecondaryItems(ascLong: chart.HousePositions.ascendant.longitude),
                        theme:        blackWhite ? .blackWhite : .color,
                        showAspects:  !hideAspects,
                        drawingType:  drawingType,
                        ringCuspLongitudes: secondaryCuspLongitudes
                    )
                )
            }
        }
    }

    // MARK: - Tab routing

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .positions:
            positionsTable
                .frame(maxWidth: 500, alignment: .leading)
        case .matches:
            matchesTable
                .frame(maxWidth: 700, alignment: .leading)
        case .midpoints:
            ProgressiveMidpointsTab(
                progressivePositions: secondaryModel.results,
                radixSectionTitle: t(SecondaryKeys.midpointsRadixHeader),
                progressiveSectionTitle: t(SecondaryKeys.midpointsSecondaryHeader),
                noMatchesText: t(SecondaryKeys.midpointsNoMatches)
            )
        case .dualWheel:
            VStack(alignment: .leading, spacing: 8) {
                dualWheelControls
                dualWheelView
            }
        }
    }

    // MARK: - Positions tab

    private var positionsTable: some View {
        GroupBox {
            VStack(spacing: 0) {
                positionsHeader
                Divider()
                ForEach(Array(sortedResults.enumerated()), id: \.element.factor.rawValue) { index, item in
                    positionRow(label: GlyphSelector.getGlyphForFactor(item.factor), isGlyph: true,
                                position: item.position, index: index)
                }
                if let cusps = secondaryModel.cuspPositions {
                    cuspRows(cusps)
                }
            }
        }
    }

    /// Progressed Ascendant, MC and house cusps, below the factors.
    @ViewBuilder
    private func cuspRows(_ cusps: SecondaryCuspPositions) -> some View {
        Divider()
        Text("\(t(SecondaryKeys.cuspsHeader)) – \(NSLocalizedString(cusps.method.rbKey, comment: ""))")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        positionRow(label: GlyphSelector.getGlyphForFactor(.ascendant), isGlyph: true,
                    position: cusps.ascendant, index: 0)
        positionRow(label: GlyphSelector.getGlyphForFactor(.mc), isGlyph: true,
                    position: cusps.mc, index: 1)
        ForEach(Array(cusps.cusps.enumerated()), id: \.offset) { index, position in
            positionRow(label: String(index + 1), isGlyph: false, position: position, index: index + 2)
        }
    }

    private var positionsHeader: some View {
        HStack(spacing: 12) {
            Spacer().frame(width: glyphWidth)
            Text(t(SecondaryKeys.columnLongitude))
                .frame(width: longitudeWidth, alignment: .trailing)
            Text(t(SecondaryKeys.columnDeclination))
                .frame(width: declinationWidth, alignment: .trailing)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    /// - Parameters:
    ///   - label: glyph of the factor, or the number of a house cusp.
    ///   - isGlyph: true if `label` is a glyph (shown in the astrological font).
    private func positionRow(label: String, isGlyph: Bool, position: ProgressivePosition, index: Int) -> some View {
        let (dmsString, sign, valid) = PositionInDegreesConversion.DoubleToDmsSign(position.longitude)
        return HStack(spacing: 12) {
            Text(label)
                .font(isGlyph ? .custom("EnigmaAstrology3", size: 18) : .body.weight(.semibold))
                .frame(width: glyphWidth, alignment: .center)

            HStack(spacing: 4) {
                if valid, let sign {
                    Text(dmsString)
                    Text(GlyphSelector.getGlyphForSign(sign))
                        .font(.custom("EnigmaAstrology3", size: 14))
                } else {
                    Text(DecimalFormat.fixed(position.longitude, 4) + "°")
                }
            }
            .frame(width: longitudeWidth, alignment: .trailing)

            Text(PositionInDegreesConversion.DoubleToDms(position.declination))
                .frame(width: declinationWidth, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    // MARK: - Matches tab

    @ViewBuilder
    private var matchesTable: some View {
        if matchRows.isEmpty {
            Text(t(SecondaryKeys.matchesNoMatches))
                .foregroundStyle(.secondary)
                .font(.callout)
        } else {
            GroupBox {
                ScrollView(.horizontal, showsIndicators: true) {
                    VStack(spacing: 0) {
                        matchesHeader
                        Divider()
                        ForEach(Array(matchRows.enumerated()), id: \.offset) { index, row in
                            matchRow(row, index: index)
                        }
                    }
                }
            }
        }
    }

    private var matchesHeader: some View {
        HStack(spacing: 8) {
            Spacer().frame(width: glyphW)
            Spacer().frame(width: glyphW)
            Spacer().frame(width: glyphW)
            Text(t(SecondaryKeys.matchesColOrb))
                .frame(width: orbW, alignment: .trailing)
            Text(t(SecondaryKeys.matchesColExactness))
                .frame(width: exactW, alignment: .trailing)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    private func matchRow(_ row: AspectMatchRow, index: Int) -> some View {
        HStack(spacing: 8) {
            Text(row.progressedGlyph)
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
            Text(row.aspectGlyph)
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
            Text(row.radixGlyph)
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)
            Text(row.orbText)
                .frame(width: orbW, alignment: .trailing)
                .foregroundStyle(.secondary)
            Text("\(row.exactness)%")
                .frame(width: exactW, alignment: .trailing)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    // MARK: - Dual Wheel tab

    private var dualWheelControls: some View {
        FlowLayout(spacing: 8) {
            Button { blackWhite.toggle() } label: {
                Image(systemName: blackWhite ? "paintpalette" : "circle.lefthalf.filled")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(blackWhite ? "Switch to color" : "Switch to black and white")

            Button { hideAspects.toggle() } label: {
                Image(systemName: "angle")
                    .foregroundStyle(hideAspects ? .secondary : .primary)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(hideAspects ? "Show aspects" : "Hide aspects")

            Button { showExport = true } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Export")
        }
    }

    @ViewBuilder
    private var dualWheelView: some View {
        if let chart = chartSession.selectedChart,
           let config = activeConfigs.first {
            DualWheelCanvas(
                radixData:    ChartWheelPlotDataBuilder.build(from: chart, config: config, drawingType: drawingType),
                transitItems: resolvedSecondaryItems(ascLong: chart.HousePositions.ascendant.longitude),
                theme:        blackWhite ? .blackWhite : .color,
                showAspects:  !hideAspects,
                drawingType:  drawingType,
                ringCuspLongitudes: secondaryCuspLongitudes
            )
        }
    }

    // MARK: - Helpers

    private struct FactorResult {
        let factor: Factors
        let position: ProgressivePosition
    }

    /// Progressed house cusps (index 0 = cusp 1), shown in the ring of the dual wheel.
    private var secondaryCuspLongitudes: [Double] {
        secondaryModel.cuspPositions?.cusps.map { $0.longitude } ?? []
    }

    private var sortedResults: [FactorResult] {
        secondaryModel.results
            .map { FactorResult(factor: $0.key, position: $0.value) }
            .sorted { $0.factor.standardIndex < $1.factor.standardIndex }
    }

    private var foundMatches: [FoundAspect] {
        guard let chart = chartSession.selectedChart,
              let config = activeConfigs.first else { return [] }
        return TransitAspectsOrchestrator.calculate(
            transitPositions: secondaryModel.aspectPositions,
            radixChart:       chart,
            factorConfig:     config.factorConfig,
            aspectConfig:     config.aspectConfig,
            baseOrb:          config.progressionsConfig.secondaryDirections.orb
        )
    }

    private var foundParallels: [FoundParallel] {
        guard let chart = chartSession.selectedChart,
              let config = activeConfigs.first else { return [] }
        return TransitParallelsOrchestrator.calculate(
            transitPositions: secondaryModel.aspectPositions,
            radixChart:       chart,
            factorConfig:     config.factorConfig,
            parallelOrb:      config.orbConfig.parallelOrb
        )
    }

    private var matchRows: [AspectMatchRow] {
        var rows: [(orb: Double, row: AspectMatchRow)] = []

        for found in foundMatches {
            let exactness = found.maxOrb > 0
                ? max(0, min(100, Int((1.0 - found.orb / found.maxOrb) * 100)))
                : 100
            let totalMin = Int(abs(found.orb) * 60)
            let orbText  = "\(totalMin / 60)°\(String(format: "%02d", totalMin % 60))'"
            rows.append((found.orb, AspectMatchRow(
                progressedGlyph: GlyphSelector.getGlyphForFactor(found.factor1),
                aspectGlyph:     GlyphSelector.getGlyphForAspect(found.aspect),
                radixGlyph:      GlyphSelector.getGlyphForFactor(found.factor2),
                orbText:         orbText,
                exactness:       exactness
            )))
        }

        for found in foundParallels {
            let exactness = found.maxOrb > 0
                ? max(0, min(100, Int((1.0 - found.orb / found.maxOrb) * 100)))
                : 100
            let totalMin = Int(abs(found.orb) * 60)
            let orbText  = "\(totalMin / 60)°\(String(format: "%02d", totalMin % 60))'"
            rows.append((found.orb, AspectMatchRow(
                progressedGlyph: GlyphSelector.getGlyphForFactor(found.factor1),
                aspectGlyph:     found.isContraParallel ? "\u{F010}" : "\u{F000}",
                radixGlyph:      GlyphSelector.getGlyphForFactor(found.factor2),
                orbText:         orbText,
                exactness:       exactness
            )))
        }

        return rows.sorted { $0.orb < $1.orb }.map { $0.row }
    }

    private func resolvedSecondaryItems(ascLong: Double) -> [WheelPlotItem] {
        let items: [WheelPlotItem] = secondaryModel.aspectPositions.filter { FactorDisplaySelector.shouldDraw($0.key) }.map { factor, position in
            let mundane = WheelGeometry.mundaneAngle(
                longitude: position.longitude,
                ascendantLongitude: ascLong
            )
            return WheelPlotItem(
                factor:            factor,
                glyph:             GlyphSelector.getGlyphForFactor(factor),
                eclipticLongitude: position.longitude,
                mundaneAngle:      mundane,
                plotAngle:         mundane,
                positionText:      cuspPositionText(longitude: position.longitude),
                speedType:         .direct
            )
        }
        return GlyphOverlapResolver.resolve(items)
    }
}

// MARK: - Row model

private struct AspectMatchRow {
    let progressedGlyph: String
    let aspectGlyph:     String
    let radixGlyph:      String
    let orbText:         String
    let exactness:       Int
}
