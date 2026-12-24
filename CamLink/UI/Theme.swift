// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI

/// The app palette — same values as the Android build.
enum Theme {

    static let bg        = Color(hex: 0x0B1220)
    static let bgDeep    = Color(hex: 0x070C16)
    static let surface   = Color(hex: 0x131C2E)
    static let surface2  = Color(hex: 0x1B2740)
    static let stroke    = Color(hex: 0x24314D)

    static let accent    = Color(hex: 0x2B6CF6)
    static let accentDark = Color(hex: 0x0B2A6B)
    static let accentSoft = Color(hex: 0x1E3A6E)

    static let text      = Color(hex: 0xEAF0FA)
    static let textDim   = Color(hex: 0x93A4C0)
    static let textFaint = Color(hex: 0x5F7191)

    static let ok        = Color(hex: 0x22C55E)
    static let warn      = Color(hex: 0xF59E0B)
    static let err       = Color(hex: 0xEF4444)

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    /// The blue gradient used on the primary button and the hero card.
    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0x3B82F6), Color(hex: 0x2B6CF6), Color(hex: 0x0B2A6B)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x16233C), Color(hex: 0x0B1220)],
        startPoint: .top,
        endPoint: .bottom
    )
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
