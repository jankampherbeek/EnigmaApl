// StoredDateText.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Shows the stored original input of a date, such as "1953 CE 01-29 08:37:30 (UT+01:00) Greg.", in the language of
/// the user. The stored text itself has a fixed format, because it is read back for editing and for export.
nonisolated enum StoredDateText {
    static func localized(_ originalInput: String) -> String {
        originalInput.components(separatedBy: " ").map(localizedToken).joined(separator: " ")
    }

    private static func localizedToken(_ token: String) -> String {
        switch token {
        case "CE":        return enumText(YearCountKeys.key(for: .ce))
        case "BC", "BCE": return enumText(YearCountKeys.key(for: .bc))
        case "DST":       return enumText(DSTOptionKeys.key(for: .dst))
        case "DST)":      return enumText(DSTOptionKeys.key(for: .dst)) + ")"
        case "Greg.":     return SharedText.text(SharedKeys.gregorianShort)
        case "Jul.":      return SharedText.text(SharedKeys.julianShort)
        default:          return token
        }
    }

    private static func enumText(_ key: String) -> String { NSLocalizedString(key, comment: "") }
}
