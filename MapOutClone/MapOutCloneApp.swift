//
//  MapOutCloneApp.swift
//  MapOutClone
//
//  Created by Chloé Dequeker on 2026-01-11.
//

import SwiftUI

@main
struct MapOutCloneApp: App {
    init() {
        // Configure network blocker before any map views are created.
        // This ensures tile requests are blocked in offline-only mode by default.
        OfflineNetworkBlocker.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
