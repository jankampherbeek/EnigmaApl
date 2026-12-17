//
//  ContentColumn.swift
//  EnigmaApl
//
//  Created by Jan Kampherbeek on 24/02/2026.
//

import SwiftUI
import SwiftData
import Combine

// The center part of the NavigationSplitView of the app.

struct ContentColumn: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.horizontalSizeClass) private var hSizeClass

    private var preferTwoColumns: Bool { hSizeClass == .compact }
    private var isRadix: Bool { app.nav.mode == .radix }

    /// True when this column shows the chart wheel (HoroscopeScreen); its buttons then belong in this column.
    private var wheelInContentColumn: Bool {
        switch app.nav.radix.inspector {
        case .positions, .analysisAspects,
             .analysisMidpoints, .analysisHarmonics, .analysisHarmonicExactAspects,
             .analysisDeclinations,
             .analysisBlaSchema, .analysisCountings,
             .newChart, .editChart:
            return true
        default:
            return false
        }
    }

    var body: some View {
        Group {
            switch app.nav.mode {
            case .radix:
                switch app.nav.radix.inspector {
                case .analysisZodiacDivisions:
                    ZodiacDivisionsInputView()
                case .analysisAltZodiacStart:
                    AltZodiacStartInputView()
                case .analysisEnneagram:
                    EnneagramOptionsView()
                case .analysisVsp:
                    VspDiagramView().withChartNameHeader()
                case .analysisParans:
                    ParansInputView()
                case .analysisHarmonicOrbs:
                    HarmonicOrbsInputScreen()
                case .analysisLots:
                    LotsInputScreen()
                case .analysisFixStars:
                    FixStarInputScreen()
                case .overview, .horoscope:
                    RadixOverviewScreen()
                case .analysis:
                    AnalysisScreen()
                case .search:
                    RadixSearchScreen()
                case .positions, .analysisAspects,
                     .analysisMidpoints, .analysisHarmonics, .analysisHarmonicExactAspects,
                     .analysisDeclinations,
                     .analysisBlaSchema, .analysisCountings,
                     .newChart, .editChart:
                    HoroscopeScreen(
                        blackWhite:  Binding(get: { app.ui.blackWhite },  set: { app.ui.blackWhite = $0 }),
                        hideAspects: Binding(get: { app.ui.hideAspects }, set: { app.ui.hideAspects = $0 }),
                        hideTime:    Binding(get: { app.ui.hideTime },    set: { app.ui.hideTime = $0 }),
                        showExport:  Binding(get: { app.ui.showExport },  set: { app.ui.showExport = $0 })
                    ).withChartNameHeader()
                }
            case .progressive:
                switch app.nav.progressive.section {
                case .transit:
                    TransitScreen()
                case .secondary:
                    SecondaryScreen()
                case .symbolic:
                    SymbolicScreen()
                case .logarithmicTimescale:
                    LogTimeScaleInputScreen()
                case .agePoint:
                    AgePointInputScreen()
                case .solar:
                    SolarInputScreen()
                case .primary:
                    PrimDirInputScreen()
                case .prenatal:
                    PreNatalInputScreen()
                case .progressiveCalendar:
                    ProgressiveCalendarInputScreen()
                default:
                    EmptyView()
                }
            case .research:
                ResearchProjectsScreen()
            case .cycles:
                switch app.nav.cycles.section {
                case .astronomicalCycles:
                    AstronomicalCyclesScreen()
                case .waves:
                    WavesScreen()
                case .ephemeris:
                    EphemerisInputScreen()
                case .longTimeEphemeris:
                    LongTimeEphemerisInputScreen()
                case .eclipses:
                    EclipsesInputScreen()
                }
            case .config:
                ConfigListScreen()
            case .synastry:
                SynastryInputScreen()
            case .importExport:
                ImportExportScreen()
            }
        }
        .fitsInputRows(.content, measuresContent: true)
        .navigationTitle(le(app.nav.mode.rbKey))
        .columnToolbar {
            // Drill-down from the analysis overview: back to the grouped list
            if isRadix && app.nav.radix.inspector.isAnalysisItem {
                Button { app.nav.radix.inspector = .analysis } label: {
                    Label(le(RadixInspector.analysis.rbKey), systemImage: "chevron.left")
                        .labelStyle(.titleAndIcon)
                }
            }
            if preferTwoColumns {
                Button { app.setInspectorSheet(true) } label: {
                    Label(nv(NavigationKeys.details), systemImage: "sidebar.right")
                }
            }
            // Buttons of the chart wheel, only when the wheel is shown in this column
            if isRadix && wheelInContentColumn {
                RadixWheelToolbarButtons()
            }
        }
    }
}

private func nv(_ key: String) -> String {
    NSLocalizedString(key, tableName: "Navigation", bundle: .main, comment: "")
}

private func le(_ key: String) -> String {
    NSLocalizedString(key, bundle: .main, comment: "")
}
