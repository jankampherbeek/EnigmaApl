// FactorOrderTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import Testing

@testable import EnigmaApl

struct FactorOrderTests {

    @Test func factorsAreReturnedInStandardOrder() {
        let selected: [Factors] = [.pluto, .moon, .chiron, .sun, .mars]
        #expect(Factors.inStandardOrder(selected) == [.sun, .moon, .mars, .pluto, .chiron])
    }

    @Test func standardOrderOfAllFactors() {
        let expected: [Factors] = [
            .sun, .moon, .mercury, .venus, .earth, .mars, .jupiter, .saturn, .uranus, .neptune, .pluto,
            .northNode, .southNode, .chiron, .pholus, .ceres, .pallas, .juno, .vesta, .hygieia, .astraea,
            .nessus, .eris, .huya, .varuna, .ixion, .quaoar, .haumea, .orcus, .makemake, .sedna, .cupidoUra,
            .hadesUra, .zeusUra, .kronosUra, .apollonUra, .admetosUra, .vulcanusUra, .poseidonUra,
            .persephoneRam, .hermesRam, .demeterRam, .isis, .persephoneCarteret, .vulcanusCarteret, .apogeeMean,
            .apogeeKoch, .apogeeInterpolated, .apogeeDuval, .priapus, .priapusKoch, .priapusInterpolated,
            .priapusDuval, .blackSun, .diamond, .dragon, .beast, .ascendant, .mc, .eastPoint, .vertex,
            .zeroAries, .parsfortuna, .logTimeScale, .agePoint
        ]
        #expect(Factors.allCases == expected)
        #expect(Factors.allCases.map(\.standardIndex) == Array(0..<expected.count))
    }

    /// The raw values are stored in configurations and research projects.
    @Test func rawValuesAreUnchanged() {
        #expect(Factors.southNode.rawValue == 54)
        #expect(Factors.vulcanusUra.rawValue == 23)
        #expect(Factors.pholus.rawValue == 26)
        #expect(Factors.apogeeDuval.rawValue == 58)
    }

    /// The order of storage in results.bin is part of the file format.
    @Test func researchFilesKeepTheirLayout() {
        let config = ResearchConfig(enabledFactorIds: [0, 11, 13, 25, 54], inquiryId: Inquiries.aspects.rawValue,
                                    houseSystemId: 0, calculationConfigJson: "{}")
        #expect(config.factorLayouts.map(\.factor) == [.sun, .northNode, .chiron, .eris, .southNode])
        #expect(config.enabledFactors == [.sun, .northNode, .southNode, .chiron, .eris])
        #expect(config.factorLayoutsInStandardOrder.map(\.factor) == config.enabledFactors)
        #expect(config.factorLayoutsInStandardOrder.map(\.byteOffset) == [0, 40, 160, 80, 120])
    }

    /// Configurations that were saved in the former order are read in the standard order.
    @Test func savedConfigurationsAreReadInStandardOrder() throws {
        let factors = Data(#"{"factorSettings":[{"factor":13,"isUsed":true,"isDrawn":true,"orbPercentage":75},{"factor":54,"isUsed":false,"isDrawn":false,"orbPercentage":50}]}"#.utf8)
        let factorConfig = try JSONDecoder().decode(FactorConfig.self, from: factors)
        #expect(factorConfig.factorSettings.map(\.factor) == [.southNode, .chiron])
        #expect(factorConfig.factorSettings.map(\.isUsed) == [false, true])

        let transits = try JSONDecoder().decode(TransitsConfig.self, from: Data(#"{"factors":[0,13,11],"orb":2}"#.utf8))
        #expect(transits.factors == [.sun, .northNode, .chiron])
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(transits)) as? [String: Any]
        #expect(encoded?["factors"] as? [Int] == [0, 11, 13])
    }

    @Test func standardOrderOfNoFactorsIsEmpty() {
        #expect(Factors.inStandardOrder([]).isEmpty)
    }
}
