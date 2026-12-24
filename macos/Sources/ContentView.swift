// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import AppKit

struct ContentView: View {
    @State private var serialNumber = SystemInfo.serialNumber()
    @State private var osVersion = SystemInfo.osVersion()
    @State private var modelName = SystemInfo.modelIdentifier()
    @State private var method = 1
    @State private var grantInput = ""
    @State private var code4 = ""
    @State private var serverStatus = "Checking server..."
    @State private var serverOnline = false
    @State private var logText = ""
    @State private var busy = false
    @State private var hideAccount = false
    @State private var removeICloud = false
    @State private var showResult = false
    @State private var resultTitle = ""
    @State private var resultBody = ""

    private let api = APIService()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Image("AppIcon")
                    .resizable()
                    .frame(width: 72, height: 72)
                    .cornerRadius(14)
                    .shadow(radius: 3)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("iDevicePro MacOpenMenuTool")
                            .font(.system(size: 16, weight: .bold))
                        Spacer()
                        HStack(spacing: 5) {
                            Circle()
                                .fill(serverOnline ? Color.green : Color.orange)
                                .frame(width: 8, height: 8)
                            Text(serverStatus)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    Text("Serial Number: \(serialNumber)")
                        .font(.system(size: 11, design: .monospaced))
                    Text("OS Version: \(osVersion)")
                        .font(.system(size: 11, design: .monospaced))
                    Text("Model: \(modelName)")
                        .font(.system(size: 11, design: .monospaced))
                }
            }

            Divider()

            HStack(spacing: 18) {
                Text("Method").font(.system(size: 11, weight: .semibold))
                RadioRow(label: "Method 1", value: 1, selection: $method)
                RadioRow(label: "Method 2", value: 2, selection: $method)
                Spacer()
                Text("v1.0.0").font(.system(size: 10)).foregroundColor(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Authorization URL / grant_code")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                TextField("Paste full URL containing code= or grant_code", text: $grantInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .monospaced))
            }

            HStack(spacing: 10) {
                Button(action: { Task { await generateCode() } }) {
                    HStack {
                        if busy { ProgressView().controlSize(.small) }
                        Text(busy ? "Working..." : "Login / Generate Code")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy || grantInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Tutorial") { openTutorial() }
                    .buttonStyle(.bordered)
            }

            HStack(spacing: 10) {
                Text("4-Digit Code")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                TextField("0000", text: $code4)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(width: 90)
                    .onChange(of: code4) { new in
                        code4 = String(new.prefix(4).filter { $0.isNumber })
                    }
                Button("Check Status") { Task { await checkStatus() } }
                    .buttonStyle(.bordered)
                    .disabled(code4.count != 4 || busy)
                Button("FMI OFF") { Task { await runFmiOff() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(code4.count != 4 || busy)
                Spacer()
                Button("Send to Telegram") {
                    NSWorkspace.shared.open(URL(string: AppConfig.telegramURL)!)
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 18) {
                Toggle("Hidden Account", isOn: $hideAccount)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                Toggle("Remove iCloud", isOn: $removeICloud)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                Spacer()
                Button("Apply Local") { applyLocalChanges() }
                    .buttonStyle(.bordered)
                    .disabled(!hideAccount && !removeICloud)
                Button("Restore") { restoreLocal() }
                    .buttonStyle(.bordered)
            }

            ScrollView {
                Text(logText)
                    .font(.system(size: 10.5, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 110)
            .background(Color(NSColor.textBackgroundColor))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.3)))
        }
        .padding(16)
        .frame(width: 640, height: 470)
        .alert(isPresented: $showResult) {
            Alert(title: Text(resultTitle), message: Text(resultBody), dismissButton: .default(Text("OK")))
        }
        .task {
            await checkServer()
            appendLog("iDevicePro MacOpenMenuTool 1.0.0")
            appendLog("API: \(AppConfig.apiBase)")
            appendLog("Full Disk Access: \(AccountsManager.hasFullDiskAccess() ? "GRANTED" : "NOT GRANTED")")
        }
    }

    private func appendLog(_ line: String) {
        let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logText += "[\(ts)] \(line)\n"
    }

    private func checkServer() async {
        do {
            let pong = try await api.ping()
            serverOnline = (pong.success ?? false)
            serverStatus = serverOnline ? "API Online" : "API Offline"
        } catch {
            serverOnline = false
            serverStatus = "API Error"
            appendLog("Ping failed: \(error.localizedDescription)")
        }
    }

    private func generateCode() async {
        busy = true
        defer { busy = false }
        let input = grantInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard APIService.extractGrantCode(input) != nil else {
            appendLog("ERROR: No grant_code / code= found in input")
            return
        }
        appendLog("Method \(method): requesting 4-digit code from API...")
        do {
            let deviceData = SystemInfo.deviceDataJSON()
            let res = try await api.generate(input, deviceData: deviceData)
            if res.success == true, let c = res.code {
                code4 = c
                appendLog("SUCCESS: Code \(c) (expires \(res.expires ?? "24h"))")
                appendLog("Send this code to @idevice_pro1 to process FMI OFF")
                resultTitle = "Code Generated"
                resultBody = "Your 4-digit code: \(c)\n\nSend it to @idevice_pro1."
                showResult = true
            } else {
                appendLog("FAILED: \(res.error ?? "Unknown server error")")
            }
        } catch {
            appendLog("ERROR: \(error.localizedDescription)")
        }
    }

    private func checkStatus() async {
        guard code4.count == 4 else { return }
        busy = true
        defer { busy = false }
        do {
            let res = try await api.status(code4)
            if res.exists == true {
                appendLog("Code \(code4): ACTIVE (created \(res.created_at ?? "?"), expires \(res.expires_at ?? "?"))")
            } else {
                appendLog("Code \(code4): NOT FOUND OR EXPIRED")
            }
        } catch {
            appendLog("Status error: \(error.localizedDescription)")
        }
    }

    private func runFmiOff() async {
        guard code4.count == 4 else { return }
        busy = true
        defer { busy = false }
        appendLog("Requesting FMI OFF for code \(code4)...")
        do {
            let res = try await api.remove(code4)
            let ok = res.success ?? false
            let text = res.response ?? res.server_output ?? res.error ?? "No output"
            appendLog("\(ok ? "SUCCESS" : "FAILED"): \(res.status ?? (ok ? "REMOVED" : "FAILED"))")
            appendLog(String(text.prefix(1200)))
            resultTitle = ok ? "FMI OFF / REMOVED" : "FMI OFF Result"
            resultBody = String(text.prefix(2000))
            showResult = true
        } catch {
            appendLog("FMI OFF error: \(error.localizedDescription)")
        }
    }

    private func applyLocalChanges() {
        guard AccountsManager.hasFullDiskAccess() else {
            appendLog("ERROR: Full Disk Access not granted. Enable it in System Preferences > Security & Privacy.")
            return
        }
        do {
            if hideAccount {
                let n = try AccountsManager.hideAccount()
                appendLog("Hidden Account: updated \(n) record(s)")
            }
            if removeICloud {
                let n = try AccountsManager.removeAccounts()
                appendLog("Remove iCloud: deleted \(n) record(s)")
            }
        } catch {
            appendLog("Local operation error: \(error.localizedDescription)")
        }
    }

    private func restoreLocal() {
        guard let path = AccountsManager.databasePath() else {
            appendLog("ERROR: Accounts database not found")
            return
        }
        do {
            try AccountsManager.restore(path)
            appendLog("Accounts database restored from backup")
        } catch {
            appendLog("Restore error: \(error.localizedDescription)")
        }
    }

    private func openTutorial() {
        let url = URL(string: AppConfig.tutorialURL) ?? URL(string: AppConfig.telegramURL)!
        NSWorkspace.shared.open(url)
        appendLog("Opened tutorial: \(url.absoluteString)")
    }
}

struct RadioRow: View {
    let label: String
    let value: Int
    @Binding var selection: Int

    var body: some View {
        Button(action: { selection = value }) {
            HStack(spacing: 5) {
                Image(systemName: selection == value ? "largecircle.fill.circle" : "circle")
                    .foregroundColor(.accentColor)
                Text(label).font(.system(size: 11))
            }
        }
        .buttonStyle(.plain)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
