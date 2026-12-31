// PositionsScreen.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026
import SwiftUI
import SwiftData

struct PositionsScreen: View {
    @EnvironmentObject private var chartSession: ChartSession

    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    private var calcConfig: CalculationConfig {
        activeConfigs.first?.calculationConfig ?? CalculationConfig()
    }

    /// Factors selected (isUsed) in the active configuration. The positions list shows every
    /// selected factor, regardless of whether it is drawn in the chart wheel.
    private var usedFactors: Set<Factors> {
        let settings = activeConfigs.first?.factorConfig.factorSettings ?? FactorConfig.defaultSettings
        return Set(settings.filter { $0.isUsed }.map { $0.factor })
    }

    @Environment(\.horizontalSizeClass) private var hSizeClass

    @State private var selectedSystem: CoordinateSystems = .ecliptical
    @State private var showHelp = false

    /// The compact layout (one coordinate system at a time) is only used on small screens (iPhone).
    /// Elsewhere all columns are shown; when the column is too narrow the table scrolls horizontally.
    private var isCompact: Bool { hSizeClass == .compact }

    private func positionRows(for chart: FullChart) -> [PositionRow] {
        PositionRow.rows(for: chart, usedFactors: usedFactors, config: calcConfig)
    }

    // Full column widths (iPad / regular size class)
    private let planetColumnWidths: [CGFloat] = [50, 120, 40, 120, 140, 120, 120, 120, 120]
    private let cuspColumnWidths: [CGFloat] = [70, 120, 140, 120, 120, 120]

