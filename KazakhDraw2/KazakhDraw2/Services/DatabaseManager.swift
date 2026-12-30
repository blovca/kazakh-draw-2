import Foundation
import SQLite3

/// Lightweight local SQLite database for projects and custom library items.
/// Uses the system `libsqlite3` directly so zero external Swift packages are required.
public final class DatabaseManager {
    public static let shared = DatabaseManager()

    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "kz.kazakhdraw2.sqlite", qos: .userInitiated)
    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private init() {
        openDatabase()
        createTables()
    }

    deinit {
        if let db = db { sqlite3_close(db) }
    }

    private func openDatabase() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dbURL = docs.appendingPathComponent("kazakhdraw2.sqlite")
        if sqlite3_open(dbURL.path, &db) != SQLITE_OK {
            print("SQLite open error")
        }
    }

    private func createTables() {
        let sqlProjects = """
        CREATE TABLE IF NOT EXISTS projects (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            updated_at REAL NOT NULL,
            payload BLOB NOT NULL
        );
        """
        let sqlLibrary = """
        CREATE TABLE IF NOT EXISTS library_items (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            created_at REAL NOT NULL,
            payload BLOB NOT NULL
        );
        """
        exec(sqlProjects)
        exec(sqlLibrary)
    }

    private func exec(_ sql: String) {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            if let errMsg = errMsg {
                print("SQLite exec error:", String(cString: errMsg))
                sqlite3_free(errMsg)
            }
        }
    }

    // MARK: - Projects

    public func saveProject(_ project: CartoonProject) {
        queue.sync {
            guard let db = self.db, let data = try? self.encoder.encode(project) else { return }
            let sql = "INSERT OR REPLACE INTO projects (id, title, updated_at, payload) VALUES (?, ?, ?, ?);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }

            let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, (project.id.uuidString as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, (project.title as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 3, project.updatedAt.timeIntervalSince1970)
            data.withUnsafeBytes { raw in
                sqlite3_bind_blob(stmt, 4, raw.baseAddress, Int32(data.count), SQLITE_TRANSIENT)
            }
            sqlite3_step(stmt)
        }
    }

    public func loadAllProjects() -> [CartoonProject] {
        queue.sync {
            guard let db = self.db else { return [] }
            let sql = "SELECT payload FROM projects ORDER BY updated_at DESC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }

            var results: [CartoonProject] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let ptr = sqlite3_column_blob(stmt, 0) {
                    let count = Int(sqlite3_column_bytes(stmt, 0))
                    let data = Data(bytes: ptr, count: count)
                    if let project = try? self.decoder.decode(CartoonProject.self, from: data) {
                        results.append(project)
                    }
                }
            }
            return results
        }
    }

    public func deleteProject(id: UUID) {
        queue.sync {
            guard let db = self.db else { return }
            let sql = "DELETE FROM projects WHERE id = ?;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, (id.uuidString as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
    }

    // MARK: - Custom Library Items

    public func saveLibraryItem(_ item: LibraryItem) {
        queue.sync {
            guard let db = self.db, let data = try? self.encoder.encode(item) else { return }
            let sql = "INSERT OR REPLACE INTO library_items (id, name, category, created_at, payload) VALUES (?, ?, ?, ?, ?);"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }

            let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, (item.id.uuidString as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 2, (item.name as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_text(stmt, 3, (item.category.rawValue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_double(stmt, 4, item.createdAt.timeIntervalSince1970)
            data.withUnsafeBytes { raw in
                sqlite3_bind_blob(stmt, 5, raw.baseAddress, Int32(data.count), SQLITE_TRANSIENT)
            }
            sqlite3_step(stmt)
        }
    }

    public func loadCustomLibraryItems() -> [LibraryItem] {
        queue.sync {
            guard let db = self.db else { return [] }
            let sql = "SELECT payload FROM library_items ORDER BY created_at DESC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }

            var results: [LibraryItem] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let ptr = sqlite3_column_blob(stmt, 0) {
                    let count = Int(sqlite3_column_bytes(stmt, 0))
                    let data = Data(bytes: ptr, count: count)
                    if let item = try? self.decoder.decode(LibraryItem.self, from: data) {
                        results.append(item)
                    }
                }
            }
            return results
        }
    }

    public func deleteLibraryItem(id: UUID) {
        queue.sync {
            guard let db = self.db else { return }
            let sql = "DELETE FROM library_items WHERE id = ?;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
            defer { sqlite3_finalize(stmt) }
            let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(stmt, 1, (id.uuidString as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_step(stmt)
        }
    }

    // MARK: - JSON Import/Export

    public func exportLibraryItemJSON(_ item: LibraryItem) -> Data? {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return try? e.encode(item)
    }

    public func importLibraryItemJSON(_ data: Data) -> LibraryItem? {
        guard var item = try? decoder.decode(LibraryItem.self, from: data) else { return nil }
        item.id = UUID()
        item.isBuiltIn = false
        item.category = .custom
        saveLibraryItem(item)
        return item
    }
}
