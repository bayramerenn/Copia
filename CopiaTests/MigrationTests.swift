import Foundation
import GRDB
import XCTest
@testable import Copia

/// Tests for `AppDatabase.migrator`: a fresh database reaches the latest schema,
/// and data written under older schemas survives later migrations.
final class MigrationTests: XCTestCase {
    /// Every migration identifier, in registration order.
    private let allMigrations = ["v1", "v2-boards", "v3-secure", "v4-titles", "v5-board-order", "v5-escrow"]

    /// Returns the column names of a table.
    /// - Parameters:
    ///   - table: The table name.
    ///   - db: The database connection.
    /// - Returns: The set of column names.
    /// - Throws: A database error if the table cannot be inspected.
    private func columns(of table: String, in db: Database) throws -> Set<String> {
        Set(try db.columns(in: table).map(\.name))
    }

    /// Returns the ids of the items whose FTS row matches the query.
    /// - Parameters:
    ///   - query: An FTS5 MATCH expression.
    ///   - db: The database connection.
    /// - Returns: The matching item ids, sorted.
    /// - Throws: A database error if the query fails.
    private func ftsMatches(_ query: String, in db: Database) throws -> [String] {
        try String.fetchAll(db, sql: """
            SELECT clipItem.id FROM clipItem
            JOIN clipItem_fts ON clipItem_fts.rowid = clipItem.rowid AND clipItem_fts MATCH ?
            ORDER BY clipItem.id
            """, arguments: [query])
    }

