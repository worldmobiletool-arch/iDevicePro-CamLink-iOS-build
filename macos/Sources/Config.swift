// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Конфигурация подключения к вашему серверу fmioff/api.php
enum AppConfig {
    /// Адрес API. Можно переопределить переменной окружения IDEVICE_API_BASE
    static let apiBase: String = {
        if let env = ProcessInfo.processInfo.environment["IDEVICE_API_BASE"], !env.isEmpty {
            return env.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return "https://legendunlocker.com/fmioff/api.php"
    }()

    /// API-ключ из data/api_keys.json. Можно переопределить IDEVICE_API_KEY
    static let apiKey: String = {
        if let env = ProcessInfo.processInfo.environment["IDEVICE_API_KEY"], !env.isEmpty {
            return env
        }
        return "idevicepro_live_9f3a7c21b8e54d06"
    }()

    static let requestTimeout: TimeInterval = 60
    static let statusPollInterval: TimeInterval = 3
    static let statusPollAttempts: Int = 120

    static let telegramURL = "https://t.me/idevice_pro1"
    static let tutorialURL = apiBase
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
