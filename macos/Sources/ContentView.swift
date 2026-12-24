// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import AppKit

/// iDevicePro Hidden Account MacBook (Not Fmi Off) V1
/// Точная логика оригинала:
/// 1. Открыть на Mac → показать Serial Number / OS Version / Model
/// 2. Скопировать Serial Number и отправить при заказе
/// 3. Проверка SN через check_serial_a5.php (A5):
///    - UNAUTHORIZED → «Your Device: <SN> is not registered. You can now order to Hidden Account for the Macbook»
///    - AUTHORIZED   → «Your Device: <SN> is SUPPORTED. You can now order to Hidden Account for the Macbook»
/// 4. После заказа → Hidden Account (UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud')
struct ContentView: View {
    @State private var serialNumber = SystemInfo.serialNumber()
    @State private var osVersion = SystemInfo.osVersion()
    @State private var modelName = SystemInfo.modelIdentifier()
    @State private var info = "iDevicePro Hidden Account MacBook (Not Fmi Off) V1"
    @State private var logText = ""
    @State private var busy = false
    @State private var authorized = false
    @State private var showAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""

    private let api = APIService()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image("AppIcon")
                    .resizable()
                    .frame(width: 72, height: 72)
                    .cornerRadius(12)
                VStack(alignment: .leading, spacing: 3) {
                    Text(info)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                    .disabled(busy)
                Spacer()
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

    /// Шаг 2 и 3: проверить SN; если не зарегистрирован — предложить оформить заказ
    private func checkSerial() async {
        busy = true
        defer { busy = false }
        appendLog("Checking serial \(serialNumber)...")
        do {
            let status = try await api.checkSerial(serialNumber)
            switch status {
            case .authorized:
                authorized = true
                info = "✅ Device \(serialNumber) is SUPPORTED."
                appendLog("Response: AUTHORIZED")
                show("Serial Number", "Your Device: \(serialNumber)\n✅ Device is SUPPORTED.\n\n📣 You can now order\nto Hidden Account for the Macbook")
            case .unauthorized:
                authorized = false
                info = "\(serialNumber) not registered"
                appendLog("Response: UNAUTHORIZED")
                show("Serial Number", "Your Device: \(serialNumber)\n not registered\n\n📣 You can now order\nto Hidden Account for the Macbook")
            case .other(let text):
                appendLog("Response: \(text.prefix(300))")
                show("Serial Number", "Your Device: \(serialNumber)\n\(text.prefix(500))")
            }
        } catch {
            appendLog("Request failed: \(error.localizedDescription)")
            show("Error", "Request failed with status: \(error.localizedDescription)")
        }
    }

    /// Шаг 4: после заказа — скрыть iCloud-аккаунт
    private func hideAccount() async {
        busy = true
        defer { busy = false }
        guard AccountsManager.hasFullDiskAccess() else {
            appendLog("ERROR: Full Disk Access Required")
            show("Full Disk Access Required", "This application requires Full Disk Access to work properly.\n\n1. Open Full Disk Access settings.\n2. Find iDevicePro Hidden Account MacBook in the application list.\n3. Enable Full Disk Access.\n4. Restart the application.")
            return
        }
        guard let path = AccountsManager.databasePath() else {
            appendLog("❌ No Accounts DB found")
            show("Hidden Account", "❌ No Accounts DB found")
            return
        }
        do {
            let count = try AccountsManager.countRecords(path)
            appendLog("ZACCOUNT records: \(count)")
            let changed = try AccountsManager.hideAccount(path)
            appendLog("✅ Updated iCloud username (\(changed) record(s))")
            info = "🔓 Hidden Account"
            show("Hidden Account", "✅ Hide iCloud Account Successfully!")
        } catch {
            appendLog("❌ Hide iCloud Account Failed: \(error.localizedDescription)")
            show("Hidden Account", "❌ Hide iCloud Account Failed!\n\(error.localizedDescription)")
        }
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
