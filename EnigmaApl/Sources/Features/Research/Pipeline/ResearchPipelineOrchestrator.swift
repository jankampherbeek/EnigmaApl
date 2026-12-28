// ResearchPipelineOrchestrator.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Combine
import Foundation

// MARK: - Progress

/// Phases the pipeline moves through in order.
enum PipelinePhase: Sendable {
    case idle
    case readingInput
    case calculating
    case writingResults
    case completed
    case failed(Error)
}

/// Snapshot of pipeline progress, published on the main actor.
struct PipelineProgress: Sendable, Equatable {
    static func == (lhs: PipelineProgress, rhs: PipelineProgress) -> Bool {
        lhs.recordsDone == rhs.recordsDone
            && lhs.totalRecords == rhs.totalRecords
            && lhs.phaseTag == rhs.phaseTag
    }
    /// String tag used for equality — avoids comparing associated values on `PipelinePhase`.
    private var phaseTag: String {
        switch phase {
        case .idle:           return "idle"
        case .readingInput:   return "readingInput"
        case .calculating:    return "calculating"
        case .writingResults: return "writingResults"
        case .completed:      return "completed"
        case .failed:         return "failed"
        }
    }
    let phase: PipelinePhase
    let recordsDone: Int
    let totalRecords: Int

    var fraction: Double {
        totalRecords > 0 ? Double(recordsDone) / Double(totalRecords) : 0
    }
}

// MARK: - Errors

enum PipelineError: Error {
    case missingCalculationConfig
    case inputReadFailed(Error)
    case binaryFileCreationFailed(Error)
    case calculationFailed(recordId: Int, underlying: Error)
    case writeFailed(Error)
    case cancelled
}

// MARK: - Orchestrator

/// Runs the full research calculation pipeline for one `ResearchProjectModel`.
///
/// Pipeline flow:
/// 1. Read all `ResearchInputRecord` rows from `horoscope_data.db`
/// 2. Create `results.bin` with the correct header
/// 3. For each record: calculate via Swiss Ephemeris on real OS threads
/// 4. Write each result immediately into `results.bin`
/// 5. Publish `PipelineProgress` updates on the main actor (throttled)
/// 6. Honour cancellation between records
@MainActor
final class ResearchPipelineOrchestrator: ObservableObject {

    // MARK: - Published state

    @Published private(set) var progress = PipelineProgress(
        phase: .idle, recordsDone: 0, totalRecords: 0
    )

    // MARK: - Private state

    private var pipelineTask: Task<Void, Never>?
    /// Held separately so cancel() can reach the detached task directly.
    /// Task.detached is unstructured — cancelling the outer Task does not
    /// propagate into it, so we must cancel this handle explicitly.
    private var detachedTask: Task<PipelineProgress, Never>?

    // MARK: - Public API

    /// Starts the pipeline for the given project.
    /// Cancels any previously running pipeline first.
    /// The heavy computation runs on real OS threads via GCD;
    /// progress updates are marshalled back to the main actor.
    func run(project: ResearchProjectModel, config: ResearchConfig) {
        cancel()

        let projectPath = project.path
        let configSnapshot = config

        self.progress = PipelineProgress(phase: .readingInput, recordsDone: 0, totalRecords: 0)

        pipelineTask = Task { [weak self] in
            guard let self else { return }
            await self.runDetached(path: projectPath, config: configSnapshot)
        }
    }

    /// Cancels a running pipeline.
    func cancel() {
        detachedTask?.cancel()
        detachedTask = nil
        pipelineTask?.cancel()
        pipelineTask = nil
    }

    // MARK: - Internal

    private func runDetached(path: String, config: ResearchConfig) async {
        let task = Task.detached(priority: .userInitiated) { [weak self] in
            await PipelineRunner.run(path: path, config: config, onProgress: { p in
                await MainActor.run { [weak self] in self?.progress = p }
            })
        }
        detachedTask = task
        let finalProgress = await task.value
        detachedTask = nil
        self.progress = finalProgress
    }

    @MainActor
    private func publishOnMain(_ p: PipelineProgress) {
        self.progress = p
    }
}

// MARK: - Off-actor pipeline runner

/// Stateless namespace. Runs entirely off the main actor.
/// Progress callbacks hop to the main actor via `MainActor.run`; the loop awaits each one,
/// guaranteeing SwiftUI sees every update (200 hops max for any practical dataset).
enum PipelineRunner {

    typealias ProgressCallback = @Sendable (PipelineProgress) async -> Void

