import Foundation
import GRDB

/// Manages the GRDB `DatabaseQueue` setup and migrations.
/// Data is stored under Application Support/Copia/.
nonisolated enum AppDatabase {
    /// Returns the Application Support/Copia directory (creating it if it does not exist).
    /// - Returns: The URL of the support directory.
    /// - Throws: An error if the directory cannot be located or created.
    static func supportDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = base.appendingPathComponent("Copia", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Opens the SQLite database queue and runs all pending migrations.
    /// - Returns: A ready-to-use, migrated `DatabaseQueue`.
    /// - Throws: An error if the queue cannot be opened or migrations fail.
    static func makeQueue() throws -> DatabaseQueue {
        let url = try supportDirectory().appendingPathComponent("paste.sqlite")
        var config = Configuration()
        config.prepareDatabase { db in
            // Overwrite deleted content with zeros, so a locked item's former
            // plaintext does not linger in the file's free pages.
            try db.execute(sql: "PRAGMA secure_delete = ON")
        }
        let queue = try DatabaseQueue(path: url.path, configuration: config)
        try migrator.migrate(queue)
        return queue
    }

    /// The migrator defining the database schema across versioned migrations.
    /// Internal (not private) so the unit tests can migrate an in-memory database,
    /// including only up to an older migration to test upgrades from it.
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1") { db in
            try db.create(table: "clipItem") { t in
                t.column("id", .text).primaryKey()
                t.column("kind", .text).notNull()
                t.column("textContent", .text)
                t.column("blobPath", .text)
                t.column("previewText", .text)
                t.column("sourceAppId", .text)
                t.column("sourceAppName", .text)
                t.column("contentHash", .text).notNull().indexed()
                t.column("isPinned", .boolean).notNull().defaults(to: false)
                t.column("createdAt", .datetime).notNull()
                t.column("lastUsedAt", .datetime).notNull().indexed()
            }

            // External-content FTS5 table over clipItem's content; kept in sync via triggers.
            try db.create(virtualTable: "clipItem_fts", using: FTS5()) { t in
                t.synchronize(withTable: "clipItem")
                t.column("textContent")
                t.column("previewText")
                t.column("sourceAppName")
            }
        }

        migrator.registerMigration("v2-boards") { db in
            try db.create(table: "board") { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("colorHex", .text).notNull()
                t.column("createdAt", .datetime).notNull()
            }
            try db.alter(table: "clipItem") { t in
                t.add(column: "boardId", .text).indexed()
            }
        }

        // Locked (encrypted) items and secure boards. A locked item keeps its
        // content only in `secret` (and an encrypted blob file); `textContent`
        // and `previewText` are cleared, which also removes it from the FTS index.
        migrator.registerMigration("v3-secure") { db in
            try db.alter(table: "clipItem") { t in
                t.add(column: "isLocked", .boolean).notNull().defaults(to: false)
                t.add(column: "secret", .blob)
            }
            try db.alter(table: "board") { t in
                t.add(column: "isSecure", .boolean).notNull().defaults(to: false)
            }
        }

        // User-given card titles. The FTS table is rebuilt so titles are searchable.
        migrator.registerMigration("v4-titles") { db in
            try db.alter(table: "clipItem") { t in
                t.add(column: "title", .text)
            }
            try db.dropFTS5SynchronizationTriggers(forTable: "clipItem_fts")
            try db.drop(table: "clipItem_fts")
            try db.create(virtualTable: "clipItem_fts", using: FTS5()) { t in
                t.synchronize(withTable: "clipItem")
                t.column("title")
                t.column("textContent")
                t.column("previewText")
                t.column("sourceAppName")
            }
        }

        // User-defined board order. Existing boards keep their creation order.
        migrator.registerMigration("v5-board-order") { db in
            try db.alter(table: "board") { t in
                t.add(column: "sortOrder", .integer).notNull().defaults(to: 0)
            }
            try db.execute(sql: """
                UPDATE board SET sortOrder = (
                    SELECT COUNT(*) FROM board AS earlier
                    WHERE earlier.createdAt < board.createdAt
                       OR (earlier.createdAt = board.createdAt AND earlier.id < board.id)
                )
                """)
        }

        // Escrow copy of a locked item's content, sealed to the backup escrow key so
        // backups can include locked items without Touch ID (see BackupEscrow).
        migrator.registerMigration("v5-escrow") { db in
            try db.alter(table: "clipItem") { t in
                t.add(column: "escrow", .blob)
            }
        }

        return migrator
    }
}
