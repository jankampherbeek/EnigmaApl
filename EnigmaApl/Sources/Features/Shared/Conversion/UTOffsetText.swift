// UTOffsetText.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

/// The stored text for an offset from UT: "+01:00" or, if the offset has seconds, "+00:19:32".
/// "+" means that the local time is later than UT (east of Greenwich).
nonisolated enum UTOffsetText {

    static func text(totalSeconds: Int) -> String {
        let sign = totalSeconds < 0 ? "-" : "+"
        let magnitude = abs(totalSeconds)
        let base = String(format: "%@%02d:%02d", sign, magnitude / 3600, magnitude % 3600 / 60)
        return magnitude % 60 == 0 ? base : base + String(format: ":%02d", magnitude % 60)
    }

    /// The offset in seconds, or nil when the text is not an offset. The seconds in the text are optional.
    static func totalSeconds(_ text: String) -> Int? {
        guard let first = text.first, first == "+" || first == "-" else { return nil }
        let parts = text.dropFirst().split(separator: ":").map { Int($0) }
        guard (2...3).contains(parts.count), let hours = parts[0], let minutes = parts[1] else { return nil }
        guard let seconds = parts.count == 3 ? parts[2] : 0 else { return nil }
        let magnitude = hours * 3600 + minutes * 60 + seconds
        return first == "-" ? -magnitude : magnitude
    }

    /// The total offset in seconds for the fields of an input screen, daylight saving time included.
    static func totalSeconds(hour: Int, minute: Int, second: Int, direction: UTOffsetDirection, dst: DSTOption) -> Int {
        let standard = hour * 3600 + minute * 60 + second
        return (direction == .later ? standard : -standard) + (dst == .dst ? 3600 : 0)
    }
}
