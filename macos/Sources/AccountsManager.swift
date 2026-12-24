// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import SQLite3

/// Локальные операции с /Library/Accounts/Accounts*.sqlite (Hidden Account / Remove iCloud)
/// Требуют Full Disk Access.
enum AccountsManager {

    enum AccountError: LocalizedError {
        case notFound
        case sqlite(String)

        var errorDescription: String? {
            switch self {
            case .notFound: return "Accounts database not found"
            case .sqlite(let m): return "SQLite error: \(m)"
            }
        }
    }

    static func databasePath() -> String? {
        let dir = "/Library/Accounts"
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir) else { return nil }
        for name in files where name.hasPrefix("Accounts") && name.hasSuffix(".sqlite") {
            return (dir as NSString).appendingPathComponent(name)
        }
        return nil
    }

    static func hasFullDiskAccess() -> Bool {
        guard let path = databasePath() else { return false }
        return FileManager.default.isReadableFile(atPath: path)
    }

    static func backup(_ path: String) throws -> String {
        let backup = path + ".idevicepro_bak"
        if !FileManager.default.fileExists(atPath: backup) {
            try FileManager.default.copyItem(atPath: path, toPath: backup)
        }
        return backup
    }

    static func restore(_ path: String) throws {
        let backup = path + ".idevicepro_bak"
        guard FileManager.default.fileExists(atPath: backup) else {
            throw AccountError.notFound
        }
        if FileManager.default.fileExists(atPath: path) {
            try FileManager.default.removeItem(atPath: path)
        }
        try FileManager.default.copyItem(atPath: backup, toPath: path)
    }

    /// Скрыть iCloud-аккаунт: UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud'
    static func hideAccount() throws -> Int {
        guard let path = databasePath() else { throw AccountError.notFound }
        _ = try backup(path)
        let db = try open(path)
        defer { sqlite3_close(db) }

        let sql = "UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';"
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return Int(sqlite3_changes(db))
    }

    /// Удалить все записи аккаунтов
    static func removeAccounts() throws -> Int {
        guard let path = databasePath() else { throw AccountError.notFound }
        _ = try backup(path)
        let db = try open(path)
        defer { sqlite3_close(db) }

        guard sqlite3_exec(db, "DELETE FROM ZACCOUNT;", nil, nil, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return Int(sqlite3_changes(db))
    }

    private static func open(_ path: String) throws -> OpaquePointer {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK, let handle = db else {
            let msg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot open DB"
            if let db = db { sqlite3_close(db) }
            throw AccountError.sqlite(msg)
        }
        return handle
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
