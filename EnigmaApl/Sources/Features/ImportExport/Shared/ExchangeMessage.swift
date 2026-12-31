// ExchangeMessage.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Severity of a single message produced while importing or exporting a
/// record in an exchange format. A warning never aborts the surrounding
/// record or file; a fatal error aborts only the record it belongs to.
nonisolated enum ExchangeSeverity {
    case warning
    case fatal
}

/// A single diagnostic produced while parsing, mapping, importing or
/// exporting one record of an exchange format (QCK, AAF'97, Astro-Databank XML).
/// `recordNumber` is 1-based and refers to the record/line within the source
/// file; it is nil for messages that apply to the file as a whole.
nonisolated struct ExchangeMessage {
    let severity: ExchangeSeverity
    let recordNumber: Int?
    let field: String?
    let message: String

    init(severity: ExchangeSeverity, recordNumber: Int? = nil, field: String? = nil, message: String) {
        self.severity = severity
        self.recordNumber = recordNumber
        self.field = field
        self.message = message
    }

    /// - Parameters:
    ///   - key: key of the text in ImportExport.strings, see ImportExportKeys.
    ///   - args: values for the placeholders in the text.
    static func warning(_ key: String, _ args: Any..., recordNumber: Int? = nil, field: String? = nil) -> ExchangeMessage {
        ExchangeMessage(severity: .warning, recordNumber: recordNumber, field: field, message: text(key, args))
    }

    /// - Parameters:
    ///   - key: key of the text in ImportExport.strings, see ImportExportKeys.
    ///   - args: values for the placeholders in the text.
    static func fatal(_ key: String, _ args: Any..., recordNumber: Int? = nil, field: String? = nil) -> ExchangeMessage {
        ExchangeMessage(severity: .fatal, recordNumber: recordNumber, field: field, message: text(key, args))
    }

    /// Localized name of a field that is mentioned in a message.
    static func fieldName(_ field: String) -> String {
        NSLocalizedString(ImportExportKeys.fieldPrefix + field.lowercased(), tableName: "ImportExport", bundle: .main,
                          value: field, comment: "")
    }

    private static func text(_ key: String, _ args: [Any]) -> String {
        String(format: NSLocalizedString(key, tableName: "ImportExport", bundle: .main, comment: ""),
               arguments: args.map { String(describing: $0) as NSString })
    }
}
