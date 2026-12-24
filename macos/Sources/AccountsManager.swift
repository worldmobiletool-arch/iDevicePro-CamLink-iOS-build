// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import SQLite3

/// Оригинальная логика Hidden Account из MacOpenMenuTool:
///   /Library/Accounts/Accounts*.sqlite
///   COUNT(*) FROM ZACCOUNT
///   UPDATE ZACCOUNT SET ZUSERNAME = '' WHERE ZACCOUNTDESCRIPTION = 'iCloud'
///   DELETE FROM ZACCOUNT;
///   Restore из .restore_tmp / .bak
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

    /// Создать бэкап: <db>.backup_YYYYMMDDHHMMSS (оригинал: "Backup created:")
    @discardableResult
    static func createBackup(_ path: String) throws -> String {
        let stamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .none)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMddHHmmss"
        let backup = path + ".backup_" + fmt.string(from: Date())
        if FileManager.default.fileExists(atPath: backup) { return backup }
        try FileManager.default.copyItem(atPath: path, toPath: backup)
        _ = stamp
        return backup
    }

    static func lastBackup(_ path: String) -> String? {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: (path as NSString).deletingLastPathComponent) else { return nil }
        let base = (path as NSString).lastPathComponent
        return files
            .filter { $0.hasPrefix(base + ".backup_") }
            .sorted()
            .last
            .map { ((path as NSString).deletingLastPathComponent as NSString).appendingPathComponent($0) }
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

    /// Оригинал: DELETE FROM ZACCOUNT;
    static func deleteAccounts(_ path: String) throws -> Int {
        try createBackup(path)
        let db = try open(path)
        defer { sqlite3_close(db) }
        guard sqlite3_exec(db, "DELETE FROM ZACCOUNT;", nil, nil, nil) == SQLITE_OK else {
            throw AccountError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return Int(sqlite3_changes(db))
    }

    /// Оригинал: Restore из бэкапа (.restore_tmp)
    static func restore(_ path: String) throws {
        guard let backup = lastBackup(path) else { throw AccountError.notFound }
        let tmp = path + ".restore_tmp"
        try FileManager.default.copyItem(atPath: backup, toPath: tmp)
        if FileManager.default.fileExists(atPath: path) {
            try FileManager.default.removeItem(atPath: path)
        }
        try FileManager.default.moveItem(atPath: tmp, toPath: path)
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
