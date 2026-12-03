// DecimalFormat.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Formats decimal numbers for display, using the decimal separator that belongs to the language of the user interface:
/// a comma for Dutch and French, a point for English and German.
/// Use this for every decimal number that is shown to the user (screens, PDF's, CSV-exports). Do not use it for
/// file formats with a fixed syntax (AAF, Quick*Chart, Enigma-export) or for logging.
nonisolated enum DecimalFormat {

    /// Languages that use a comma as decimal separator.
    private static let commaLanguages: Set<String> = ["nl", "fr"]

    /// Language code of the user interface (the localization that is actually used by the bundle).
    static var uiLanguage: String {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        return String(preferred.prefix(2)).lowercased()
    }

    /// Decimal separator for the language of the user interface.
    static var separator: String {
        separator(forLanguage: uiLanguage)
    }

    /// Decimal separator for the given language code ("nl", "fr" → ","; all others → ".").
    static func separator(forLanguage language: String) -> String {
        commaLanguages.contains(String(language.prefix(2)).lowercased()) ? "," : "."
    }

    /// Formats a value with a fixed number of decimals, e.g. fixed(12.3456, 2) → "12.35" or "12,35".
    static func fixed(_ value: Double, _ decimals: Int) -> String {
        fixed(value, decimals, separator: separator)
    }

    /// Formats a value with a fixed number of decimals and an explicit separator.
    static func fixed(_ value: Double, _ decimals: Int, separator: String) -> String {
        localize(String(format: "%.\(max(0, decimals))f", value), separator: separator)
    }

    /// Formats a value with at most `maxDecimals` decimals, removing trailing zeros (and a trailing separator),
    /// e.g. trimmed(2.50, 4) → "2.5" or "2,5"; trimmed(3.0, 4) → "3".
    static func trimmed(_ value: Double, maxDecimals: Int) -> String {
        var text = String(format: "%.\(max(0, maxDecimals))f", value)
        if text.contains(".") {
            while text.hasSuffix("0") { text.removeLast() }
            if text.hasSuffix(".") { text.removeLast() }
        }
        if text == "-0" { text = "0" }
        return localize(text)
    }

    /// Formats a value with at most `significantDigits` significant digits, e.g. 22.5 → "22.5" or "22,5".
    static func significant(_ value: Double, digits significantDigits: Int) -> String {
        let text = value.formatted(.number
            .precision(.significantDigits(1...max(1, significantDigits)))
            .grouping(.never)
            .locale(Locale(identifier: "en_US_POSIX")))
        return localize(text)
    }

    /// Replaces the decimal point in a number that was formatted with a point (POSIX) by the separator of the UI language.
    static func localize(_ posixNumber: String) -> String {
        localize(posixNumber, separator: separator)
    }

    private static func localize(_ posixNumber: String, separator: String) -> String {
        separator == "." ? posixNumber : posixNumber.replacingOccurrences(of: ".", with: separator)
    }

    /// Parses user input that may use either a point or a comma as decimal separator.
    static func parse(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }
}
