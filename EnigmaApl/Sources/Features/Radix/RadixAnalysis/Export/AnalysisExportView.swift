// AnalysisExportView.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

extension EnvironmentValues {
    /// True while a view is drawn for an export. Views then leave out scroll views and controls, as these are not drawn
    /// in an export.
    @Entry var isExporting: Bool = false
}

/// Fixed measures for the figures in an export.
enum AnalysisExportLayout {
    static let contentWidth: CGFloat = 700
    /// For charts with a legend that does not fit in the usual width.
    static let wideContentWidth: CGFloat = 1000
    static let margin: CGFloat = 24
    /// Space between figures and tables. Larger than the space within them, so pages of a PDF end between them.
    static let blockSpacing: CGFloat = 28
}

/// The content of an exported analysis: title, name of the horoscope and calculation settings, with the figures and
/// tables below it. Always in light colors on a white background.
struct AnalysisExportView<Content: View>: View {
    let title: String
    let caption: ExportCaption
    /// Settings made in the screen itself, such as the number of the harmonic.
    let details: String?
    let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title2.weight(.semibold))
                if !caption.name.isEmpty {
                    Text(caption.name)
                        .font(.title3)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                if !caption.config.isEmpty {
                    Text(caption.config)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let details, !details.isEmpty {
                    Text(details)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: AnalysisExportLayout.contentWidth, alignment: .leading)

            content
        }
        .fixedSize()
        .padding(AnalysisExportLayout.margin)
        .background(Color.white)
        .foregroundStyle(.black)
        .groupBoxStyle(ExportGroupBoxStyle())
        .environment(\.isExporting, true)
        .environment(\.colorScheme, .light)
    }
}

/// The standard group box is not drawn in an export.
struct ExportGroupBoxStyle: GroupBoxStyle {
    /// False if the content, such as a chart, has to fill the available width.
    var isCompact = true

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            configuration.label
            configuration.content
        }
        .fixedSize(horizontal: isCompact, vertical: false)
        .padding(8)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(white: 0.8), lineWidth: 1))
    }
}

/// A heading with the grid or table that belongs to it. In an export they are close together, so a page of a PDF does not
/// end between them.
struct HeadedBlock<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isExporting) private var isExporting

    var body: some View {
        VStack(alignment: .leading, spacing: isExporting ? 8 : 20) { content }
    }
}

extension View {
    /// Gives a square figure, such as a chart wheel, its size in an export.
    func exportFigure() -> some View {
        frame(width: AnalysisExportLayout.contentWidth, height: AnalysisExportLayout.contentWidth)
    }
}

extension View {
    /// Lets the user select text on the screen. Selectable text is not drawn in an export, so it is fixed there.
    func selectableText() -> some View {
        modifier(SelectableTextModifier())
    }
}

private struct SelectableTextModifier: ViewModifier {
    @Environment(\.isExporting) private var isExporting

    func body(content: Content) -> some View {
        if isExporting {
            content
        } else {
            content.textSelection(.enabled)
        }
    }
}