    // Compact column widths (iPhone / compact size class)
    private let compactGlyphWidth: CGFloat = 44
    private let compactSpeedWidth: CGFloat = 36
    private let compactLengthWidth: CGFloat = 140
    private let compactLatitudeWidth: CGFloat = 100
    private let compactRAWidth: CGFloat = 110
    private let compactDeclWidth: CGFloat = 95
    private let compactDistWidth: CGFloat = 95
    private let compactAzimuthWidth: CGFloat = 100
    private let compactAltitudeWidth: CGFloat = 100
    private let compactCuspNumWidth: CGFloat = 44

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "RadixPositions", bundle: .main, comment: "")
    }

    /// A missing value is shown as "-".
    private func dms(_ number: Double?) -> String {
        number.map { PositionInDegreesConversion.DoubleToDms($0) } ?? "-"
    }

    /// A missing value is shown as "-".
    private func decimal(_ number: Double?) -> String {
        number.map { DecimalFormat.fixed($0, 6) } ?? "-"
    }

    @ViewBuilder
    private func porphyryFallbackWarning(for chart: FullChart) -> some View {
        if chart.HousePositions.porphyryFallback {
            Label(t(PositionsKeys.porphyryFallback), systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func glyphCell(_ factor: Factors, width: CGFloat) -> some View {
        Text(GlyphSelector.getGlyphForFactor(factor))
            .font(.custom("EnigmaAstrology3", size: 18))
            .frame(width: width, alignment: .leading)
            .accessibilityLabel(NSLocalizedString(factor.localizedName, comment: ""))
    }

    private func lengthAttributedString(dmsString: String, sign: Signs) -> AttributedString {
        var dmsAttr = AttributedString(dmsString + " ")
        dmsAttr.font = .body
        var glyphAttr = AttributedString(GlyphSelector.getGlyphForSign(sign))
        glyphAttr.font = .custom("EnigmaAstrology3", size: 18)
        return dmsAttr + glyphAttr
    }

    @ViewBuilder
    private func lengthCell(_ value: Double, width: CGFloat) -> some View {
        let (dmsString, sign, success) = PositionInDegreesConversion.DoubleToDmsSign(value)
        if success, let sign {
            Text(lengthAttributedString(dmsString: dmsString, sign: sign))
                .frame(width: width, alignment: .trailing)
        } else {
            tableCell(dms(value), width: width, alignment: .trailing)
        }
    }

    @ViewBuilder
    private func tableCell(_ text: String, width: CGFloat, alignment: Alignment, bold: Bool = false) -> some View {
        Text(text)
            .font(bold ? .body.weight(.semibold) : .body)
            .frame(width: width, alignment: alignment)
    }

    // MARK: - Full tables (iPad / regular size class)

    @ViewBuilder
    private func planetsTable(for chart: FullChart) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    tableCell("", width: planetColumnWidths[0], alignment: .leading, bold: true)
                    tableCell(t(PositionsKeys.length), width: planetColumnWidths[1], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.speed), width: planetColumnWidths[2], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.latitude), width: planetColumnWidths[3], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.rightAscension), width: planetColumnWidths[4], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.declination), width: planetColumnWidths[5], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.distance), width: planetColumnWidths[6], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.azimuth), width: planetColumnWidths[7], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.altitude), width: planetColumnWidths[8], alignment: .trailing, bold: true)
                }
                .padding(.vertical, 6)

                Divider()

                let planetRows = positionRows(for: chart)

                ForEach(planetRows.indices, id: \.self) { index in
                    let row = planetRows[index]
                    HStack(spacing: 12) {
                        glyphCell(row.factor, width: planetColumnWidths[0])
                        lengthCell(row.longitude, width: planetColumnWidths[1])
                        tableCell(row.speedText, width: planetColumnWidths[2], alignment: .trailing)
                        tableCell(dms(row.latitude), width: planetColumnWidths[3], alignment: .trailing)
                        tableCell(dms(row.rightAscension), width: planetColumnWidths[4], alignment: .trailing)
                        tableCell(dms(row.declination), width: planetColumnWidths[5], alignment: .trailing)
                        tableCell(decimal(row.distance), width: planetColumnWidths[6], alignment: .trailing)
                        tableCell(dms(row.azimuth), width: planetColumnWidths[7], alignment: .trailing)
                        tableCell(dms(row.altitude), width: planetColumnWidths[8], alignment: .trailing)
                    }
                    .padding(.vertical, 6)
                    .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
                }
            }
            .textSelection(.enabled)
        }
    }

    /// Rows of the cusps table: the house cusps, numbered from 1. Without cusps (house system
    /// 'No houses') only the ascendant and MC.
    private func cuspRows(for chart: FullChart) -> [(label: String, cusp: FullCuspPosition)] {
        let houses = chart.HousePositions
        guard !houses.cusps.isEmpty else {
            return [(t(PositionsKeys.cuspAscendant), houses.ascendant), (t(PositionsKeys.cuspMc), houses.midheaven)]
        }
        return houses.cusps.enumerated().map { (String($0.offset + 1), $0.element) }
    }

    @ViewBuilder
    private func cuspsTable(for chart: FullChart) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    tableCell(t(PositionsKeys.cusp), width: cuspColumnWidths[0], alignment: .leading, bold: true)
                    tableCell(t(PositionsKeys.length), width: cuspColumnWidths[1], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.rightAscension), width: cuspColumnWidths[2], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.declination), width: cuspColumnWidths[3], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.azimuth), width: cuspColumnWidths[4], alignment: .trailing, bold: true)
                    tableCell(t(PositionsKeys.altitude), width: cuspColumnWidths[5], alignment: .trailing, bold: true)
                }
                .padding(.vertical, 6)

                Divider()

                ForEach(Array(cuspRows(for: chart).enumerated()), id: \.offset) { index, row in
                    let cusp = row.cusp
                    HStack(spacing: 12) {
                        tableCell(row.label, width: cuspColumnWidths[0], alignment: .leading)
                        lengthCell(cusp.longitude, width: cuspColumnWidths[1])
                        tableCell(dms(cusp.rightAscension), width: cuspColumnWidths[2], alignment: .trailing)
                        tableCell(dms(cusp.declination), width: cuspColumnWidths[3], alignment: .trailing)
                        tableCell(dms(cusp.horizontal.azimuth), width: cuspColumnWidths[4], alignment: .trailing)
                        tableCell(dms(cusp.horizontal.altitude), width: cuspColumnWidths[5], alignment: .trailing)
                    }
                    .padding(.vertical, 6)
                    .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
                }
            }
            .textSelection(.enabled)
        }
    }

    // MARK: - Compact tables (iPhone / compact size class)

    @ViewBuilder
    private func compactPlanetsHeader() -> some View {
        HStack(spacing: 12) {
            tableCell("", width: compactGlyphWidth, alignment: .leading, bold: true)
            if selectedSystem == .ecliptical {
                tableCell(t(PositionsKeys.length), width: compactLengthWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.speed), width: compactSpeedWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.declination), width: compactLatitudeWidth, alignment: .trailing, bold: true)
            } else if selectedSystem == .equatorial {
                tableCell(t(PositionsKeys.ra), width: compactRAWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.decl), width: compactDeclWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.dist), width: compactDistWidth, alignment: .trailing, bold: true)
            } else {
                tableCell(t(PositionsKeys.azimuth), width: compactAzimuthWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.altitude), width: compactAltitudeWidth, alignment: .trailing, bold: true)
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func compactPlanetRow(_ row: PositionRow, index: Int) -> some View {
        HStack(spacing: 12) {
            glyphCell(row.factor, width: compactGlyphWidth)
            if selectedSystem == .ecliptical {
                lengthCell(row.longitude, width: compactLengthWidth)
                tableCell(row.speedText, width: compactSpeedWidth, alignment: .trailing)
                tableCell(dms(row.declination), width: compactLatitudeWidth, alignment: .trailing)
            } else if selectedSystem == .equatorial {
                tableCell(dms(row.rightAscension), width: compactRAWidth, alignment: .trailing)
                tableCell(dms(row.declination), width: compactDeclWidth, alignment: .trailing)
                tableCell(decimal(row.distance), width: compactDistWidth, alignment: .trailing)
            } else {
                tableCell(dms(row.azimuth), width: compactAzimuthWidth, alignment: .trailing)
                tableCell(dms(row.altitude), width: compactAltitudeWidth, alignment: .trailing)
            }
        }
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    @ViewBuilder
    private func planetsTableCompact(for chart: FullChart) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                compactPlanetsHeader()
                Divider()

                let planetRows = positionRows(for: chart)

                ForEach(planetRows.indices, id: \.self) { index in
                    compactPlanetRow(planetRows[index], index: index)
                }
            }
            .textSelection(.enabled)
        }
    }

    @ViewBuilder
    private func compactCuspsHeader() -> some View {
        HStack(spacing: 12) {
            tableCell(t(PositionsKeys.cuspNumber), width: compactCuspNumWidth, alignment: .leading, bold: true)
            if selectedSystem == .ecliptical {
                tableCell(t(PositionsKeys.length), width: compactLengthWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.declination), width: compactDeclWidth, alignment: .trailing, bold: true)
            } else if selectedSystem == .equatorial {
                tableCell(t(PositionsKeys.ra), width: compactRAWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.decl), width: compactDeclWidth, alignment: .trailing, bold: true)
            } else {
                tableCell(t(PositionsKeys.azimuth), width: compactAzimuthWidth, alignment: .trailing, bold: true)
                tableCell(t(PositionsKeys.altitude), width: compactAltitudeWidth, alignment: .trailing, bold: true)
            }
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private func compactCuspRow(index: Int, label: String, cusp: FullCuspPosition) -> some View {
        HStack(spacing: 12) {
            tableCell(label, width: compactCuspNumWidth, alignment: .leading)
            if selectedSystem == .ecliptical {
                lengthCell(cusp.longitude, width: compactLengthWidth)
                tableCell(dms(cusp.declination), width: compactDeclWidth, alignment: .trailing)
            } else if selectedSystem == .equatorial {
                tableCell(dms(cusp.rightAscension), width: compactRAWidth, alignment: .trailing)
                tableCell(dms(cusp.declination), width: compactDeclWidth, alignment: .trailing)
            } else {
                tableCell(dms(cusp.horizontal.azimuth), width: compactAzimuthWidth, alignment: .trailing)
                tableCell(dms(cusp.horizontal.altitude), width: compactAltitudeWidth, alignment: .trailing)
            }
        }
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    @ViewBuilder
    private func cuspsTableCompact(for chart: FullChart) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 0) {
                compactCuspsHeader()
                Divider()

                ForEach(Array(cuspRows(for: chart).enumerated()), id: \.offset) { index, row in
                    compactCuspRow(index: index, label: row.label, cusp: row.cusp)
                }
            }
            .textSelection(.enabled)
        }
    }

    // MARK: - PDF export

    private func exportPDF() {
        guard let chart = chartSession.selectedChart else { return }
        let caption = ExportCaption(
            name:   chartSession.selected?.name ?? "",
            config: chartSession.selected.map { ChartConfigSummary.text(for: $0.baseRequest.calculationConfig) } ?? "")
        guard let data = PositionsPDFExporter.makePDF(
            title:   t(PositionsKeys.title),
            caption: caption,
            tables:  [planetsPDFTable(for: chart), cuspsPDFTable(for: chart)]) else { return }
        PositionsPDFExporter.save(data, filename: AnalysisExportName.baseName(analysis: t(PositionsKeys.title)) + ".pdf")
    }

    private func planetsPDFTable(for chart: FullChart) -> PositionsPDFExporter.Table {
        PositionsPDFExporter.Table(
            columns: [
                ("", 30), (t(PositionsKeys.length), 100), (t(PositionsKeys.speed), 35), (t(PositionsKeys.latitude), 95),
                (t(PositionsKeys.rightAscension), 110), (t(PositionsKeys.declination), 95), (t(PositionsKeys.distance), 90),
                (t(PositionsKeys.azimuth), 95), (t(PositionsKeys.altitude), 95)
            ],
            rows: positionRows(for: chart).map { row in
                [
                    .init(glyph: GlyphSelector.getGlyphForFactor(row.factor)), lengthPDFCell(row.longitude), .init(text: row.speedText),
                    .init(text: dms(row.latitude)), .init(text: dms(row.rightAscension)), .init(text: dms(row.declination)),
                    .init(text: decimal(row.distance)), .init(text: dms(row.azimuth)), .init(text: dms(row.altitude))
                ]
            })
    }

    private func cuspsPDFTable(for chart: FullChart) -> PositionsPDFExporter.Table {
        PositionsPDFExporter.Table(
            columns: [
                (t(PositionsKeys.cusp), 50), (t(PositionsKeys.length), 100), (t(PositionsKeys.rightAscension), 110),
                (t(PositionsKeys.declination), 95), (t(PositionsKeys.azimuth), 95), (t(PositionsKeys.altitude), 95)
            ],
            rows: cuspRows(for: chart).map { label, cusp in
                [
                    .init(text: label), lengthPDFCell(cusp.longitude), .init(text: dms(cusp.rightAscension)),
                    .init(text: dms(cusp.declination)), .init(text: dms(cusp.horizontal.azimuth)), .init(text: dms(cusp.horizontal.altitude))
                ]
            },
            warning: chart.HousePositions.porphyryFallback ? t(PositionsKeys.porphyryFallback) : "")
    }

    private func lengthPDFCell(_ longitude: Double) -> PositionsPDFExporter.Cell {
        let (dmsString, sign, success) = PositionInDegreesConversion.DoubleToDmsSign(longitude)
        guard success, let sign else { return .init(text: dms(longitude)) }
        return .init(text: dmsString, glyph: GlyphSelector.getGlyphForSign(sign))
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(t(PositionsKeys.title))
                    .font(.title2.weight(.semibold))
                ChartNameHeader(showsConfig: true)
            }
            .padding([.horizontal, .top])

            if let chart = chartSession.selectedChart {
                if isCompact {
                    VStack(spacing: 0) {
                        Picker("", selection: $selectedSystem) {
                            ForEach(CoordinateSystems.allCases, id: \.self) { system in
                                Text(LocalizedStringKey(system.rbKey))
                                    .tag(system)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding()

                        AdaptiveScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                planetsTableCompact(for: chart)
                                porphyryFallbackWarning(for: chart)
                                cuspsTableCompact(for: chart)
                            }
                            .padding()
                        }
                    }
                } else {
                    ScrollView([.horizontal, .vertical]) {
                        VStack(alignment: .leading, spacing: 12) {
                            planetsTable(for: chart)
                            porphyryFallbackWarning(for: chart)
                                .frame(width: cuspColumnWidths.reduce(0, +), alignment: .leading)
                            cuspsTable(for: chart)
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding()
                    }
                }
            } else {
                Text(t(PositionsKeys.empty))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding()
            }
        }
        .columnToolbar {
            Button { exportPDF() } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .disabled(chartSession.selectedChart == nil)
            .help(t(PositionsKeys.exportPDF))
            .accessibilityLabel(t(PositionsKeys.exportPDF))
            Button {
                showHelp = true
            } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel(SharedText.help)
        }
        .sheet(isPresented: $showHelp) {
            NavigationStack {
                AdaptiveScrollView {
                    Text(t(PositionsKeys.help))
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
}
