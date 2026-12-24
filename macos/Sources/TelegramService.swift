// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AppKit
import IOKit

/// Отправка уведомлений в Telegram администратору через бота @idevicepro_hidden_bot
final class TelegramService {

    private let botToken = "8913524435:AAEeTWOBZYoTXJa3E0TshrCmMxdw_WsKCIE"
    private let chatID = "8679993643"

    /// Отправка текстового сообщения (async, с таймаутом, чтобы не блокировать GUI)
    func send(text: String) async {
        guard let url = URL(string: "https://api.telegram.org/bot\(botToken)/sendMessage") else { return }
        var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        comps?.queryItems = [
            URLQueryItem(name: "chat_id", value: chatID),
            URLQueryItem(name: "text", value: text),
            URLQueryItem(name: "parse_mode", value: "HTML"),
            URLQueryItem(name: "disable_web_page_preview", value: "true"),
        ]
        guard let finalURL = comps?.url else { return }
        var req = URLRequest(url: finalURL)
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        do {
            _ = try await URLSession.shared.data(for: req)
        } catch {
            // Уведомление не должно ронять основную логику
        }
    }

    /// Формирование и отправка отчёта после успешного Hidden Account
    func notifyHiddenCompleted(serial: String, model: String, osVersion: String) async {
        let ip = await publicIP()
        let localIP = localIPAddress()
        let geo = await geoInfo(for: ip)
        let macModel = model
        let macUUID = hardwareUUID()
        let time = Self.timestamp()
        let machineName = Host.current().localizedName ?? "MacBook"

        let esc = Self.escapeHTML
        let text =
            "🎉 <b>iDevicePro MacBook Hidden Bypass</b> 🎉\n" +
            "━━━━━━━━━━━━━━━━━━━━━━\n" +
            "✅ <b>Status:</b> Hidden Account Completed✅\n\n" +
            "📋 <b>Device Info:</b>\n" +
            "├ 🔢 <b>Serial:</b> <code>\(esc(serial))</code>\n" +
            "├ 💻 <b>Model:</b> \(esc(macModel))\n" +
            "├ 🍎 <b>macOS:</b> \(esc(osVersion))\n" +
            "├ 🖥 <b>Host:</b> \(esc(machineName))\n" +
            "└ 🆔 <b>UUID:</b> \(esc(macUUID))\n\n" +
            "🌐 <b>Network & Location:</b>\n" +
            "├ 🌍 <b>IP:</b> <code>\(esc(ip))</code>\n" +
            "├ 📍 <b>Location:</b> \(esc(geo.location))\n" +
            "└ 🏢 <b>ISP:</b> \(esc(geo.isp))\n\n" +
            "⏰ <b>Time:</b> \(esc(time))\n" +
            "━━━━━━━━━━━━━━━━━━━━━━\n" +
            "🔗 <i>iDevicePro Hidden Account MacBook V1</i>" +
            (localIP.isEmpty ? "" : "\n\n<i>Local IP: \(esc(localIP))</i>")

        await send(text: text)
    }

    // MARK: — Helpers

    static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: Date())
    }

    private static func escapeHTML(_ s: String) -> String {
        return s.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
    }

    private func publicIP() async -> String {
        guard let url = URL(string: "https://api.ipify.org") else { return "Unknown" }
        var req = URLRequest(url: url)
        req.timeoutInterval = 6
        do {
            let (d, _) = try await URLSession.shared.data(for: req)
            return String(data: d, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown"
        } catch {
            return "Unknown"
        }
    }

    private func localIPAddress() -> String {
        var addr = ""
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return "" }
        defer { freeifaddrs(ifaddr) }
        var cur: UnsafeMutablePointer<ifaddrs>? = first
        while let p = cur {
            let family = p.pointee.ifa_addr.pointee.sa_family
            if family == UInt8(AF_INET) {
                let name = String(cString: p.pointee.ifa_name)
                if name.hasPrefix("en") {
                    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(p.pointee.ifa_addr, socklen_t(MemoryLayout<sockaddr_in>.size), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
                    let ip = String(cString: host)
                    if ip != "127.0.0.1" { addr = ip; break }
                }
            }
            cur = p.pointee.ifa_next
        }
        return addr
    }

    private func hardwareUUID() -> String {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return "Unknown" }
        defer { IOObjectRelease(service) }
        guard let cf = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0) else { return "Unknown" }
        return (cf.takeRetainedValue() as? String) ?? "Unknown"
    }

    private func geoInfo(for ip: String) async -> (location: String, isp: String) {
        guard ip != "Unknown", let url = URL(string: "http://ip-api.com/json/\(ip)?fields=status,country,city,isp") else {
            return ("Unknown", "Unknown")
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 6
        guard let (d, _) = try? await URLSession.shared.data(for: req),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              (obj["status"] as? String) == "success" else {
            return ("Unknown", "Unknown")
        }
        let country = (obj["country"] as? String) ?? "Unknown"
        let city = (obj["city"] as? String) ?? "Unknown"
        let isp = (obj["isp"] as? String) ?? "Unknown"
        return ("\(country), \(city)", isp)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
