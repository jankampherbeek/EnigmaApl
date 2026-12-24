// SecondaryModel.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Foundation
import SwiftData
import Combine

/// Shared model for SecondaryScreen and SecondaryResults.
/// Created once in AppComposition and injected as an EnvironmentObject.
@MainActor
final class SecondaryModel: ObservableObject {

    @Published private(set) var events: [EventModel] = []
    @Published private(set) var horoscope: HoroscopeModel?
    @Published var selectedEvent: EventModel?
    @Published private(set) var results: [Factors: ProgressivePosition] = [:]
    /// Progressed cusps, Ascendant and MC; nil when `cuspMethod` is `.none` or nothing was calculated.
    @Published private(set) var cuspPositions: SecondaryCuspPositions?
    /// Method for progressed cusps. Changing it clears the results.
    @Published var cuspMethod: SecondaryCuspMethods = .none {
        didSet { if oldValue != cuspMethod { clearResults() } }
    }
    @Published var errorMessage: String?

    /// Radix chart for which the horoscope was loaded; used for the progressed cusps.
    private var radixChart: NamedChart?

    /// Secondary positions used for aspects with the radix: the factors plus the progressed
    /// Ascendant and MC. The other progressed cusps are not used for aspects.
    var aspectPositions: [Factors: ProgressivePosition] {
        var positions = results
        if let cusps = cuspPositions {
            positions[.ascendant] = cusps.ascendant
            positions[.mc] = cusps.mc
        }
        return positions
    }

    private var modelContext: ModelContext?
    private var progressiveSession: ProgressiveSession?
    private var cancellables = Set<AnyCancellable>()

    func setup(context: ModelContext) {
        modelContext = context
    }

    func setSession(_ session: ProgressiveSession) {
        progressiveSession = session
        selectedEvent = session.selectedEvent
        session.horoscopeWillBeDeleted
            .sink { [weak self] in
                self?.horoscope = nil
                self?.events = []
                self?.selectedEvent = self?.progressiveSession?.selectedEvent
                self?.clearResults()
            }
            .store(in: &cancellables)
        session.$selectedEvent
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] event in
                self?.selectedEvent = event
                self?.clearResults()
            }
            .store(in: &cancellables)
    }

    func loadHoroscope(matching namedChart: NamedChart) {
        guard let context = modelContext else { return }
        let repo = HoroscopeRepository(context: context)
        do {
            let all = try repo.fetchAll()
            let newHoroscope = all.first(where: { $0.id == namedChart.horoscopeId })
            if let current = horoscope, current.id != newHoroscope?.id {
                progressiveSession?.clearSelection()
                clearResults()
            }
            radixChart = namedChart
            horoscope = newHoroscope
            refreshEvents()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func select(_ event: EventModel) {
        progressiveSession?.select(event)
        clearResults()
    }

    func reload() {
        refreshEvents()
    }

    func calculate() {
        guard let event = selectedEvent, let context = modelContext else { return }
        errorMessage = nil
        guard let natalJD = horoscope?.dateTimes.first(where: { $0.isPreferred })?.julianDate else {
            errorMessage = NSLocalizedString(SecondaryKeys.errorNoNatalJD, tableName: "Secondary", bundle: .main, comment: "")
            return
        }
        let request = ProgressiveCalcRequest(
            julianDay: event.julianDate,
            method: .secdir,
            natalJulianDay: natalJD
        )
        let orchestrator = ProgressiveOrchestrator(context: context)
        do {
            results = try orchestrator.progressivePositions(request)
            cuspPositions = nil
            if cuspMethod != .none, let radix = radixChart {
                cuspPositions = try SecondaryCuspsCalculator.calculate(
                    method:       cuspMethod,
                    radix:        radix.chart,
                    radixRequest: radix.baseRequest,
                    natalJD:      natalJD,
                    eventJD:      event.julianDate,
                    seWrapper:    SEWrapper()
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func clearResults() {
        results = [:]
        cuspPositions = nil
    }

    private func refreshEvents() {
        events = (horoscope?.events ?? []).sorted { $0.julianDate < $1.julianDate }
    }
}
