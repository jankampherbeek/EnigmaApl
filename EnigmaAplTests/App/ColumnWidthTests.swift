// ColumnWidthTests.swift
// EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
// Created by Jan Kampherbeek 2026

import AppKit
import SwiftUI
import SwiftData
import Testing
@testable import EnigmaApl

/// Opens the main window outside the screen and checks that input screens in the middle column are wide enough.
@MainActor
@Suite("Width of the middle column when an input screen is opened")
struct ColumnWidthTests {

    /// The width of the middle column that is not covered by the sidebar.
    private func visibleContentWidth(in view: NSView) -> CGFloat {
        guard let columns = splitView(in: view)?.arrangedSubviews, columns.count == 3 else { return 0 }
        return columns[1].frame.maxX - max(columns[1].frame.minX, columns[0].frame.maxX)
    }

    private func splitView(in view: NSView) -> NSSplitView? {
        if let splitView = view as? NSSplitView { return splitView }
        return view.subviews.lazy.compactMap { splitView(in: $0) }.first
    }

    @Test("The part beside the sidebar has the width the screen needs")
    func inputScreensAreWideEnough() async throws {
        let app = AppState()
        let composition = AppComposition(app: app)
        let host = NSHostingView(rootView: RootView()
            .environmentObject(composition)
            .environmentObject(app)
            .modelContainer(PersistenceController.shared.container))
        host.sizingOptions = []
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 100, width: 1280, height: 800),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.setContentSize(NSSize(width: 1280, height: 800))
        window.orderFrontRegardless()
        defer { window.close() }

        /// Waits until the column has at least this width, for 5 seconds at most.
        func width(atLeast minimum: CGFloat) async throws -> CGFloat {
            for _ in 0..<50 where visibleContentWidth(in: host) < minimum {
                try await Task.sleep(for: .milliseconds(100))
            }
            return visibleContentWidth(in: host)
        }

        // A screen that needs little space first, so the next screens have to make the column wider.
        app.nav.radix.inspector = .analysisLots
        try await Task.sleep(for: .milliseconds(500))
        app.nav.radix.inspector = .search
        // Text field (at least 200) and search button.
        #expect(try await width(atLeast: 300) >= 300)

        app.nav.mode = .cycles
        app.nav.cycles.section = .astronomicalCycles
        // Two columns with names of factors.
        #expect(try await width(atLeast: 440) >= 440)
    }
}
