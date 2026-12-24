// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import AppKit

/// iDevicePro Hidden Account MacBook (Not Fmi Off) V1
/// Точная логика:
/// 1. Открыть на Mac → показать Serial Number / OS Version / Model
/// 2. Скопировать Serial Number → отправить при оформлении заказа
/// 3. Check Serial → check_serial_a5.php (сервис A5):
///    - AUTHORIZED   → кнопка Hidden Account РАЗБЛОКИРОВАНА
///    - UNAUTHORIZED → кнопка Hidden Account ЗАБЛОКИРОВАНА, показывается «not registered / You can now order»
/// 4. После AUTHORIZED нажать Hidden Account → запрос пароля macOS (как в оригинале) → скрыть iCloud-аккаунт
struct ContentView: View {
    @State private var serialNumber = SystemInfo.serialNumber()
    @State private var osVersion = SystemInfo.osVersion()
    @State private var modelName = SystemInfo.modelIdentifier()
    @State private var info = "iDevicePro Hidden Account MacBook (Not Fmi Off) V1"
    @State private var logText = ""
    @State private var busy = false

    /// Статус регистрации SN на сервере — кнопка Hidden Account активна только при AUTHORIZED
    @State private var isAuthorized = false

    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    private let api = APIService()
    private let telegram = TelegramService()

    /// Иконка приложения из бандла (AppIcon.icns лежит в Resources, не в asset catalog)
    private var appIcon: NSImage? {
        if let path = Bundle.main.path(forResource: "AppIcon", ofType: "icns") {
            return NSImage(contentsOfFile: path)
        }
        return NSApp.applicationIconImage
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Group {
                    if let icon = appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .scaledToFit()
                    } else {
                        Image(systemName: "eye.slash.fill")
                            .resizable()
                            .scaledToFit()
                            .foregroundColor(.accentColor)
                    }
                }
                .frame(width: 72, height: 72)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 3) {
                    Text(info)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(2)
                    Text("Serial Number: \(serialNumber)")
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                    Text("OS Version: \(osVersion)")
                        .font(.system(size: 11, design: .monospaced))
                    Text("Model: \(modelName)")
                        .font(.system(size: 11, design: .monospaced))
                }
            }

            Divider()

            HStack(spacing: 10) {
                Button("Check Serial") { Task { await checkSerial() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(busy)

                Button("Hidden Account") { Task { await hideAccount() } }
                    .buttonStyle(.bordered)
                    .disabled(busy || !isAuthorized)

                Spacer()

                Text(isAuthorized ? "REGISTERED" : (busy ? "..." : "NOT CHECKED"))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(isAuthorized ? .green : .orange)

                Text("V1").font(.system(size: 10)).foregroundColor(.secondary)
            }

            if busy {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            ScrollView {
                Text(logText)
                    .font(.system(size: 10.5, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 130)
            .background(Color(NSColor.textBackgroundColor))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.3)))
        }
        .padding(16)
        .frame(width: 640, height: 400)
        .alert(isPresented: $showAlert) {
            Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK")))
        }
        .task {
            appendLog("iDevicePro Hidden Account MacBook (Not Fmi Off) V1")
            appendLog("Serial Number: \(serialNumber)")
            appendLog("Full Disk Access: \(AccountsManager.hasFullDiskAccess() ? "GRANTED" : "NOT GRANTED")")
        }
    }

    private func appendLog(_ line: String) {
        let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logText += "[\(ts)] \(line)\n"
    }

    private func show(_ title: String, _ message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }

    /// Проверка SN на сервере — при смене SN или новой проверке статус сбрасывается до ответа
    private func checkSerial() async {
        busy = true
        isAuthorized = false
        defer { busy = false }
        appendLog("Checking serial \(serialNumber)...")
        do {
            let status = try await api.checkSerial(serialNumber)
            switch status {
            case .authorized:
                isAuthorized = true
                info = "✅ Device \(serialNumber) is SUPPORTED."
                appendLog("Response: AUTHORIZED")
                show("Serial Number", "Your Device: \(serialNumber)\n✅ Device is SUPPORTED.\n\n📣 You can now order\nto Hidden Account for the Macbook")
            case .unauthorized:
                isAuthorized = false
                info = "\(serialNumber) not registered"
                appendLog("Response: UNAUTHORIZED")
                show("Serial Number", "Your Device: \(serialNumber)\n not registered\n\n📣 You can now order\nto Hidden Account for the Macbook")
            case .other(let text):
                isAuthorized = false
                appendLog("Response: \(text.prefix(300))")
                show("Serial Number", "Your Device: \(serialNumber)\n\(text.prefix(500))")
            }
        } catch {
            isAuthorized = false
            appendLog("Request failed: \(error.localizedDescription)")
            show("Error", "Request failed with status: \(error.localizedDescription)")
        }
    }

    /// Hidden Account — выполняется только для авторизованного SN
    private func hideAccount() async {
        guard isAuthorized, !busy else { return }
        busy = true
        defer { busy = false }

        guard AccountsManager.hasFullDiskAccess() else {
            appendLog("ERROR: Full Disk Access Required")
            show("Full Disk Access Required", "This application requires Full Disk Access to work properly.\n\n1. Open Full Disk Access settings.\n2. Find iDevicePro Hidden Account MacBook in the application list.\n3. Enable Full Disk Access.\n4. Restart the application.")
            return
        }

        appendLog("Running Hidden Account...")
        do {
            let message = try AccountsManager.hideICloudAccount()
            appendLog("✅ \(message)")
            info = "🔓 Hidden Account"
            appendLog("Отправка уведомления администратору в Telegram...")
            await telegram.notifyHiddenCompleted(serial: serialNumber, model: modelName, osVersion: osVersion)
            appendLog("✅ Telegram уведомление отправлено")
            show("Hidden Account", "✅ Hide iCloud Account Successfully!\n\(message)")
        } catch AccountsManager.AccountError.cancelled {
            appendLog("Cancelled by user.")
        } catch {
            appendLog("❌ Hide iCloud Account Failed: \(error.localizedDescription)")
            show("Hidden Account", "❌ Hide iCloud Account Failed!\n\(error.localizedDescription)")
        }
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
