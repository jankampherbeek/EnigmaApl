// HoroscopeDeletionTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
import SwiftData
import Foundation
@testable import EnigmaApl

@MainActor
struct HoroscopeDeletionTests {

    private let context: ModelContext
    private let horoscopes: HoroscopeRepository
    private let events: EventRepository
    private let first: HoroscopeModel
    private let second: HoroscopeModel

    init() throws {
        context = ModelContext(try PersistenceController.makeContainer(inMemory: true))
        horoscopes = HoroscopeRepository(context: context)
        events = EventRepository(context: context)
        first = try horoscopes.add(name: "First")
        second = try horoscopes.add(name: "Second")
        _ = try events.add(title: "Only first", julianDate: 1, horoscopes: [first])
        _ = try events.add(title: "Only second", julianDate: 2, horoscopes: [second])
        _ = try events.add(title: "Shared", julianDate: 3, horoscopes: [first, second])
    }

    @Test("Deleting a horoscope also deletes the events that are linked to that horoscope only")
    func testDelete() throws {
        #expect(horoscopes.exclusiveEvents(of: first).map(\.title) == ["Only first"])

        try horoscopes.delete(first)

        #expect(try horoscopes.fetchAll().map(\.name) == ["Second"])
        #expect(try events.fetchAll().map(\.title) == ["Only second", "Shared"])
        #expect(second.events.count == 2)
    }

    @Test("The clean-up deletes only events without a horoscope")
    func testCleanUp() throws {
        // The situation left by earlier versions: the horoscope is gone, its event is not.
        context.delete(first)
        try context.save()
        #expect(try events.fetchAll().count == 3)

        try events.deleteWithoutHoroscope()

        #expect(try events.fetchAll().map(\.title) == ["Only second", "Shared"])
    }

    @Test("A deleted horoscope and its events are released by the session and the event list")
    func testSessionReleasesDeletedEvents() throws {
        let session = ProgressiveSession()
        let model = TransitModel()
        model.setup(context: context)
        model.setSession(session)
        let deletedEvents = horoscopes.exclusiveEvents(of: first)
        session.select(try #require(deletedEvents.first))

        session.prepareForHoroscopeDeletion(events: deletedEvents)
        try horoscopes.delete(first)

        #expect(session.selectedEvent == nil)
        #expect(model.selectedEvent == nil)
        #expect(model.horoscope == nil)
        #expect(model.events.isEmpty)
    }
}
