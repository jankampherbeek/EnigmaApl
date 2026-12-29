// UnaspectWorker.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

// MARK: - Result types

/// Count of unaspected occurrences for one factor, split by data group.
public nonisolated struct UnaspectCount: Sendable {
    public let factor: Factors
    public let dataCount: Int
    public let controlCount: Int
}

/// Full result of an `UnaspectWorker` run.
public nonisolated struct UnaspectResult: Sendable {
    public let counts: [UnaspectCount]
    public let skippedRecords: Int
}

// MARK: - Errors

public nonisolated enum UnaspectWorkerError: Error {
    case eclipticalNotEnabled
    case fileNotMapped
    case noAspectsConfigured
}

// MARK: - Worker

/// Reads `results.bin` and counts how many times each enabled factor is unaspected —
/// i.e. forms no aspect (within orb) with any other enabled factor — separately for
/// real-data and control-group records.
///
/// The maximum orb per combination is the same as for the aspects inquiry:
/// `baseOrb × aspect orb fraction × max(orb fraction factor 1, orb fraction factor 2)`.
public nonisolated struct UnaspectWorker {

    private let binaryFile: ResultsBinaryFile
    private let config: ResearchConfig
    private let aspectAngles: [Double]
    /// Orb fraction (orb percentage / 100) per aspect, in the same order as `aspectAngles`.
    private let aspectOrbFractions: [Double]
    /// Orb fraction (orb percentage / 100) per factor. Missing factors use 1.0.
    private let factorOrbFractions: [Factors: Double]
    /// Base orb in degrees.
    private let baseOrb: Double

    public init(binaryFile: ResultsBinaryFile, config: ResearchConfig,
                aspectAngles: [Double], aspectOrbFractions: [Double],
                factorOrbFractions: [Factors: Double], baseOrb: Double) {
        self.binaryFile = binaryFile
        self.config = config
        self.aspectAngles = aspectAngles
        self.aspectOrbFractions = aspectOrbFractions
        self.factorOrbFractions = factorOrbFractions
        self.baseOrb = baseOrb
    }

    public func run() throws -> UnaspectResult {
        guard config.useEcliptical else { throw UnaspectWorkerError.eclipticalNotEnabled }
        guard !aspectAngles.isEmpty else { throw UnaspectWorkerError.noAspectsConfigured }

        let layouts = config.factorLayoutsInStandardOrder
        let recordCount = Int(binaryFile.recordCount)
        let n = layouts.count

        var dataCounts    = [Int](repeating: 0, count: n)
        var controlCounts = [Int](repeating: 0, count: n)
        var skipped = 0
        let implicit = (0..<n).map { i in (0..<n).map { j in ImplicitAspects.isImplicit(layouts[i].factor, layouts[j].factor) } }
        let factorFractions = layouts.map { factorOrbFractions[$0.factor] ?? 1.0 }
        let aspectFractions = aspectAngles.indices.map { $0 < aspectOrbFractions.count ? aspectOrbFractions[$0] : 1.0 }

        for position in 0..<recordCount {
            guard let (_, isData, regionData) = try? binaryFile.read(at: position) else {
                skipped += 1; continue
            }

            var longitudes = [Double?](repeating: nil, count: n)
            for (fi, layout) in layouts.enumerated() {
                guard layout.hasEcliptical else { continue }
                guard let lon = readDouble(from: regionData, at: layout.byteOffset) else { continue }
                longitudes[fi] = ((lon.truncatingRemainder(dividingBy: 360)) + 360)
                    .truncatingRemainder(dividingBy: 360)
            }

            for i in 0..<n {
                guard let lonI = longitudes[i] else { continue }
                let isUnaspected = !layouts.indices.contains { j in
                    guard j != i, !implicit[i][j], let lonJ = longitudes[j] else { return false }
                    let arc = shortestArc(lonI, lonJ)
                    let factorFraction = max(factorFractions[i], factorFractions[j])
                    return aspectAngles.indices.contains { k in
                        abs(arc - aspectAngles[k]) <= baseOrb * factorFraction * aspectFractions[k]
                    }
                }
                if isUnaspected {
                    if isData { dataCounts[i] += 1 }
                    else       { controlCounts[i] += 1 }
                }
            }
        }

        let counts = layouts.enumerated().map { (fi, layout) in
            UnaspectCount(factor: layout.factor,
                          dataCount: dataCounts[fi],
                          controlCount: controlCounts[fi])
        }
        return UnaspectResult(counts: counts, skippedRecords: skipped)
    }

    private func shortestArc(_ a: Double, _ b: Double) -> Double {
        let diff = abs(a - b).truncatingRemainder(dividingBy: 360)
        return diff > 180 ? 360 - diff : diff
    }
}
