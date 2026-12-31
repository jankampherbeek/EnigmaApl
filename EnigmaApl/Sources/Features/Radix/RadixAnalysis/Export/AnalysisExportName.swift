// AnalysisExportName.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Default file name for the export of an analysis: the name of the analysis, followed by the name of the part that is
/// exported (such as a tab), if any.
nonisolated enum AnalysisExportName {
    private static let invalidCharacters = CharacterSet(charactersIn: "/\\:*?\"<>|")
        .union(.controlCharacters)
        .union(.newlines)

    /// - Parameters:
    ///   - analysis: localized name of the analysis.
    ///   - part: localized name of the exported part; ignored if empty or equal to the name of the analysis.
    /// - Returns: the name without file extension.
    static func baseName(analysis: String, part: String? = nil) -> String {
        let name = clean(analysis)
        guard let part = part.map(clean), !part.isEmpty,
              part.caseInsensitiveCompare(name) != .orderedSame else { return name }
        return "\(name) - \(part)"
    }

    private static func clean(_ text: String) -> String {
        text.components(separatedBy: invalidCharacters)
            .joined(separator: " ")
            .split(separator: " ")
            .joined(separator: " ")
    }
}
