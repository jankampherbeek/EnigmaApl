// ChartNameHeader.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// Shows the name of the horoscope a screen works with.
/// The font is smaller than a screen title (.title2) and larger than regular text (.body).
/// Without an explicit name, the name of the selected chart in the session is used.
/// Shows nothing when there is no name.
struct ChartNameHeader: View {
    @EnvironmentObject private var chartSession: ChartSession

    private let explicitName: String?
    private let padded: Bool

    /// - Parameters:
    ///   - name: the name to show; nil uses the selected chart in the session.
    ///   - padded: adds horizontal and top padding, for screens without their own padded stack.
    init(_ name: String? = nil, padded: Bool = false) {
        self.explicitName = name
        self.padded = padded
    }

    private var name: String {
        (explicitName ?? chartSession.selected?.name ?? "").trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        if !name.isEmpty {
            Text(name)
                .font(.title3)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
                .padding(padded ? [.horizontal, .top] : [])
        }
    }
}

extension View {
    /// Places the name of the selected horoscope above this view.
    /// For screens that do not have a title of their own inside their content.
    func withChartNameHeader() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ChartNameHeader(padded: true)
            self
        }
    }
}
