// SynastryDeclinationComparisonView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

private func t(_ key: String) -> String {
    NSLocalizedString(key, tableName: "Synastry", bundle: .main, comment: "")
}

/// Two parallel tables for a synastry comparison: each table lists, for one person's
/// factors, the parallels and contra-parallels formed to the other person's factors
/// (parallel glyph + orb). Factors and orbs follow the active configuration.
struct SynastryDeclinationComparisonView: View {
    let first: NamedChart
    let second: NamedChart

    @Environment(\.exportCaption) private var exportCaption
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    private let factorW: CGFloat = 68
    private let glyphW: CGFloat = 32
    private let orbW:   CGFloat = 80
    private let minTableWidth: CGFloat = 288
    private let sectionSpacing: CGFloat = 24

    @State private var availableWidth: CGFloat = 0
    @State private var showHelp = false

    private var sideBySide: Bool { availableWidth >= minTableWidth * 2 + sectionSpacing }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            toolbarRow

            if sideBySide {
                HStack(alignment: .top, spacing: sectionSpacing) {
                    parallelSection(ownerName: first.name, isFirst: true, matches: matches)
                        .frame(minWidth: minTableWidth, alignment: .leading)
                    parallelSection(ownerName: second.name, isFirst: false, matches: matches.map { $0.reversed })
                        .frame(minWidth: minTableWidth, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 20) {
                    parallelSection(ownerName: first.name, isFirst: true, matches: matches)
                    Divider()
                    parallelSection(ownerName: second.name, isFirst: false, matches: matches.map { $0.reversed })
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { newWidth in
            availableWidth = newWidth
        }
        .sheet(isPresented: $showHelp) {
            WheelHelpSheet(helpText: t(SynastryKeys.helpDeclinationComparison))
        }
    }

    private var toolbarRow: some View {
        HStack(spacing: 8) {
            exportButton
            helpButton
        }
    }

    private var exportButton: some View {
        Button { exportPDF() } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(SharedText.exportPDF)
    }

    private var helpButton: some View {
        Button { showHelp = true } label: {
            Image(systemName: "questionmark.circle")
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(SharedText.help)
    }

    // MARK: - Section

    @ViewBuilder
    private func parallelSection(ownerName: String, isFirst: Bool, matches: [ParallelRow], scrollable: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(ownerName)
                .font(.title3.weight(.semibold))

            if matches.isEmpty {
                Text(t(SynastryKeys.declinationComparisonNoMatches))
                    .foregroundStyle(.secondary)
                    .font(.callout)
            } else {
                table(isFirst: isFirst, matches: matches.sorted {
                    ($0.ownFactor.standardIndex, $0.otherFactor.standardIndex) < ($1.ownFactor.standardIndex, $1.otherFactor.standardIndex)
                }, scrollable: scrollable)
            }
        }
    }

    // MARK: - Table

    /// GroupBox is deliberately avoided when `scrollable == false`: it collapses to
    /// the wrong (near-zero) height when snapshotted off-screen by ImageRenderer for
    /// PDF export, silently cutting off every row below the header.
    @ViewBuilder
    private func table(isFirst: Bool, matches: [ParallelRow], scrollable: Bool) -> some View {
        if scrollable {
            GroupBox {
                ScrollView(.horizontal, showsIndicators: true) {
                    tableContent(isFirst: isFirst, matches: matches)
                }
            }
        } else {
            tableContent(isFirst: isFirst, matches: matches)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.black.opacity(0.15))
                )
        }
    }

