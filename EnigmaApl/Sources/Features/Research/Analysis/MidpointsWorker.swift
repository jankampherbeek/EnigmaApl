// MidpointsWorker.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

// MARK: - Result types

/// Count of an occupied midpoint (factorA/factorB midpoint occupied by factorC).
public nonisolated struct MidpointCount: Sendable {
    public let factorA: Factors
    public let factorB: Factors
    public let occupant: Factors
    public let dialSize: Int        // 360, 90, or 45
    public let dataCount: Int
    public let controlCount: Int
}

/// Full result of a `MidpointsWorker` run.
public nonisolated struct MidpointsResult: Sendable {
    public let counts: [MidpointCount]
    public let skippedRecords: Int
}

// MARK: - Errors

public nonisolated enum MidpointsWorkerError: Error {
    case eclipticalNotEnabled
    case fileNotMapped
    case noDialSizesConfigured
}

// MARK: - Worker

/// Reads `results.bin` and counts occupied midpoints on one or more dial sizes.
///
/// For a given dial `d` (360, 90, or 45): compute the midpoint of factorA and factorB in 360°
/// as `(lonA + lonB) / 2`, reduce it modulo `d`, and check if factorC's longitude (also reduced
/// modulo `d`) is within `orb` of that midpoint. Both the midpoint and the opposite point count:
/// in the 360° dial the opposite point is checked separately, in the 90° and 45° dials it
/// coincides with the midpoint.
public nonisolated struct MidpointsWorker {

    private let binaryFile: ResultsBinaryFile
    private let config: ResearchConfig
    private let dialSizes: [Int]
    private let orbsPerDialSize: [Int: Double]

    public init(binaryFile: ResultsBinaryFile, config: ResearchConfig,
                dialSizes: [Int], orbsPerDialSize: [Int: Double]) {
        self.binaryFile = binaryFile
        self.config = config
        self.dialSizes = dialSizes
        self.orbsPerDialSize = orbsPerDialSize
    }

    public func run() throws -> MidpointsResult {
        guard config.useEcliptical else { throw MidpointsWorkerError.eclipticalNotEnabled }
        guard !dialSizes.isEmpty   else { throw MidpointsWorkerError.noDialSizesConfigured }

        let layouts = config.factorLayoutsInStandardOrder
        let recordCount = Int(binaryFile.recordCount)
        let n = layouts.count

        // Key: (indexA, indexB, indexC, dialIndex) → (dataCount, controlCount)
        var dataCounts    = [FourKey: Int]()
        var controlCounts = [FourKey: Int]()
        var skipped = 0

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

            for (di, dial) in dialSizes.enumerated() {
                let d = Double(dial)
                let orb = orbsPerDialSize[dial] ?? 1.5
                for a in 0..<n {
                    guard let lonA = longitudes[a] else { continue }
                    for b in (a + 1)..<n {
                        guard let lonB = longitudes[b] else { continue }
                        // The midpoint is calculated in 360° and only then reduced to the dial.
                        // In the 360° dial the opposite point (midpoint + 180°) is also checked.
                        // In the 90° and 45° dials the opposite point coincides with the midpoint
                        // after reduction, so it is included automatically. Reducing the longitudes
                        // before averaging would add a spurious point at half the dial size.
                        let mid1 = ((lonA + lonB) / 2).truncatingRemainder(dividingBy: d)
                        let mid2: Double? = dial == 360 ? (mid1 + 180).truncatingRemainder(dividingBy: 360) : nil
                        for c in 0..<n {
                            guard let lonC = longitudes[c] else { continue }
                            let rc = lonC.truncatingRemainder(dividingBy: d)
                            var deviation = min(abs(rc - mid1), d - abs(rc - mid1))
                            if let mid2 {
                                deviation = min(deviation, min(abs(rc - mid2), d - abs(rc - mid2)))
                            }
                            if deviation <= orb {
                                let key = FourKey(a, b, c, di)
                                if isData { dataCounts[key, default: 0] += 1 }
                                else       { controlCounts[key, default: 0] += 1 }
                            }
                        }
                    }
                }
            }
        }

        var counts: [MidpointCount] = []
        for (key, dc) in dataCounts {
            let cc = controlCounts[key, default: 0]
            counts.append(MidpointCount(
                factorA: layouts[key.a].factor,
                factorB: layouts[key.b].factor,
                occupant: layouts[key.c].factor,
                dialSize: dialSizes[key.d],
                dataCount: dc,
                controlCount: cc
            ))
        }
        // Include entries that exist only in control counts
        for (key, cc) in controlCounts where dataCounts[key] == nil {
            counts.append(MidpointCount(
                factorA: layouts[key.a].factor,
                factorB: layouts[key.b].factor,
                occupant: layouts[key.c].factor,
                dialSize: dialSizes[key.d],
                dataCount: 0,
                controlCount: cc
            ))
        }
        return MidpointsResult(counts: counts.sorted {
            if $0.factorA.standardIndex != $1.factorA.standardIndex { return $0.factorA.standardIndex < $1.factorA.standardIndex }
            if $0.factorB.standardIndex != $1.factorB.standardIndex { return $0.factorB.standardIndex < $1.factorB.standardIndex }
            return $0.occupant.standardIndex < $1.occupant.standardIndex
        }, skippedRecords: skipped)
    }
}

private nonisolated struct FourKey: Hashable {
    let a, b, c, d: Int
    init(_ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        self.a = a; self.b = b; self.c = c; self.d = d
    }
}
