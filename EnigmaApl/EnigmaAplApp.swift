//
//  EnigmaAplApp.swift
//  EnigmaApl
//
//  Created by Jan Kampherbeek on 15/12/2025.
//

import SwiftUI
import SwiftData
import CoreText

@main
struct EnigmaAplApp: App {

    @StateObject private var composition: AppComposition

    // Create a single SEWrapper instance at app startup for thread-safety
    // Swiss Ephemeris is single-threaded, so we must use one instance throughout the app lifecycle
    // Stored as a let property to ensure it persists for the entire app lifetime
    private let seWrapper: SEWrapper

    init() {
        // Register custom font explicitly — UIAppFonts is iOS-only and ignored on macOS
        if let fontURL = Bundle.main.url(forResource: "EnigmaAstrology3", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
#if os(macOS)
        // Always show scrollers in this app, also when the system setting is "when scrolling", so it is clear
        // when content does not fit and can be scrolled. Must be set before the first scroll view is created.
        UserDefaults.standard.set("Always", forKey: "AppleShowScrollBars")
#endif
        // Initialize logging
        Logger.configure()
        // Create SEWrapper in init to ensure it's initialized before body is accessed
        self.seWrapper = SEWrapper()

        // Create ONE AppState and pass it into composition
        let state = AppState()
        _composition = StateObject(wrappedValue: AppComposition(app: state))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .scrollIndicators(.visible)
                .environmentObject(composition)
                .environmentObject(composition.app)
                .modelContainer(PersistenceController.shared.container)
        }
        .commands {
            // Show/Hide Sidebar in the View menu (HIG)
            SidebarCommands()
            AppCommands(
                app: composition.app,
                radixNav: composition.radixNav,
                progressiveNav: composition.progressiveNav,
                researchNav: composition.researchNav,
                cyclesNav: composition.cyclesNav,
                importExportNav: composition.importExportNav,
                unsavedChanges: composition.unsavedChanges
            )
        }

        Settings {
            SettingsScreen()
        }

        Window(Text(NSLocalizedString("about.title", tableName: "About", bundle: .main, comment: "")), id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
        // Prevents the automatic item for this window in the Window menu
        .commandsRemoved()
    }
}
