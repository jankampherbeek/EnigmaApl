// EphemerisFactorsTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing

@testable import EnigmaApl

struct EphemerisFactorsTests {

    @Test func heliocentricHasEarthButNotTheFactorsOfCarteret() {
        let factors = EphemerisCalculator.availableFactors(for: .helioCentric)
        #expect(factors.contains(.earth) && factors.contains(.mars))
        #expect(!factors.contains(.persephoneCarteret) && !factors.contains(.vulcanusCarteret))
        #expect(AstronCalcOrchestrator.notApplicableFactors(for: .helioCentric).isDisjoint(with: factors))
    }

    @Test func geocentricStillHasTheFactorsOfCarteret() {
        let factors = EphemerisCalculator.availableFactors(for: .geoCentric)
        #expect(factors.contains(.persephoneCarteret) && factors.contains(.vulcanusCarteret))
        #expect(!factors.contains(.earth))
    }
}
