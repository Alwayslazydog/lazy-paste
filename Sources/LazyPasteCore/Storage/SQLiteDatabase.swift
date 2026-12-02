import Foundation
import SQLite3

public enum SQLiteError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case executionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLite open failed: \(msg)"
        case .prepareFailed(let msg): return "SQLite prepare failed: \(msg)"
        case .stepFailed(let msg): return "SQLite step failed: \(msg)"
        case .executionFailed(let msg): return "SQLite execution failed: \(msg)"
        }
    }
}

public enum SQLiteValue {
    case text(String)
    case integer(Int64)
    case double(Double)
    case null
}

public final class SQLiteRow {
    private let stmt: OpaquePointer

    init(stmt: OpaquePointer) {
        self.stmt = stmt
    }

    public func string(at index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL,
              let cStr = sqlite3_column_text(stmt, index) else {
            return nil
        }
        return String(cString: cStr)
    }

    public func int(at index: Int32) -> Int? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else {
            return nil
        }
        return Int(sqlite3_column_int64(stmt, index))
    }

    public func double(at index: Int32) -> Double? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else {
            return nil
        }
        return sqlite3_column_double(stmt, index)
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class SQLiteDatabase {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "io.lazypaste.sqlite", qos: .userInitiated)

    public init(path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        let result = sqlite3_open_v2(path, &handle, flags, nil)
        guard result == SQLITE_OK, let opened = handle else {
            let message = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Unknown error (\(result))"
            if let handle { sqlite3_close(handle) }
            throw SQLiteError.openFailed(message)
        }
        self.db = opened
        try execute("PRAGMA journal_mode = WAL;")
        try execute("PRAGMA synchronous = NORMAL;")
        try execute("PRAGMA foreign_keys = ON;")
        try execute("PRAGMA busy_timeout = 3000;")
    }

    deinit {
        if let db {
            sqlite3_close_v2(db)
        }
    }

    public func sync<T>(_ block: () throws -> T) rethrows -> T {
        try queue.sync(execute: block)
    }

    public func execute(_ sql: String) throws {
        var errorPtr: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errorPtr)
        if rc != SQLITE_OK {
            let msg = errorPtr.map { String(cString: $0) } ?? currentErrorMessage()
            sqlite3_free(errorPtr)
            throw SQLiteError.executionFailed(msg)
        }
    }

    public func run(_ sql: String, bindings: [SQLiteValue] = []) throws {
        let stmt = try prepare(sql, bindings: bindings)
        defer { sqlite3_finalize(stmt) }
        let rc = sqlite3_step(stmt)
        guard rc == SQLITE_DONE || rc == SQLITE_ROW else {
            throw SQLiteError.stepFailed(currentErrorMessage())
        }
    }

    public func query<T>(_ sql: String, bindings: [SQLiteValue] = [], map: (SQLiteRow) -> T) throws -> [T] {
        let stmt = try prepare(sql, bindings: bindings)
        defer { sqlite3_finalize(stmt) }

        var results: [T] = []
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW {
                results.append(map(SQLiteRow(stmt: stmt)))
            } else if rc == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(currentErrorMessage())
            }
        }
        return results
    }

    public func transaction<T>(_ block: () throws -> T) throws -> T {
        try execute("BEGIN IMMEDIATE;")
        do {
            let value = try block()
            try execute("COMMIT;")
            return value
        } catch {
            try? execute("ROLLBACK;")
            throw error
        }
    }

    private func prepare(_ sql: String, bindings: [SQLiteValue]) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let prepared = stmt else {
            throw SQLiteError.prepareFailed(currentErrorMessage())
        }

        for (offset, value) in bindings.enumerated() {
            let index = Int32(offset + 1)
            switch value {
            case .text(let s):
                sqlite3_bind_text(prepared, index, s, -1, sqliteTransient)
            case .integer(let i):
                sqlite3_bind_int64(prepared, index, i)
            case .double(let d):
                sqlite3_bind_double(prepared, index, d)
            case .null:
                sqlite3_bind_null(prepared, index)
            }
        }
        return prepared
    }

    private func currentErrorMessage() -> String {
        guard let db else { return "Database closed" }
        return String(cString: sqlite3_errmsg(db))
    }
}
