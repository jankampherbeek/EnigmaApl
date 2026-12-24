//
//  AppComposition.swift
//  EnigmaApl
//
//  Created by Jan Kampherbeek on 24/02/2026.
//

import SwiftUI
import SwiftData
import Combine

// Creates and injects app-level objects (including navigators) as EnvironmentObjects
@MainActor
final class AppComposition: ObservableObject {
    let app: AppState
    let chartSession: ChartSession
    let radixNav: RadixNavigator
    let progressiveNav: ProgressiveNavigator
    let researchNav: ResearchNavigator
    let cyclesNav: CyclesNavigator
    let synastryNav: SynastryNavigator
    let synastryModel: SynastryModel
    let importExportNav: ImportExportNavigator
    let cyclesModel: AstronomicalCyclesModel
    let wavesModel: WavesModel
    let progressiveSession: ProgressiveSession
    let transitModel: TransitModel
    let secondaryModel: SecondaryModel
    let symbolicModel: SymbolicModel
    let logTimeScaleModel: LogTimeScaleModel
    let agePointModel: AgePointModel
    let zodiacDivisionsModel: ZodiacDivisionsModel
    let altZodiacStartModel: AltZodiacStartModel
    let enneagramModel: EnneagramModel
    let vspModel: VspModel
    let solarReturnModel: SolarReturnModel
    let primDirModel: PrimDirModel
    let preNatalModel: PreNatalModel
    let progressiveCalendarModel: ProgressiveCalendarModel
    let eclipsesModel: EclipsesModel
    let ephemerisModel: EphemerisModel
    let longTimeEphemerisModel: LongTimeEphemerisModel
    let fixStarModel: FixStarModel
    let paranModel: ParansModel
    let harmonicOrbsModel: HarmonicOrbsModel
    let lotsModel: LotsModel
    let configNav: ConfigNavigator
    let unsavedChanges: UnsavedChangesGuard
    let horoscopeRepository: HoroscopeRepository
    let eventRepository: EventRepository
    let locationService: LocationService
    let startupChartModel: StartupChartModel

    init(app: AppState) {
        self.app = app
        self.chartSession = ChartSession()
        self.configNav = ConfigNavigator()
        self.unsavedChanges = UnsavedChangesGuard()
        let context = PersistenceController.shared.container.mainContext
        self.horoscopeRepository = HoroscopeRepository(context: context)
        self.eventRepository = EventRepository(context: context)
        self.locationService = LocationService()
        self.startupChartModel = StartupChartModel(locationProvider: locationService)

        self.radixNav = RadixNavigator(nav: Binding(
            get: { app.nav.radix },
            set: { app.nav.radix = $0 }
        ))

        self.progressiveNav = ProgressiveNavigator(nav: Binding(
            get: { app.nav.progressive },
            set: { app.nav.progressive = $0 }
        ))

        self.researchNav = ResearchNavigator(nav: Binding(
            get: { app.nav.research },
            set: { app.nav.research = $0 }
        ))

        self.cyclesNav = CyclesNavigator(nav: Binding(
            get: { app.nav.cycles },
            set: { app.nav.cycles = $0 }
        ))

        self.synastryNav = SynastryNavigator(nav: Binding(
            get: { app.nav.synastry },
            set: { app.nav.synastry = $0 }
        ))
        self.synastryModel = SynastryModel()
        self.importExportNav = ImportExportNavigator(nav: Binding(
            get: { app.nav.importExport },
            set: { app.nav.importExport = $0 }
        ))
        self.cyclesModel = AstronomicalCyclesModel()
        self.wavesModel = WavesModel()
        self.progressiveSession = ProgressiveSession()
        self.transitModel = TransitModel()
        self.secondaryModel = SecondaryModel()
        self.symbolicModel = SymbolicModel()
        self.logTimeScaleModel = LogTimeScaleModel()
        self.agePointModel = AgePointModel()
        self.zodiacDivisionsModel = ZodiacDivisionsModel()
        self.altZodiacStartModel = AltZodiacStartModel()
        self.enneagramModel = EnneagramModel()
        self.vspModel = VspModel()
        self.solarReturnModel = SolarReturnModel()
        self.primDirModel = PrimDirModel()
        self.preNatalModel = PreNatalModel()
        self.progressiveCalendarModel = ProgressiveCalendarModel()
        self.eclipsesModel = EclipsesModel()
        self.ephemerisModel = EphemerisModel()
        self.longTimeEphemerisModel = LongTimeEphemerisModel()
        self.fixStarModel = FixStarModel()
        self.paranModel = ParansModel()
        self.harmonicOrbsModel = HarmonicOrbsModel()
        self.lotsModel = LotsModel()
        removeOrphanedEventsOnce()
    }

    /// One-time clean-up: earlier versions kept the events of a deleted horoscope, without any link to a horoscope.
    private func removeOrphanedEventsOnce() {
        let key = "orphanedEventsRemoved"
        guard !AppEnvironment.usesInMemoryStore, !UserDefaults.standard.bool(forKey: key) else { return }
        // On failure the flag is not set, so it is tried again at the next start.
        guard (try? eventRepository.deleteWithoutHoroscope()) != nil else { return }
        UserDefaults.standard.set(true, forKey: key)
    }
}
