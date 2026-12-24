// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import SQLite3

/// Оригинальная логика Hidden Account из MacOpenMenuTool (без Restore):
///   /Library/Accounts/Accounts*.sqlite
///   SELECT COUNT(*) FROM ZACCOUNT;
///   UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud'
enum AccountsManager {

    enum AccountError: LocalizedError {
        case notFound
        case sqlite(String)

        var errorDescription: String? {
            switch self {
            case .notFound: return "Accounts database not found."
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

    /// Создать бэкап перед изменением (оригинал: "Backup created:")
    @discardableResult
    static func createBackup(_ path: String) throws -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMddHHmmss"
        let backup = path + ".backup_" + fmt.string(from: Date())
        if FileManager.default.fileExists(atPath: backup) { return backup }
        try FileManager.default.copyItem(atPath: path, toPath: backup)
        return backup
    }

    static func countRecords(_ path: String) throws -> Int {
        let db = try open(path)
        defer { sqlite3_close(db) }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM ZACCOUNT;", -1, &stmt, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw AccountError.sqlite("Count query failed")
        }
        return Int(sqlite3_column_int(stmt, 0))
    }

    /// Оригинал: UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';
    static func hideAccount(_ path: String) throws -> Int {
        try createBackup(path)
        let db = try open(path)
        defer { sqlite3_close(db) }
        let sql = "UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud';"
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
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
