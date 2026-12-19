// SolarReturnConfigTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

struct SolarReturnConfigTests {

    @Test("SolarReturnConfig: default values are correct")
    func testDefaultValues() {
        let config = SolarReturnConfig()
        #expect(config.orb == 1.0)
        #expect(config.method == .tropicalParallax)
        #expect(config.location == .birth)
    }

    @Test("SolarMethod: all cases accepted")
    func testAllSolarMethods() {
        for method in SolarMethod.allCases {
            let config = SolarReturnConfig(method: method)
            #expect(config.method == method)
        }
    }

    @Test("SolarMethod: raw values are correct")
    func testSolarMethodRawValues() {
        #expect(SolarMethod.tropicalParallax.rawValue == 0)
        #expect(SolarMethod.tropicalNoParallax.rawValue == 1)
        #expect(SolarMethod.siderealParallax.rawValue == 2)
        #expect(SolarMethod.siderealNoParallax.rawValue == 3)
    }

    @Test("SolarLocation: all cases accepted")
    func testAllSolarLocations() {
        for location in SolarLocation.allCases {
            let config = SolarReturnConfig(location: location)
            #expect(config.location == location)
        }
    }

    @Test("SolarLocation: raw values are correct")
    func testSolarLocationRawValues() {
        #expect(SolarLocation.birth.rawValue == 0)
        #expect(SolarLocation.relocateResidence.rawValue == 2)
    }

    @Test("SolarReturnConfig: encodes and decodes correctly")
    func testCodableRoundtrip() throws {
        let original = SolarReturnConfig(orb: 2.0, method: .siderealParallax, location: .relocateResidence)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(SolarReturnConfig.self, from: data)
        #expect(decoded.orb == original.orb)
        #expect(decoded.method == original.method)
        #expect(decoded.location == original.location)
    }

    @Test("SolarLocation: obsolete raw value 1 (relocate birthday) is read as birth")
    func testObsoleteLocationDecodesAsBirth() throws {
        let json = #"{"orb":1.0,"method":0,"location":1}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(SolarReturnConfig.self, from: json)
        #expect(decoded.location == .birth)
    }

    @Test("SolarMethod: sidereal and parallax flags")
    func testSolarMethodFlags() {
        #expect(!SolarMethod.tropicalParallax.isSidereal && SolarMethod.tropicalParallax.usesParallax)
        #expect(!SolarMethod.tropicalNoParallax.isSidereal && !SolarMethod.tropicalNoParallax.usesParallax)
        #expect(SolarMethod.siderealParallax.isSidereal && SolarMethod.siderealParallax.usesParallax)
        #expect(SolarMethod.siderealNoParallax.isSidereal && !SolarMethod.siderealNoParallax.usesParallax)
    }
}
