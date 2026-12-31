// SharedKeys.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

/// Localization keys for shared UI elements, resolved from Shared.strings.
nonisolated struct SharedKeys {
    private init() {}

    static let close = "shared.btn.close"
    static let factsheet = "shared.btn.factsheet"
    static let ok = "shared.btn.ok"
    static let cancel = "shared.btn.cancel"
    static let help = "shared.btn.help"
    static let export = "shared.btn.export"
    static let exportPDF = "shared.btn.exportpdf"
    static let toColor = "shared.btn.color"
    static let toBlackWhite = "shared.btn.blackwhite"
    static let showAspects = "shared.btn.showaspects"
    static let hideAspects = "shared.btn.hideaspects"
    static let showTime = "shared.btn.showtime"
    static let hideTime = "shared.btn.hidetime"
    static let factsheetNotFound = "shared.factsheet.notfound"

    static let datePlaceholder = "shared.date.placeholder"
    static let timePlaceholder = "shared.time.placeholder"
    static let invalidMonth = "shared.date.invalidmonth"
    static let invalidDay = "shared.date.invalidday"
    static let dayTooLargeGregorian = "shared.date.daytoolarge.gregorian"
    static let dayTooLargeJulian = "shared.date.daytoolarge.julian"
    static let invalidDate = "shared.date.invalid"
    static let gregorianShort = "shared.calendar.gregorian.short"
    static let julianShort = "shared.calendar.julian.short"

    static let locationDbNotFound = "shared.locationdb.notfound"
    static let locationDbCannotOpen = "shared.locationdb.cannotopen"
    static let locationDbQueryFailed = "shared.locationdb.queryfailed"

    static let configHouses   = "shared.config.houses"
    static let configTropical = "shared.config.tropical"
    static let configSidereal = "shared.config.sidereal"
}
