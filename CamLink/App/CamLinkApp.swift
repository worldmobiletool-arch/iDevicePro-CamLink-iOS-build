// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI

@main
struct CamLinkApp: App {

    init() {
        // dark status bar text on our dark background
        UINavigationBar.appearance().tintColor = UIColor(Theme.accent)
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    var body: some Scene {
        WindowGroup {
            MainView()
                .preferredColorScheme(.dark)
        }
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
