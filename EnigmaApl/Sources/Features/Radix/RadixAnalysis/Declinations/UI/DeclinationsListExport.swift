// DeclinationsListExport.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import UniformTypeIdentifiers

/// A column in an exported declinations list.
struct DeclListColumn {
    let header: String
    let width: CGFloat
    let alignment: Alignment
}

/// A cell in an exported declinations list: plain text, optionally followed by a glyph.
/// Use an empty text for a glyph-only cell.
struct DeclListCell {
    let text: String
    let glyph: String

    init(_ text: String, glyph: String = "") {
        self.text  = text
        self.glyph = glyph
    }

    static func glyph(_ glyph: String) -> DeclListCell { DeclListCell("", glyph: glyph) }
}

/// Exports a declinations list (title, chart name, calculation settings, table) as a vector PDF.
enum DeclinationsListExport {

    @MainActor
    static func exportPDF(title: String, chartName: String, config: String,
                          columns: [DeclListColumn], rows: [[DeclListCell]],
                          filename: String) {
        let content = DeclListPrintView(title: title, chartName: chartName, config: config,
                                        columns: columns, rows: rows)
        guard let data = makePDF(content) else { return }
        save(data: data, filename: filename)
    }

    // MARK: - PDF

    @MainActor
    private static func makePDF<V: View>(_ view: V) -> Data? {
        let renderer = ImageRenderer(content: view)
        let data = NSMutableData()
        var ok = false
        renderer.render { size, renderContext in
            var box = CGRect(origin: .zero, size: size)
            guard let consumer = CGDataConsumer(data: data as CFMutableData),
                  let pdf = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            renderContext(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            ok = true
        }
        return ok && data.length > 0 ? data as Data : nil
    }

    // MARK: - Save

    #if os(macOS)
    @MainActor
    private static func save(data: Data, filename: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [.pdf]
        panel.nameFieldStringValue = filename
        panel.canCreateDirectories = true
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window) { response in
                guard response == .OK, let url = panel.url else { return }
                try? data.write(to: url)
            }
        } else {
            panel.begin { response in
                guard response == .OK, let url = panel.url else { return }
                try? data.write(to: url)
            }
        }
    }
    #else
    @MainActor
    private static func save(data: Data, filename: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? data.write(to: url)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root  = scene.keyWindow?.rootViewController else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        root.present(activity, animated: true)
    }
    #endif
}

// MARK: - Print view

private struct DeclListPrintView: View {
    let title: String
    let chartName: String
    let config: String
    let columns: [DeclListColumn]
    let rows: [[DeclListCell]]

    private var tableWidth: CGFloat {
        columns.reduce(0) { $0 + $1.width } + CGFloat(max(columns.count - 1, 0)) * 8 + 16
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.title2.weight(.semibold))
            if !chartName.isEmpty {
                Text(chartName)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
            if !config.isEmpty {
                Text(config)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }

            HStack(spacing: 8) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                    Text(column.header)
                        .frame(width: column.width, alignment: column.alignment)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.top, 16)
            .padding(.bottom, 4)

            Divider()

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 8) {
                    ForEach(Array(zip(columns, row).enumerated()), id: \.offset) { _, pair in
                        cellView(pair.1)
                            .frame(width: pair.0.width, alignment: pair.0.alignment)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(index.isMultiple(of: 2) ? Color.clear : Color.black.opacity(0.06))
            }
        }
        .padding(24)
        .frame(width: tableWidth + 48, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.white)
        .foregroundStyle(.black)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder
    private func cellView(_ cell: DeclListCell) -> some View {
        HStack(spacing: 4) {
            if !cell.text.isEmpty {
                Text(cell.text).monospacedDigit()
            }
            if !cell.glyph.isEmpty {
                Text(cell.glyph).font(.custom("EnigmaAstrology3", size: 18))
            }
        }
    }
}
