// GeoCoordinateConversionTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
@testable import EnigmaApl

/// Geographic coordinates are rounded to the nearest second; astronomical positions are truncated.
struct GeoCoordinateConversionTests {

    @Test("Seconds are rounded, with carry", arguments: [
        (52.21833, 52, 13, 6, true),        // 5.988 seconds
        (6.89555, 6, 53, 44, true),         // 43.98 seconds
        (-0.12574, 0, 7, 33, false),        // 32.664 seconds
        (10.0001, 10, 0, 0, true),          // 0.36 seconds
        (51.99999, 52, 0, 0, true)          // 51:59:59.964
    ])
    func componentsAreRounded(value: Double, degrees: Int, minutes: Int, seconds: Int, positive: Bool) {
        let dms = GeoCoordinateConversion.components(fromDecimalDegrees: value)
        #expect(dms.degrees == degrees)
        #expect(dms.minutes == minutes)
        #expect(dms.seconds == seconds)
        #expect(dms.isPositiveDirection == positive)
    }

    @Test("Every combination of minutes and seconds survives the conversion to decimal degrees and back")
    func roundTrip() {
        var differences = 0
        for minutes in 0..<60 {
            for seconds in 0..<60 {
                let value = GeoCoordinateConversion.decimalDegrees(degrees: 52, minutes: minutes, seconds: seconds, isPositiveDirection: false)
                let dms = GeoCoordinateConversion.components(fromDecimalDegrees: value)
                if dms != (52, minutes, seconds, false) { differences += 1 }
            }
        }
        #expect(differences == 0)
    }

    @Test("The text has no sign, and an astronomical position is still truncated")
    func text() {
        #expect(GeoCoordinateConversion.dmsText(fromDecimalDegrees: -52.21833) == "52°13'06\"")
        #expect(PositionInDegreesConversion.DoubleToDms(52.21833) == "52°13'05\"")
    }
}
