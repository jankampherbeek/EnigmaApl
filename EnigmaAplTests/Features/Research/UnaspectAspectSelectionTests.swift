// UnaspectAspectSelectionTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// The inquiry Unaspected only checks the aspects that are in use in the configuration.
@MainActor
struct UnaspectAspectSelectionTests {

    /// Counts for one chart with Sun and Moon at a distance of 45 degrees.
    private func counts(_ aspectConfig: AspectConfig) throws -> [Int] {
        let config = ResearchConfig(
            enabledFactorIds: [Factors.sun.rawValue, Factors.moon.rawValue],
            inquiryId: Inquiries.unaspect.rawValue,
            houseSystemId: HouseSystems.placidus.rawValue,
            calculationConfigJson: "{}",
            enabledAspectIds: aspectConfig.usedAspectIds,
            unaspectOrbOverride: 3.0)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("EnigmaUnaspect-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        func position(_ longitude: Double) -> FullFactorPosition {
            FullFactorPosition(ecliptical: [MainAstronomicalPosition(mainPos: longitude, deviation: 0, distance: 1)],
                               equatorial: [], horizontal: [])
        }
        let file = try ResultsBinaryFile.create(at: folder.path, config: config, recordCount: 1)
        try file.openForWriting()
        try file.write(recordId: 1, isData: true, at: 0, coordinates: [.sun: position(10), .moon: position(55)], config: config)
        file.closeForWriting()

        let result = try AnalysisOrchestrator().runWith(path: folder.path, configJson: try config.toJson(),
                                                        inquiryId: Inquiries.unaspect.rawValue)
        guard case .unaspect(let unaspect) = result else { return [] }
        return unaspect.counts.map(\.dataCount)
    }

    @Test func usedAspectIdsContainsOnlyAspectsInUse() {
        let expected: [Aspects] = [.conjunction, .opposition, .trine, .square, .sextile, .inconjunct]
        #expect(AspectConfig().usedAspectIds == expected.map(\.rawValue).sorted())
    }

    @Test func aspectNotInUseIsIgnored() throws {
        #expect(try counts(AspectConfig()) == [1, 1])
    }

    @Test func aspectInUseIsCounted() throws {
        #expect(try counts(AspectConfig(aspectSettings: [AspectSettings(aspect: .semisquare, isUsed: true, isDrawn: true)])) == [0, 0])
    }
}
