// ExportCaption.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// Name of the horoscope and the most important calculation settings, as shown in exported images and PDFs.
struct ExportCaption: Equatable {
    let name: String
    let config: String
}

extension EnvironmentValues {
    /// Caption for exports from screens that do not work with the selected chart of the session, such as synastry.
    /// If nil, the export uses the selected chart.
    @Entry var exportCaption: ExportCaption? = nil
}

/// The content of an exported drawing: the caption, with the drawing below it.
struct CaptionedExportView<Content: View>: View {
    let caption: ExportCaption
    let side: CGFloat
    let content: Content

    var body: some View {
        VStack(spacing: 0) {
            if !caption.name.isEmpty || !caption.config.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if !caption.name.isEmpty {
                        Text(caption.name)
                            .font(.system(size: 28))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    if !caption.config.isEmpty {
                        Text(caption.config)
                            .font(.system(size: 18))
                            .foregroundStyle(Color(white: 0.35))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .foregroundStyle(.black)
                .padding([.horizontal, .top], 24)
                .padding(.bottom, 8)
                .frame(width: side, alignment: .leading)
            }
            content.frame(width: side, height: side)
        }
        .background(Color.white)
    }
}
