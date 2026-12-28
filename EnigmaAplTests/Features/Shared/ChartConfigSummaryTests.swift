// ChartConfigSummaryTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Testing
@testable import EnigmaApl

/// The line with the most important calculation settings in the result screens.
@MainActor
struct ChartConfigSummaryTests {

    private let special = CalculationConfig(ayanamsha: .lahiri, observerPosition: .topoCentric, projectionType: .obliqueLongitude)

    private func main(_ key: String) -> String { NSLocalizedString(key, bundle: .main, comment: "") }
    private func shared(_ key: String) -> String { NSLocalizedString(key, tableName: "Shared", bundle: .main, comment: "") }
    private func houses(_ system: HouseSystems) -> String {
        String(format: shared(SharedKeys.configHouses), main(system.localizedName))
    }
    private var sidereal: String { String(format: shared(SharedKeys.configSidereal), "Lahiri") }

    @Test func tropicalDoesNotMentionStandardProjection() {
        #expect(ChartConfigSummary.text(for: CalculationConfig())
            == [houses(.placidus), main(ObserverPositions.geoCentric.rbKey), shared(SharedKeys.configTropical)].joined(separator: " · "))
    }

    @Test func siderealMentionsAyanamshaAndObliqueLongitude() {
        #expect(ChartConfigSummary.text(for: special)
            == [houses(.placidus), main(ObserverPositions.topoCentric.rbKey), sidereal,
                main(ProjectionTypes.obliqueLongitude.rbKey)].joined(separator: " · "))
    }

    @Test func basisReplacesSettingsTheScreenDoesNotUse() {
        let geocentric = main(ObserverPositions.geoCentric.rbKey)
        #expect(ChartConfigSummary.text(for: special, houseSystem: .koch, basis: .tropicalGeocentric)
            == [houses(.koch), geocentric, shared(SharedKeys.configTropical)].joined(separator: " · "))
        #expect(ChartConfigSummary.text(for: special, basis: .geocentric)
            == [houses(.placidus), geocentric, sidereal].joined(separator: " · "))
    }

    @Test func severalChartsGiveOneLinePerDifferentSetOfSettings() {
        let text = ChartConfigSummary.text(for: [CalculationConfig(), special, CalculationConfig()])
        #expect(text.split(separator: "\n").count == 2)
    }

    @Test(arguments: ["nl", "en", "de", "fr"])
    func textsExistInAllLanguages(language: String) throws {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        for key in [SharedKeys.configHouses, SharedKeys.configTropical, SharedKeys.configSidereal] {
            let text = bundle.localizedString(forKey: key, value: nil, table: "Shared")
            #expect(text != key)
            #expect(text.contains("%@") == (key != SharedKeys.configTropical))
        }
    }
}
