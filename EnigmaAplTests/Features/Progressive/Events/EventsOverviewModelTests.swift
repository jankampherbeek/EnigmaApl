// EventsOverviewModelTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import SwiftData
import Foundation
@testable import EnigmaApl

@MainActor
struct EventsOverviewModelTests {

    private func makeContext() throws -> ModelContext {
        let schema = Schema([HoroscopeModel.self, HoroscopeDateTimeModel.self, EventModel.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: schema, configurations: config))
    }

    private func makeRequest() -> CalcRequest {
        CalcRequest(JulianDay: 2434406.8, FactorsToUse: [], HouseSystem: 80, Latitude: 52.0,
                    Longitude: 6.0, Height: 0.0, calculationConfig: CalculationConfig())
    }

    private func makeChart() -> FullChart {
        let cusp = FullCuspPosition(longitude: 0, rightAscension: 0, declination: 0,
                                    horizontal: HorizontalPosition(azimuth: 0, altitude: 0))
        let houses = HousePositions(cusps: [], ascendant: cusp, midheaven: cusp, eastpoint: cusp, vertex: cusp)
        return FullChart(Coordinates: [:], HousePositions: houses, SiderealTime: 0, JulianDay: 2434406.8, Obliquity: 23.4)
    }

    /// A stored horoscope with two events, loaded in the model.
    private func makeModel(session: ProgressiveSession, context: ModelContext) throws -> EventsOverviewModel {
        let horoscope = HoroscopeModel(name: "Test", latitude: 52.0, longitude: 6.0)
        context.insert(horoscope)
        try context.save()
        let orchestrator = EventsOrchestrator(context: context)
        try orchestrator.create(values: EventValues(title: "First", julianDate: 2450000.5), chartId: horoscope.id)
        try orchestrator.create(values: EventValues(title: "Second", julianDate: 2460000.5), chartId: horoscope.id)

        let model = EventsOverviewModel()
        model.setup(context: context)
        model.setSession(session)
        model.loadHoroscope(matching: NamedChart(name: "Test", chart: makeChart(), baseRequest: makeRequest(), horoscopeId: horoscope.id))
        return model
    }

    @Test("Deleting an event removes it from the list and from the selection")
    func testDelete() throws {
        let context = try makeContext()
        let session = ProgressiveSession()
        let model = try makeModel(session: session, context: context)
        #expect(model.events.map(\.title) == ["First", "Second"])
        model.select(model.events[0])

        model.delete(model.events[0])

        #expect(model.errorMessage == nil)
        #expect(model.events.map(\.title) == ["Second"])
        #expect(session.selectedEvent == nil)
    }

    @Test("Edited values are shown in the list and used for the selected event")
    func testEdit() throws {
        let context = try makeContext()
        let session = ProgressiveSession()
        let model = try makeModel(session: session, context: context)
        model.select(model.events[0])

        try EventsOrchestrator(context: context).updateValues(
            model.events[0], values: EventValues(title: "Changed", julianDate: 2451111.5))
        model.reload()

        #expect(model.events.map(\.title) == ["Changed", "Second"])
        #expect(session.selectedEvent?.julianDate == 2451111.5)
    }

    @Test("A chart that is not stored gets no horoscope, even when a stored horoscope has the same name")
    func testNotStored() throws {
        let context = try makeContext()
        let session = ProgressiveSession()
        let model = try makeModel(session: session, context: context)
        model.select(model.events[0])

        model.loadHoroscope(matching: NamedChart(name: "Test", chart: makeChart(), baseRequest: makeRequest()))

        #expect(model.horoscope == nil)
        #expect(model.events.isEmpty)
        #expect(session.selectedEvent == nil)
    }
}