    /// The first column shows the owner's factors: partner 1 in the table of the first chart (`isFirst`),
    /// partner 2 in the table of the second chart.
    @ViewBuilder
    private func tableContent(isFirst: Bool, matches: [ParallelRow]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(t(isFirst ? SynastryKeys.declinationComparisonColPartner1 : SynastryKeys.declinationComparisonColPartner2))
                    .frame(width: factorW, alignment: .center)
                Spacer().frame(width: glyphW)
                Text(t(isFirst ? SynastryKeys.declinationComparisonColPartner2 : SynastryKeys.declinationComparisonColPartner1))
                    .frame(width: factorW, alignment: .center)
                Text(t(SynastryKeys.declinationComparisonColOrb))
                    .frame(width: orbW, alignment: .trailing)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            ForEach(Array(matches.enumerated()), id: \.offset) { index, row in
                rowView(row, index: index)
            }
        }
    }

    @ViewBuilder
    private func rowView(_ row: ParallelRow, index: Int) -> some View {
        HStack(spacing: 8) {
            Text(GlyphSelector.getGlyphForFactor(row.ownFactor))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: factorW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(row.ownFactor.localizedName, comment: ""))

            Text(row.isContraParallel ? "\u{F010}" : "\u{F000}")
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: glyphW, alignment: .center)

            Text(GlyphSelector.getGlyphForFactor(row.otherFactor))
                .font(.custom("EnigmaAstrology3", size: 18))
                .frame(width: factorW, alignment: .center)
                .accessibilityLabel(NSLocalizedString(row.otherFactor.localizedName, comment: ""))

            Text(orbText(row.orb))
                .frame(width: orbW, alignment: .trailing)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.06))
    }

    // MARK: - Data

    private struct ParallelRow {
        let ownFactor: Factors
        let isContraParallel: Bool
        let otherFactor: Factors
        let orb: Double

        var reversed: ParallelRow {
            ParallelRow(ownFactor: otherFactor, isContraParallel: isContraParallel, otherFactor: ownFactor, orb: orb)
        }
    }

    private var matches: [ParallelRow] {
        guard let config = activeConfigs.first else { return [] }
        let found = SynastryDeclinationOrchestrator.calculate(
            chartA: first.chart,
            chartB: second.chart,
            factorConfig: config.factorConfig,
            orbConfig: config.orbConfig
        )
        return found.map {
            ParallelRow(ownFactor: $0.factor1, isContraParallel: $0.isContraParallel, otherFactor: $0.factor2, orb: $0.actualOrb)
        }
    }

    private func orbText(_ orb: Double) -> String {
        let totalMin = Int(abs(orb) * 60)
        return "\(totalMin / 60)°\(String(format: "%02d", totalMin % 60))'"
    }

    // MARK: - PDF export

    /// Fixed width for the exported page. ImageRenderer needs an explicit width to lay out
    /// against off-screen — without it, GroupBox/ForEach content collapses to zero height.
    private let exportWidth: CGFloat = 620

    /// Both tables laid out side by side at natural size, without the on-screen
    /// horizontal scrolling — used only for the rendered PDF page.
    private var exportContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(t(SynastryKeys.resultsTitleDeclinationComparison))
                    .font(.title2.weight(.semibold))
                if let config = exportCaption?.config, !config.isEmpty {
                    Text(config)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(alignment: .top, spacing: sectionSpacing) {
                parallelSection(ownerName: first.name, isFirst: true, matches: matches, scrollable: false)
                parallelSection(ownerName: second.name, isFirst: false, matches: matches.map { $0.reversed }, scrollable: false)
            }
        }
        .padding(24)
        .frame(width: exportWidth, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.white)
    }

    private func exportPDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [.pdf]
        panel.nameFieldStringValue = AnalysisExportName.baseName(analysis: t(SynastryKeys.title), part: t(SynastryKeys.resultsTitleDeclinationComparison)) + ".pdf"
        panel.canCreateDirectories = true

        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window) { response in
                guard response == .OK, let url = panel.url else { return }
                writePDF(to: url)
            }
        } else {
            panel.begin { response in
                guard response == .OK, let url = panel.url else { return }
                writePDF(to: url)
            }
        }
    }

    private func writePDF(to url: URL) {
        let renderer = ImageRenderer(content: exportContent)
        renderer.render { size, renderContext in
            var mediaBox = CGRect(origin: .zero, size: size)
            guard let consumer = CGDataConsumer(url: url as CFURL),
                  let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)
            else { return }
            pdfContext.beginPDFPage(nil)
            renderContext(pdfContext)
            pdfContext.endPDFPage()
            pdfContext.closePDF()
        }
    }
}
