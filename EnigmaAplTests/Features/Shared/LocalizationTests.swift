// LocalizationTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Testing
@testable import EnigmaApl

/// All texts for the user exist in all four languages.
@MainActor
struct LocalizationTests {

    private static let languages = ["nl", "en", "de", "fr"]

    private static let tables: [String] = {
        guard let path = Bundle.main.path(forResource: "nl", ofType: "lproj"),
              let files = try? FileManager.default.contentsOfDirectory(atPath: path) else { return [] }
        return files.filter { $0.hasSuffix(".strings") }.sorted()
    }()

    private func texts(_ file: String, _ language: String) throws -> [String: String] {
        let folder = try #require(Bundle.main.url(forResource: language, withExtension: "lproj"))
        return try #require(NSDictionary(contentsOf: folder.appendingPathComponent(file)) as? [String: String])
    }

    private func placeholders(_ text: String) -> [String] {
        text.matches(of: /%(\d+\$)?(\.\d+)?(@|d|ld|lld|f|s)/).map { String($0.output.0) }.sorted()
    }

    @Test func tablesAreFound() {
        #expect(Self.tables.count > 40)
    }

    @Test(arguments: tables)
    func allLanguagesHaveTheSameKeysAndPlaceholders(file: String) throws {
        let dutch = try texts(file, "nl")
        for language in Self.languages.dropFirst() {
            let other = try texts(file, language)
            #expect(Set(other.keys).symmetricDifference(dutch.keys).isEmpty, "\(file) \(language)")
            for (key, text) in dutch {
                #expect(placeholders(other[key] ?? "") == placeholders(text), "\(file) \(language) \(key)")
            }
        }
    }

    @Test func enumKeysHaveATranslation() {
        let keys = RoddenRating.allCases.map(\.rbKey) + Factors.allCases.map(\.localizedName)
            + Aspects.allCases.map(\.rbKey) + HouseSystems.allCases.map(\.localizedName)
        for key in keys {
            #expect(NSLocalizedString(key, comment: "") != key, "\(key)")
        }
    }

    @Test func roddenRatingStartsWithItsCode() {
        for rating in RoddenRating.allCases where rating != .none {
            #expect(NSLocalizedString(rating.rbKey, comment: "").hasPrefix("\(rating.rawValue) - "))
        }
    }

    // MARK: - Texts that were in the code

    @Test func storedDateIsShownInTheLanguageOfTheUser() {
        let ce = NSLocalizedString(YearCountKeys.key(for: .ce), comment: "")
        let dst = NSLocalizedString(DSTOptionKeys.key(for: .dst), comment: "")
        #expect(StoredDateText.localized("1953 CE 01-29 08:37:30 (UT+01:00 DST) Greg.")
            == "1953 \(ce) 01-29 08:37:30 (UT+01:00 \(dst)) \(SharedText.text(SharedKeys.gregorianShort))")
        #expect(StoredDateText.localized("something else") == "something else")
    }

    @Test func invalidDateMentionsTheNumbers() throws {
        let result = AstronomicalDateValidation.validateDateComponents(year: 2023, month: 2, day: 30, gregorian: true)
        let message = try #require(result.message)
        #expect(message.contains("30") && message.contains("28"))
        #expect(!message.contains("shared."))
    }

    @Test func exchangeMessageIsLocalizedWithItsValues() {
        let message = ExchangeMessage.warning(ImportExportKeys.msgQckTruncated, ExchangeMessage.fieldName("name"), 30, 23,
                                              "long", "short", recordNumber: 2, field: "name").message
        #expect(!message.contains("importexport.") && !message.contains("%"))
        for value in [ExchangeMessage.fieldName("name"), "30", "23", "'long'", "'short'"] {
            #expect(message.contains(value))
        }
        #expect(ExchangeMessage.fieldName("lastName") != "lastName")
    }
}
