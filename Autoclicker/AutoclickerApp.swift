//
//  AutoclickerApp.swift
//  Autoclicker
//
//  Created by Jaidi Grotemeyer on 28.12.26.
//

import SwiftUI

/// Beendet die App beim Schließen des Fensters und stoppt dabei immer das Klicken.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        Clicker.shared.stop(reason: "App beendet.")
        Clicker.shared.unregisterStopHotKey()
    }
}

@main
struct AutoclickerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}
