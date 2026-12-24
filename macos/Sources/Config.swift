// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Конфигурация: iDevicePro Hidden Account MacBook (Not Fmi Off) V1
enum AppConfig {
    /// Основной адрес Check Serial (можно переопределить IDEVICE_API_BASE)
    static let apiBase: String = {
        if let env = ProcessInfo.processInfo.environment["IDEVICE_API_BASE"], !env.isEmpty {
            return env.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return "https://idevicepro.ru/panel"
    }()

    static let snCheckURL = apiBase + "/check_serial_a5.php"

    /// Необязательный токен/ключ для авторизации на панели (IDEVICE_API_KEY)
    static let apiKey: String = {
        ProcessInfo.processInfo.environment["IDEVICE_API_KEY"] ?? ""
    }()

    /// Необязательный cookie сессии панели (IDEVICE_SESSION)
    static let sessionCookie: String = {
        ProcessInfo.processInfo.environment["IDEVICE_SESSION"] ?? ""
    }()

    static let requestTimeout: TimeInterval = 15
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
