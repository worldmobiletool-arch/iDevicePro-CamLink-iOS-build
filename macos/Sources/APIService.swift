// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Проверка SN через check_serial_core.php (IDP_ALLOWED_SERVICE_KEY = 'A5')
/// Ответ: plain text "AUTHORIZED" / "UNAUTHORIZED"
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

    enum SerialStatus {
        case authorized
        case unauthorized
        case other(String)
    }

    /// Ephemeral-сессия: без кэша и cookie, чтобы ответ всегда был живым
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.httpCookieStorage = nil
        cfg.timeoutIntervalForRequest = AppConfig.requestTimeout
        return URLSession(configuration: cfg)
    }()

    func checkSerial(_ serial: String) async throws -> SerialStatus {
        guard var comps = URLComponents(string: AppConfig.snCheckURL) else {
            throw APIError.invalidURL
        }
        comps.queryItems = [URLQueryItem(name: "sn", value: serial)]
        guard let url = comps.url else { throw APIError.invalidURL }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = AppConfig.requestTimeout
        req.setValue("text/plain, */*", forHTTPHeaderField: "Accept")

        let data: Data
        do {
            (data, _) = try await session.data(for: req)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        let text = (String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if text == "AUTHORIZED" { return .authorized }
        if text == "UNAUTHORIZED" { return .unauthorized }
        return .other(text)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
