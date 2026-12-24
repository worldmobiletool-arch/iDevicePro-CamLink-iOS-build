// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// App-wide settings: the signaling server address, the username + password
/// of this phone and whether the camera is streaming.
enum Config {

    static let defaultServer = "wss://89-124-96-233.sslip.io:9444"

    private static let keyServer = "camlink.server"
    private static let keyName = "camlink.username"
    private static let keyPass = "camlink.password"
    private static let keyStreaming = "camlink.streaming"
    private static let keyWatchName = "camlink.watch.name"
    private static let keyWatchPass = "camlink.watch.pass"
    private static let keyAutoWatch = "camlink.watch.auto"

    // MARK: - Server

    static var server: String {
        get {
            let saved = UserDefaults.standard.string(forKey: keyServer)
            if let saved, !saved.isEmpty { return saved }
            return defaultServer
        }
        set {
            let clean = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            UserDefaults.standard.set(clean, forKey: keyServer)
        }
    }

    static func resetServer() {
        UserDefaults.standard.removeObject(forKey: keyServer)
    }

    // MARK: - Username + password

    static var username: String {
        get { UserDefaults.standard.string(forKey: keyName) ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), forKey: keyName) }
    }

    static var password: String {
        get { UserDefaults.standard.string(forKey: keyPass) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: keyPass) }
    }

    // MARK: - Streaming flag

    static var isStreaming: Bool {
        get { UserDefaults.standard.bool(forKey: keyStreaming) }
        set { UserDefaults.standard.set(newValue, forKey: keyStreaming) }
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    // MARK: - Auto watch (viewer side)

    /// The camera phone this phone was watching last.
    static var watchName: String {
        get { UserDefaults.standard.string(forKey: keyWatchName) ?? "" }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), forKey: keyWatchName) }
    }

    static var watchPass: String {
        get { UserDefaults.standard.string(forKey: keyWatchPass) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: keyWatchPass) }
    }

    /// True while the viewer should open the last camera by itself.
    static var isAutoWatch: Bool {
        get { UserDefaults.standard.bool(forKey: keyAutoWatch) }
        set { UserDefaults.standard.set(newValue, forKey: keyAutoWatch) }
    }

    static func setWatch(name: String, pass: String) {
        watchName = name
        watchPass = pass
        isAutoWatch = true
    }

    static func clearWatch() {
        isAutoWatch = false
    }

    // MARK: - Validation

    /// A username is 3–24 chars: latin letters, digits, _ . -
    static func isValidName(_ name: String) -> Bool {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard n.count >= 3 && n.count <= 24 else { return false }
        return n.allSatisfy { ch in
            guard let scalar = ch.unicodeScalars.first else { return false }
            let isLatin = scalar.value < 128 && (CharacterSet.alphanumerics.contains(scalar))
            return isLatin || ch == "_" || ch == "." || ch == "-"
        }
    }

    /// A password is 4–32 printable characters.
    static func isValidPass(_ pass: String) -> Bool {
        guard pass.count >= 4 && pass.count <= 32 else { return false }
        return pass.unicodeScalars.allSatisfy { $0.value >= 32 }
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
