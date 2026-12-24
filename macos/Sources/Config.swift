// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Конфигурация: только原 логика Hidden Account + проверка серийного номера
enum AppConfig {
    /// Базовый адрес сервера проверки SN (можно переопределить IDEVICE_API_BASE)
    static let apiBase: String = {
        if let env = ProcessInfo.processInfo.environment["IDEVICE_API_BASE"], !env.isEmpty {
            return env.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return "https://thanhlapapple.vn"
    }()

    /// Точка проверки серийного номера
    static let snCheckURL = apiBase + "/api/sncheck?sn="

    /// Точка регистрации/проверки статуса (checktool / Hidden Account)
    static let checkToolURL = apiBase + "/api/checktool"

    /// Проверка регистрации в системе (оригинал: checkreghide / checkreg)
    static let checkRegURL = apiBase + "/api/checkreg"

    /// Таймаут сетевых запросов
    static let requestTimeout: TimeInterval = 15

    /// Интервал повторной проверки после заказа
    static let recheckInterval: TimeInterval = 15
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
