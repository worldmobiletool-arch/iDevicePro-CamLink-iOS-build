// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Check Serial через https://idevicepro.ru/panel/check_serial_a5.php
final class APIService {

    enum APIError: LocalizedError {
        case invalidURL
        case transport(String)

        var errorDescription: String? {
            switch self {
            case .invalidURL: return "Invalid URL"
            case .transport(let m): return "Connection error: \(m)"
            }
        }
    }

    func checkSerial(_ serial: String) async throws -> String {
        guard let url = URL(string: AppConfig.snCheckURL) else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = AppConfig.requestTimeout
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        req.httpBody = "sn=\(serial)".data(using: .utf8)

        if !AppConfig.apiKey.isEmpty {
            req.setValue(AppConfig.apiKey, forHTTPHeaderField: "X-API-Key")
            req.setValue(AppConfig.apiKey, forHTTPHeaderField: "Authorization")
        }
        if !AppConfig.sessionCookie.isEmpty {
            req.setValue("PHPSESSID=" + AppConfig.sessionCookie, forHTTPHeaderField: "Cookie")
        }

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
