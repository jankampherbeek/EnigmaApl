// SecondaryKeys.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

nonisolated struct SecondaryKeys {
    private init() {}

    static let help             = "view.secondaryscreen.help"
    static let title           = "view.secondaryscreen.title"
    static let noChart         = "view.secondaryscreen.nochart"
    static let chartLabel      = "view.secondaryscreen.chart"
    static let createEvent     = "view.secondaryscreen.createevent"
    static let eventsHeader    = "view.secondaryscreen.eventsheader"
    static let noEvents        = "view.secondaryscreen.noevents"
    static let columnTitle     = "view.secondaryscreen.col.title"
    static let columnDateTime  = "view.secondaryscreen.col.datetime"
    static let columnLocation  = "view.secondaryscreen.col.location"
    static let select          = "view.secondaryscreen.select"
    static let calculate       = "view.secondaryscreen.calculate"
    static let errorCalcFailed = "view.secondaryscreen.error.calcfailed"
    static let errorNoNatalJD  = "view.secondaryscreen.error.nonataldate"
    static let cuspMethodLabel = "view.secondaryscreen.cuspmethod"

    // SecondaryResults - tabs
    static let helpResults       = "view.secondaryresults.help"
    static let resultsTitle      = "view.secondaryresults.title"
    static let noResults         = "view.secondaryresults.noresults"
    static let tabPositions      = "view.secondaryresults.tab.positions"
    static let tabMatches        = "view.secondaryresults.tab.matches"
    static let tabDualWheel      = "view.secondaryresults.tab.dualwheel"

    // Positions tab
    static let columnFactor      = "view.secondaryresults.col.factor"
    static let columnLongitude   = "view.secondaryresults.col.longitude"
    static let columnDeclination = "view.secondaryresults.col.declination"
    static let cuspsHeader       = "view.secondaryresults.cuspsheader"

    // Matches tab
    static let matchesNoMatches    = "view.secondaryresults.matches.nomatches"
    static let matchesColSecondary = "view.secondaryresults.matches.col.secondary"
    static let matchesColAspect    = "view.secondaryresults.matches.col.aspect"
    static let matchesColRadix     = "view.secondaryresults.matches.col.radix"
    static let matchesColOrb       = "view.secondaryresults.matches.col.orb"
    static let matchesColExactness = "view.secondaryresults.matches.col.exactness"
    static let parallelName        = "view.secondaryresults.parallel"
    static let contraparallelName  = "view.secondaryresults.contraparallel"

    // Midpoints tab
    static let tabMidpoints              = "view.secondaryresults.tab.midpoints"
    static let midpointsRadixHeader      = "view.secondaryresults.midpoints.radixheader"
    static let midpointsSecondaryHeader  = "view.secondaryresults.midpoints.secondaryheader"
    static let midpointsNoMatches        = "view.secondaryresults.midpoints.nomatches"
}
