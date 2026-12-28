// ResearchPeriodTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import Foundation
@testable import EnigmaApl

/// Research with charts outside the calculable period of a factor: that factor is not counted for these charts.
@MainActor
@Suite(.tags(.integration))
struct ResearchPeriodTests {

    private func config(_ inquiry: Inquiries) throws -> ResearchConfig {
        ResearchConfig(
            enabledFactorIds: [Factors.sun.rawValue, Factors.chiron.rawValue],
            inquiryId: inquiry.rawValue,
            houseSystemId: HouseSystems.placidus.rawValue,
            calculationConfigJson: String(data: try JSONEncoder().encode(CalculationConfig()), encoding: .utf8)!)
    }

    /// Calculates two charts, for 1950 and for 100 CE, and returns the results.
    private func calculate(_ config: ResearchConfig, _ analyse: (ResultsBinaryFile) throws -> Void) async throws {
        _ = SEWrapperTestCoordinator.shared.getSEWrapper()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("EnigmaResearch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            let db = try ResearchDbManager(folderPath: folder.path)
            for (id, year) in [(1, 1950), (2, 100)] {
                try db.insert(ResearchInputRecord(id: id, isData: true, geoLat: 52.0, geoLon: 7.0, year: year, month: 6, day: 1,
                                                  hour: 12, minute: 0, second: 0, offset: 0.0))
            }
        }
        let progress = await PipelineRunner.run(path: folder.path, config: config, onProgress: { _ in })
        #expect(progress.recordsDone == 2)
        try analyse(try ResultsBinaryFile.open(at: folder.path))
    }

    @Test func factorsInSignsCountsOnlyCalculablePositions() async throws {
        let config = try config(.factorsInSigns)
        try await calculate(config) { file in
            let result = try FactorsInSignsWorker(binaryFile: file, config: config).run()
            #expect(result.distributions.map { $0.signCounts.reduce(0) { $0 + $1.dataCount } } == [2, 1])
        }
    }

    /// All selectable factors have the same positions as in a chart; none of them is left at 0 degrees.
    /// Zero Aries is not available in a sidereal zodiac.
    @Test(arguments: [(Inquiries.factorsInSigns, Ayanamshas.tropical, ProjectionTypes.twoDimensional),
                      (.factorsInSigns, .lahiri, .obliqueLongitude), (.parallels, .lahiri, .twoDimensional)])
    func allFactorsHaveTheSamePositionsAsInAChart(inquiry: Inquiries, ayanamsha: Ayanamshas, projection: ProjectionTypes) async throws {
        let factors = Factors.selectableCases.filter { $0 != .earth }
        let config = ResearchConfig(
            enabledFactorIds: factors.map(\.rawValue), inquiryId: inquiry.rawValue, houseSystemId: HouseSystems.placidus.rawValue,
            calculationConfigJson: String(data: try JSONEncoder().encode(
                CalculationConfig(ayanamsha: ayanamsha, projectionType: projection)), encoding: .utf8)!)
        let longitudeOnly: Set<Factors> = [.persephoneCarteret, .vulcanusCarteret, .apogeeDuval, .priapusDuval]
        try await calculate(config) { file in
            let seWrapper = SEWrapperTestCoordinator.shared.getSEWrapper()
            let data = try file.read(at: 0).data
            let jd = seWrapper.julianDay(date: AstronomicalDate(Year: 1950, Month: 6, Day: 1), time: AstronomicalTime(HourDecimal: 12.0))
            let chart = AstronCalcOrchestrator.PerformCalculation(CalcRequest(
                JulianDay: jd, FactorsToUse: factors, HouseSystem: Int(HouseSystems.placidus.seId.asciiValue ?? 80),
                Latitude: 52.0, Longitude: 7.0, Height: 0.0, calculationConfig: CalculationConfig(ayanamsha: ayanamsha)
            ), seWrapper: seWrapper).Coordinates
            for layout in config.factorLayouts {
                guard layout.factor.isMeaningful(in: ayanamsha) else {
                    #expect(chart[layout.factor] == nil)
                    #expect(readDouble(from: data, at: layout.byteOffset) == nil, "\(layout.factor)")
                    continue
                }
                let position = try #require(chart[layout.factor])
                let expected = config.useEcliptical ? position.ecliptical[0] : position.equatorial[0]
                let main = readDouble(from: data, at: layout.byteOffset)
                let deviation = readDouble(from: data, at: layout.byteOffset + 8)
                if config.useEquatorial && longitudeOnly.contains(layout.factor) {
                    #expect(deviation == nil, "\(layout.factor)")
                    continue
                }
                #expect(abs(try #require(main) - expected.mainPos) < 1e-4, "\(layout.factor)")
                #expect(abs(try #require(deviation) - expected.deviation) < 1e-4, "\(layout.factor)")
            }
        }
    }

    @Test func otherInquiriesIgnoreMissingPositions() async throws {
        let unaspect = try config(.unaspect)
        try await calculate(unaspect) { file in
            let result = try UnaspectWorker(binaryFile: file, config: unaspect, aspectAngles: [0.0], aspectOrbFractions: [1.0],
                                            factorOrbFractions: [:], baseOrb: 0.0).run()
            #expect(result.counts.map(\.dataCount) == [2, 1])
        }
        let parallels = try config(.parallels)
        try await calculate(parallels) { file in
            let result = try ParallelsWorker(binaryFile: file, config: parallels, orb: 200.0).run()
            #expect(result.counts.map(\.dataCount) == [1, 1])
        }
    }
}
