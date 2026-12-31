// UTOffsetTextTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import Testing
@testable import EnigmaApl

struct UTOffsetTextTests {

    @Test("Offset text: seconds are shown only when there are any, and are read back",
          arguments: [(3600, "+01:00"), (-19800, "-05:30"), (1172, "+00:19:32"), (-1172, "-00:19:32"), (0, "+00:00")])
    func testRoundTrip(seconds: Int, text: String) {
        #expect(UTOffsetText.text(totalSeconds: seconds) == text)
        #expect(UTOffsetText.totalSeconds(text) == seconds)
    }

    @Test("Offset text: text that is not an offset gives nil", arguments: ["", "UTC", "+01", "+aa:00", "+01:00:xx"])
    func testUnreadable(text: String) {
        #expect(UTOffsetText.totalSeconds(text) == nil)
    }

    @Test("Offset from input fields: daylight saving time is added")
    func testFields() {
        #expect(UTOffsetText.totalSeconds(hour: 0, minute: 19, second: 32, direction: .later, dst: .dst) == 4772)
        #expect(UTOffsetText.totalSeconds(hour: 5, minute: 0, second: 1, direction: .earlier, dst: .noDST) == -18001)
    }
}
