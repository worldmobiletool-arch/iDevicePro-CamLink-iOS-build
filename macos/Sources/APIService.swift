// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Только проверка серийного номера и статуса Hidden Account (как в оригинале)
final class APIService {

    enum APIError: LocalizedError {
        case invalidURL
        case transport(String)
        case server(String)

        var errorDescription: String? {
            switch self {
            case .invalidURL: return "Invalid URL"
            case .transport(let m): return "Connection error: \(m)"
            case .server(let m): return "Server error: \(m)"
            }
        }
    }

    /// GET /api/sncheck?sn=<SERIAL>  (curl -sk в оригинале)
    func checkSerial(_ serial: String) async throws -> String {
        let urlStr = AppConfig.snCheckURL + serial.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
        guard let url = URL(string: urlStr) else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = AppConfig.requestTimeout
        return try await send(req)
    }

    /// POST /api/checktool  -d "SN=<SERIAL>"
    func checkTool(_ serial: String) async throws -> String {
        guard let url = URL(string: AppConfig.checkToolURL) else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = AppConfig.requestTimeout
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = "SN=\(serial)".data(using: .utf8)
        return try await send(req)
    }

    /// GET /api/checkreg?sn=<SERIAL> — проверка, оформлен ли заказ
    func checkRegistered(_ serial: String) async throws -> String {
        let urlStr = AppConfig.checkRegURL + "?sn=" + serial.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
        guard let url = URL(string: urlStr) else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = AppConfig.requestTimeout
        return try await send(req)
    }

    private func send(_ req: URLRequest) async throws -> String {
        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: req)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }
        return String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
