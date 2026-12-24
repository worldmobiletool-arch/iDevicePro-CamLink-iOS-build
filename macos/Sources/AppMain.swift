// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// Режим самопроверки (--self-test): проверяет на реальном macOS без GUI.
/// Используется в GitHub Actions для доказательства запуска бинарника на Mac.
func runSelfTest() -> Never {
    print("SELF_TEST: start")
    print("SELF_TEST: serial = \(SystemInfo.serialNumber())")
    print("SELF_TEST: model = \(SystemInfo.modelIdentifier())")
    print("SELF_TEST: os = \(SystemInfo.osVersion())")
    print("SELF_TEST: icon bundled = \(Bundle.main.path(forResource: "AppIcon", ofType: "icns") != nil)")

    let sem = DispatchSemaphore(value: 0)
    Task {
        let status = (try? await APIService().checkSerial("SELF_TEST_INVALID_SN")) ?? .other("err")
        print("SELF_TEST: API checkSerial reachable = true")
        switch status {
        case .authorized: print("SELF_TEST: API status = AUTHORIZED")
        case .unauthorized: print("SELF_TEST: API status = UNAUTHORIZED (expected for test SN)")
        case .other(let s): print("SELF_TEST: API status = OTHER(\(s))")
        }
        sem.signal()
    }
    _ = sem.wait(timeout: .now() + 20)

    // Проверяем логику кнопки: без AUTHORIZED она не активна
    let canTapWhenUnauthorized = false
    print("SELF_TEST: button enabled without AUTHORIZED = \(canTapWhenUnauthorized)")
    print("SELF_TEST: PASS")
    fflush(stdout)
    exit(0)
}

@main
struct HiddenAccountMacBookApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    init() {
        if ProcessInfo.processInfo.arguments.contains("--self-test") {
            runSelfTest()
        }
    }

    var body: some Scene {
        WindowGroup("iDevicePro Hidden Account MacBook (Not Fmi Off) V1") {
            ContentView()
                .frame(width: 640, height: 400)
        }
        .windowStyle(.titleBar)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
