// DecimalFormatTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
@testable import EnigmaApl

struct DecimalFormatTests {

    @Test("Separator: comma for Dutch and French, point for English and German")
    func testSeparatorPerLanguage() {
        #expect(DecimalFormat.separator(forLanguage: "nl") == ",")
        #expect(DecimalFormat.separator(forLanguage: "fr") == ",")
        #expect(DecimalFormat.separator(forLanguage: "en") == ".")
        #expect(DecimalFormat.separator(forLanguage: "de") == ".")
        #expect(DecimalFormat.separator(forLanguage: "nl-NL") == ",")
    }

    @Test("Fixed: explicit separator")
    func testFixedExplicitSeparator() {
        #expect(DecimalFormat.fixed(12.34567, 4, separator: ",") == "12,3457")
        #expect(DecimalFormat.fixed(12.34567, 4, separator: ".") == "12.3457")
        #expect(DecimalFormat.fixed(-0.5, 2, separator: ",") == "-0,50")
        #expect(DecimalFormat.fixed(45.5, 0, separator: ",") == "46")
    }

    @Test("Fixed: uses separator of the UI language")
    func testFixedUsesUiSeparator() {
        #expect(DecimalFormat.fixed(1.25, 2) == "1" + DecimalFormat.separator + "25")
    }

    @Test("Trimmed: removes trailing zeros")
    func testTrimmed() {
        let s = DecimalFormat.separator
        #expect(DecimalFormat.trimmed(2.5, maxDecimals: 4) == "2" + s + "5")
        #expect(DecimalFormat.trimmed(3.0, maxDecimals: 4) == "3")
        #expect(DecimalFormat.trimmed(-0.00001, maxDecimals: 2) == "0")
    }

    @Test("Significant: limits significant digits")
    func testSignificant() {
        let s = DecimalFormat.separator
        #expect(DecimalFormat.significant(22.5, digits: 5) == "22" + s + "5")
        #expect(DecimalFormat.significant(120.0, digits: 5) == "120")
    }

    @Test("Parse: accepts point and comma")
    func testParse() {
        #expect(DecimalFormat.parse("2.5") == 2.5)
        #expect(DecimalFormat.parse("2,5") == 2.5)
        #expect(DecimalFormat.parse(" 7 ") == 7.0)
        #expect(DecimalFormat.parse("abc") == nil)
    }
}