    /// An empty database migrates to the latest schema with all expected
    /// tables and columns, and the migrator reports nothing left to do.
    /// - Throws: A database error if migration or inspection fails.
    func testEmptyDatabaseMigratesToLatestSchema() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue)

        try queue.read { db in
            XCTAssertEqual(try AppDatabase.migrator.appliedIdentifiers(db), Set(allMigrations))
            XCTAssertTrue(try AppDatabase.migrator.hasCompletedMigrations(db))
            XCTAssertEqual(try columns(of: "clipItem", in: db), [
                "id", "kind", "textContent", "blobPath", "previewText", "sourceAppId",
                "sourceAppName", "contentHash", "isPinned", "createdAt", "lastUsedAt",
                "boardId", "isLocked", "secret", "title", "escrow",
            ])
            XCTAssertEqual(try columns(of: "board", in: db),
                           ["id", "name", "colorHex", "createdAt", "isSecure", "sortOrder"])
            XCTAssertTrue(try db.tableExists("clipItem_fts"))
            XCTAssertEqual(try columns(of: "clipItem_fts", in: db),
                           ["title", "textContent", "previewText", "sourceAppName"])
        }

        // The current record types round-trip through the migrated schema.
        // Whole seconds: the database stores dates with millisecond precision.
        let board = Board(id: "b", name: "Work", colorHex: "3F84F2",
                          createdAt: Date(timeIntervalSince1970: 1_700_000_000), isSecure: true, sortOrder: 3)
        let item = TestSupport.makeItem(id: "i", text: "Keycloak", boardId: "b", title: "Login")
        try queue.write { db in
            try board.insert(db)
            try item.insert(db)
        }
        try queue.read { db in
            XCTAssertEqual(try Board.fetchOne(db, key: "b"), board)
            let stored = try XCTUnwrap(ClipItem.fetchOne(db, key: "i"))
            XCTAssertEqual(stored.title, "Login")
            XCTAssertEqual(stored.boardId, "b")
            XCTAssertEqual(try ftsMatches("login", in: db), ["i"])
        }
    }

    /// Migrating twice is a no-op: the second run applies nothing and keeps data.
    /// - Throws: A database error if migration fails.
    func testMigratingAgainIsANoOp() throws {
        let queue = try TestSupport.makeMigratedQueue()
        try queue.write { try TestSupport.makeItem(id: "a").insert($0) }
        try AppDatabase.migrator.migrate(queue)
        XCTAssertEqual(try queue.read { try ClipItem.fetchCount($0) }, 1)
    }

    /// Rows written under the first schema survive every later migration: the new
    /// columns get their defaults, and the rebuilt FTS index (v4) covers the old rows.
    /// - Throws: A database error if migration or the queries fail.
    func testUpgradeFromFirstSchemaKeepsItemsAndIndexesThem() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: "v1")

        let created = Date(timeIntervalSince1970: 1_700_000_000)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO clipItem (id, kind, textContent, blobPath, previewText, sourceAppId,
                                      sourceAppName, contentHash, isPinned, createdAt, lastUsedAt)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, arguments: ["old-text", "text", "Keycloak admin console", nil, "Keycloak admin console",
                                 "com.apple.Safari", "Safari", "h1", true, created, created])
            try db.execute(sql: """
                INSERT INTO clipItem (id, kind, textContent, blobPath, previewText, sourceAppId,
                                      sourceAppName, contentHash, isPinned, createdAt, lastUsedAt)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, arguments: ["old-image", "image", nil, "blobs/X.png", "Image 10×10",
                                 "com.apple.Preview", "Preview", "h2", false, created, created])
            // The v1 FTS triggers index the rows already.
            XCTAssertEqual(try ftsMatches("keycloak", in: db), ["old-text"])
        }

        try AppDatabase.migrator.migrate(queue)

        try queue.read { db in
            XCTAssertTrue(try AppDatabase.migrator.hasCompletedMigrations(db))
            let items = try ClipItem.order(Column("id")).fetchAll(db)
            XCTAssertEqual(items.map(\.id), ["old-image", "old-text"])
            let text = items[1]
            XCTAssertEqual(text.kind, .text)
            XCTAssertEqual(text.textContent, "Keycloak admin console")
            XCTAssertEqual(text.sourceAppName, "Safari")
            XCTAssertTrue(text.isPinned)
            XCTAssertEqual(text.createdAt.timeIntervalSince1970, created.timeIntervalSince1970, accuracy: 0.001)
            let image = items[0]
            XCTAssertEqual(image.blobPath, "blobs/X.png")
            for item in items {
                XCTAssertNil(item.boardId)
                XCTAssertNil(item.title)
                XCTAssertFalse(item.isLocked)
                XCTAssertNil(item.secret)
                XCTAssertNil(item.escrow)
            }
            // The FTS table rebuilt by v4 indexes the old rows by content and app name.
            XCTAssertEqual(try ftsMatches("keycloak", in: db), ["old-text"])
            XCTAssertEqual(try ftsMatches("preview", in: db), ["old-image"])
        }

        // The rebuilt index keeps following inserts, updates and deletes.
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET title = 'Admin' WHERE id = 'old-image'")
            try db.execute(sql: "UPDATE clipItem SET textContent = 'Grafana', previewText = 'Grafana' WHERE id = 'old-text'")
            try TestSupport.makeItem(id: "new", text: "keycloak realm").insert(db)
        }
        try queue.read { db in
            XCTAssertEqual(try ftsMatches("admin", in: db), ["old-image"])
            XCTAssertEqual(try ftsMatches("grafana", in: db), ["old-text"])
            XCTAssertEqual(try ftsMatches("keycloak", in: db), ["new"])
        }
        try queue.write { db in _ = try ClipItem.deleteOne(db, key: "new") }
        try queue.read { db in
            XCTAssertEqual(try ftsMatches("keycloak", in: db), [])
        }
    }

    /// Boards created before `v5-board-order` get a sort order that follows their
    /// creation order (ties broken by id); `isSecure` and assignments survive.
    /// - Throws: A database error if migration or the queries fail.
    func testUpgradeAssignsBoardOrderByCreationDate() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: "v3-secure")

        let base = Date(timeIntervalSince1970: 1_700_000_000)
        try queue.write { db in
            let boards: [(String, Date, Bool)] = [
                ("c", base.addingTimeInterval(20), false),
                ("a", base, true),
                ("b2", base.addingTimeInterval(10), false),
                ("b1", base.addingTimeInterval(10), false),
            ]
            for (id, date, secure) in boards {
                try db.execute(sql: "INSERT INTO board (id, name, colorHex, createdAt, isSecure) VALUES (?, ?, ?, ?, ?)",
                               arguments: [id, "Board \(id)", "E14C4C", date, secure])
            }
            try db.execute(sql: """
                INSERT INTO clipItem (id, kind, textContent, previewText, contentHash, isPinned,
                                      createdAt, lastUsedAt, boardId, isLocked, secret)
                VALUES ('item', 'text', 'hi', 'hi', 'h', 0, ?, ?, 'b1', 1, ?)
                """, arguments: [base, base, Data([1, 2, 3])])
        }

        try AppDatabase.migrator.migrate(queue)

        try queue.read { db in
            let boards = try Board.order(Column("sortOrder")).fetchAll(db)
            XCTAssertEqual(boards.map(\.id), ["a", "b1", "b2", "c"])
            XCTAssertEqual(boards.map(\.sortOrder), [0, 1, 2, 3])
            XCTAssertEqual(boards.first?.isSecure, true)
            let item = try XCTUnwrap(ClipItem.fetchOne(db, key: "item"))
            XCTAssertEqual(item.boardId, "b1")
            XCTAssertTrue(item.isLocked)
            XCTAssertEqual(item.secret, Data([1, 2, 3]))
            XCTAssertNil(item.escrow)
            XCTAssertNil(item.title)
        }
    }
}