    static func run(
        path: String,
        config: ResearchConfig,
        onProgress: @escaping ProgressCallback
    ) async -> PipelineProgress {
        do {
            return try await execute(path: path, config: config, onProgress: onProgress)
        } catch is CancellationError {
            return PipelineProgress(phase: .failed(PipelineError.cancelled),
                                    recordsDone: 0, totalRecords: 0)
        } catch let e as PipelineError {
            if case .cancelled = e {
                return PipelineProgress(phase: .failed(PipelineError.cancelled),
                                        recordsDone: 0, totalRecords: 0)
            }
            return PipelineProgress(phase: .failed(e), recordsDone: 0, totalRecords: 0)
        } catch {
            return PipelineProgress(phase: .failed(error), recordsDone: 0, totalRecords: 0)
        }
    }

    private static func execute(
        path: String,
        config: ResearchConfig,
        onProgress: @escaping ProgressCallback
    ) async throws -> PipelineProgress {

        guard let calcConfig = config.calculationConfig else {
            throw PipelineError.missingCalculationConfig
        }

        // ── Phase 1: Read input ──────────────────────────────────────────────
        let inputRecords: [ResearchInputRecord]
        do {
            let db = try ResearchDbManager(folderPath: path)
            inputRecords = try db.fetchAll()
        } catch {
            throw PipelineError.inputReadFailed(error)
        }

        let total = inputRecords.count
        guard total > 0 else {
            return PipelineProgress(phase: .completed, recordsDone: 0, totalRecords: 0)
        }

        // ── Phase 2: Create results.bin ──────────────────────────────────────
        let resultsBinURL = URL(fileURLWithPath: path, isDirectory: true)
            .appendingPathComponent("results.bin")
        try? FileManager.default.removeItem(at: resultsBinURL)

        do {
            _ = try ResultsBinaryFile.create(at: path, config: config, recordCount: UInt64(total))
        } catch {
            throw PipelineError.binaryFileCreationFailed(error)
        }

        // ── Phase 3 + 4: Serial calculation + write (libswe is not thread-safe) ─
        await onProgress(PipelineProgress(phase: .calculating, recordsDone: 0, totalRecords: total))

        let layouts    = config.factorLayouts
        let recordSize = config.recordSize

        // Pre-compute SE flags once — they are constant across all records.
        let eclFlags = SEFlags.defineFlags(calculationConfig: calcConfig, coordSystem: .ecliptical)
        let eqFlags  = SEFlags.defineFlags(calculationConfig: calcConfig, coordSystem: .equatorial)

        // House system as the ASCII int that swe_houses expects (e.g. 'P'=80 for Placidus).
        let houseSystemInt = Int(config.houseSystem.seId.asciiValue ?? 80)

        // Flags derived from config — evaluated once, used per-record.
        let isTopocentric = calcConfig.observerPosition == .topoCentric
        let isSidereal    = calcConfig.ayanamsha != .tropical
        let notApplicable = AstronCalcOrchestrator.notApplicableFactors(for: calcConfig.observerPosition)
        let derivedFactors = layouts.map(\.factor).filter { isDerived($0) && !notApplicable.contains($0) }
        // Lunar node: mean node = SE id 10, true node = SE id 11.
        let northNodeSeId = calcConfig.lunarNodeType == .trueNode ? 11 : 10

        let seWrapper = SEWrapper()

        guard let handle = try? FileHandle(forWritingTo: resultsBinURL) else {
            throw PipelineError.binaryFileCreationFailed(
                ResultsBinaryFileError.cannotOpenFile(resultsBinURL.path))
        }
        defer { try? handle.close() }

        let updateInterval = max(100, total / 200)
        var lastPublished  = 0

        let kRecordPrefix = 16

        // Every record starts as this empty record: an empty prefix and a data region in which
        // all positions are marked as not available (NaN).
        var emptyRecord = [UInt8](repeating: 0, count: recordSize)
        for offset in stride(from: kRecordPrefix, to: recordSize - 7, by: 8) {
            withUnsafeBytes(of: Double.nan.bitPattern.littleEndian) {
                emptyRecord.replaceSubrange(offset..<offset + 8, with: $0)
            }
        }
        var bytes = emptyRecord

        let kBytesPerCoord = 40   // 5 Doubles × 8 bytes
        let kHeaderSize    = 256

        for (index, record) in inputRecords.enumerated() {
            try Task.checkCancellation()

            // ── Reset record ──────────────────────────────────────────────────
            bytes = emptyRecord
            var rid = Int64(record.id).littleEndian
            withUnsafeMutableBytes(of: &rid) { bytes.replaceSubrange(0..<8, with: $0) }
            bytes[8] = record.isData ? 1 : 0

            // ── Julian Day ────────────────────────────────────────────────────
            let utHour = (Double(record.hour) + Double(record.minute) / 60.0
                         + Double(record.second) / 3600.0) - record.offset
            let date   = AstronomicalDate(Year: record.year, Month: record.month, Day: record.day)
            let julDay = seWrapper.julianDay(date: date, time: AstronomicalTime(HourDecimal: utHour))

            // Hold the lock for the whole record: the ayanamsha and the topocentric position are global in the SE.
            // Between records other calculations can run, so set both for every record.
            SEWrapper.locked {
                if isSidereal {
                    seWrapper.setAyanamsha(idAyanamsha: calcConfig.ayanamsha.seId)
                }
                if isTopocentric {
                    seWrapper.setTopocentric(geoLon: record.geoLon, geoLat: record.geoLat, height: 0)
                }

                // ── Per-factor calculation + write ────────────────────────────────
                let derivedPositions = derivedPositions(
                    derivedFactors.filter { $0.isCalculable(at: julDay) }, julianDay: julDay, record: record,
                    houseSystem: houseSystemInt, config: calcConfig, seWrapper: seWrapper)
                var byteOffset = kRecordPrefix
                for layout in layouts {
                    // Without a position for this date or observer the values stay 'not available'.
                    guard !notApplicable.contains(layout.factor), layout.factor.isCalculable(at: julDay) else {
                        byteOffset += layout.byteSize
                        continue
                    }
                    switch layout.factor.calculationType {

                    case .CommonSe:
                        // Hot path: direct swe_calc_ut — no intermediate structs,
                        // no Dictionary lookups, no array allocations.
                        // North Node: mean (10) or true (11) per lunarNodeType config.
                        let seId = layout.factor == .northNode ? northNodeSeId : layout.factor.seId
                        if layout.hasEcliptical {
                            if let pos = seWrapper.calculateFactorPosition(
                                    julianDay: julDay,
                                    factor: seId,
                                    flags: eclFlags) {
                                byteOffset = writeCoordBytes(
                                    pos.mainPos, pos.deviation, pos.distance,
                                    pos.mainPosSpeed, pos.deviationSpeed,
                                    into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }
                        if layout.hasEquatorial {
                            if let pos = seWrapper.calculateFactorPosition(
                                    julianDay: julDay,
                                    factor: seId,
                                    flags: eqFlags) {
                                byteOffset = writeCoordBytes(
                                    pos.mainPos, pos.deviation, pos.distance,
                                    pos.mainPosSpeed, pos.deviationSpeed,
                                    into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }

                    case .Mundane:
                        // Asc, MC, EastPoint, Vertex — use swe_houses.
                        // ascmc layout: [0]=Asc, [1]=MC, [2]=ARMC, [3]=Vertex, [4]=EastPoint
                        let ascmcIndex: Int?
                        switch layout.factor.seId {
                        case 700: ascmcIndex = 1   // MC
                        case 701: ascmcIndex = 0   // Ascendant
                        case 702: ascmcIndex = 4   // EastPoint
                        case 703: ascmcIndex = 3   // Vertex
                        default:  ascmcIndex = nil
                        }
                        // Resolve longitudes once — reused by both coordinate blocks.
                        // The ecliptic block uses the zodiac of the configuration (sidereal or tropical);
                        // the equatorial block is always converted from the tropical longitude.
                        var mundaneLong: Double? = nil
                        var mundaneTropicalLong: Double? = nil
                        if layout.hasEcliptical || layout.hasEquatorial,
                           let idx = ascmcIndex,
                           let (_, ascmc) = try? seWrapper.calculateHouses(
                               julianDay: julDay,
                               latitude: record.geoLat,
                               longitude: record.geoLon,
                               houseSystem: houseSystemInt),
                           ascmc.count > idx {
                            mundaneTropicalLong = ascmc[idx]
                            mundaneLong = ascmc[idx]
                            if isSidereal {
                                if let (_, siderealAscmc) = try? seWrapper.calculateHouses(
                                       julianDay: julDay,
                                       latitude: record.geoLat,
                                       longitude: record.geoLon,
                                       houseSystem: houseSystemInt,
                                       sidereal: true),
                                   siderealAscmc.count > idx {
                                    mundaneLong = siderealAscmc[idx]
                                } else {
                                    mundaneLong = nil
                                }
                            }
                        }
                        if layout.hasEcliptical {
                            if let lon = mundaneLong {
                                byteOffset = writeCoordBytes(lon, 0, 0, 0, 0,
                                                             into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }
                        if layout.hasEquatorial {
                            if let lon = mundaneTropicalLong {
                                // Convert ecliptic longitude (latitude = 0) to equatorial
                                // using the true obliquity for this Julian day.
                                let obl = seWrapper.calculateFactorPosition(
                                    julianDay: julDay, factor: -1, flags: 2)?.mainPos ?? 23.4393
                                let (ra, dec) = seWrapper.eclipticToEquatorial(
                                    eclipticCoordinates: [lon, 0.0], obliquity: obl)
                                byteOffset = writeCoordBytes(ra, dec, 0, 0, 0,
                                                             into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }

                    // Fixed stars (future inquiry):
                    //     // swe_fixstar2_ut — needs star name lookup table

                    default:
                        guard let derived = derivedPositions[layout.factor] else {
                            byteOffset += layout.byteSize
                            continue
                        }
                        if layout.hasEcliptical {
                            if let pos = derived.ecliptical.first {
                                byteOffset = writeCoordBytes(
                                    pos.mainPos, pos.deviation, pos.distance,
                                    pos.mainPosSpeed, pos.deviationSpeed,
                                    into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }
                        if layout.hasEquatorial {
                            if hasEquatorialPosition(layout.factor), let pos = derived.equatorial.first {
                                byteOffset = writeCoordBytes(
                                    pos.mainPos, pos.deviation, pos.distance,
                                    pos.mainPosSpeed, pos.deviationSpeed,
                                    into: &bytes, at: byteOffset)
                            } else { byteOffset += kBytesPerCoord }
                        }
                    }
                }
            }

            // ── Write to file (pwrite: single syscall, no seek needed) ────────
            let fileOffset = off_t(kHeaderSize + index * recordSize)
            bytes.withUnsafeBytes { ptr in
                _ = Darwin.pwrite(handle.fileDescriptor,
                                  ptr.baseAddress!, recordSize,
                                  fileOffset)
            }

            let done = index + 1
            if done - lastPublished >= updateInterval || done == total {
                lastPublished = done
                let snapshot = PipelineProgress(
                    phase: .calculating, recordsDone: done, totalRecords: total)
                await onProgress(snapshot)
            }
        }

        return PipelineProgress(phase: .completed, recordsDone: total, totalRecords: total)
    }

    // MARK: - Derived factors

    /// Factors that Swiss Ephemeris or the house calculation do not give directly, e.g. South Node, Priapus,
    /// Black Sun and Fortuna.
    private static func isDerived(_ factor: Factors) -> Bool {
        factor.calculationType != .CommonSe && factor.calculationType != .Mundane
    }

    /// Longitude-only formulas: latitude is unknown, so there is no right ascension or declination.
    private static func hasEquatorialPosition(_ factor: Factors) -> Bool {
        factor != .priapusDuval && factor.calculationType != .CommonFormulaLongitude
    }

    /// Positions of the selected derived factors, from the same calculation as the charts. Like the other
    /// factors in research they are always calculated without the oblique longitude projection.
    private static func derivedPositions(_ derivedFactors: [Factors], julianDay: Double, record: ResearchInputRecord,
                                         houseSystem: Int, config: CalculationConfig,
                                         seWrapper: SEWrapper) -> [Factors: FullFactorPosition] {
        guard !derivedFactors.isEmpty else { return [:] }
        var factors = derivedFactors
        // Lots are calculated from the Sun and the Moon.
        if factors.contains(where: { $0.calculationType == .Lots }) { factors += [.sun, .moon] }
        let chartConfig = CalculationConfig(
            houseSystem: config.houseSystem, ayanamsha: config.ayanamsha, observerPosition: config.observerPosition,
            projectionType: .twoDimensional, lunarNodeType: config.lunarNodeType, lotsType: config.lotsType)
        return AstronCalcOrchestrator.PerformCalculation(CalcRequest(
            JulianDay: julianDay, FactorsToUse: factors, HouseSystem: houseSystem,
            Latitude: record.geoLat, Longitude: record.geoLon, Height: 0.0, calculationConfig: chartConfig
        ), seWrapper: seWrapper).Coordinates
    }

    // MARK: - Byte-writing helper

    /// Writes five IEEE-754 little-endian doubles into `buf` starting at `offset`.
    /// Returns the next write position.
    @inline(__always)
    private static func writeCoordBytes(
        _ v0: Double, _ v1: Double, _ v2: Double, _ v3: Double, _ v4: Double,
        into buf: inout [UInt8], at offset: Int
    ) -> Int {
        var o = offset
        for v in [v0, v1, v2, v3, v4] {
            var le = v.bitPattern.littleEndian
            withUnsafeMutableBytes(of: &le) { buf.replaceSubrange(o..<o+8, with: $0) }
            o += 8
        }
        return o
    }
}

