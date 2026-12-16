import CryptoKit
import Foundation
import GRDB

/// Access layer for `ClipItem` records: deduplicating inserts and fetching recent items.
nonisolated final class ClipRepository: Sendable {
    /// The GRDB database queue used for all reads and writes.
    private let queue: DatabaseQueue

    /// Creates a repository backed by the given database queue.
    /// - Parameter queue: The GRDB `DatabaseQueue` to use.
    init(queue: DatabaseQueue) {
        self.queue = queue
    }

    /// Inserts a new item. If its content hash matches the most recent record,
    /// it updates that record's `lastUsedAt` instead of creating a new one and
    /// deletes the new item's blob file, which would otherwise be left on disk
    /// with no record pointing at it.
    /// - Parameter item: The item to insert.
    /// - Throws: A database error if the write fails.
    func insert(_ item: ClipItem) throws {
        let isDuplicate: Bool = try queue.write { db in
            let latest = try ClipItem
                .order(Column("lastUsedAt").desc)
                .fetchOne(db)

            if let latest, latest.contentHash == item.contentHash {
                var bumped = latest
                bumped.lastUsedAt = item.lastUsedAt
                try bumped.update(db)
                return true
            } else {
                try item.insert(db)
                return false
            }
        }
        if isDuplicate {
            removeBlobs(of: [item])
        }
    }

    /// Bumps the `lastUsedAt` timestamp of the used item to now.
    /// - Parameter id: The identifier of the item to touch.
    /// - Throws: A database error if the write fails.
    func touch(id: String) throws {
        try queue.write { db in
            if var item = try ClipItem.fetchOne(db, key: id) {
                item.lastUsedAt = Date()
                try item.update(db)
            }
        }
    }

    /// Deletes the item from the database and removes its on-disk blob, if any.
    /// - Parameter item: The item to delete.
    /// - Throws: A database error if the delete fails.
    func delete(_ item: ClipItem) throws {
        _ = try queue.write { db in
            try ClipItem.deleteOne(db, key: item.id)
        }
        if let path = item.blobPath,
           let url = BlobStore.absoluteURL(for: path) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Deletes clipboard items and removes their on-disk blob files.
    /// Boards are left intact; only the captured items are cleared.
    /// - Parameter includingPinned: When `false`, pinned items are kept.
    /// - Throws: A database error if the delete cannot be performed.
    func deleteAll(includingPinned: Bool = true) throws {
        let removed: [ClipItem] = try queue.write { db in
            let toRemove = includingPinned
                ? try ClipItem.fetchAll(db)
                : try ClipItem.filter(Column("isPinned") == false).fetchAll(db)
            if includingPinned {
                try ClipItem.deleteAll(db)
            } else {
                _ = try ClipItem.filter(Column("isPinned") == false).deleteAll(db)
            }
            return toRemove
        }
        removeBlobs(of: removed)
    }

    /// Deletes items older than `maxAge` seconds, never touching pinned items,
    /// and removes their on-disk blob files.
    /// - Parameter maxAge: The maximum age in seconds; `nil` means no pruning.
    /// - Throws: A database error if the delete fails.
    func prune(olderThan maxAge: TimeInterval?) throws {
        guard let maxAge else { return }
        let cutoff = Date().addingTimeInterval(-maxAge)
        let removed: [ClipItem] = try queue.write { db in
            let request = ClipItem
                .filter(Column("isPinned") == false)
                .filter(Column("createdAt") < cutoff)
            let toRemove = try request.fetchAll(db)
            _ = try request.deleteAll(db)
            return toRemove
        }
        removeBlobs(of: removed)
    }

    /// Removes the on-disk blob files backing the given items.
    /// - Parameter items: The items whose blobs should be deleted.
    private func removeBlobs(of items: [ClipItem]) {
        for item in items {
            if let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// Fetches the most recently used items (newest to oldest).
    /// When `boardId` is given, only items assigned to that category are returned;
    /// when `kinds` is non-empty, only those kinds are returned (OR).
    /// - Parameters:
    ///   - limit: Maximum number of items to return.
    ///   - boardId: If set, restricts results to a single board.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The matching items ordered by `lastUsedAt` descending.
    /// - Throws: A database error if the read fails.
    func fetchRecent(limit: Int, boardId: String? = nil,
                     kinds: Set<ClipKind> = [],
                     appIds: Set<String> = [],
                     boardIds: Set<String> = []) throws -> [ClipItem] {
        try queue.read { db in
            // Pinned items always come first, ordered by last use among themselves.
            var request = ClipItem.order(Column("isPinned").desc, Column("lastUsedAt").desc)
            if let boardId {
                request = request.filter(Column("boardId") == boardId)
            }
            if !kinds.isEmpty {
                request = request.filter(kinds.map(\.rawValue).contains(Column("kind")))
            }
            if !appIds.isEmpty {
                request = request.filter(appIds.contains(Column("sourceAppId")))
            }
            if !boardIds.isEmpty {
                request = request.filter(boardIds.contains(Column("boardId")))
            }
            return try request.limit(limit).fetchAll(db)
        }
    }

    /// Returns the source applications that have at least one item in history (sorted by name).
    /// - Returns: Tuples of the app's bundle identifier and display name.
    /// - Throws: A database error if the read fails.
    func distinctApps() throws -> [(bundleId: String, name: String)] {
        try queue.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT sourceAppId, MAX(sourceAppName) AS name
                FROM clipItem
                WHERE sourceAppId IS NOT NULL
                GROUP BY sourceAppId
                ORDER BY name COLLATE NOCASE
                """)
            return rows.map { ($0["sourceAppId"] as String, ($0["name"] as String?) ?? "Unknown") }
        }
    }

    /// Builds a comma-separated list of `?` SQL placeholders.
    /// - Parameter count: The number of placeholders to produce.
    /// - Returns: A string like "?,?,?" with `count` placeholders.
    private static func placeholders(_ count: Int) -> String {
        Array(repeating: "?", count: count).joined(separator: ",")
    }

    /// Returns the kinds that have at least one record in the database (in a fixed order).
    /// - Returns: The present kinds ordered as text, rich, url, image, file.
    /// - Throws: A database error if the read fails.
    func distinctKinds() throws -> [ClipKind] {
        let stored = try queue.read { db in
            try String.fetchAll(db, sql: "SELECT DISTINCT kind FROM clipItem")
        }
        let present = Set(stored.compactMap(ClipKind.init(rawValue:)))
        let order: [ClipKind] = [.text, .rich, .url, .image, .file]
        return order.filter(present.contains)
    }

    // MARK: Board (category) operations

    /// Fetches all boards ordered by creation time.
    /// - Returns: The boards ordered by `createdAt` ascending.
    /// - Throws: A database error if the read fails.
    func fetchBoards() throws -> [Board] {
        try queue.read { db in
            try Board.order(Column("createdAt")).fetchAll(db)
        }
    }

    /// Creates and persists a new board.
    /// - Parameters:
    ///   - name: The display name of the board.
    ///   - colorHex: The board's color as a hex string (without a leading "#").
    /// - Returns: The newly created board.
    /// - Throws: A database error if the write fails.
    func createBoard(name: String, colorHex: String) throws -> Board {
        let board = Board(id: UUID().uuidString, name: name,
                          colorHex: colorHex, createdAt: Date())
        try queue.write { db in try board.insert(db) }
        return board
    }

    /// Updates an existing board's name and color.
    /// - Parameters:
    ///   - id: The identifier of the board to update.
    ///   - name: The new display name of the board.
    ///   - colorHex: The new color as a hex string (without a leading "#").
    /// - Throws: A database error if the write fails.
    func updateBoard(id: String, name: String, colorHex: String) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE board SET name = ?, colorHex = ? WHERE id = ?",
                           arguments: [name, colorHex, id])
        }
    }

    /// Deletes a board; the items inside are not deleted, only their assignments are cleared.
    /// - Parameter id: The identifier of the board to delete.
    /// - Throws: A database error if the write fails.
    func deleteBoard(id: String) throws {
        _ = try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET boardId = NULL WHERE boardId = ?",
                           arguments: [id])
            try Board.deleteOne(db, key: id)
        }
    }

    /// Sets the pinned state of an item. Pinned items are shown first and are
    /// never removed by retention pruning or "keep pinned" erases.
    /// - Parameters:
    ///   - itemId: The identifier of the item to update.
    ///   - isPinned: The new pinned state.
    /// - Throws: A database error if the write fails.
    func setPinned(itemId: String, isPinned: Bool) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET isPinned = ? WHERE id = ?",
                           arguments: [isPinned, itemId])
        }
    }

    /// Assigns an item to a category (pass `nil` to clear the assignment).
    /// - Parameters:
    ///   - itemId: The identifier of the item to assign.
    ///   - boardId: The target board's identifier, or `nil` to unassign.
    /// - Throws: A database error if the write fails.
    func assign(itemId: String, toBoard boardId: String?) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET boardId = ? WHERE id = ?",
                           arguments: [boardId, itemId])
        }
    }

    /// Updates the text content. If `rtfData` is provided the item is stored as
    /// rich text (a new blob is written); otherwise it reverts to plain text.
    /// The old blob is deleted in either case.
    /// - Parameters:
    ///   - itemId: The identifier of the item to update.
    ///   - newText: The new plain-text content.
    ///   - rtfData: Optional RTF data; when set, stores the item as rich text.
    /// - Throws: A database error, or an error if the RTF blob cannot be written.
    func updateText(itemId: String, newText: String, rtfData: Data? = nil) throws {
        var newBlobPath: String?
        if let rtfData {
            newBlobPath = try BlobStore().save(rtfData, fileExtension: "rtf")
        }

        var stalePath: String?
        try queue.write { db in
            guard var item = try ClipItem.fetchOne(db, key: itemId) else { return }
            stalePath = item.blobPath
            item.textContent = newText
            item.previewText = String(newText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
            item.contentHash = SHA256.hash(data: Data(newText.utf8))
                .map { String(format: "%02x", $0) }.joined()
            if item.kind == .text || item.kind == .rich {
                item.kind = rtfData == nil ? .text : .rich
            }
            item.blobPath = newBlobPath
            item.lastUsedAt = Date()
            try item.update(db)
        }
        if let stalePath, let url = BlobStore.absoluteURL(for: stalePath) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Performs a full-text search via FTS5 (prefix matching: "keyc" → "Keycloak").
    /// Searches across content, preview and source application name. When the
    /// query has no word characters FTS5 can index (e.g. "://"), it falls back
    /// to a literal substring match over the same columns.
    /// - Parameters:
    ///   - query: The search query string.
    ///   - limit: Maximum number of results to return.
    ///   - boardId: If set, restricts results to a single board (the selected board),
    ///     applied in SQL before the limit so no matches are cut off.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The matching items, pinned items first, then by `lastUsedAt` descending.
    /// - Throws: A database error if the read fails.
    func search(_ query: String, limit: Int,
                boardId: String? = nil,
                kinds: Set<ClipKind> = [],
                appIds: Set<String> = [],
                boardIds: Set<String> = []) throws -> [ClipItem] {
        var sql: String
        var arguments: [DatabaseValueConvertible]
        var conditions: [String] = []
        if let pattern = FTS5Pattern(matchingAllPrefixesIn: query) {
            sql = """
                SELECT clipItem.*
                FROM clipItem
                JOIN clipItem_fts ON clipItem_fts.rowid = clipItem.rowid
                    AND clipItem_fts MATCH ?
                """
            arguments = [pattern]
        } else {
            // The FTS tokenizer drops punctuation, so queries such as "://" or "@"
            // yield no pattern; fall back to a case-insensitive substring match.
            let needle = "%" + Self.escapeLike(query) + "%"
            sql = "SELECT clipItem.* FROM clipItem"
            conditions.append("""
                (clipItem.textContent LIKE ? ESCAPE '\\' \
                OR clipItem.previewText LIKE ? ESCAPE '\\' \
                OR clipItem.sourceAppName LIKE ? ESCAPE '\\')
                """)
            arguments = [needle, needle, needle]
        }
        if let boardId {
            conditions.append("clipItem.boardId = ?")
            arguments.append(boardId)
        }
        if !kinds.isEmpty {
            conditions.append("clipItem.kind IN (\(Self.placeholders(kinds.count)))")
            arguments += kinds.map(\.rawValue)
        }
        if !appIds.isEmpty {
            conditions.append("clipItem.sourceAppId IN (\(Self.placeholders(appIds.count)))")
            arguments += Array(appIds)
        }
        if !boardIds.isEmpty {
            conditions.append("clipItem.boardId IN (\(Self.placeholders(boardIds.count)))")
            arguments += Array(boardIds)
        }
        if !conditions.isEmpty {
            sql += " WHERE " + conditions.joined(separator: " AND ")
        }
        // Same order as fetchRecent: pinned items first, then most recently used.
        sql += " ORDER BY clipItem.isPinned DESC, clipItem.lastUsedAt DESC LIMIT ?"
        arguments.append(limit)
        return try queue.read { db in
            try ClipItem.fetchAll(db, sql: sql,
                                  arguments: StatementArguments(arguments))
        }
    }

    /// Escapes the LIKE wildcards (`%`, `_`) and the escape character itself so
    /// the text is matched literally in a `LIKE ... ESCAPE '\'` clause.
    /// - Parameter text: The raw user input.
    /// - Returns: The escaped text.
    private static func escapeLike(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }
}
