// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Конфигурация: iDevicePro Hidden Account MacBook (Not Fmi Off) V1
enum AppConfig {
    /// Сервер проверки серийного номера (сервис A5, ответ: AUTHORIZED / UNAUTHORIZED)
    static let snCheckURL = "https://idevicepro.ru/panel/check_serial_a5.php"

    /// Ссылка на оформление заказа/регистрацию SN
    static let orderURL = "https://idevicepro.ru/panel/register.php"

    static let requestTimeout: TimeInterval = 15
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
