// SynastryKeys.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

nonisolated struct SynastryKeys {
    private init() {}

    // MARK: - Input screen
    static let title              = "view.synastry.title"
    static let selectedHeader     = "view.synastry.selected.header"
    static let selectedEmpty      = "view.synastry.selected.empty"
    static let selectedMinHint    = "view.synastry.selected.minhint"
    static let remove             = "view.synastry.selected.remove"

    // MARK: - Quick add from session
    static let sessionHeader      = "view.synastry.session.header"
    static let sessionEmpty       = "view.synastry.session.empty"

    // MARK: - Search
    static let searchHeader       = "view.synastry.search.header"
    static let searchPartOfName   = "view.synastry.search.partofname"
    static let searchButton       = "view.synastry.search.button"
    static let searchNoResults    = "view.synastry.search.noresults"

    // MARK: - Action buttons
    static let buttonCompare            = "view.synastry.button.compare"
    static let buttonComposite          = "view.synastry.button.composite"
    static let buttonCombine            = "view.synastry.button.combine"
    static let buttonAspectComparison      = "view.synastry.button.aspectcomparison"
    static let buttonMidpointComparison    = "view.synastry.button.midpointcomparison"
    static let buttonDeclinationComparison = "view.synastry.button.declinationcomparison"

    // MARK: - Results screen
    static let resultsTitleCompare               = "view.synastry.results.title.compare"
    static let resultsTitleComposite             = "view.synastry.results.title.composite"
    static let resultsTitleCombine               = "view.synastry.results.title.combine"
    static let resultsTitleAspectComparison      = "view.synastry.results.title.aspectcomparison"
    static let resultsTitleMidpointComparison    = "view.synastry.results.title.midpointcomparison"
    static let resultsTitleDeclinationComparison = "view.synastry.results.title.declinationcomparison"
    static let resultsChartsHeader   = "view.synastry.results.chartsheader"
    static let close                 = "view.synastry.results.close"

    // MARK: - Composite
    static let compositeMethodLabel             = "view.synastry.composite.methodlabel"
    static let compositeMethodMidpointsOnly     = "view.synastry.composite.method.midpointsonly"
    static let compositeMethodReferenceLocation = "view.synastry.composite.method.referencelocation"
    static let compositeShowChart               = "view.synastry.composite.showchart"
    static let compositeChartTitle              = "view.synastry.composite.charttitle"
    static let compositePorphyryFallback        = "view.synastry.composite.porphyryfallback"

    // MARK: - Combine (Davison)
    static let combineMethodLabel             = "view.synastry.combine.methodlabel"
    static let combineMethodSimplified         = "view.synastry.combine.method.simplified"
    static let combineMethodOriginal           = "view.synastry.combine.method.original"
    static let combineMethodReferenceLocation  = "view.synastry.combine.method.referencelocation"
    static let combineMethodSphericalMidpoint  = "view.synastry.combine.method.sphericalmidpoint"
    static let combineShowChart                = "view.synastry.combine.showchart"
    static let combineChartTitle               = "view.synastry.combine.charttitle"
    static let combineResultDate               = "view.synastry.combine.result.date"
    static let combineResultTime               = "view.synastry.combine.result.time"
    static let combineResultLocation           = "view.synastry.combine.result.location"

    // MARK: - Compare wheel (dual wheel view)
    static let compareInnerLabel = "view.synastry.compare.innerlabel"
    static let compareOuterLabel = "view.synastry.compare.outerlabel"
    static let compareSwap       = "view.synastry.compare.swap"

    // MARK: - Aspect comparison
    static let aspectComparisonNoAspects  = "view.synastry.aspectcomparison.noaspects"
    static let aspectComparisonColOrb     = "view.synastry.aspectcomparison.colorb"
    static let aspectComparisonColPartner1 = "view.synastry.aspectcomparison.col.partner1"
    static let aspectComparisonColPartner2 = "view.synastry.aspectcomparison.col.partner2"

    // MARK: - Midpoint comparison
    static let midpointComparisonNoMatches = "view.synastry.midpointcomparison.nomatches"
    static let midpointComparisonColPartner1 = "view.synastry.midpointcomparison.col.partner1"
    static let midpointComparisonColPartner2 = "view.synastry.midpointcomparison.col.partner2"
    static let midpointComparisonColRadix    = "view.synastry.midpointcomparison.col.radix"

    // MARK: - Declination comparison
    static let declinationComparisonNoMatches = "view.synastry.declinationcomparison.nomatches"
    static let declinationComparisonColOrb     = "view.synastry.declinationcomparison.colorb"
    static let declinationComparisonColPartner1 = "view.synastry.declinationcomparison.col.partner1"
    static let declinationComparisonColPartner2 = "view.synastry.declinationcomparison.col.partner2"

    // MARK: - Help
    static let helpInput                 = "view.synastry.help.input"
    static let helpCompare                = "view.synastry.help.compare"
    static let helpComposite              = "view.synastry.help.composite"
    static let helpCombine                = "view.synastry.help.combine"
    static let helpAspectComparison       = "view.synastry.help.aspectcomparison"
    static let helpMidpointComparison     = "view.synastry.help.midpointcomparison"
    static let helpDeclinationComparison  = "view.synastry.help.declinationcomparison"
}
