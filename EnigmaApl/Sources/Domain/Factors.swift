// Factors.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation

// MARK: - CalculationTypes
/// Methods for the calculation of a factor
/// CommonSE: Calculation of celestial points via the Swiss Ephemeris.
/// CommonElements: Calculation of celestial points based on ecliptical elements.
/// CommonFormula: Calculation of celestial points based on a formula.
/// Mundane: Calculation of mundane points, either via the Swiss Ephemeris of based on a formula.
/// Lots: Calculation of Hellenistic lots.
public nonisolated enum CalculationTypes: Int, CaseIterable, Sendable {
    case Unknown = 0
    case CommonSe = 1
    case CommonElements = 2
    case CommonFormulaLongitude = 3
    case CommonFormulaFull = 4
    case Mundane = 5
    case Lots = 6
    case ZodiacFixed = 7
    case Apsides = 8
}

// MARK: - Factors

/// Factors, lights, planets, mathematical points etc.
///
/// The order of the cases is the standard order in which factors are shown. The raw values do not follow that order:
/// they are stored in configurations and research projects, so an existing raw value should never be changed.
/// Use `standardIndex` to sort factors, not `rawValue`.
public nonisolated enum Factors: Int, CaseIterable, Codable, Sendable {
    case sun = 0
    case moon = 1
    case mercury = 2
    case venus = 3
    case earth = 4
    case mars = 5
    case jupiter = 6
    case saturn = 7
    case uranus = 8
    case neptune = 9
    case pluto = 10
    case northNode = 11
    case southNode = 54
    case chiron = 13
    case pholus = 26
    case ceres = 27
    case pallas = 28
    case juno = 29
    case vesta = 30
    case hygieia = 41
    case astraea = 42
    case nessus = 32
    case eris = 25
    case huya = 33
    case varuna = 34
    case ixion = 35
    case quaoar = 36
    case haumea = 37
    case orcus = 38
    case makemake = 39
    case sedna = 40
    case cupidoUra = 17
    case hadesUra = 18
    case zeusUra = 19
    case kronosUra = 20
    case apollonUra = 21
    case admetosUra = 22
    case vulcanusUra = 23
    case poseidonUra = 24
    case persephoneRam = 14
    case hermesRam = 15
    case demeterRam = 16
    case isis = 31
    case persephoneCarteret = 47
    case vulcanusCarteret = 48
    case apogeeMean = 43
    case apogeeKoch = 44
    case apogeeInterpolated = 45
    case apogeeDuval = 58
    case priapus = 50
    case priapusKoch = 51
    case priapusInterpolated = 60
    case priapusDuval = 59
    case blackSun = 56
    case diamond = 57
    case dragon = 52
    case beast = 53
    case ascendant = 1001
    case mc = 1002
    case eastPoint = 1003
    case vertex = 1004
    case zeroAries = 3001
    case parsfortuna = 4001
    case logTimeScale = 5001
    case agePoint = 5002

    /// Indicates if the calculation of this point can be performed by the Swiss Ephemeris
    var calculationType: CalculationTypes {
        switch self {
        case .sun, .moon, .mercury, .venus, .earth, .mars, .jupiter, .saturn, .uranus, .neptune, .pluto,
                .northNode, .apogeeMean, .apogeeKoch, .chiron, .pholus, .ceres, .pallas, .juno, .vesta,
             .apogeeInterpolated, .cupidoUra, .hadesUra, .zeusUra, .kronosUra, .apollonUra, .admetosUra, .vulcanusUra, .poseidonUra,
             .isis, .eris, .nessus, .huya, .varuna, .ixion, .quaoar, .haumea, .orcus, .makemake, .sedna, .hygieia, .astraea:
            return .CommonSe
        case .persephoneRam, .hermesRam, .demeterRam:
            return .CommonElements
        case .persephoneCarteret, .vulcanusCarteret, .apogeeDuval:
            return .CommonFormulaLongitude
        case .priapus, .priapusKoch, .priapusDuval, .priapusInterpolated, .dragon, .beast, .southNode:
            return .CommonFormulaFull
        case .mc, .ascendant, .eastPoint, .vertex:
            return .Mundane
        case .zeroAries:
            return .ZodiacFixed
        case .parsfortuna:
            return .Lots
        case .blackSun, .diamond:
            return .Apsides
        case .logTimeScale, .agePoint:
            return .CommonFormulaFull
        }
    }
    
    /// Swiss Ephemeris index for this point, honouring the configured lunar node type:
    /// for the North Node this returns 11 (true node) or 10 (mean node).
    func seId(lunarNodeType: LunarNodeTypes) -> Int {
        if self == .northNode { return lunarNodeType == .trueNode ? 11 : 10 }
        return seId
    }

    /// Swiss Ephemeris index for this point
    var seId: Int {
        switch self {
        case .sun: return 0
        case .moon: return 1
        case .mercury: return 2
        case .venus: return 3
        case .mars: return 4
        case .jupiter: return 5
        case .saturn: return 6
        case .uranus: return 7
        case .neptune: return 8
        case .pluto: return 9
        case .northNode: return 10
        case .apogeeMean: return 12
        case .apogeeKoch: return 13
        case .earth: return 14
        case .chiron: return 15
        case .pholus: return 16
        case .ceres: return 17
        case .pallas: return 18
        case .juno: return 19
        case .vesta: return 20
        case .apogeeInterpolated: return 21
  //      case .perigeeInterpolated: return 22
        case .cupidoUra: return 40
        case .hadesUra: return 41
        case .zeusUra: return 42
        case .kronosUra: return 43
        case .apollonUra: return 44
        case .admetosUra: return 45
        case .vulcanusUra: return 46
        case .poseidonUra: return 47
        case .isis: return 48
        case .eris: return 1009001
        case .nessus: return 17066
        case .huya: return 48628
        case .varuna: return 30000
        case .ixion: return 38978
        case .quaoar: return 60000
        case .haumea: return 146108
        case .orcus: return 100482
        case .makemake: return 146472
        case .sedna: return 100377
        case .hygieia: return 10010
        case .astraea: return 10005
        case .persephoneRam: return 300
        case .hermesRam: return 301
        case .demeterRam: return 302
        case .persephoneCarteret: return 400
        case .vulcanusCarteret: return 401
        case .priapus: return 501
        case .priapusKoch: return 604
        case .priapusDuval: return 605
        case .priapusInterpolated: return 606
        case .dragon: return 503
        case .beast: return 504
        case .southNode: return 505
        case .blackSun: return 601
        case .diamond: return 602
        case .apogeeDuval: return 603
        case .mc: return 700
        case .ascendant: return 701
        case .eastPoint: return 702
        case .vertex: return 703
        case .zeroAries: return 800
        case .parsfortuna: return 900
        default: return 0
        }
    }
    
    /// Period (Julian Day for UT) for which the position of this factor can be calculated, given the Swiss Ephemeris
    /// data files that are part of the application. `nil` if there is no limit, because the ephemeris is not used.
    /// The limits are rounded inwards, so all coordinates can be calculated within the period.
    var calculablePeriod: ClosedRange<Double>? {
        switch self {
        case .chiron:
            return 1967602.0...3419437.0         // 675 CE - 4649 CE
        case .pholus:
            return 640648.0...4390616.0          // 2960 BCE - 7308 CE
        case .eris, .nessus, .huya, .varuna, .ixion, .quaoar, .haumea, .orcus, .makemake, .sedna,
             .hygieia, .astraea:
            return 625385.0...2816292.0          // 3001 BCE - 2998 CE
        case .apogeeInterpolated, .priapusInterpolated:
            return 625000.0...2818000.0          // 3002 BCE - 3003 CE
        case .persephoneRam, .hermesRam, .demeterRam, .persephoneCarteret, .vulcanusCarteret,
             .ascendant, .mc, .eastPoint, .vertex, .zeroAries, .logTimeScale, .agePoint:
            return nil
        default:
            return -3026600.0...7857120.0        // 13000 BCE - 16799 CE
        }
    }

    /// `true` if the position of this factor can be calculated for the given Julian Day.
    func isCalculable(at julianDay: Double) -> Bool { calculablePeriod?.contains(julianDay) ?? true }

    /// `false` for zero Aries in a sidereal zodiac: that point only has a meaning in the tropical zodiac.
    func isMeaningful(in ayanamsha: Ayanamshas) -> Bool { self != .zeroAries || ayanamsha == .tropical }

    var localizedName: String { FactorKeys.key(for: self) }

    /// Factors that are internal to a specific Progressive feature (LogTimeScale, AgePoint)
    /// and must not appear in general factor-selection UI (config screens, pickers, etc.).
    static let selectableCases: [Factors] = allCases.filter { $0 != .logTimeScale && $0 != .agePoint }

    private static let standardIndices: [Factors: Int] =
        Dictionary(uniqueKeysWithValues: allCases.enumerated().map { ($1, $0) })

    /// Position of this factor in the standard order: the order of the cases in this enum.
    var standardIndex: Int { Factors.standardIndices[self] ?? Int.max }

    /// Returns the given factors in the standard order: the order of this enum.
    static func inStandardOrder(_ factors: [Factors]) -> [Factors] {
        let selected = Set(factors)
        return allCases.filter { selected.contains($0) }
    }

    /// Factors that by definition have no astronomical (ecliptic) latitude: they lie on the ecliptic.
    /// For these factors an out-of-bounds analysis is meaningless.
    static let factorsWithoutLatitude: Set<Factors> = [
        .sun, .mc, .ascendant, .northNode, .southNode,
        .persephoneRam, .hermesRam, .persephoneCarteret, .vulcanusCarteret,
        .blackSun, .diamond, .apogeeDuval, .priapusDuval
    ]

    /// `true` when this factor can have an astronomical (ecliptic) latitude.
    var canHaveLatitude: Bool { !Factors.factorsWithoutLatitude.contains(self) }

    static func fromIndex(_ index: Int) -> Factors? {
        guard index >= 0 && index < Factors.allCases.count else {
            return nil
        }
        return Factors.allCases.dropFirst(index).first
    }
}

