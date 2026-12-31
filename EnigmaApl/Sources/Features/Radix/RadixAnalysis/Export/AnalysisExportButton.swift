// AnalysisExportButton.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import UniformTypeIdentifiers

/// Toolbar button that exports an analysis as PNG or PDF: the figures and the tables together, below the title, the name
/// of the horoscope and the calculation settings.
struct AnalysisExportButton<Content: View>: View {
    /// Key for the name of the analysis, from RadixAnalysisKeys.
    private let analysisKey: String
    private let part: String?
    private let title: String
    private let details: String?
    private let houseSystem: HouseSystems?
    private let basis: ChartConfigSummary.Basis
    private let isEmpty: Bool
    private let content: () -> Content

    @EnvironmentObject private var chartSession: ChartSession
    @State private var showSheet = false

    /// - Parameters:
    ///   - analysisKey: key for the name of the analysis, from RadixAnalysisKeys; used for the file name.
    ///   - part: localized name of the exported part, such as a tab; added to the file name.
    ///   - title: localized title above the export.
    ///   - details: settings made in the screen itself, such as the number of the harmonic.
    ///   - houseSystem: house system selected in the screen itself; nil uses the one of the settings.
    ///   - basis: which settings the screen really uses.
    ///   - isEmpty: true if there is nothing to export.
    ///   - content: the figures and tables, without title.
    init(analysisKey: String, part: String? = nil, title: String, details: String? = nil,
         houseSystem: HouseSystems? = nil, basis: ChartConfigSummary.Basis = .configured, isEmpty: Bool = false,
         @ViewBuilder content: @escaping () -> Content) {
        self.analysisKey = analysisKey
        self.part        = part
        self.title       = title
        self.details     = details
        self.houseSystem = houseSystem
        self.basis       = basis
        self.isEmpty     = isEmpty
        self.content     = content
    }

    var body: some View {
        Button { showSheet = true } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .help(t(RadixAnalysisKeys.exportButton))
        .accessibilityLabel(t(RadixAnalysisKeys.exportButton))
        .disabled(isEmpty || chartSession.selectedChart == nil)
        .sheet(isPresented: $showSheet) {
            AnalysisExportSheet { format in export(as: format) }
        }
    }

    private var caption: ExportCaption {
        guard let selected = chartSession.selected else { return ExportCaption(name: "", config: "") }
        return ExportCaption(
            name:   selected.name.trimmingCharacters(in: .whitespaces),
            config: ChartConfigSummary.text(for: selected.baseRequest.calculationConfig,
                                            houseSystem: houseSystem, basis: basis)
        )
    }

    private var exportView: some View {
        AnalysisExportView(title: title, caption: caption, details: details, content: VStack(alignment: .leading, spacing: AnalysisExportLayout.blockSpacing) {
            content()
        })
    }

    private func export(as format: WheelExportFormat) {
        let data     = AnalysisExporter.data(for: exportView, format: format)
        let baseName = AnalysisExportName.baseName(analysis: t(analysisKey), part: part)
        Task { @MainActor in
            // Wait until the sheet is closed: only one sheet can be shown for a window.
            try? await Task.sleep(nanoseconds: 400_000_000)
            AnalysisExportSaver.save(data: data, baseName: baseName, format: format,
                                     failureText: t(RadixAnalysisKeys.exportFailed))
        }
    }

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "RadixAnalysis", bundle: .main, comment: "")
    }
}

/// Asks for the format of the export.
private struct AnalysisExportSheet: View {
    let onExport: (WheelExportFormat) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var format: WheelExportFormat = .png

    var body: some View {
        VStack(spacing: 20) {
            Text(NSLocalizedString(RadixAnalysisKeys.exportTitle, tableName: "RadixAnalysis", bundle: .main, comment: ""))
                .font(.headline)

            Picker(t(ChartWheelKeys.exportFormat), selection: $format) {
                ForEach(WheelExportFormat.allCases, id: \.self) { f in
                    Text(f.rawValue).tag(f)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 220)

            HStack(spacing: 12) {
                Button(t(ChartWheelKeys.exportCancel)) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(t(ChartWheelKeys.exportSave)) {
                    onExport(format)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
        .frame(minWidth: 320)
    }

    private func t(_ key: String) -> String {
        NSLocalizedString(key, tableName: "ChartWheel", bundle: .main, comment: "")
    }
}

/// Asks for a location and saves the export. Shows a message if that is not possible.
@MainActor
private enum AnalysisExportSaver {
    #if os(macOS)
    static func save(data: Data?, baseName: String, format: WheelExportFormat, failureText: String) {
        guard let data else {
            showFailure(failureText)
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [format == .png ? .png : .pdf]
        panel.nameFieldStringValue = baseName
        panel.canCreateDirectories = true

        let write: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                showFailure(failureText, detail: error.localizedDescription)
            }
        }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: write)
        } else {
            panel.begin(completionHandler: write)
        }
    }

    private static func showFailure(_ text: String, detail: String = "") {
        let alert = NSAlert()
        alert.messageText     = text
        alert.informativeText = detail
        alert.runModal()
    }
    #else
    static func save(data: Data?, baseName: String, format: WheelExportFormat, failureText: String) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(baseName + (format == .png ? ".png" : ".pdf"))
        guard let data, (try? data.write(to: url)) != nil,
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root  = scene.keyWindow?.rootViewController else { return }
        root.present(UIActivityViewController(activityItems: [url], applicationActivities: nil), animated: true)
    }
    #endif
}
