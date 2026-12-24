// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AppKit
import SQLite3

/// Логика Hidden Account как в оригинале MacOpenMenuTool:
///   1. Проверка Full Disk Access (чтение /Library/Accounts)
///   2. Пароль macOS через osascript `with administrator privileges` (как promptPasswordWithDialog в оригинале)
///   3. Бэкап Accounts*.sqlite
///   4. UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';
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

    /// Поиск Accounts*.sqlite в /Library/Accounts (как в оригинале)
    static func databasePath() -> String? {
        let dir = "/Library/Accounts"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return nil }
        for name in files.sorted() where name.hasPrefix("Accounts") && name.hasSuffix(".sqlite") {
            return (dir as NSString).appendingPathComponent(name)
        }
        return nil
    }

    /// Проверка Full Disk Access (оригинал: hasFullDiskAccess — проверяет чтение папки /Library/Accounts)
    static func hasFullDiskAccess() -> Bool {
        let dir = "/Library/Accounts"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return false }
        return !files.isEmpty
    }

    /// Проверка прав на запись в базу от текущего пользователя
    static func isWritable() -> Bool {
        guard let path = databasePath() else { return false }
        return FileManager.default.isWritableFile(atPath: path)
    }

    private static func escapeForAppleScript(_ s: String) -> String {
        return s.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// Запуск shell-команды от root через AppleScript `with administrator privileges`
    /// macOS сам покажет стандартный диалог Password (как в оригинале).
    @discardableResult
    static func runPrivilegedShell(_ command: String) throws -> String {
        let script = "do shell script \"" + escapeForAppleScript(command) + "\" with administrator privileges"
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", script]

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            throw AccountError.sqlite("Failed to launch osascript: \(error.localizedDescription)")
        }
        // Считываем ДО waitUntilExit, чтобы не зависнуть на полном pipe
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        let outStr = String(data: outData, encoding: .utf8) ?? ""
        let errStr = String(data: errData, encoding: .utf8) ?? ""

        if proc.terminationStatus != 0 {
            if errStr.contains("(-128)") { throw AccountError.cancelled }
            if errStr.lowercased().contains("not authorized") || errStr.lowercased().contains("incorrect password") {
                throw AccountError.wrongPassword
            }
            let msg = errStr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw AccountError.sqlite(msg.isEmpty ? "Privileged command failed (exit \(proc.terminationStatus))" : msg)
        }
        return outStr
    }

    /// Основной метод Hidden Account — 1в1 по шагам оригинала
    static func hideICloudAccount() throws -> String {
        guard hasFullDiskAccess() else { throw AccountError.accessDenied }
        guard let dbPath = databasePath() else { throw AccountError.notFound }

        // Путь 1: если уже есть права на запись (например, запущено от root) — напрямую через SQLite API
        if isWritable() {
            do {
                _ = try createBackupDirect(dbPath)
                let changed = try updateDirect(dbPath)
                return "Updated iCloud username (\(changed) record(s))"
            } catch AccountError.sqlite(let m) where m.lowercased().contains("readonly") {
                // перейдём к пути root ниже
            } catch {
                throw error
            }
        }

        // Путь 2 (стандартный для Mac): root через AppleScript `with administrator privileges`
        // Сам macOS покажет окно «Password Required: Please enter your macOS password to continue.»
        let stamp = backupStamp()
        let backupPath = dbPath + ".backup_" + stamp
        let sql = "UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';"

        // /usr/bin/sqlite3 и /bin/cp входят в macOS всегда (без python3).
        // AppleScript do shell script выполняет команду через /bin/sh — кавычки безопасны.
        let command = "/bin/cp -n '\(dbPath)' '\(backupPath)' 2>/dev/null; " +
                      "/usr/bin/sqlite3 '\(dbPath)' \"\(sql)\" && echo OK"

        let out = try runPrivilegedShell(command)
        if out.trimmingCharacters(in: .whitespacesAndNewlines) != "OK" {
            throw AccountError.sqlite(out.isEmpty ? "Update failed" : out)
        }
        return "Updated iCloud username"
    }

    // MARK: — Direct SQLite (когда есть права на запись)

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
        return fmt.string(from: Date())
    }

    static func createBackupDirect(_ path: String) throws -> String {
        let backup = path + ".backup_" + backupStamp()
        if FileManager.default.fileExists(atPath: backup) { return backup }
        do {
            try FileManager.default.copyItem(atPath: path, toPath: backup)
        } catch {
            throw AccountError.sqlite("Backup failed: \(error.localizedDescription)")
        }
        return backup
    }

    static func updateDirect(_ path: String) throws -> Int {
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
