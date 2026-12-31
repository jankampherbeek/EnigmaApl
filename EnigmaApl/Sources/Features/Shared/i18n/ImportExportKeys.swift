// ImportExportKeys.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

/// Localization keys for the Import/Export feature, resolved from ImportExport.strings.
nonisolated struct ImportExportKeys {
    private init() {}

    // MARK: - ImportExportScreen
    static let title  = "view.importexport.title"
    static let select = "view.importexport.select"

    // MARK: - ImportExportDetailScreen
    static let detailTitle = "view.importexport.detail.title"

    // MARK: - EnigmaImportExportScreen
    static let enigmaBody          = "view.importexport.enigma.body"
    static let enigmaExportButton  = "view.importexport.enigma.export.button"
    static let enigmaImportButton  = "view.importexport.enigma.import.button"
    static let enigmaExportSuccess = "view.importexport.enigma.export.success"
    static let enigmaEventNoCharts = "view.importexport.enigma.import.eventnocharts"
    static let enigmaImportSuccess = "view.importexport.enigma.import.success"

    // MARK: - QckImportExportScreen
    static let qckBody          = "view.importexport.qck.body"
    static let qckExportButton  = "view.importexport.qck.export.button"
    static let qckImportButton  = "view.importexport.qck.import.button"
    static let qckExportSuccess = "view.importexport.qck.export.success"
    static let qckImportSuccess = "view.importexport.qck.import.success"
    static let qckRecordMessage = "view.importexport.qck.record.message"

    // MARK: - AafImportExportScreen
    static let aafBody          = "view.importexport.aaf.body"
    static let aafExportButton  = "view.importexport.aaf.export.button"
    static let aafImportButton  = "view.importexport.aaf.import.button"
    static let aafExportSuccess = "view.importexport.aaf.export.success"
    static let aafImportSuccess = "view.importexport.aaf.import.success"
    static let aafRecordMessage = "view.importexport.aaf.record.message"

    // MARK: - Messages (ExchangeMessage)
    static let msgEncodingUnconfirmed = "importexport.msg.encoding.unconfirmed"
    static let msgEncodingNotUtf8 = "importexport.msg.encoding.notutf8"
    static let msgEncodingLoss = "importexport.msg.encoding.loss"
    static let msgInvalidDate = "importexport.msg.invaliddate"
    static let msgNoDateTime = "importexport.msg.nodatetime"
    static let msgNoCoordinates = "importexport.msg.nocoordinates"
    static let msgSaveFailed = "importexport.msg.savefailed"
    static let msgQckInvalidLength = "importexport.msg.qck.invalidlength"
    static let msgQckInvalidMonth = "importexport.msg.qck.invalidmonth"
    static let msgQckInvalidNumber = "importexport.msg.qck.invalidnumber"
    static let msgQckYearRange = "importexport.msg.qck.yearrange"
    static let msgQckBeforeCutover = "importexport.msg.qck.beforecutover"
    static let msgQckInvalidTime = "importexport.msg.qck.invalidtime"
    static let msgQckInvalidAmPm = "importexport.msg.qck.invalidampm"
    static let msgQckTimeRange = "importexport.msg.qck.timerange"
    static let msgQckNoonBug = "importexport.msg.qck.noonbug"
    static let msgQckInvalidCorrection = "importexport.msg.qck.invalidcorrection"
    static let msgQckInvalidLongitude = "importexport.msg.qck.invalidlongitude"
    static let msgQckLongitudeDirection = "importexport.msg.qck.longitudedirection"
    static let msgQckLongitudeRange = "importexport.msg.qck.longituderange"
    static let msgQckInvalidLatitude = "importexport.msg.qck.invalidlatitude"
    static let msgQckLatitudeDirection = "importexport.msg.qck.latitudedirection"
    static let msgQckLatitudeRange = "importexport.msg.qck.latituderange"
    static let msgQckLmtMismatch = "importexport.msg.qck.lmtmismatch"
    static let msgQckTzAbbreviation = "importexport.msg.qck.tzabbreviation"
    static let msgQckTzNotPreserved = "importexport.msg.qck.tznotpreserved"
    static let msgQckWriteYearRange = "importexport.msg.qck.writeyearrange"
    static let msgQckWriteMonth = "importexport.msg.qck.writemonth"
    static let msgQckTruncated = "importexport.msg.qck.truncated"
    static let msgAafChunkBeforeA93 = "importexport.msg.aaf.chunkbeforea93"
    static let msgAafUnknownChunk = "importexport.msg.aaf.unknownchunk"
    static let msgAafA93FieldCount = "importexport.msg.aaf.a93fieldcount"
    static let msgAafNoB93 = "importexport.msg.aaf.nob93"
    static let msgAafB93FieldCount = "importexport.msg.aaf.b93fieldcount"
    static let msgAafInvalidEnid = "importexport.msg.aaf.invalidenid"
    static let msgAafInvalidDate = "importexport.msg.aaf.invaliddate"
    static let msgAafInvalidYear = "importexport.msg.aaf.invalidyear"
    static let msgAafInvalidTime = "importexport.msg.aaf.invalidtime"
    static let msgAafTimeRange = "importexport.msg.aaf.timerange"
    static let msgAafInvalidCoordinate = "importexport.msg.aaf.invalidcoordinate"
    static let msgAafCoordinateRange = "importexport.msg.aaf.coordinaterange"
    static let msgAafInvalidOffset = "importexport.msg.aaf.invalidoffset"
    static let msgAafInvalidOffsetDirection = "importexport.msg.aaf.invalidoffsetdirection"
    static let msgAafJdMismatch = "importexport.msg.aaf.jdmismatch"
    static let msgAafGender = "importexport.msg.aaf.gender"
    static let msgAafUnknownOffset = "importexport.msg.aaf.unknownoffset"
    static let msgAafUnknownTimeType = "importexport.msg.aaf.unknowntimetype"
    static let msgAafTzNotPreserved = "importexport.msg.aaf.tznotpreserved"
    static let msgAafPlaceComma = "importexport.msg.aaf.placecomma"
    static let msgAafFieldComma = "importexport.msg.aaf.fieldcomma"
    static let msgEncodingLossy = "importexport.msg.encoding.lossy"
    static let msgEncodingLossyUtf8 = "importexport.msg.encoding.lossyutf8"
    static let msgQckShortLongitude = "importexport.msg.qck.shortlongitude"
    static let msgQckShortLatitude = "importexport.msg.qck.shortlatitude"
    static let msgAafNoA93 = "importexport.msg.aaf.noa93"

    /// Prefix for the names of the fields that are mentioned in the messages, followed by the name in lower case.
    static let fieldPrefix = "importexport.field."
}
