// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import AppKit

/// Точная логика оригинального MacOpenMenuTool (только Hidden Account):
/// 1. Показать Serial Number / OS Version / Model
/// 2. Отправить SN на сервер проверки → "Device is SUPPORTED. You can now order to Hidden Account"
/// 3. После заказа нажать Hidden Account → скрыть iCloud-аккаунт в /Library/Accounts
/// 4. Restore → вернуть аккаунт из бэкапа
struct ContentView: View {
    @State private var serialNumber = SystemInfo.serialNumber()
    @State private var osVersion = SystemInfo.osVersion()
    @State private var modelName = SystemInfo.modelIdentifier()
    @State private var info = "MacOpenMenuTool — Hidden Account"
    @State private var logText = ""
    @State private var busy = false
    @State private var hiddenOn = false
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
                Button(hiddenOn ? "🔓 Hidden Account" : "Hidden Account") {
                    Task { await hideAccount() }
                }
                .buttonStyle(.bordered)
                .disabled(busy)
                Button("Restore") { restoreAccount() }
                    .buttonStyle(.bordered)
                    .disabled(busy)
                Spacer()
                Text("1.0.3").font(.system(size: 10)).foregroundColor(.secondary)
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
            appendLog("MacOpenMenuTool 1.0.3 — Hidden Account")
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

    /// Шаг 2 и 3 инструкции: отправить SN, получить "SUPPORTED", сделать заказ
    private func checkSerial() async {
        busy = true
        defer { busy = false }
        appendLog("Checking serial \(serialNumber)...")
        do {
            let resp = try await api.checkSerial(serialNumber)
            let text = resp.trimmingCharacters(in: .whitespacesAndNewlines)
            appendLog("Response: \(text.prefix(400))")
            if text.localizedCaseInsensitiveContains("supported") || text.localizedCaseInsensitiveContains("ok") || text.localizedCaseInsensitiveContains("registered") {
                info = "✅ Device \(serialNumber) is SUPPORTED."
                show("Serial Number", "Your Device: \(serialNumber)\n✅ Device is SUPPORTED.\nYou can now order to Hidden Account for the Macbook.")
            } else {
                info = "❌ Device not supported / not registered"
                show("Serial Number", "Your Device: \(serialNumber)\n\(text.prefix(500))")
            }
        } catch {
            // Fallback: /api/checktool (curl --max-time 10 -X POST -d "SN=...")
            appendLog("sncheck failed: \(error.localizedDescription); trying checktool...")
            do {
                let resp = try await api.checkTool(serialNumber)
                appendLog("Response: \(resp.prefix(400))")
                info = "✅ Device \(serialNumber) is SUPPORTED."
                show("Serial Number", "Your Device: \(serialNumber)\n\(resp.prefix(500))")
            } catch {
                appendLog("Request failed: \(error.localizedDescription)")
                show("Error", "Request failed with status: \(error.localizedDescription)")
            }
        }
    }

    /// Шаг 4: после заказа — скрыть iCloud-аккаунт
    private func hideAccount() async {
        busy = true
        defer { busy = false }
        guard AccountsManager.hasFullDiskAccess() else {
            appendLog("ERROR: Full Disk Access Required")
            show("Full Disk Access Required", "This application requires Full Disk Access to work properly.\n\n1. Open Full Disk Access settings.\n2. Find MacOpenMenuTool in the application list.\n3. Enable Full Disk Access.\n4. Restart the application.")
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
            hiddenOn = true
            info = "🔓 Hidden Account"
            show("Hidden Account", "✅ Hide iCloud Account Successfully!")
        } catch {
            appendLog("❌ Hide iCloud Account Failed: \(error.localizedDescription)")
            show("Hidden Account", "❌ Hide iCloud Account Failed!\n\(error.localizedDescription)")
        }
    }

    private func restoreAccount() {
        guard let path = AccountsManager.databasePath() else {
            show("Restore", "❌ No Accounts DB found")
            return
        }
        do {
            try AccountsManager.restore(path)
            appendLog("Accounts database restored successfully.")
            hiddenOn = false
            show("Restore", "✅ Accounts database restored successfully.\nTurn off macbook internet and check iCloud OFF before restore.")
        } catch {
            appendLog("Restore error: \(error.localizedDescription)")
            show("Restore", "❌ Restore error: \(error.localizedDescription)")
        }
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
