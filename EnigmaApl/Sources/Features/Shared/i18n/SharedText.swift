// SharedText.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// Localized texts that are used on many screens, such as the labels of the toolbar buttons.
/// Resolved from Shared.strings.
nonisolated enum SharedText {
    static func text(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Shared", bundle: .main, comment: "")
    }

    static var ok: String        { text(SharedKeys.ok) }
    static var cancel: String    { text(SharedKeys.cancel) }
    static var help: String      { text(SharedKeys.help) }
    static var export: String    { text(SharedKeys.export) }
    static var exportPDF: String { text(SharedKeys.exportPDF) }

    /// Label for the button that switches between color and black and white.
    static func blackWhite(isOn: Bool) -> String { text(isOn ? SharedKeys.toColor : SharedKeys.toBlackWhite) }

    /// Label for the button that shows or hides the aspects.
    static func aspects(areHidden: Bool) -> String { text(areHidden ? SharedKeys.showAspects : SharedKeys.hideAspects) }

    /// Label for the button that shows or hides what depends on the time.
    static func time(isHidden: Bool) -> String { text(isHidden ? SharedKeys.showTime : SharedKeys.hideTime) }
}
