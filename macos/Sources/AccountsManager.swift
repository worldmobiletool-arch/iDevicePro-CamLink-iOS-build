// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AppKit
import SQLite3

/// Логика Hidden Account как в оригинале MacOpenMenuTool (ViewController.swift):
///   • hasFullDiskAccess() — проверка чтения /Library/Accounts
///   • promptPasswordWithDialog — диалог Password Required с NSSecureTextField
///   • savedPassword (UserDefaults "savedPassword") — повторное использование пароля
///   • /usr/bin/env sudo -S -p "" /bin/sh -c "..." — запуск от root
///   • Бэкап Accounts*.sqlite (.backup_YYYYMMDDhhmmss)
///   • UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';
enum AccountsManager {

    enum AccountError: LocalizedError {
        case notFound
        case accessDenied
        case cancelled
        case wrongPassword
        case sqlite(String)

        var errorDescription: String? {
            switch self {
            case .notFound: return "Accounts database not found."
            case .accessDenied: return "Full Disk Access is required."
            case .cancelled: return "Cancelled by user."
            case .wrongPassword: return "Incorrect macOS password."
            case .sqlite(let m): return "SQLite error: \(m)"
            }
        }
    }

    private static let savedPasswordKey = "savedPassword"

    static func databasePath() -> String? {
        let dir = "/Library/Accounts"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return nil }
        for name in files.sorted() where name.hasPrefix("Accounts") && name.hasSuffix(".sqlite") {
            return (dir as NSString).appendingPathComponent(name)
        }
        return nil
    }

    static func hasFullDiskAccess() -> Bool {
        let dir = "/Library/Accounts"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return false }
        return !files.isEmpty
    }

    static func isWritable() -> Bool {
        guard let path = databasePath() else { return false }
        return FileManager.default.isWritableFile(atPath: path)
    }

    // MARK: — Пароль (как promptPasswordWithDialog + savedPassword в оригинале)

    static func promptPasswordWithDialog() -> String? {
        let alert = NSAlert()
        alert.messageText = "Password Required"
        alert.informativeText = "Please enter your macOS password to continue."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")

        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = "Password"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        if alert.runModal() == .alertFirstButtonReturn {
            let pass = field.stringValue
            return pass.isEmpty ? nil : pass
        }
        return nil
    }

    private static func savedPassword() -> String? {
        let p = UserDefaults.standard.string(forKey: savedPasswordKey)
        return (p?.isEmpty == false) ? p : nil
    }

    private static func savePassword(_ pass: String) {
        UserDefaults.standard.set(pass, forKey: savedPasswordKey)
        UserDefaults.standard.synchronize()
    }

    private static func clearSavedPassword() {
        UserDefaults.standard.removeObject(forKey: savedPasswordKey)
        UserDefaults.standard.synchronize()
    }

    /// Выполнение команды от root через `/usr/bin/env sudo -S -p "" /bin/sh -c ...`
    /// Пароль передаётся в standardInput первой строкой.
    private static func runSudoShell(_ command: String, password: String) throws -> (ok: Bool, output: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        proc.arguments = ["sudo", "-S", "-p", "", "/bin/sh", "-c", command]

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            throw AccountError.sqlite("Cannot run sudo: \(error.localizedDescription)")
        }

        if let data = (password + "\n").data(using: .utf8) {
            inPipe.fileHandleForWriting.write(data)
        }
        try? inPipe.fileHandleForWriting.close()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        let out = String(data: outData, encoding: .utf8) ?? ""
        let err = String(data: errData, encoding: .utf8) ?? ""
        return (proc.terminationStatus == 0, out + err)
    }

    /// Запрос пароля (из кэша или через диалог) + повтор при неверном пароле (до 3 попыток)
    private static func runPrivileged(command: String) throws -> String {
        // 1. Пробуем сохранённый пароль (как savedPassword в оригинале)
        if let cached = savedPassword() {
            let r = try runSudoShell(command, password: cached)
            if r.ok { return r.output }
            clearSavedPassword()
        }

        // 2. Диалог пароля
        var lastErr = ""
        for _ in 0..<3 {
            guard let pass = promptPasswordWithDialog() else {
                throw AccountError.cancelled
            }
            let r = try runSudoShell(command, password: pass)
            if r.ok {
                savePassword(pass)
                return r.output
            }
            lastErr = r.output.trimmingCharacters(in: .whitespacesAndNewlines)
            clearSavedPassword()
        }
        throw AccountError.sqlite("Hide iCloud Account Failed. \(lastErr.prefix(200))")
    }

    // MARK: — Основная операция

    static func hideICloudAccount() throws -> String {
        guard hasFullDiskAccess() else { throw AccountError.accessDenied }
        guard let dbPath = databasePath() else { throw AccountError.notFound }

        let sql = "UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';"

        // Путь 1: если процесс уже имеет права на запись (например root) — напрямую через SQLite API
        if isWritable() {
            do {
                _ = try createBackupDirect(dbPath)
                let changed = try updateDirect(dbPath)
                return "Updated iCloud username (\(changed) record(s))"
            } catch AccountError.sqlite(let m) where m.lowercased().contains("readonly") {
                // идём к sudo ниже
            } catch {
                throw error
            }
        }

        // Путь 2: sudo с паролем macOS (как в оригинале: пароль → sudo → бэкап → SQL)
        let stamp = backupStamp()
        let backupPath = dbPath + ".backup_" + stamp
        let escapedSQL = sql.replacingOccurrences(of: "'", with: "'\\''")
        let command = "/bin/cp '\(dbPath)' '\(backupPath)' 2>/dev/null; " +
                      "/usr/bin/sqlite3 '\(dbPath)' '\(escapedSQL)'"

        let out = try runPrivileged(command: command).trimmingCharacters(in: .whitespacesAndNewlines)
        return "Updated iCloud username" + (out.isEmpty ? "" : " \(out)")
    }

    // MARK: — Direct SQLite

    private static func open(_ path: String) throws -> OpaquePointer {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK, let handle = db else {
            let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot open DB"
            if let db = db { sqlite3_close(db) }
            throw AccountError.sqlite(msg)
        }
        return handle
    }

    private static func backupStamp() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMddHHmmss"
        fmt.locale = Locale(identifier: "en_US_POSIX")
        return fmt.string(from: Date())
    }

    private static func createBackupDirect(_ path: String) throws -> String {
        let backup = path + ".backup_" + backupStamp()
        if FileManager.default.fileExists(atPath: backup) { return backup }
        do {
            try FileManager.default.copyItem(atPath: path, toPath: backup)
        } catch {
            throw AccountError.sqlite("Backup failed: \(error.localizedDescription)")
        }
        return backup
    }

    private static func updateDirect(_ path: String) throws -> Int {
        let db = try open(path)
        defer { sqlite3_close(db) }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM ZACCOUNT;", -1, &stmt, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        _ = sqlite3_step(stmt)

        let sql = "UPDATE ZACCOUNT\nSET ZUSERNAME = ''\nWHERE ZACCOUNTDESCRIPTION = 'iCloud';"
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return Int(sqlite3_changes(db))
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
