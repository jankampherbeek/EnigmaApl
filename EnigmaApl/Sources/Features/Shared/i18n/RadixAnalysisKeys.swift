// RadixAnalysisKeys.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

/// Localization keys for AnalysisScreen, HarmonicsScreen and related views, resolved from RadixAnalysis.strings.
nonisolated struct RadixAnalysisKeys {
    private init() {}

    // AnalysisScreen
    static let title              = "view.analysisscreen.title"
    static let btnAspects         = "view.analysisscreen.btn.aspects"
    static let btnMidpoints       = "view.analysisscreen.btn.midpoints"
    static let btnHarmonics       = "view.analysisscreen.btn.harmonics"
    static let btnHarmonicExactAspects = "view.analysisscreen.btn.harmonicexactaspects"
    static let btnDeclinations       = "view.analysisscreen.btn.declinations"
    static let btnZodiacDivisions    = "view.analysisscreen.btn.zodiacdivisions"
    static let btnAltZodiacStart     = "view.analysisscreen.btn.altzodiacstart"
    static let btnEnneagram          = "view.analysisscreen.btn.enneagram"
    static let btnVsp                = "view.analysisscreen.btn.vsp"
    static let btnFixStars           = "view.analysisscreen.btn.fixstars"
    static let btnParans             = "view.analysisscreen.btn.parans"
    static let btnHarmonicOrbs        = "view.analysisscreen.btn.harmonicorbs"
    static let btnLots                = "view.analysisscreen.btn.lots"
    static let btnBlaSchema           = "view.analysisscreen.btn.blaschema"
    static let btnCountings           = "view.analysisscreen.btn.countings"
    static let help                  = "view.analysisscreen.help"
    static let groupGeneral          = "view.analysisscreen.group.general"
    static let groupHarmonics        = "view.analysisscreen.group.harmonics"
    static let groupZodiac           = "view.analysisscreen.group.zodiac"
    static let groupSchemas          = "view.analysisscreen.group.schemas"
    static let groupStars            = "view.analysisscreen.group.stars"

    // HarmonicsScreen — shared
    static let noChart            = "view.harmonicsscreen.nochart"
    static let inputLabel         = "view.harmonicsscreen.inputlabel"
    static let btnAllHarmonics    = "view.harmonicsscreen.btn.allharmonics"
    static let btnMatches         = "view.harmonicsscreen.btn.matches"
    static let btnDrawing         = "view.harmonicsscreen.btn.drawing"
    static let btnHarmonicAspects = "view.harmonicsscreen.btn.aspects"

    // AllHarmonicsView
    static let allHarmonicsTitle  = "view.allharmonicsview.title"
    static let allHarmonicsNoData = "view.allharmonicsview.nodata"
    static let colFactor          = "view.allharmonicsview.col.factor"
    static let colPosition        = "view.allharmonicsview.col.position"

    // HarmonicMatchesView
    static let matchesTitle       = "view.harmonicmatchesview.title"
    static let matchesNoData      = "view.harmonicmatchesview.nodata"
    static let colHarmonicFactor  = "view.harmonicmatchesview.col.harmonicfactor"
    static let colRadixFactor     = "view.harmonicmatchesview.col.radixfactor"
    static let colOrb             = "view.harmonicmatchesview.col.orb"
    static let colExactness       = "view.harmonicmatchesview.col.exactness"

    // HarmonicAspectsView
    static let aspectsTitle       = "view.harmonicaspectsview.title"
    static let aspectsNoData      = "view.harmonicaspectsview.nodata"
    static let colAspFactor1      = "view.harmonicaspectsview.col.factor1"
    static let colAspAspect       = "view.harmonicaspectsview.col.aspect"
    static let colAspFactor2      = "view.harmonicaspectsview.col.factor2"
    static let colAspOrb          = "view.harmonicaspectsview.col.orb"
    static let colAspExactness    = "view.harmonicaspectsview.col.exactness"

    // HarmonicDrawingView
    static let drawingTitle       = "view.harmonicdrawingview.title"
    static let drawingPlaceholder = "view.harmonicdrawingview.placeholder"
    static let drawingShowAscMc   = "view.harmonicdrawingview.showascmc"
    static let drawingHideAscMc   = "view.harmonicdrawingview.hideascmc"

    // Help texts
    static let allHarmonicsHelp   = "view.allharmonicsview.help"
    static let matchesHelp        = "view.harmonicmatchesview.help"
    static let drawingHelp        = "view.harmonicdrawingview.help"
    static let aspectsHelp        = "view.harmonicaspectsview.help"

    // Export of an analysis
    static let exportButton       = "view.analysisexport.button"
    static let exportTitle        = "view.analysisexport.title"
    static let exportFailed       = "view.analysisexport.failed"
}
