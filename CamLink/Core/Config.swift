// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// App-wide settings: the signaling server address.
/// The default points at the iDevicePro relay on the user's VPS.
enum Config {

    static let defaultServer = "wss://89-124-96-233.sslip.io:9444"

    private static let key = "camlink.server"

    static var server: String {
        get {
            let saved = UserDefaults.standard.string(forKey: key)
            if let saved, !saved.isEmpty { return saved }
            return defaultServer
        }
        set {
            let clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            UserDefaults.standard.set(clean, forKey: key)
        }
    }

    static func resetServer() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
