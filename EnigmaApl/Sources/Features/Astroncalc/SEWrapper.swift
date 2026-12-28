// SEWrapper.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

/// Wrapper for the functions of the Swiss Ephemeris

@preconcurrency import Foundation
import SwissEphC

// MARK: - Errors
/// TODO: Implement specific error handling and remove this enum.
/// Result of a house calculation.
public nonisolated struct HouseCalculationResult {
    /// Cusps, using index 1...12 (1...36 for Gauquelin); index 0 is not used.
    public let cusps: [Double]
    /// Ascendant, MC, ARMC, Vertex, equatorial ascendant etc., see `calculateHouses`.
    public let ascmc: [Double]
    /// Ascii code of the house system that was actually used.
    public let houseSystemUsed: Int
    /// True when the requested house system could not be calculated (polar regions) and Porphyry was used.
    public let porphyryFallback: Bool
}

public nonisolated enum SEError: Error, Sendable {
    case initializationFailed(String)
    case calculationFailed(String)
    case houseCalculationFailed(Int32) // return code
}

public nonisolated class SEWrapper {

    private var isInitialized = false

    /// Swiss Ephemeris keeps its state (open ephemeris files, topocentric position, sidereal mode) in C globals
    /// and is not thread-safe. Every call to the library goes through this lock, so calls from the main thread,
    /// actors and background tasks never run at the same time.
    private static let seLock = NSRecursiveLock()

    /// Runs `body` while holding the Swiss Ephemeris lock. Use it for every direct `swe_*` call, and around every
    /// combination of `setTopocentric` or `setAyanamsha` with the calculations that depend on it: otherwise a
    /// simultaneous calculation can change the position or ayanamsha in between. The lock is recursive.
    /// Do not hold it during long calculations, because all other calculations have to wait.
    @discardableResult
    static func locked<T>(_ body: () throws -> T) rethrows -> T {
        seLock.lock()
        defer { seLock.unlock() }
        return try body()
    }

    // Static flag to ensure path is only set once globally
    private static var pathSet = false
    private static let pathSetLock = NSLock()

    // MARK: - Initialization
    public init() {
        initialize()
    }

    // MARK: - Setup Methods
    private func initialize() {
        guard !isInitialized else { return }
        
        // Set the ephemeris path to the se directory
        // Try multiple possible locations for the se folder
        var sePath = ""
        
        // Helper function to check if a path exists and is a directory
        func checkPath(_ path: String) -> Bool {
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            return exists && isDirectory.boolValue
        }
        
        // First, try to find it in the bundle's resources (main bundle or test bundle)
        // Bundle.main is thread-safe to access from any thread, despite Swift's strict concurrency checking
        // We access it directly - the nonisolated context makes this safe
        let bundlesToCheck: [Bundle] = [Bundle.main, Bundle(for: type(of: self))]
        
        for bundle in bundlesToCheck {
            if let resourcePath = bundle.resourcePath {
                let resourceSePath = (resourcePath as NSString).appendingPathComponent("se")
                if checkPath(resourceSePath) {
                    sePath = resourceSePath
                    break
                }
            }
        }
        
        // Try CSwissEphemeris/se in bundle resources
        if sePath.isEmpty {
            for bundle in bundlesToCheck {
                if let resourcePath = bundle.resourcePath {
                    let csEphSePath = (resourcePath as NSString).appendingPathComponent("CSwissEphemeris/se/")
                    if checkPath(csEphSePath) {
                        sePath = csEphSePath
                        break
                    }
                }
            }
        }
        
        // Try in the bundle path itself (for macOS apps)
        if sePath.isEmpty {
            var possiblePaths: [String] = []
            for bundle in bundlesToCheck {
                possiblePaths.append(contentsOf: [
                    bundle.bundlePath + "/Contents/Resources/se/",
                ])
            }
            
            for path in possiblePaths {
                if checkPath(path) {
                    sePath = path
                    break
                }
            }
        }
        
        // Try relative to the current working directory (for tests and development)
        if sePath.isEmpty {
            let currentDir = FileManager.default.currentDirectoryPath
            sePath = currentDir + "/EnigmaApl/CSwissEphemeris/se"
        }
        
        if sePath.isEmpty {
            Logger.log.error("Could not find se directory")
            return
        }
        
        // Verify the path is actually accessible and is a directory
        var isDirectory: ObjCBool = false
        let pathExists = FileManager.default.fileExists(atPath: sePath, isDirectory: &isDirectory)
        
        guard pathExists && isDirectory.boolValue else {
            Logger.log.error("Path exists but is not a directory or is not accessible: \(sePath)")
            return
        }
        
        // Only set the path once globally to avoid memory management issues
        SEWrapper.pathSetLock.lock()
        if !SEWrapper.pathSet {
            Logger.log.info("Setting Swiss Ephemeris path to: \(sePath)")
            sePath.withCString { cString in
                SEWrapper.locked { swe_set_ephe_path(cString) }
            }
            SEWrapper.pathSet = true
        }
        SEWrapper.pathSetLock.unlock()
        

        isInitialized = true
        Logger.log.info("Swiss Ephemeris initialization completed successfully")
    }
    
    // MARK: - Define topocentric
    /// Prepare for topocentric calculations
    /// Uses geographic longitude and latitude and height above sea-level (in meters)
    public func setTopocentric(geoLon: Double, geoLat: Double, height: Double) {
        SEWrapper.locked { swe_set_topo(geoLon, geoLat, height) }
    }
    
    
    
    // MARK: - Define and get ayanamsha
    /// Define Ayanamsha for calculation of sidereal positions.
    /// - Parameters:
    ///     - idAyanamsha is seId for the ayanamsa
    /// Run this method if sidereal calculations will be used. If this method has not run during the current session, Fagan/Bradley is used as default ayanamsha.
    /// The method from the CommonSE dll is called using parameters t0 and t1 with the value 0, these will be ignored for all prdefined ayanamsha's.
    /// From docu SE:
    ///     void swe_set_sid_mode(int32 sid_mode, double t0, double ayan_t0);
    ///     This function can be used to specify the mode for sidereal computations.
    ///     swe_calc() or swe_fixstar() has then to be called with the bit SEFLG_SIDEREAL.
    ///     If swe_set_sid_mode() is not called, the default ayanamsha (Fagan/Bradley) is used.
    ///     If a predefined mode is wanted, the variable sid_mode has to be set, while t0 and ayan_t0 are not considered, i.e. can be 0.
    public func setAyanamsha(idAyanamsha: Int)
    {
        if (idAyanamsha >= -1 && idAyanamsha <= 39)
        {
            SEWrapper.locked { swe_set_sid_mode(Int32(idAyanamsha), 0, 0) };
        }
    }

    /// Get offset for ayanamsha, including nutation: the SE also applies nutation to sidereal positions and houses.
    /// - Parameters
    ///     - jdUt: Julian day in UT
    /// - Returns
    ///     - offset for ayanamsha
    /// From docu SE:
    ///     int32 swe_get_ayanamsa_ex_ut(
    ///     double tjd_ut,      /* input: Julian day number in UT */
    ///     int32 ephe_flag,    /* ephemeris flag; nutation is included unless SEFLG_NONUT is added */
    ///     double *daya,       /* output: ayanamsha value */
    ///     char *serr);
    public func getAyanamshaOffset(jdUt: Double) -> Double
    {
        var offset = 0.0
        var error = [CChar](repeating: 0, count: 256)
        let returnCode = SEWrapper.locked { swe_get_ayanamsa_ex_ut(jdUt, 2, &offset, &error) }
        if returnCode < 0 {
            Logger.log.error("Error calculating ayanamsha: \(String(cString: error))")
        }
        return offset
    }
    
    // MARK: - Julian Day Conversion
    /// Convert date and time (using UT) to a Julian Day Number.
    /// - Parameters
    ///     - date : AstronomicalDate (Date and calendar, based on astreonomical dates)
    ///     - time :  AstronomicalTime (Time, both sexagesimal and decimal
    /// - Returns
    ///     - Julian day for UT
    /// From docu SE:
    ///     double swe_julday(
    ///         int year,
    ///         int month,
    ///         int day,
    ///         double hour,
    ///         int gregflag);
    public func julianDay(date: AstronomicalDate, time: AstronomicalTime) -> Double {
        let gregflag = date.Gregorian ? 1 : 0
        let ut = time.HourDecimal
        return SEWrapper.locked { swe_julday(Int32(date.Year), Int32(date.Month), Int32(date.Day), ut, Int32(gregflag)) }
    }
    
    /// Convert Julian Day to an AstronomicalDateTime
    /// - Parameters
    ///     - julianDay: julianDay for UT
    ///     - gregorian: true for Gregorian calendar, false for Julian calendar
    /// - Returns
    ///     - Populated struct AstronomicalDateTime
    public func dateFromJulianDay(_ julianDay: Double, gregorian: Bool = true) -> AstronomicalDateTime {
        let gregflag = gregorian ? 1 : 0
        var year: Int32 = 0
        var month: Int32 = 0
        var day: Int32 = 0
        var hour: Double = 0
        
        SEWrapper.locked { swe_revjul(julianDay, Int32(gregflag), &year, &month, &day, &hour) }
        
        let date = AstronomicalDate(Year: Int(year), Month: Int(month), Day: Int(day), Gregorian: gregorian)
        let time = AstronomicalTime(HourDecimal: hour)
        let dateTime = AstronomicalDateTime(Date: date, Time: time)
        return dateTime
    }
    
    
    
    // MARK: - Delta T Calculation
    /// Calculate Delta T (difference between Terrestrial Time and Universal Time).
    /// - Parameters
    ///     - jdUt: Julian day number in UT
    ///     - flag: ephemeris flag; always pass 2 (SEFLG_SWIEPH)
    /// - Returns
    ///     - Delta T in seconds
    /// From docu SE:
    ///     double swe_deltat_ex(
    ///         double tjd,     /* Julian day number */
    ///         int32 iflag,    /* ephemeris flag */
    ///         char *serr);    /* error string */
    ///     The function returns DeltaT in days; multiply by 86400 to get seconds.
    public func calculateDeltaT(jdUt: Double, flag: Int = 2) -> Double {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return 0.0
        }

        var error = [CChar](repeating: 0, count: 256)
        var deltaT: Double = 0.0

        error.withUnsafeMutableBufferPointer { errorBuffer in
            guard let errorPtr = errorBuffer.baseAddress else {
                Logger.log.error("Failed to get valid pointer for Delta T calculation")
                return
            }
            deltaT = SEWrapper.locked { swe_deltat_ex(jdUt, Int32(flag), errorPtr) }
            if errorBuffer[0] != 0 {
                let errorMessage = String(cString: errorPtr)
                Logger.log.error("Error calculating Delta T: \(errorMessage)")
            }
        }

        return deltaT * 86400.0   // SE returns days; convert to seconds
    }

    // MARK: - Sidereal Time
    /// Calculate the apparent sidereal time at Greenwich.
    /// - Parameters
    ///     - jdUt: Julian day number in UT
    /// - Returns
    ///     - Sidereal time at Greenwich, in hours (0–24)
    /// From docu SE:
    ///     double swe_sidtime(
    ///         double tjd_ut);     /* Julian day number, UT */
    public func siderealTime(jdUt: Double) -> Double {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return 0.0
        }
        return SEWrapper.locked { swe_sidtime(jdUt) }
    }

    // MARK: - Obliquity and Nutation Calculation
    /// Calculate mean obliquity, true obliquity and nutation in longitude.
    /// - Parameters
    ///     - jdUt: Julian day number in UT
    /// - Returns
    ///     - Tuple (meanObliquity, trueObliquity, nutation) in degrees, or nil on error
    /// From docu SE:
    ///     Call swe_calc_ut() with ipl = SE_ECL_NUT (-1).
    ///     xx[0] = true obliquity of the ecliptic (epsilon true)
    ///     xx[1] = mean obliquity of the ecliptic (epsilon mean)
    ///     xx[2] = nutation in longitude (delta psi)
    ///     xx[3] = nutation in obliquity (delta epsilon)
    public func calculateObliquity(jdUt: Double) -> (meanObliquity: Double, trueObliquity: Double, nutation: Double)? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var result = [Double](repeating: 0.0, count: 6)
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0
        var errorMessage: String = ""

        result.withUnsafeMutableBufferPointer { resultBuffer in
            error.withUnsafeMutableBufferPointer { errorBuffer in
                guard let resultPtr = resultBuffer.baseAddress,
                      let errorPtr = errorBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for obliquity calculation")
                    return
                }
                returnCode = SEWrapper.locked { swe_calc_ut(jdUt, SE_ECL_NUT, SEFLG_SWIEPH, resultPtr, errorPtr) }
                if returnCode < 0 {
                    errorMessage = String(cString: errorPtr)
                }
            }
        }

        guard returnCode >= 0 else {
            Logger.log.error("Error calculating obliquity: \(errorMessage)")
            return nil
        }

        return (meanObliquity: result[1], trueObliquity: result[0], nutation: result[2])
    }

    // MARK: - Factor Position Calculation
    /// Calculate the position of a factor.
    /// - Parameters
    ///     - julianDay: Julian day for UT
    ///     - factor: id for Swiss ephemeris for a factor
    ///     - flags: combined value of flags for the SE
    /// - Returns
    ///     - Populated struct MainAstronomicalPosition
    /// Docu from SE
    ///     int32 swe_calc_ut(
    ///         double tjd_ut,
    ///         int32 ipl,
    ///         int32 iflag,
    ///         double* xx,
    ///         char* serr);
    ///     where
    ///     tjd_ut   = Julian day, Universal Time
    ///     ipl      = body number
    ///     iflag    = a 32 bit integer containing bit flags that indicate what kind of computation is wanted
    ///     xx       = array of 6 doubles for longitude, latitude, distance, speed in long., speed in lat., and speed in dist.
    ///     serr[256] = character string to return error messages in case of error.
    public func calculateFactorPosition(julianDay: Double, factor: Int, flags: Int) -> MainAstronomicalPosition? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }
        
        var result = [Double](repeating: 0.0, count: 6)
        var error = [CChar](repeating: 0, count: 256)

        let preciseJD = julianDay
        
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        // This prevents EXC_BAD_ACCESS errors from invalid pointer access
        var returnCode: Int32 = 0
        var errorMessage: String = ""
        
        result.withUnsafeMutableBufferPointer { resultBuffer in
            error.withUnsafeMutableBufferPointer { errorBuffer in
                // Ensure all base addresses are non-nil before calling C function
                guard let resultPtr = resultBuffer.baseAddress,
                      let errorPtr = errorBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for factor position calculation")
                    return
                }
                
                returnCode = SEWrapper.locked { swe_calc_ut(preciseJD, Int32(factor), Int32(flags), resultPtr, errorPtr) }
                
                if returnCode < 0 {
                    errorMessage = String(cString: errorPtr)
                }
            }
        }
        
        guard returnCode >= 0 else {
            Logger.log.error("Error calculating planet position: \(errorMessage)")
            return nil
        }
            
        return MainAstronomicalPosition(
            mainPos: result[0],
            deviation: result[1],
            distance: result[2],
            mainPosSpeed: result[3],
            deviationSpeed: result[4],
            distanceSpeed: result[5]
        )
    }
    
    /// Calculate an ecliptical position in the given zodiac. For a sidereal zodiac the ayanamsha is set and the
    /// position is calculated while holding the lock, so that a simultaneous calculation with another
    /// ayanamsha cannot interfere.
    /// - Parameters
    ///     - julianDay: Julian day in Universal Time
    ///     - factor: Swiss Ephemeris id of the factor
    ///     - flags: combined value of flags for the SE, without the flag for sidereal positions
    ///     - ayanamsha: the zodiac, `.tropical` for tropical positions
    /// - Returns
    ///     - Populated struct MainAstronomicalPosition, or nil on error
    public func calculateFactorPosition(julianDay: Double, factor: Int, flags: Int, ayanamsha: Ayanamshas) -> MainAstronomicalPosition? {
        guard ayanamsha != .tropical else {
            return calculateFactorPosition(julianDay: julianDay, factor: factor, flags: flags)
        }
        return SEWrapper.locked {
            setAyanamsha(idAyanamsha: ayanamsha.seId)
            return calculateFactorPosition(julianDay: julianDay, factor: factor, flags: flags | Int(SEWrapper.seFlagSidereal))
        }
    }

    /// Difference between tropical and sidereal longitudes, as applied by the SE to calculated positions.
    /// - Parameters
    ///     - julianDay: Julian day in Universal Time
    ///     - ayanamsha: the zodiac
    /// - Returns
    ///     - Degrees to subtract from a tropical longitude; 0.0 for `.tropical`
    public func siderealOffset(julianDay: Double, ayanamsha: Ayanamshas) -> Double {
        guard ayanamsha != .tropical,
              let tropical = calculateFactorPosition(julianDay: julianDay, factor: 0, flags: 2),
              let sidereal = calculateFactorPosition(julianDay: julianDay, factor: 0, flags: 2, ayanamsha: ayanamsha)
        else { return 0.0 }
        return RangeUtil.valueToRange(tropical.mainPos - sidereal.mainPos, lowerLimit: 0.0, upperLimit: 360.0)
    }

    // MARK: - Fixed Star Position Calculation
    /// Calculate the position of a fixed star.
    /// - Parameters
    ///     - jdUt: Julian day in Universal Time
    ///     - starName: name of the fixed star to be searched
    ///     - flags: combined value of flags for the SE
    /// - Returns
    ///     - Populated struct MainAstronomicalPosition, or nil on error
    /// Docu from SE:
    ///     int32 swe_fixstar2_ut(
    ///         char* star,       /* name of fixed star to search; returns matched name */
    ///         double tjd_ut,    /* Julian day, Universal Time */
    ///         int32 iflag,      /* flags */
    ///         double* xx,       /* array of 6 doubles: longitude, latitude, distance, speeds */
    ///         char* serr);      /* error string, 256 chars */
    public func calculateFixStar(jdUt: Double, starName: String, flags: Int) -> MainAstronomicalPosition? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var result = [Double](repeating: 0.0, count: 6)
        var error = [CChar](repeating: 0, count: 256)
        // SE_MAX_STNAME is 256; star is both input (search name) and output (matched name)
        var starBuffer = [CChar](repeating: 0, count: 256)
        let starNameBytes = Array(starName.utf8CString)
        let copyCount = min(starNameBytes.count, 255)
        for i in 0..<copyCount {
            starBuffer[i] = starNameBytes[i]
        }

        var returnCode: Int32 = 0
        var errorMessage: String = ""

        starBuffer.withUnsafeMutableBufferPointer { starBuf in
            result.withUnsafeMutableBufferPointer { resultBuffer in
                error.withUnsafeMutableBufferPointer { errorBuffer in
                    guard let starPtr = starBuf.baseAddress,
                          let resultPtr = resultBuffer.baseAddress,
                          let errorPtr = errorBuffer.baseAddress else {
                        Logger.log.error("Failed to get valid pointers for fixed star calculation")
                        return
                    }
                    returnCode = SEWrapper.locked { swe_fixstar2_ut(starPtr, jdUt, Int32(flags), resultPtr, errorPtr) }
                    if returnCode < 0 {
                        errorMessage = String(cString: errorPtr)
                    }
                }
            }
        }

        guard returnCode >= 0 else {
            Logger.log.error("Error calculating fixed star position: \(errorMessage)")
            return nil
        }

        return MainAstronomicalPosition(
            mainPos: result[0],
            deviation: result[1],
            distance: result[2],
            mainPosSpeed: result[3],
            deviationSpeed: result[4],
            distanceSpeed: result[5]
        )
    }

    // MARK: - Fixed Star Magnitude
    /// Return the magnitude of a fixed star.
    /// - Parameters
    ///     - starName: name of the fixed star to be searched
    /// - Returns
    ///     - Magnitude as Double, or nil on error
    /// Docu from SE:
    ///     int32 swe_fixstar2_mag(
    ///         char* star,   /* name of fixed star to search; returns matched name */
    ///         double* mag,  /* returned magnitude */
    ///         char* serr);  /* error string, 256 chars */
    public func calculateFixStarMagnitude(starName: String) -> Double? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var starBuffer = [CChar](repeating: 0, count: 256)
        let starNameBytes = Array(starName.utf8CString)
        let copyCount = min(starNameBytes.count, 255)
        for i in 0..<copyCount {
            starBuffer[i] = starNameBytes[i]
        }

        var magnitude: Double = 0.0
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0
        var errorMessage: String = ""

        starBuffer.withUnsafeMutableBufferPointer { starBuf in
            error.withUnsafeMutableBufferPointer { errorBuffer in
                guard let starPtr = starBuf.baseAddress,
                      let errorPtr = errorBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for fixed star magnitude calculation")
                    return
                }
                returnCode = SEWrapper.locked { swe_fixstar2_mag(starPtr, &magnitude, errorPtr) }
                if returnCode < 0 {
                    errorMessage = String(cString: errorPtr)
                }
            }
        }

        guard returnCode >= 0 else {
            Logger.log.error("Error calculating fixed star magnitude: \(errorMessage)")
            return nil
        }

        return magnitude
    }

    // MARK: - House Calculation
    /// Calculate the position of house cusps
    /// - Parameters
    ///     - julianDay: Julian day in UT
    ///     - latitude: geographic latitude
    ///     - longitude; geographic longitude
    ///     - houseSystem; ascii code for abbrevation of the house system
    /// - Returns
    ///     - Tuple with arrays with cusps (using index 1 .. 13) and array with Ascendant, MC, ARMC etc (see below)
    /// Docu Se;/
    ///     int swe_houses(
    ///         double tjd_ut,      /* Julian day number, UT */
    ///         double geolat,      /* geographic latitude, in degrees */
    ///         double geolon,      /* geographic longitude, in degrees
    ///                       * eastern longitude is positive,
    ///                       * western longitude is negative,
    ///                       * northern latitude is positive,
    ///                       * southern latitude is negative */
    ///         int hsys,                /* house method, ascii code of one of the letters documented below */
    ///         double *cusps,      /* array for 13 (or 37 for hsys G) doubles, explained further below */
    ///         double *ascmc);     /* array for 10 doubles, explained further below */
    ///     Content of second array:
    ///         ascmc[0] = Ascendant
    ///         ascmc[1] = MC
    ///         ascmc[2] = ARMC
    ///         ascmc[3] = Vertex
    ///         ascmc[4] = "equatorial ascendant"
    ///         ascmc[5] = "co-ascendant" (Walter Koch)
    ///         ascmc[6] = "co-ascendant" (Michael Munkasey)
    ///         ascmc[7] = "polar ascendant" (M. Munkasey)
    /// Convenience variant that returns only the cusps and the ascmc array; see `calculateHouseResult`.
    public func calculateHouses(julianDay: Double, latitude: Double, longitude: Double, houseSystem: Int,
                                sidereal: Bool = false) throws -> ([Double], [Double]) {
        let result = try calculateHouseResult(julianDay: julianDay, latitude: latitude, longitude: longitude,
                                              houseSystem: houseSystem, sidereal: sidereal)
        return (result.cusps, result.ascmc)
    }

    /// Calculates house cusps, Ascendant, MC etc.
    /// - Parameters:
    ///     - sidereal: true for sidereal longitudes; the ayanamsha must have been set with `setAyanamsha` before.
    ///       All longitudes, including Ascendant and MC, are then sidereal; ARMC is not affected.
    /// - Returns: the result. Some house systems (e.g. Placidus and Koch) cannot be calculated within the polar
    ///   circles; Porphyry is then used and `porphyryFallback` is true. Ascendant and MC are always calculated.
    /// - Throws: `SEError.houseCalculationFailed` when even Porphyry cannot be calculated.
    public func calculateHouseResult(julianDay: Double, latitude: Double, longitude: Double, houseSystem: Int,
                                     sidereal: Bool = false) throws -> HouseCalculationResult {
        let flags: Int32 = sidereal ? SEWrapper.seFlagSidereal : 0
        let (returnCode, cusps, ascmc) = housesEx(julianDay: julianDay, flags: flags, latitude: latitude,
                                                  longitude: longitude, houseSystem: houseSystem)
        if returnCode >= 0 {
            return HouseCalculationResult(cusps: cusps, ascmc: ascmc, houseSystemUsed: houseSystem, porphyryFallback: false)
        }
        guard houseSystem != SEWrapper.porphyryId else {
            Logger.log.error("Error calculating houses (return code: \(returnCode))")
            throw SEError.houseCalculationFailed(returnCode)
        }
        Logger.log.info("House system '\(Character(UnicodeScalar(UInt8(clamping: houseSystem))))' cannot be calculated for latitude \(latitude), using Porphyry")
        let (fallbackCode, fallbackCusps, fallbackAscmc) = housesEx(julianDay: julianDay, flags: flags, latitude: latitude,
                                                                    longitude: longitude, houseSystem: SEWrapper.porphyryId)
        guard fallbackCode >= 0 else {
            Logger.log.error("Error calculating houses with Porphyry fallback (return code: \(fallbackCode))")
            throw SEError.houseCalculationFailed(fallbackCode)
        }
        return HouseCalculationResult(cusps: fallbackCusps, ascmc: fallbackAscmc, houseSystemUsed: SEWrapper.porphyryId, porphyryFallback: true)
    }

    /// SEFLG_SIDEREAL
    static let seFlagSidereal: Int32 = 64 * 1024
    /// Ascii code of 'O' (Porphyry).
    static let porphyryId = 79
    private static let gauquelinId = 71

    /// Calls swe_houses_ex; cusps uses index 1...12 (1...36 for Gauquelin).
    private func housesEx(julianDay: Double, flags: Int32, latitude: Double, longitude: Double,
                          houseSystem: Int) -> (Int32, [Double], [Double]) {
        let nrOfHouses = houseSystem == SEWrapper.gauquelinId ? 36 : 12
        var cusps = [Double](repeating: 0.0, count: nrOfHouses + 1) // 12 or 36 houses + 1 extra
        var ascmc = [Double](repeating: 0.0, count: 10)
        guard isInitialized else { return (0, cusps, ascmc) }

        var returnCode: Int32 = 0
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        cusps.withUnsafeMutableBufferPointer { cuspsBuffer in
            ascmc.withUnsafeMutableBufferPointer { ascmcBuffer in
                guard let cuspsPtr = cuspsBuffer.baseAddress,
                      let ascmcPtr = ascmcBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for house calculation")
                    returnCode = -1
                    return
                }
                returnCode = SEWrapper.locked { swe_houses_ex(julianDay, flags, latitude, longitude, Int32(houseSystem), cuspsPtr, ascmcPtr) }
            }
        }
        return (returnCode, cusps, ascmc)
    }

    // MARK: - House Calculation from ARMC
    /// Calculate the position of house cusps from an already known ARMC.
    /// Use this instead of `calculateHouses` when the ARMC has already been derived
    /// (e.g. for a directed or progressed chart), so it does not need to be recomputed
    /// from Julian day and geographic longitude.
    /// - Parameters:
    ///     - armc: ARMC (right ascension of the Midheaven), in degrees
    ///     - latitude: geographic latitude
    ///     - obliquity: obliquity of the ecliptic, in degrees
    ///     - houseSystem; ascii code for abbrevation of the house system
    /// - Returns
    ///     - Tuple with arrays with cusps (using index 1 .. 13) and array with Ascendant, MC, ARMC etc (see below)
    /// Docu SE:
    ///     int swe_houses_armc(
    ///         double armc,        /* ARMC */
    ///         double geolat,      /* geographic latitude, in degrees */
    ///         double eps,              /* ecliptic obliquity, in degrees */
    ///         int hsys,                /* house method, ascii code of one of the letters documented below */
    ///         double *cusps,      /* array for 13 (or 37 for hsys G) doubles, explained further below */
    ///         double *ascmc);     /* array for 10 doubles, explained further below */
    ///     Content of second array:
    ///         ascmc[0] = Ascendant
    ///         ascmc[1] = MC
    ///         ascmc[2] = ARMC
    ///         ascmc[3] = Vertex
    ///         ascmc[4] = "equatorial ascendant"
    ///         ascmc[5] = "co-ascendant" (Walter Koch)
    ///         ascmc[6] = "co-ascendant" (Michael Munkasey)
    ///         ascmc[7] = "polar ascendant" (M. Munkasey)
    public func calculateHousesArmc(armc: Double, latitude: Double, obliquity: Double, houseSystem: Int) throws -> ([Double], [Double]) {
        let result = try calculateHouseResultArmc(armc: armc, latitude: latitude, obliquity: obliquity, houseSystem: houseSystem)
        return (result.cusps, result.ascmc)
    }

    /// Same as `calculateHousesArmc`, but also tells whether Porphyry was used because the requested
    /// house system cannot be calculated for this latitude (polar regions).
    public func calculateHouseResultArmc(armc: Double, latitude: Double, obliquity: Double, houseSystem: Int) throws -> HouseCalculationResult {

        let gauquelinIndex = 71
        let nrOfHouses = houseSystem == gauquelinIndex ? 36 : 12
        var cusps = [Double](repeating: 0.0, count: nrOfHouses + 1) // 12 or 36 houses + 1 extra
        var ascmc = [Double](repeating: 0.0, count: 10)

        guard isInitialized else {
            return HouseCalculationResult(cusps: cusps, ascmc: ascmc, houseSystemUsed: houseSystem, porphyryFallback: false)
        }

        // Ensure maximum precision by storing in a local variable with explicit type
        let preciseArmc: Double = armc
        let preciseLatitude: Double = latitude
        let preciseObliquity: Double = obliquity

        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        // This prevents EXC_BAD_ACCESS errors from invalid pointer access
        var returnCode: Int32 = 0

        cusps.withUnsafeMutableBufferPointer { cuspsBuffer in
            ascmc.withUnsafeMutableBufferPointer { ascmcBuffer in
                // Ensure all base addresses are non-nil before calling C function
                guard let cuspsPtr = cuspsBuffer.baseAddress,
                      let ascmcPtr = ascmcBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for house calculation from ARMC")
                    return
                }

                returnCode = SEWrapper.locked { swe_houses_armc(preciseArmc, preciseLatitude, preciseObliquity, Int32(houseSystem), cuspsPtr, ascmcPtr) }
            }
        }

        guard returnCode >= 0 else {
            // Some house systems (e.g. Placidus and Koch) cannot be calculated within the polar circles: use Porphyry.
            if houseSystem != SEWrapper.porphyryId {
                Logger.log.info("House system '\(Character(UnicodeScalar(UInt8(clamping: houseSystem))))' cannot be calculated from ARMC for latitude \(latitude), using Porphyry")
                let fallback = try calculateHouseResultArmc(armc: armc, latitude: latitude, obliquity: obliquity, houseSystem: SEWrapper.porphyryId)
                return HouseCalculationResult(cusps: fallback.cusps, ascmc: fallback.ascmc, houseSystemUsed: SEWrapper.porphyryId, porphyryFallback: true)
            }
            Logger.log.error("Error calculating houses from ARMC (return code: \(returnCode))")
            throw SEError.houseCalculationFailed(returnCode)
        }
        return HouseCalculationResult(cusps: cusps, ascmc: ascmc, houseSystemUsed: houseSystem, porphyryFallback: false)
    }


    // MARK: - Azimuth and altitude
    /// Calculate azimuth and altitude. Ignore atmospheric pressure and termperature.
    /// - Parameters
    ///     - julianDay: Julian day for UT
    ///     - rightAscension: right ascension in degrees
    ///     - declination: Declination
    ///     - observerlatitude: geographic latitude of observer
    ///     - height for location observer aboe sea level, in meters
    /// - Returns
    ///     - Tuple with azimuth and altitude
    /// Docu from SE
    ///     void swe_azalt(
    ///         double tjd_ut,      // UT
    ///         int32 calc_flag,    // SE_ECL2HOR or SE_EQU2HOR
    ///         double *geopos,     // array of 3 doubles: geograph. long., lat., height
    ///         double atpress,     // atmospheric pressure in mbar (hPa)
    ///         double attemp,      // atmospheric temperature in degrees Celsius
    ///         double *xin,        // array of 3 doubles: position of body in either ecliptical or equatorial coordinates, depending on calc_flag
    ///         double *xaz);       // return array of 3 doubles, containing azimuth, true altitude, apparent altitude
    ///     If calc_flag = SE_ECL2HOR, set xin[0] = ecl. long., xin[1] = ecl. lat., (xin[2] = distance (not required));
    ///     else
    ///     if calc_flag = SE_EQU2HOR, set xin[0] = right ascension, xin[1] = declination, (xin[2] = distance (not required));
    ///     #define SE_ECL2HOR  0
    ///     #define SE_EQU2HOR  1
    ///     The return values are:
    ///     ·     xaz[0] = azimuth, i.e. position degree, measured from the south point to west;
    ///     ·     xaz[1] = true altitude above horizon in degrees;
    ///     ·     xaz[2] = apparent (refracted) altitude above horizon in degrees.
    public func azimuthAndAltitude(julianDay: Double, rightAscension: Double, declination: Double, observerLatitude: Double, observerLongitude: Double, height: Double
    ) -> (azimuth: Double, altitude: Double) {
    
        let flag = 1        // Corresponds to SE_EQU2HOR in SE, handles equatorial coordinates
        var geoPos: [Double] = [observerLongitude, observerLatitude, height]
        var equCoordinates: [Double] = [rightAscension, declination, 0.0]
        let atPress = 0.0       // ignore atmospheric pressure
        let atTemp = 0.0        // ignore atmospheric temperature
        var azimuthAltitude = [Double](repeating: 0.0, count: 3)
        
        // Ensure maximum precision by storing in a local variable with explicit type
        let preciseJulianDay: Double = julianDay
        
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        // This prevents EXC_BAD_ACCESS errors from invalid pointer access
        var azimuth: Double = 0.0
        var altitude: Double = 0.0
        
        geoPos.withUnsafeMutableBufferPointer { geoPosBuffer in
            equCoordinates.withUnsafeMutableBufferPointer { equCoordinatesBuffer in
                azimuthAltitude.withUnsafeMutableBufferPointer { azimuthAltitudeBuffer in
                    // Ensure all base addresses are non-nil before calling C function
                    guard let geoPosPtr = geoPosBuffer.baseAddress,
                          let equCoordinatesPtr = equCoordinatesBuffer.baseAddress,
                          let azimuthAltitudePtr = azimuthAltitudeBuffer.baseAddress else {
                        Logger.log.error("Failed to get valid pointers for azimuth and altitude calculation")
                        return
                    }
                    
                    SEWrapper.locked { swe_azalt(
                        preciseJulianDay,
                        Int32(flag),
                        geoPosPtr,
                        atPress,
                        atTemp,
                        equCoordinatesPtr,
                        azimuthAltitudePtr
                    ) }
                    
                    // Extract results from the buffer - C function modifies the memory directly
                    if azimuthAltitudeBuffer.count >= 2 {
                        azimuth = azimuthAltitudeBuffer[0]
                        altitude = azimuthAltitudeBuffer[1]
                    }
                }
            }
        }
        
        return (azimuth, altitude)
    }
    
    // MARK: - Coordinate transfer from ecliptic to equatorial
    /// Calclate right ascension and declination
    /// - Parameters
    ///     - eclipticCoordinates : longitude and latitude, in that order
    ///     - obliquity : Obliquity of the earth'w axis
    /// - Returns
    ///     - tuple with right ascension and declination, in that order
    /// Docu from SE:
    ///     /* equator -> ecliptic    : eps must be positive
    ///     * ecliptic -> equator    : eps must be negative
    ///     * eps, longitude and latitude are in positive degrees! */
    ///     void swe_cotrans(
    ///         double *xpo,        /* 3 doubles: long., lat., dist. to be converted; distance remains unchanged, can be set to 1.00 */
    ///         double *xpn,        /* 3 doubles: long., lat., dist. Result of the conversion */
    ///         double eps);        /* obliquity of ecliptic, in degrees. */
    ///
    public func eclipticToEquatorial(eclipticCoordinates: [Double], obliquity: Double) -> (rightAscension: Double, declination: Double) {
        guard eclipticCoordinates.count >= 2 else {
            Logger.log.error("eclipticToEquatorial requires at least 2 coordinates (longitude, latitude)")
            return (0.0, 0.0)
        }
        
        let negativeObliquity = -obliquity     // negative obliquity required for transferring ecliptic to equatorial coordinates
        let distance = 1.0    // ignore distance as it won't change
        var allEclipticCoordinates: [Double] = [eclipticCoordinates[0], eclipticCoordinates[1], distance]
        var equCoordinates: [Double] = [Double](repeating: 0.0, count: 3)
        
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        // This prevents EXC_BAD_ACCESS errors from invalid pointer access
        var ra: Double = 0.0
        var dec: Double = 0.0
        
        allEclipticCoordinates.withUnsafeMutableBufferPointer { eclipticBuffer in
            equCoordinates.withUnsafeMutableBufferPointer { equBuffer in
                // Ensure all base addresses are non-nil before calling C function
                guard let eclipticPtr = eclipticBuffer.baseAddress,
                      let equPtr = equBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for coordinate transformation")
                    return
                }
                
                SEWrapper.locked { swe_cotrans(eclipticPtr, equPtr, negativeObliquity) }
                
                // Extract results from the buffer - C function modifies the memory directly
                if equBuffer.count >= 2 {
                    ra = equBuffer[0]
                    dec = equBuffer[1]
                }
            }
        }
        
        return (ra, dec)
    }
    
    // MARK: - Orbital Elements Calculation
    /// Calculate orbital elements for a planet
    /// - Parameters:
    ///   - julianDay: Julian day for UT (Universal Time). This will be converted to ET internally.
    ///   - planet: Swiss Ephemeris planet ID
    ///   - flags: Calculation flags (e.g., SEFLG_SWIEPH)
    /// - Returns
    ///     - OrbitalElements if calculation succeeds, nil otherwise
    ///   Docu from SE:
    ///     int32 swe_get_orbital_elements(
    ///         double tjd_et,
    ///         int32 ipl,
    ///         int32 iflag,
    ///         double *dret,
    ///         char *serr);
    ///     /* Function calculates osculating orbital elements (Kepler elements) of a planet or asteroid or the EMB. The function returns error if called for the Sun, the lunar nodes, or the apsides.
    ///     * Input parameters:
    ///     * tjd_et Julian day number, in TT (ET)
    ///     * ipl object number
    ///     * iflag can contain
    ///     * - ephemeris flag: SEFLG_JPLEPH, SEFLG_SWIEPH, SEFLG_MOSEPH
    ///     * - center:
    ///     * Sun: SEFLG_HELCTR (assumed as default) or
    ///     * SS Barycentre: SEFLG_BARYCTR (rel. to solar system barycentre)
    ///     * (only possible for planets beyond Jupiter)
    ///     * For elements of the Moon, the calculation is geocentric.
    ///     * - sum all masses inside the orbit to be computed (method of Astronomical Almanac):
    ///     * SEFLG_ORBEL_AA
    ///     * - reference ecliptic: SEFLG_J2000;
    ///     * if missing, mean ecliptic of date is chosen (still not implemented)
    ///     * output parameters:
    ///     * dret[] array of return values, declare as dret[50]
    ///     * dret[0] semimajor axis (a)
    ///     * dret[1] eccentricity (e)
    ///     * dret[2] inclination (in)
    ///     * dret[3] longitude of ascending node (upper case omega OM)
    ///     * dret[4] argument of periapsis (lower case omega om)
    ///     * dret[5] longitude of periapsis (peri)
    ///     * dret[6] mean anomaly at epoch (M0)
    ///     * dret[7] true anomaly at epoch (N0)
    ///     * dret[8] eccentric anomaly at epoch (E0)
    ///     * dret[9] mean longitude at epoch (LM)
    ///     * dret[10] sidereal orbital period in tropical years
    ///     * dret[11] mean daily motion
    ///     * dret[12] tropical period in years
    ///     * dret[13] synodic period in days,
    ///     * negative, if inner planet (Venus, Mercury, Aten asteroids) or Moon
    ///     * dret[14] time of perihelion passage
    ///     * dret[15] perihelion distance
    ///     * dret[16] aphelion distance
     
    public func calcOrbitalElements(julianDay: Double, planet: Int, flags: Int) -> OrbitalElements? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }
        Logger.log.info("Starting calculation of orbital elements")
        // Swiss Ephemeris requires dret[] to be declared with 50 elements, even though
        // only the first ~17 are documented/used here — swe_get_orbital_elements writes
        // across the full 50-slot buffer internally.
        var result = [Double](repeating: 0.0, count: 50)
        var error = [CChar](repeating: 0, count: 256)
        
        let preciseJD = julianDay
        
        // swe_get_orbital_elements may not support all flags - remove SPEED flag and use only SWIEPH
        // SPEED flag (256) might cause issues with orbital elements calculation
        let orbitalElementsFlags = flags
        
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing arrays to C function
        // This prevents EXC_BAD_ACCESS errors from invalid pointer access
        var returnCode: Int32 = 0
        var errorMessage: String = ""

        Logger.log.info("Handling memory for orbital elements")
        result.withUnsafeMutableBufferPointer { resultBuffer in
            error.withUnsafeMutableBufferPointer { errorBuffer in
                // Ensure all base addresses are non-nil before calling C function
                guard let resultPtr = resultBuffer.baseAddress,
                      let errorPtr = errorBuffer.baseAddress else {
                    Logger.log.error("Failed to get valid pointers for orbital elements calculation")
                    return
                }
                Logger.log.info("About to call SE for orbital elements")
                returnCode = SEWrapper.locked { swe_get_orbital_elements(preciseJD, Int32(planet), Int32(orbitalElementsFlags), resultPtr, errorPtr) }
                Logger.log.info("Just called SE for orbital elements")
                if returnCode < 0 {
                    errorMessage = String(cString: errorPtr)
                }
            }
        }
        
        guard returnCode >= 0 else {
            Logger.log.error("Error calculating orbital elements: \(errorMessage)")
            return nil
        }
        
        // Swiss Ephemeris returns 12 values in the result array:
        // [0] = semi-major axis (a) in AU
        // [1] = eccentricity (e)
        // [2] = inclination (i) in degrees
        // [3] = argument of perihelion (ω) in degrees
        // [4] = ascending node (Ω) in degrees
        // [5] = mean anomaly (M) in degrees
        // [6] = true anomaly (v) in degrees
        // [7] = eccentric anomaly (E) in degrees
        // [8] = mean longitude (L) in degrees
        // [9] = true longitude (L') in degrees
        // [10] = distance (r) in AU
        // [11] = speed (v) in AU/day
        return OrbitalElements(
            semiMajorAxis: result[0],
            eccentricity: result[1],
            inclination: result[2],
            argumentOfPerihelion: result[3],
            ascendingNode: result[4],
            meanAnomaly: result[5],
            trueAnomaly: result[6],
            eccentricAnomaly: result[7],
            meanLongitude: result[8],
            trueLongitude: result[9],
            distance: result[10],
            speed: result[11]
        )
    }
    
    // MARK: - Eclipse Finding

    /// Find the next global solar eclipse after the given Julian Day,
    /// returning type flags and the Sun's ecliptic longitude at maximum eclipse.
    /// - Parameter afterJD: Start search after this JD (UT)
    /// - Parameter backward: Pass true to search backward in time
    /// - Parameter ayanamsha: Zodiac for the longitude, `.tropical` for tropical
    /// - Returns: NextSolarEclipseResult, or nil on error
    public func nextSolarEclipse(afterJD: Double, backward: Bool = false, ayanamsha: Ayanamshas = .tropical) -> NextSolarEclipseResult? {
        guard let g = solEclipseGlobal(afterJD: afterJD, backward: backward) else { return nil }
        let lon = calculateFactorPosition(julianDay: g.maxJD, factor: Int(SE_SUN),
                                          flags: Int(SEFLG_SWIEPH), ayanamsha: ayanamsha)?.mainPos ?? 0
        return NextSolarEclipseResult(isTotal: g.isTotal, isAnnular: g.isAnnular, isHybrid: g.isHybrid,
                                      isPartial: g.isPartial, maxJD: g.maxJD, longitude: lon)
    }

    /// Find the next local solar eclipse visible at a geographic location after the given Julian Day.
    /// - Parameters:
    ///   - afterJD: Start search after this JD (UT)
    ///   - geoLon: Geographic longitude of observer (east positive)
    ///   - geoLat: Geographic latitude of observer (north positive)
    ///   - height: Height above sea level in metres
    ///   - backward: Pass true to search backward in time
    /// - Returns: SolarEclipseLocalResult, or nil on error
    /// Docu from SE:
    ///     int32 swe_sol_eclipse_when_loc(
    ///         double tjd_start,   /* start date for search, Jul. day UT */
    ///         int32 ifl,          /* ephemeris flag */
    ///         double *geopos,     /* 3 doubles: geographic lon, lat, height */
    ///         double *tret,       /* return array, 10 doubles */
    ///         double *attr,       /* return array, 20 doubles */
    ///         AS_BOOL backward,   /* TRUE, if backward search */
    ///         char *serr);        /* return error string */
    ///     tret[0]  = time of maximum eclipse
    ///     attr[2]  = fraction of solar disc covered by moon (obscuration)
    ///     attr[9]  = saros series number
    ///     attr[10] = saros series member number
    public func solEclipseLocal(afterJD: Double, geoLon: Double, geoLat: Double, height: Double,
                                backward: Bool = false) -> SolarEclipseLocalResult? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var geoPos: [Double] = [geoLon, geoLat, height]
        var tret = [Double](repeating: 0.0, count: 10)
        var attr = [Double](repeating: 0.0, count: 20)
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0
        var errorMessage: String = ""

        geoPos.withUnsafeMutableBufferPointer { geoPosBuf in
            tret.withUnsafeMutableBufferPointer { tretBuf in
                attr.withUnsafeMutableBufferPointer { attrBuf in
                    error.withUnsafeMutableBufferPointer { errBuf in
                        guard let geoPosPtr = geoPosBuf.baseAddress,
                              let tretPtr   = tretBuf.baseAddress,
                              let attrPtr   = attrBuf.baseAddress,
                              let errPtr    = errBuf.baseAddress else {
                            Logger.log.error("Failed to get valid pointers for local solar eclipse calculation")
                            return
                        }
                        returnCode = SEWrapper.locked { swe_sol_eclipse_when_loc(
                            afterJD,
                            SEFLG_SWIEPH,
                            geoPosPtr,
                            tretPtr,
                            attrPtr,
                            backward ? 1 : 0,
                            errPtr
                        ) }
                        if returnCode < 0 {
                            errorMessage = String(cString: errPtr)
                        }
                    }
                }
            }
        }

        guard returnCode >= 0 else {
            Logger.log.error("Error calculating local solar eclipse: \(errorMessage)")
            return nil
        }

        return SolarEclipseLocalResult(
            isTotal:          (returnCode & SE_ECL_TOTAL)   != 0,
            isAnnular:        (returnCode & SE_ECL_ANNULAR) != 0,
            isHybrid:         (returnCode & SE_ECL_HYBRID)  != 0,
            isPartial:        (returnCode & SE_ECL_PARTIAL) != 0,
            isVisible:        (returnCode & SE_ECL_VISIBLE) != 0,
            maxEclipseJD:     tret[0],
            obscuration:      attr[2],
            sarosNumber:      attr[9],
            sarosMemberNumber: attr[10]
        )
    }

    /// Find the next global lunar eclipse after the given Julian Day,
    /// returning type flags and the Moon's ecliptic longitude at maximum eclipse.
    /// - Parameter afterJD: Start search after this JD (UT)
    /// - Parameter backward: Pass true to search backward in time
    /// - Parameter ayanamsha: Zodiac for the longitude, `.tropical` for tropical
    /// - Returns: NextLunarEclipseResult, or nil on error
    public func nextLunarEclipse(afterJD: Double, backward: Bool = false, ayanamsha: Ayanamshas = .tropical) -> NextLunarEclipseResult? {
        guard let g = lunEclipseGlobal(afterJD: afterJD, backward: backward) else { return nil }
        let lon = calculateFactorPosition(julianDay: g.maxJD, factor: Int(SE_MOON),
                                          flags: Int(SEFLG_SWIEPH), ayanamsha: ayanamsha)?.mainPos ?? 0
        return NextLunarEclipseResult(isTotal: g.isTotal, isPenumbral: g.isPenumbral, isPartial: g.isPartial,
                                       maxJD: g.maxJD, longitude: lon)
    }

    /// Find the next global solar eclipse after the given Julian Day, returning type info.
    /// - Parameters:
    ///   - afterJD: Start search after this JD (UT)
    ///   - backward: Pass true to search backward in time
    /// - Returns: SolarEclipseGlobalResult, or nil on error
    public func solEclipseGlobal(afterJD: Double, backward: Bool = false) -> SolarEclipseGlobalResult? {
        guard isInitialized else { return nil }
        var tret = [Double](repeating: 0.0, count: 10)
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0

        tret.withUnsafeMutableBufferPointer { tretBuf in
            error.withUnsafeMutableBufferPointer { errBuf in
                guard let tretPtr = tretBuf.baseAddress,
                      let errPtr  = errBuf.baseAddress else { return }
                returnCode = SEWrapper.locked { swe_sol_eclipse_when_glob(afterJD, SEFLG_SWIEPH, 0, tretPtr,
                                                       backward ? 1 : 0, errPtr) }
            }
        }
        guard returnCode >= 0 else { return nil }
        return SolarEclipseGlobalResult(
            isTotal:   (returnCode & SE_ECL_TOTAL)   != 0,
            isAnnular: (returnCode & SE_ECL_ANNULAR) != 0,
            isHybrid:  (returnCode & SE_ECL_HYBRID)  != 0,
            isPartial: (returnCode & SE_ECL_PARTIAL) != 0,
            maxJD:     tret[0]
        )
    }

    /// Find the next global lunar eclipse after the given Julian Day, returning type info.
    /// - Parameters:
    ///   - afterJD: Start search after this JD (UT)
    ///   - backward: Pass true to search backward in time
    /// - Returns: LunarEclipseGlobalResult, or nil on error
    public func lunEclipseGlobal(afterJD: Double, backward: Bool = false) -> LunarEclipseGlobalResult? {
        guard isInitialized else { return nil }
        var tret = [Double](repeating: 0.0, count: 10)
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0

        tret.withUnsafeMutableBufferPointer { tretBuf in
            error.withUnsafeMutableBufferPointer { errBuf in
                guard let tretPtr = tretBuf.baseAddress,
                      let errPtr  = errBuf.baseAddress else { return }
                returnCode = SEWrapper.locked { swe_lun_eclipse_when(afterJD, SEFLG_SWIEPH, 0, tretPtr,
                                                  backward ? 1 : 0, errPtr) }
            }
        }
        guard returnCode >= 0 else { return nil }
        return LunarEclipseGlobalResult(
            isTotal:     (returnCode & SE_ECL_TOTAL)     != 0,
            isPenumbral: (returnCode & SE_ECL_PENUMBRAL) != 0,
            isPartial:   (returnCode & SE_ECL_PARTIAL)   != 0,
            maxJD:       tret[0]
        )
    }

    /// Returns Saros series and member numbers for a solar eclipse at the given JD by locating
    /// the eclipse path's central point (swe_sol_eclipse_where). Works regardless of observer location.
    public func solEclipseSaros(jd: Double) -> (sarosNumber: Double, sarosMemberNumber: Double)? {
        guard isInitialized else { return nil }
        // geopos[] must hold 10 doubles: swe_sol_eclipse_where returns the central line in
        // geopos[0..1] and then writes the northern/southern limits of umbra and penumbra into
        // geopos[2..9]. A shorter buffer is written past its end and corrupts the heap, which
        // later crashes inside Swiss Ephemeris' own file and segment buffers.
        var geopos = [Double](repeating: 0.0, count: 10)
        var attr   = [Double](repeating: 0.0, count: 20)
        var error  = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0

        geopos.withUnsafeMutableBufferPointer { geoposBuf in
            attr.withUnsafeMutableBufferPointer { attrBuf in
                error.withUnsafeMutableBufferPointer { errBuf in
                    guard let geoposPtr = geoposBuf.baseAddress,
                          let attrPtr   = attrBuf.baseAddress,
                          let errPtr    = errBuf.baseAddress else { return }
                    returnCode = SEWrapper.locked { swe_sol_eclipse_where(jd, SEFLG_SWIEPH, geoposPtr, attrPtr, errPtr) }
                }
            }
        }
        guard returnCode > 0 else { return nil }
        return (attr[9], attr[10])
    }

    /// Returns Saros series and member numbers for a lunar eclipse at the given JD.
    /// swe_lun_eclipse_how returns 0 when the Moon is below the horizon at the given location,
    /// so four equatorial longitudes 90° apart are tried in turn. Since the Moon is above the
    /// horizon for roughly half of Earth at any time, at least one candidate always succeeds.
    public func lunEclipseSaros(jd: Double) -> (sarosNumber: Double, sarosMemberNumber: Double)? {
        guard isInitialized else { return nil }
        for tryLon in [0.0, 90.0, 180.0, 270.0] {
            var geopos = [tryLon, 0.0, 0.0]
            var attr   = [Double](repeating: 0.0, count: 20)
            var error  = [CChar](repeating: 0, count: 256)
            var returnCode: Int32 = 0

            geopos.withUnsafeMutableBufferPointer { geoposBuf in
                attr.withUnsafeMutableBufferPointer { attrBuf in
                    error.withUnsafeMutableBufferPointer { errBuf in
                        guard let geoposPtr = geoposBuf.baseAddress,
                              let attrPtr   = attrBuf.baseAddress,
                              let errPtr    = errBuf.baseAddress else { return }
                        returnCode = SEWrapper.locked { swe_lun_eclipse_how(jd, SEFLG_SWIEPH, geoposPtr, attrPtr, errPtr) }
                    }
                }
            }
            if returnCode > 0 { return (attr[9], attr[10]) }
        }
        return nil
    }

    /// Find the next local lunar eclipse visible at a geographic location after the given Julian Day.
    /// - Parameters:
    ///   - afterJD: Start search after this JD (UT)
    ///   - geoLon: Geographic longitude of observer (east positive)
    ///   - geoLat: Geographic latitude of observer (north positive)
    ///   - height: Height above sea level in metres
    ///   - backward: Pass true to search backward in time
    /// - Returns: LunarEclipseLocalResult, or nil on error
    /// Docu from SE:
    ///     int32 swe_lun_eclipse_when_loc(
    ///         double tjd_start,   /* start date for search, Jul. day UT */
    ///         int32 ifl,          /* ephemeris flag */
    ///         double *geopos,     /* 3 doubles: geographic lon, lat, height */
    ///         double *tret,       /* return array, 10 doubles */
    ///         double *attr,       /* return array, 20 doubles */
    ///         AS_BOOL backward,   /* TRUE, if backward search */
    ///         char *serr);        /* return error string */
    ///     tret[0]  = time of maximum eclipse
    ///     attr[5]  = true altitude of moon above horizon at tjd
    ///     attr[9]  = saros series number
    ///     attr[10] = saros series member number
    public func lunEclipseLocal(afterJD: Double, geoLon: Double, geoLat: Double, height: Double,
                                backward: Bool = false) -> LunarEclipseLocalResult? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var geoPos: [Double] = [geoLon, geoLat, height]
        var tret = [Double](repeating: 0.0, count: 10)
        var attr = [Double](repeating: 0.0, count: 20)
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0
        var errorMessage: String = ""

        geoPos.withUnsafeMutableBufferPointer { geoPosBuf in
            tret.withUnsafeMutableBufferPointer { tretBuf in
                attr.withUnsafeMutableBufferPointer { attrBuf in
                    error.withUnsafeMutableBufferPointer { errBuf in
                        guard let geoPosPtr = geoPosBuf.baseAddress,
                              let tretPtr   = tretBuf.baseAddress,
                              let attrPtr   = attrBuf.baseAddress,
                              let errPtr    = errBuf.baseAddress else {
                            Logger.log.error("Failed to get valid pointers for local lunar eclipse calculation")
                            return
                        }
                        returnCode = SEWrapper.locked { swe_lun_eclipse_when_loc(
                            afterJD,
                            SEFLG_SWIEPH,
                            geoPosPtr,
                            tretPtr,
                            attrPtr,
                            backward ? 1 : 0,
                            errPtr
                        ) }
                        if returnCode < 0 {
                            errorMessage = String(cString: errPtr)
                        }
                    }
                }
            }
        }

        guard returnCode >= 0 else {
            Logger.log.error("Error calculating local lunar eclipse: \(errorMessage)")
            return nil
        }

        return LunarEclipseLocalResult(
            isTotal:           (returnCode & SE_ECL_TOTAL)     != 0,
            isPenumbral:       (returnCode & SE_ECL_PENUMBRAL) != 0,
            isPartial:         (returnCode & SE_ECL_PARTIAL)   != 0,
            maxEclipseJD:      tret[0],
            trueAltitude:      attr[5],
            sarosNumber:       attr[9],
            sarosMemberNumber: attr[10]
        )
    }

    // MARK: - Paran Transit Calculation
    /// Calculate the next rise, set, or meridian transit of a planet or fixed star after a given Julian Day.
    /// - Parameters:
    ///   - jdUt: Search after this time (UT)
    ///   - ipl: SE planet id (pass 0 when calculating for a fixed star)
    ///   - starName: Bayer designation of the star with comma prefix (e.g. ",alTau"); pass empty string for a planet
    ///   - rsmi: Transit type: 1=rise, 2=set, 4=upper meridian transit, 8=lower meridian transit
    ///           Add 256 (disc centre) and/or 512 (no refraction) to rise/set as needed
    ///   - geoLon: Geographic longitude of observer (east positive)
    ///   - geoLat: Geographic latitude of observer (north positive)
    ///   - height: Height above sea level in metres
    /// - Returns: Julian Day (UT) of the transit event, or nil on error or circumpolar
    public func calculateParanTimes(jdUt: Double, ipl: Int, starName: String, rsmi: Int,
                                    geoLon: Double, geoLat: Double, height: Double) -> Double? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }

        var geoPos: [Double] = [geoLon, geoLat, height]
        var tret: Double = 0.0
        var error = [CChar](repeating: 0, count: 256)
        var returnCode: Int32 = 0

        if starName.isEmpty {
            geoPos.withUnsafeMutableBufferPointer { geoBuf in
                error.withUnsafeMutableBufferPointer { errBuf in
                    guard let geoPtr = geoBuf.baseAddress,
                          let errPtr = errBuf.baseAddress else { return }
                    returnCode = SEWrapper.locked { swe_rise_trans(jdUt, Int32(ipl), nil, SEFLG_SWIEPH,
                                               Int32(rsmi), geoPtr, 0.0, 0.0, &tret, errPtr) }
                }
            }
        } else {
            var starBuffer = [CChar](repeating: 0, count: 256)
            let starBytes = Array(starName.utf8CString)
            let copyCount = min(starBytes.count, 255)
            for i in 0..<copyCount { starBuffer[i] = starBytes[i] }

            starBuffer.withUnsafeMutableBufferPointer { starBuf in
                geoPos.withUnsafeMutableBufferPointer { geoBuf in
                    error.withUnsafeMutableBufferPointer { errBuf in
                        guard let starPtr = starBuf.baseAddress,
                              let geoPtr  = geoBuf.baseAddress,
                              let errPtr  = errBuf.baseAddress else { return }
                        returnCode = SEWrapper.locked { swe_rise_trans(jdUt, 0, starPtr, SEFLG_SWIEPH,
                                                   Int32(rsmi), geoPtr, 0.0, 0.0, &tret, errPtr) }
                    }
                }
            }
        }

        guard returnCode >= 0 else {
            return nil
        }
        return tret
    }

    // MARK: - Apsides Calculation
    /// Calculate nodes and apsides (perihelion/aphelion for planets, perigee/apogee for Moon)
    /// - Parameters:
    ///   - julianDay: Julian day for UT
    ///   - planet: Swiss Ephemeris planet ID
    ///   - flags: Calculation flags (e.g., SEFLG_SWIEPH)
    ///   - method: Method flag (SE_NODBIT_MEAN = 1 for mean, SE_NODBIT_OSCU = 2 for osculating)
    /// - Returns: ApsidesResult containing nodes and apsides positions, or nil if calculation fails
    /// Docu from SE;
    ///     int32 swe_nod_aps_ut(
    ///         double tjd_ut, // Julian day number in UT
    ///         int32 ipl,     // planet number
    ///         int32 iflag,   // flag bits
    ///         int32 method,  // method, see explanations below
    ///         double *xnasc, // array of 6 double for ascending node
    ///         double *xndsc, // array of 6 double for descending node
    ///         double *xperi, // array of 6 double for perihelion
    ///         double *xaphe, // array of 6 double for aphelion
    ///         char *serr);   // character string to contain error messages, 256 chars
    ///     The parameter method tells the function what kind of nodes or apsides are required:
    ///     #define SE_NODBIT_MEAN        1
    ///     Mean nodes and apsides are calculated for the bodies that have them, i.e. for the Moon and the planets Mercury through Neptune, osculating ones for Pluto and the asteroids. This is the default method, also used if method=0.
    ///     #define SE_NODBIT_OSCU        2
    ///     Osculating nodes and apsides are calculated for all bodies.
    ///     #define SE_NODBIT_OSCU_BAR     4
    ///     Osculating nodes and apsides are calculated for all bodies. With planets beyond Jupiter, the nodes and apsides are calculated from barycentric positions and speed. Cf. the explanations in swisseph.doc.
    ///     If this bit is combined with SE_NODBIT_MEAN, mean values are given for the planets Mercury - Neptune.
    ///     #define SE_NODBIT_FOPOINT 256
    ///     The second focal point of the orbital ellipse is computed and returned in the array of the aphelion. This bit can be combined with any other bit.


    public func calculateApsides(julianDay: Double, planet: Int, flags: Int, method: Int = 1) -> ApsidesResult? {
        guard isInitialized else {
            Logger.log.error("Swiss Ephemeris not initialized")
            return nil
        }
        var xnasc = [Double](repeating: 0.0, count: 6)  // ascending node
        var xndsc = [Double](repeating: 0.0, count: 6)  // descending node
        var xperi = [Double](repeating: 0.0, count: 6)  // perihelion/perigee
        var xaphe = [Double](repeating: 0.0, count: 6)  // aphelion/apogee
        var error = [CChar](repeating: 0, count: 256)
        
        // Ensure maximum precision by storing in a local variable with explicit type
        let preciseJD = julianDay
        
        // Use withUnsafeMutableBufferPointer to ensure proper memory handling when passing multiple arrays to C function
        // This ensures all arrays are properly aligned and contiguous in memory
        var returnCode: Int32 = 0
        var errorMessage: String = ""
        
        xnasc.withUnsafeMutableBufferPointer { xnascBuffer in
            xndsc.withUnsafeMutableBufferPointer { xndscBuffer in
                xperi.withUnsafeMutableBufferPointer { xperiBuffer in
                    xaphe.withUnsafeMutableBufferPointer { xapheBuffer in
                        error.withUnsafeMutableBufferPointer { errorBuffer in
                            // Ensure all base addresses are non-nil before calling C function
                            guard let xnascPtr = xnascBuffer.baseAddress,
                                  let xndscPtr = xndscBuffer.baseAddress,
                                  let xperiPtr = xperiBuffer.baseAddress,
                                  let xaphePtr = xapheBuffer.baseAddress,
                                  let errorPtr = errorBuffer.baseAddress else {
                                Logger.log.error("Failed to get valid pointers for apsides calculation")
                                return
                            }
                            returnCode = SEWrapper.locked { swe_nod_aps_ut(
                                preciseJD,
                                Int32(planet),
                                Int32(flags),
                                Int32(method),
                                xnascPtr,
                                xndscPtr,
                                xperiPtr,
                                xaphePtr,
                                errorPtr
                            ) }
                            if returnCode < 0 {
                                errorMessage = String(cString: errorPtr)
                            }
                        }
                    }
                }
            }
        }
        
        guard returnCode >= 0 else {
            Logger.log.error("Error calculating apsides: \(errorMessage)")
            return nil
        }
        
        return ApsidesResult(
            ascendingNode: xnasc,
            descendingNode: xndsc,
            perihelion: xperi,
            aphelion: xaphe
        )
    }
    
}
