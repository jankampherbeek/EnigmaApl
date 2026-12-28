// ChartNameHeader.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

/// Shows the name of the horoscope a screen works with and, in result screens, the most important calculation settings.
/// The font of the name is smaller than a screen title (.title2) and larger than regular text (.body).
/// Without an explicit name, the name of the selected chart in the session is used.
/// Shows nothing when there is no name and there are no settings to show.
struct ChartNameHeader: View {
    @EnvironmentObject private var chartSession: ChartSession

    private let explicitName: String?
    private let padded: Bool
    private let showsConfig: Bool
    private let configs: [CalculationConfig]?
    private let houseSystem: HouseSystems?
    private let basis: ChartConfigSummary.Basis

    /// - Parameters:
    ///   - name: the name to show; nil uses the selected chart in the session.
    ///   - padded: adds horizontal and top padding, for screens without their own padded stack.
    ///   - showsConfig: shows the calculation settings below the name; for result screens.
    ///   - configs: the settings to show; nil uses the settings the selected chart was calculated with.
    ///   - houseSystem: house system selected in the screen itself; nil uses the one of the settings.
    ///   - basis: which settings the screen really uses.
    init(_ name: String? = nil, padded: Bool = false, showsConfig: Bool = false, configs: [CalculationConfig]? = nil,
         houseSystem: HouseSystems? = nil, basis: ChartConfigSummary.Basis = .configured) {
        self.explicitName = name
        self.padded = padded
        self.showsConfig = showsConfig
        self.configs = configs
        self.houseSystem = houseSystem
        self.basis = basis
    }

    private var name: String {
        (explicitName ?? chartSession.selected?.name ?? "").trimmingCharacters(in: .whitespaces)
    }

    private var configText: String {
        guard showsConfig else { return "" }
        let shown = configs ?? chartSession.selected.map { [$0.baseRequest.calculationConfig] } ?? []
        return ChartConfigSummary.text(for: shown, houseSystem: houseSystem, basis: basis)
    }

    var body: some View {
        if !name.isEmpty || !configText.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                if !name.isEmpty {
                    Text(name)
                        .font(.title3)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .accessibilityAddTraits(.isHeader)
                }
                if !configText.isEmpty {
                    Text(configText)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(.secondary)
            .padding(padded ? [.horizontal, .top] : [])
        }
    }
}

extension View {
    /// Places the name of the selected horoscope and its calculation settings above this view.
    /// For result screens that do not have a title of their own inside their content.
    func withChartNameHeader() -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ChartNameHeader(padded: true, showsConfig: true)
            self
        }
    }
}
