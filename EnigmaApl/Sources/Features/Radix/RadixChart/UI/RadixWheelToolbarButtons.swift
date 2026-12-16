// RadixWheelToolbarButtons.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI
import SwiftData

/// The buttons that belong to the radix chart wheel (color/black-white, aspects, time, dial type, export and help).
/// Used in the `columnToolbar` of the column that shows the wheel, so the buttons are always above the chart.
struct RadixWheelToolbarButtons: View {
    @EnvironmentObject private var app: AppState
    @Query(filter: #Predicate<UserConfiguration> { $0.isActive == true })
    private var activeConfigs: [UserConfiguration]

    @State private var showHelp = false

    private var drawingType: DrawingType {
        activeConfigs.first?.displayConfig.drawingType ?? .signBased
    }

    private var hasAspects: Bool {
        drawingType == .signBased || drawingType == .french || drawingType == .ring
    }

    private var isDial: Bool {
        drawingType == .dial360 || drawingType == .dial90 || drawingType == .dial45
    }

    var body: some View {
        Group {
            Button { app.ui.blackWhite.toggle() } label: {
                Image(systemName: app.ui.blackWhite ? "paintpalette" : "circle.lefthalf.filled")
            }
            .accessibilityLabel(nv(app.ui.blackWhite ? NavigationKeys.menuSwitchToColor : NavigationKeys.menuSwitchToBlackWhite))
            if hasAspects {
                Button { app.ui.hideAspects.toggle() } label: {
                    Image(systemName: "angle")
                        .foregroundStyle(app.ui.hideAspects ? .secondary : .primary)
                }
                .accessibilityLabel(nv(app.ui.hideAspects ? NavigationKeys.menuShowAspects : NavigationKeys.menuHideAspects))
            }
            Button { app.ui.hideTime.toggle() } label: {
                Image(systemName: "clock")
                    .foregroundStyle(app.ui.hideTime ? .secondary : .primary)
            }
            .accessibilityLabel(nv(app.ui.hideTime ? NavigationKeys.menuShowTime : NavigationKeys.menuHideTime))
            if isDial {
                Picker("", selection: dialTypeBinding) {
                    Text(tw(ChartWheelKeys.dialType360)).tag(DrawingType.dial360)
                    Text(tw(ChartWheelKeys.dialType90)).tag(DrawingType.dial90)
                    Text(tw(ChartWheelKeys.dialType45)).tag(DrawingType.dial45)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            Button { app.ui.showExport = true } label: {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel(nv(NavigationKeys.export))
            Button { showHelp = true } label: {
                Image(systemName: "questionmark.circle")
            }
            .accessibilityLabel(nv(NavigationKeys.help))
            .sheet(isPresented: $showHelp) {
                WheelHelpSheet(helpText: helpText)
            }
        }
    }

    // MARK: - Helpers

    private var helpText: String {
        switch drawingType {
        case .signBased:  return tw(ChartWheelKeys.zodiacHelp)
        case .houseBased: return tw(ChartWheelKeys.houseHelp)
        case .french:     return tw(ChartWheelKeys.frenchHelp)
        case .ring:       return tw(ChartWheelKeys.ringHelp)
        case .dial360:    return tw(ChartWheelKeys.dial360Help)
        case .dial90:     return tw(ChartWheelKeys.dial90Help)
        case .dial45:     return tw(ChartWheelKeys.dial45Help)
        }
    }

    private var dialTypeBinding: Binding<DrawingType> {
        Binding(
            get: { activeConfigs.first?.displayConfig.drawingType ?? .dial360 },
            set: { newType in
                guard let config = activeConfigs.first else { return }
                config.displayConfig = DisplayConfig(
                    drawingType: newType,
                    signColors:  config.displayConfig.signColors
                )
            }
        )
    }

    private func tw(_ key: String) -> String {
        NSLocalizedString(key, tableName: "ChartWheel", bundle: .main, comment: "")
    }

    private func nv(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Navigation", bundle: .main, comment: "")
    }
}
