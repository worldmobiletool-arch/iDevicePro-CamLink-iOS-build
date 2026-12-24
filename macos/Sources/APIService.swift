// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// Сетевой клиент для /fmioff/api.php (generate, status, remove, ping)
final class APIService {

    enum APIError: LocalizedError {
        case invalidURL
        case transport(String)
        case server(String)

        var errorDescription: String? {
            switch self {
            case .invalidURL: return "Invalid API URL"
            case .transport(let m): return "Connection error: \(m)"
            case .server(let m): return "Server error: \(m)"
            }
        }
    }

    struct GenerateResponse: Decodable {
        let success: Bool
        let code: String?
        let expires: String?
        let client: String?
        let error: String?
    }

    struct StatusResponse: Decodable {
        let success: Bool?
        let code: String?
        let exists: Bool?
        let status: String?
        let created_at: String?
        let expires_at: String?
        let error: String?
    }

    struct RemoveResponse: Decodable {
        let success: Bool?
        let code: String?
        let status: String?
        let response: String?
        let server_output: String?
        let error: String?
    }

    struct PingResponse: Decodable {
        let success: Bool?
        let message: String?
        let server: String?
        let time: String?
    }

    private func makeURL(_ params: [String: String]) throws -> URL {
        var comps = URLComponents(string: AppConfig.apiBase)
        guard comps != nil else { throw APIError.invalidURL }
        var items = [URLQueryItem(name: "key", value: AppConfig.apiKey)]
        for (k, v) in params {
            items.append(URLQueryItem(name: k, value: v))
        }
        comps!.queryItems = items
        guard let url = comps!.url else { throw APIError.invalidURL }
        return url
    }

    private func request<T: Decodable>(_ params: [String: String], as type: T.Type) async throws -> T {
        let url = try makeURL(params)
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = AppConfig.requestTimeout
        req.setValue("iDevicePro MacOpenMenuTool/1.0", forHTTPHeaderField: "User-Agent")

        let data: Data
        do {
            (data, _) = try await URLSession.shared.data(for: req)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw APIError.server("Invalid JSON: \(text.prefix(200))")
        }
    }

    func ping() async throws -> PingResponse {
        try await request(["action": "ping"], as: PingResponse.self)
    }

    /// Принимает return_url с code= или grant_code напрямую, возвращает 4-значный код
    func generate(_ input: String, deviceData: String? = nil) async throws -> GenerateResponse {
        var params = ["action": "generate"]
        if input.contains("code=") {
            params["return_url"] = input
        } else {
            params["grant_code"] = input
        }
        if let deviceData = deviceData, !deviceData.isEmpty {
            params["device_data"] = deviceData
        }
        return try await request(params, as: GenerateResponse.self)
    }

    func status(_ code: String) async throws -> StatusResponse {
        try await request(["action": "status", "code": code], as: StatusResponse.self)
    }

    /// Выполняет FMI OFF по 4-значному коду (сервер сам работает с Apple)
    func remove(_ code: String) async throws -> RemoveResponse {
        try await request(["action": "remove", "code": code], as: RemoveResponse.self)
    }

    /// Извлекает grant_code из URL или строки
    static func extractGrantCode(_ input: String) -> String? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if let range = s.range(of: "[?&/#]code=([A-Za-z0-9._\\-]+)", options: .regularExpression) {
            let part = s[range]
            if let eq = part.firstIndex(of: "=") {
                return String(part[part.index(after: eq)...])
            }
        }
        if s.range(of: "^[A-Za-z0-9._\\-]{8,}$", options: .regularExpression) != nil {
            return s
        }
        return nil
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
