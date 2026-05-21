import Foundation
import SQLite3

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class JSONFileStore {
    private(set) var directoryURL: URL
    private(set) var databaseURL: URL

    init(databaseFilename: String = AppConfig.databaseFilename) {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        directoryURL = baseURL.appendingPathComponent(AppConfig.cacheDirectoryName, isDirectory: true)
        databaseURL = directoryURL.appendingPathComponent(databaseFilename)

        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    func openDatabase() throws -> SQLiteDatabaseHandle {
        try SQLiteDatabaseHandle(url: databaseURL)
    }

    func resetDatabaseFile() throws {
        let companionURLs = [
            databaseURL,
            URL(fileURLWithPath: "\(databaseURL.path)-wal"),
            URL(fileURLWithPath: "\(databaseURL.path)-shm"),
            URL(fileURLWithPath: "\(databaseURL.path)-journal")
        ]

        for url in companionURLs where FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    static func sqliteTimestamp(from date: Date) -> Double {
        date.timeIntervalSince1970
    }

    static func date(fromSQLite value: Double?) -> Date? {
        guard let value else { return nil }
        return Date(timeIntervalSince1970: value)
    }

    static func decimal(from cents: Int64) -> Decimal {
        Decimal(cents) / Decimal(100)
    }

    static func yuanString(from cents: Int64) -> String {
        let amount = NSDecimalNumber(decimal: decimal(from: cents))
        let formatter = NumberFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.numberStyle = .currency
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0

        if let formatted = formatter.string(from: amount) {
            return formatted
        }

        let fallbackFormatter = NumberFormatter()
        fallbackFormatter.locale = .autoupdatingCurrent
        fallbackFormatter.numberStyle = .decimal
        fallbackFormatter.maximumFractionDigits = 2
        fallbackFormatter.minimumFractionDigits = 0

        return fallbackFormatter.string(from: amount) ?? amount.stringValue
    }
}

enum SQLiteStoreError: LocalizedError {
    case openDatabase(String)
    case prepare(String)
    case bind(String)
    case step(String)
    case invalidState(String)

    var errorDescription: String? {
        switch self {
        case .openDatabase(let message):
            return "无法打开数据库：\(message)"
        case .prepare(let message):
            return "数据库语句准备失败：\(message)"
        case .bind(let message):
            return "数据库参数绑定失败：\(message)"
        case .step(let message):
            return "数据库执行失败：\(message)"
        case .invalidState(let message):
            return "数据库状态异常：\(message)"
        }
    }
}

final class SQLiteDatabaseHandle {
    let url: URL
    let pointer: OpaquePointer

    init(url: URL) throws {
        self.url = url

        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var database: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(url.path, &database, flags, nil) != SQLITE_OK {
            let message = database.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
            if let database {
                sqlite3_close(database)
            }
            throw SQLiteStoreError.openDatabase(message)
        }

        guard let database else {
            throw SQLiteStoreError.openDatabase("database pointer is nil")
        }

        pointer = database

        do {
            try execute("PRAGMA foreign_keys = ON;")
            try execute("PRAGMA journal_mode = WAL;")
            try execute("PRAGMA synchronous = NORMAL;")
        } catch {
            sqlite3_close(database)
            throw error
        }
    }

    deinit {
        sqlite3_close(pointer)
    }

    func execute(_ sql: String) throws {
        var errorMessage: UnsafeMutablePointer<Int8>?
        if sqlite3_exec(pointer, sql, nil, nil, &errorMessage) != SQLITE_OK {
            let message = errorMessage.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errorMessage)
            throw SQLiteStoreError.step(message)
        }
    }

    func prepare(_ sql: String) throws -> SQLiteStatement {
        var statement: OpaquePointer?
        if sqlite3_prepare_v2(pointer, sql, -1, &statement, nil) != SQLITE_OK {
            throw SQLiteStoreError.prepare(lastErrorMessage())
        }

        guard let statement else {
            throw SQLiteStoreError.prepare("statement is nil")
        }

        return SQLiteStatement(database: self, pointer: statement)
    }

    func lastErrorMessage() -> String {
        String(cString: sqlite3_errmsg(pointer))
    }

    func userVersion() throws -> Int32 {
        let statement = try prepare("PRAGMA user_version;")
        if try statement.step() {
            return Int32(statement.int64(at: 0))
        }
        return 0
    }

    func setUserVersion(_ version: Int32) throws {
        try execute("PRAGMA user_version = \(version);")
    }

    func beginTransaction() throws {
        try execute("BEGIN IMMEDIATE TRANSACTION;")
    }

    func commit() throws {
        try execute("COMMIT;")
    }

    func rollback() {
        try? execute("ROLLBACK;")
    }
}

final class SQLiteStatement {
    private let database: SQLiteDatabaseHandle
    let pointer: OpaquePointer

    init(database: SQLiteDatabaseHandle, pointer: OpaquePointer) {
        self.database = database
        self.pointer = pointer
    }

    deinit {
        sqlite3_finalize(pointer)
    }

    func step() throws -> Bool {
        let result = sqlite3_step(pointer)
        switch result {
        case SQLITE_ROW:
            return true
        case SQLITE_DONE:
            return false
        default:
            throw SQLiteStoreError.step(database.lastErrorMessage())
        }
    }

    func bind(text: String?, at index: Int32) throws {
        let result: Int32
        if let text {
            result = sqlite3_bind_text(pointer, index, (text as NSString).utf8String, -1, sqliteTransient)
        } else {
            result = sqlite3_bind_null(pointer, index)
        }

        guard result == SQLITE_OK else {
            throw SQLiteStoreError.bind(database.lastErrorMessage())
        }
    }

    func bind(int64: Int64?, at index: Int32) throws {
        let result = int64.map { sqlite3_bind_int64(pointer, index, $0) } ?? sqlite3_bind_null(pointer, index)
        guard result == SQLITE_OK else {
            throw SQLiteStoreError.bind(database.lastErrorMessage())
        }
    }

    func bind(double: Double?, at index: Int32) throws {
        let result = double.map { sqlite3_bind_double(pointer, index, $0) } ?? sqlite3_bind_null(pointer, index)
        guard result == SQLITE_OK else {
            throw SQLiteStoreError.bind(database.lastErrorMessage())
        }
    }

    func bind(bool: Bool, at index: Int32) throws {
        guard sqlite3_bind_int(pointer, index, bool ? 1 : 0) == SQLITE_OK else {
            throw SQLiteStoreError.bind(database.lastErrorMessage())
        }
    }

    func reset() {
        sqlite3_reset(pointer)
        sqlite3_clear_bindings(pointer)
    }

    func string(at index: Int32) -> String? {
        guard let rawValue = sqlite3_column_text(pointer, index) else {
            return nil
        }
        return String(cString: rawValue)
    }

    func int64(at index: Int32) -> Int64 {
        sqlite3_column_int64(pointer, index)
    }

    func bool(at index: Int32) -> Bool {
        sqlite3_column_int(pointer, index) != 0
    }

    func double(at index: Int32) -> Double {
        sqlite3_column_double(pointer, index)
    }

    func uuid(at index: Int32) -> UUID? {
        guard let rawValue = string(at: index) else { return nil }
        return UUID(uuidString: rawValue)
    }

    func date(at index: Int32) -> Date? {
        guard sqlite3_column_type(pointer, index) != SQLITE_NULL else {
            return nil
        }
        return JSONFileStore.date(fromSQLite: double(at: index))
    }
}
