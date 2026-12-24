// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AppKit
import IOKit

/// Сбор информации о Mac: модель, серийный номер, версия macOS
enum SystemInfo {

    static func modelIdentifier() -> String {
        var size: Int = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buffer = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    static func osVersion() -> String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "macOS \(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    static func serialNumber() -> String {
        let service = IOServiceGetMatchingService(
            kIOMainPortDefault,
            IOServiceMatching("IOPlatformExpertDevice")
        )
        guard service != 0 else { return "Unknown" }
        defer { IOObjectRelease(service) }

        let key = "IOPlatformSerialNumber" as CFString
        guard let prop = IORegistryEntryCreateCFProperty(service, key, kCFAllocatorDefault, 0)
                else { return "Unknown" }
        let cfStr = prop.takeRetainedValue()
        guard let swiftStr = cfStr as? String else { return "Unknown" }
        return swiftStr
    }

    /// JSON с данными устройства для параметра device_data API
    static func deviceDataJSON() -> String {
        let size = NSScreen.main?.visibleFrame.size
        let payload: [String: Any] = [
            "model": modelIdentifier(),
            "os": osVersion(),
            "platform": "macOS",
            "ua": "iDevicePro MacOpenMenuTool/1.0",
            "screen": size.map { "\($0.width)x\($0.height)" } ?? ""
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let str = String(data: data, encoding: .utf8) else { return "{}" }
        return str
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
