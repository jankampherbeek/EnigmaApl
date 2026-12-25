// FactorOrderTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing

@testable import EnigmaApl

struct FactorOrderTests {

    @Test func factorsAreReturnedInStandardOrder() {
        let selected: [Factors] = [.pluto, .moon, .chiron, .sun, .mars]
        #expect(Factors.inStandardOrder(selected) == [.sun, .moon, .mars, .pluto, .chiron])
    }

    @Test func standardOrderOfNoFactorsIsEmpty() {
        #expect(Factors.inStandardOrder([]).isEmpty)
    }
}
