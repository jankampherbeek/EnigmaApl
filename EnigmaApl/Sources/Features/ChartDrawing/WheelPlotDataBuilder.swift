// WheelPlotDataBuilder.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import SwiftUI

struct WheelPlotDataBuilder {

    /// Builds a WheelPlotData from a FullChart and optional active configuration.
    /// - Parameter cuspLongitudes: When provided, replaces the chart's stored house cusps (e.g. to
    ///   apply a different house system than the one used when the chart was originally calculated).
    static func build(from chart: FullChart, config: UserConfiguration? = nil,
                      cuspLongitudes: [Double]? = nil) -> WheelPlotData {
        let ascLong = chart.HousePositions.ascendant.longitude
        let mcLong  = chart.HousePositions.midheaven.longitude
        let cusps   = cuspLongitudes ?? chart.HousePositions.cusps.map { $0.longitude }
        let hasTime = true  // FullChart always has time; extend later if needed

        var items: [WheelPlotItem] = []
        for (factor, position) in chart.Coordinates {
            guard factor.calculationType != .Mundane,
                  factor.calculationType != .Unknown,
                  !chart.omittedFactors.contains(factor),
                  FactorDisplaySelector.shouldDraw(factor),
                  let eclPos = position.ecliptical.first?.mainPos else { continue }

            let mundane    = WheelGeometry.mundaneAngle(longitude: eclPos, ascendantLongitude: ascLong)
            let glyph      = GlyphSelector.getGlyphForFactor(factor)
            let speed      = position.ecliptical.first?.mainPosSpeed ?? 0.0
            let calcConfig = config?.calculationConfig ?? CalculationConfig()
            let speedType  = SpeedOrchestrator().determine(speed: speed, for: factor, config: calcConfig)
            let text       = positionText(longitude: eclPos, speedType: speedType)

            items.append(WheelPlotItem(
                factor: factor,
                glyph: glyph,
                eclipticLongitude: eclPos,
                mundaneAngle: mundane,
                plotAngle: mundane,
                positionText: text,
                speedType: speedType
            ))
        }

        let resolved = GlyphOverlapResolver.resolve(items)
        let aspectItems = buildAspectItems(chart: chart, planetItems: resolved,
                                           ascLong: ascLong, mcLong: mcLong, config: config)

        return WheelPlotData(
            ascendantLongitude: ascLong,
            mcLongitude: mcLong,
            cuspLongitudes: cusps,
            planetItems: resolved,
            hasTime: hasTime,
            aspectItems: aspectItems
        )
    }

    // MARK: - Aspect items

    private static func buildAspectItems(
        chart: FullChart,
        planetItems: [WheelPlotItem],
        ascLong: Double,
        mcLong: Double,
        config: UserConfiguration?
    ) -> [WheelAspectItem] {
        guard let config else { return [] }

        let foundAspects = AspectsOrchestrator.calculate(
            chart: chart,
            factorConfig: config.factorConfig,
            aspectConfig: config.aspectConfig,
            orbConfig: config.orbConfig
        )
        guard !foundAspects.isEmpty else { return [] }

        // Map factor → mundane angle for drawn planets, plus Ascendant and MC
        // (these are drawn as cusp lines, not as planet items).
        var angleMap: [Factors: Double] = Dictionary(
            uniqueKeysWithValues: planetItems.map { ($0.factor, $0.mundaneAngle) }
        )
        angleMap[.ascendant] = WheelGeometry.mundaneAngle(longitude: ascLong, ascendantLongitude: ascLong)
        angleMap[.mc]        = WheelGeometry.mundaneAngle(longitude: mcLong, ascendantLongitude: ascLong)
        let angles: Set<Factors> = [.ascendant, .mc]

        // Build aspect color lookup from config
        let colorMap: [Aspects: Color] = Dictionary(
            uniqueKeysWithValues: config.aspectConfig.aspectSettings.map {
                ($0.aspect, Color($0.color))
            }
        )

        return foundAspects.compactMap { found in
            guard let angle1 = angleMap[found.factor1],
                  let angle2 = angleMap[found.factor2] else { return nil }
            let color     = colorMap[found.aspect] ?? .gray
            let exactness = found.maxOrb > 0 ? max(0, 1.0 - found.orb / found.maxOrb) : 1.0
            let involvesAngle = angles.contains(found.factor1) || angles.contains(found.factor2)
            return WheelAspectItem(angle1: angle1, angle2: angle2,
                                   color: color, exactness: exactness, aspect: found.aspect,
                                   involvesAngle: involvesAngle)
        }
    }

    // MARK: - Helpers

    /// Degrees°minutes' within the sign, with optional speed abbreviation suffix, e.g. "15°23' R".
    private static func positionText(longitude: Double, speedType: SpeedType) -> String {
        let inSign = longitude.truncatingRemainder(dividingBy: 30.0)
        let totalMin = Int(abs(inSign) * 60)
        let deg = totalMin / 60
        let min = totalMin % 60
        let base = "\(deg)°\(String(format: "%02d", min))'"
        return speedType == .direct ? base : "\(base) \(speedType.abbreviation)"
    }
}
