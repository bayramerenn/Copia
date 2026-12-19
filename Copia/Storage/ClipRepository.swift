import CryptoKit
import Foundation
import GRDB
import LocalAuthentication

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

    /// Deletes the item from the database and removes its on-disk blob and the
    /// blob's thumbnail, if any.
    /// - Parameter item: The item to delete.
    /// - Throws: A database error if the delete fails.
    func delete(_ item: ClipItem) throws {
        _ = try queue.write { db in
            try ClipItem.deleteOne(db, key: item.id)
        }
        removeBlobs(of: [item])
    }

    /// Deletes clipboard items and removes their on-disk blob files.
    /// Boards themselves are left intact; only the captured items are cleared.
    /// - Parameter includingKept: When `false`, pinned items and items assigned to a
    ///   board are kept, matching what automatic pruning keeps; when `true`, every
    ///   item is deleted.
    /// - Throws: A database error if the delete cannot be performed.
    func deleteAll(includingKept: Bool) throws {
        let removed: [ClipItem] = try queue.write { db in
            let request = includingKept
                ? ClipItem.all()
                : ClipItem.filter(Column("isPinned") == false && Column("boardId") == nil)
            let toRemove = try request.fetchAll(db)
            _ = try request.deleteAll(db)
            return toRemove
        }
        removeBlobs(of: removed)
    }

    /// Deletes items older than `maxAge` seconds, never touching pinned items or
    /// items on a board, and removes their on-disk blob files.
    /// - Parameter maxAge: The maximum age in seconds; `nil` means no pruning.
    /// - Throws: A database error if the delete fails.
    func prune(olderThan maxAge: TimeInterval?) throws {
        guard let maxAge else { return }
        let cutoff = Date().addingTimeInterval(-maxAge)
        let removed: [ClipItem] = try queue.write { db in
            let request = ClipItem
                .filter(Column("isPinned") == false)
                .filter(Column("boardId") == nil)
                .filter(Column("createdAt") < cutoff)
            let toRemove = try request.fetchAll(db)
            _ = try request.deleteAll(db)
            return toRemove
        }
        removeBlobs(of: removed)
    }

    /// Removes the on-disk blob files backing the given items, together with
    /// their thumbnails (see `removeBlobFile(at:)`).
    /// - Parameter items: The items whose blobs should be deleted.
    private func removeBlobs(of items: [ClipItem]) {
        for item in items {
            if let path = item.blobPath { removeBlobFile(at: path) }
        }
    }

    /// Fetches the most recently used items (newest to oldest).
    /// When `boardId` is given, only items assigned to that category are returned;
    /// when `kinds` is non-empty, only those kinds are returned (OR).
    /// - Parameters:
    ///   - limit: Maximum number of items to return.
    ///   - offset: Number of items to skip from the start of the ordered list; used
    ///     to load further pages.
    ///   - boardId: If set, restricts results to a single board.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The matching items ordered by `lastUsedAt` descending.
    /// - Throws: A database error if the read fails.
    func fetchRecent(limit: Int, offset: Int = 0, boardId: String? = nil,
                     kinds: Set<ClipKind> = [],
                     appIds: Set<String> = [],
                     boardIds: Set<String> = []) throws -> [ClipItem] {
        try queue.read { db in
            try Self.recentRequest(boardId: boardId, kinds: kinds, appIds: appIds, boardIds: boardIds)
                .limit(limit, offset: offset).fetchAll(db)
        }
    }

    /// Counts the items `fetchRecent` would return without a limit.
    /// - Parameters:
    ///   - boardId: If set, restricts the count to a single board.
    ///   - kinds: If non-empty, counts only these kinds.
    ///   - appIds: If non-empty, counts only items from these source apps.
    ///   - boardIds: If non-empty, counts only items on these boards.
    /// - Returns: The number of matching items.
    /// - Throws: A database error if the read fails.
    func countRecent(boardId: String? = nil,
                     kinds: Set<ClipKind> = [],
                     appIds: Set<String> = [],
                     boardIds: Set<String> = []) throws -> Int {
        try queue.read { db in
            try Self.recentRequest(boardId: boardId, kinds: kinds, appIds: appIds, boardIds: boardIds)
                .fetchCount(db)
        }
    }

    /// Builds the ordered, filtered request shared by `fetchRecent` and `countRecent`.
    /// - Parameters:
    ///   - boardId: If set, restricts results to a single board.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The request, pinned items first, then by `lastUsedAt` descending.
    private static func recentRequest(boardId: String?, kinds: Set<ClipKind>,
                                      appIds: Set<String>,
                                      boardIds: Set<String>) -> QueryInterfaceRequest<ClipItem> {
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
        return request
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

    /// Fetches all boards in the user's order.
    /// - Returns: The boards ordered by `sortOrder`, then `createdAt` ascending.
    /// - Throws: A database error if the read fails.
    func fetchBoards() throws -> [Board] {
        try queue.read { db in
            try Board.order(Column("sortOrder"), Column("createdAt")).fetchAll(db)
        }
    }

    /// Stores a new board order: each board's `sortOrder` becomes its index in `ids`.
    /// Boards not listed keep their current value.
    /// - Parameter ids: Board identifiers in the desired display order.
    /// - Throws: A database error if the write fails.
    func reorderBoards(ids: [String]) throws {
        try queue.write { db in
            for (index, id) in ids.enumerated() {
                try db.execute(sql: "UPDATE board SET sortOrder = ? WHERE id = ?",
                               arguments: [index, id])
            }
        }
    }

    /// Creates and persists a new board at the end of the strip.
    /// - Parameters:
    ///   - name: The display name of the board.
    ///   - colorHex: The board's color as a hex string (without a leading "#").
    ///   - isSecure: Whether items dropped on the board are locked automatically.
    /// - Returns: The newly created board.
    /// - Throws: A database error if the write fails.
    func createBoard(name: String, colorHex: String, isSecure: Bool = false) throws -> Board {
        try queue.write { db in
            let last = try Int.fetchOne(db, sql: "SELECT MAX(sortOrder) FROM board") ?? -1
            let board = Board(id: UUID().uuidString, name: name, colorHex: colorHex,
                              createdAt: Date(), isSecure: isSecure, sortOrder: last + 1)
            try board.insert(db)
            return board
        }
    }

    /// Updates an existing board's name, color and secure flag.
    /// - Parameters:
    ///   - id: The identifier of the board to update.
    ///   - name: The new display name of the board.
    ///   - colorHex: The new color as a hex string (without a leading "#").
    ///   - isSecure: Whether items dropped on the board are locked automatically.
    /// - Throws: A database error if the write fails.
    func updateBoard(id: String, name: String, colorHex: String, isSecure: Bool) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE board SET name = ?, colorHex = ?, isSecure = ? WHERE id = ?",
                           arguments: [name, colorHex, isSecure, id])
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

    /// Sets or clears an item's user-given title.
    /// - Parameters:
    ///   - itemId: The identifier of the item to rename.
    ///   - title: The new title; blank or `nil` removes the title.
    /// - Throws: A database error if the write fails.
    func setTitle(itemId: String, title: String?) throws {
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = (trimmed?.isEmpty ?? true) ? nil : trimmed
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET title = ? WHERE id = ?",
                           arguments: [value, itemId])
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
    /// The old blob (and its thumbnail, if any) is deleted in either case.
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
            // Locked items are edited through `updateLockedText`, which re-encrypts.
            guard var item = try ClipItem.fetchOne(db, key: itemId), !item.isLocked else { return }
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
        if let stalePath { removeBlobFile(at: stalePath) }
    }

    /// Performs a full-text search via FTS5 (prefix matching: "keyc" → "Keycloak").
    /// Searches across title, content, preview and source application name. When the
    /// query has no word characters FTS5 can index (e.g. "://"), it falls back
    /// to a literal substring match over the same columns.
    /// - Parameters:
    ///   - query: The search query string.
    ///   - limit: Maximum number of results to return.
    ///   - offset: Number of results to skip from the start of the ordered list; used
    ///     to load further pages.
    ///   - boardId: If set, restricts results to a single board (the selected board),
    ///     applied in SQL before the limit so no matches are cut off.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The matching items, pinned items first, then by `lastUsedAt` descending.
    /// - Throws: A database error if the read fails.
    func search(_ query: String, limit: Int, offset: Int = 0,
                boardId: String? = nil,
                kinds: Set<ClipKind> = [],
                appIds: Set<String> = [],
                boardIds: Set<String> = []) throws -> [ClipItem] {
        var (sql, arguments) = Self.searchSQL(query, boardId: boardId, kinds: kinds,
                                              appIds: appIds, boardIds: boardIds)
        // Same order as fetchRecent: pinned items first, then most recently used.
        sql += " ORDER BY clipItem.isPinned DESC, clipItem.lastUsedAt DESC LIMIT ? OFFSET ?"
        arguments.append(limit)
        arguments.append(offset)
        return try queue.read { db in
            try ClipItem.fetchAll(db, sql: sql,
                                  arguments: StatementArguments(arguments))
        }
    }

    /// Counts the results `search` would return without a limit.
    /// - Parameters:
    ///   - query: The search query string.
    ///   - boardId: If set, restricts the count to a single board.
    ///   - kinds: If non-empty, counts only these kinds.
    ///   - appIds: If non-empty, counts only items from these source apps.
    ///   - boardIds: If non-empty, counts only items on these boards.
    /// - Returns: The number of matching items.
    /// - Throws: A database error if the read fails.
    func countSearch(_ query: String,
                     boardId: String? = nil,
                     kinds: Set<ClipKind> = [],
                     appIds: Set<String> = [],
                     boardIds: Set<String> = []) throws -> Int {
        let (sql, arguments) = Self.searchSQL(query, boardId: boardId, kinds: kinds,
                                              appIds: appIds, boardIds: boardIds)
        return try queue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM (\(sql))",
                             arguments: StatementArguments(arguments)) ?? 0
        }
    }

    /// Builds the unordered, unlimited SQL shared by `search` and `countSearch`.
    /// - Parameters:
    ///   - query: The search query string.
    ///   - boardId: If set, restricts results to a single board.
    ///   - kinds: If non-empty, restricts results to these kinds.
    ///   - appIds: If non-empty, restricts results to these source app bundle identifiers.
    ///   - boardIds: If non-empty, restricts results to these boards.
    /// - Returns: The SQL selecting matching `clipItem` rows and its arguments.
    private static func searchSQL(_ query: String, boardId: String?, kinds: Set<ClipKind>,
                                  appIds: Set<String>, boardIds: Set<String>)
        -> (String, [DatabaseValueConvertible]) {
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
                (clipItem.title LIKE ? ESCAPE '\\' \
                OR clipItem.textContent LIKE ? ESCAPE '\\' \
                OR clipItem.previewText LIKE ? ESCAPE '\\' \
                OR clipItem.sourceAppName LIKE ? ESCAPE '\\')
                """)
            arguments = [needle, needle, needle, needle]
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
        return (sql, arguments)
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

// MARK: - Locked items

/// The plaintext fields of a locked item, encrypted together into `ClipItem.secret`.
nonisolated struct LockedPayload: Codable, Sendable {
    /// The item's original text content.
    var textContent: String?
    /// The item's original preview text.
    var previewText: String?
    /// The original file extension of the item's blob (e.g. "rtf", "png"), if it had one.
    var blobExtension: String?
}

/// Why an edit of a locked item could not be saved.
nonisolated enum LockedEditError: Error {
    /// The item was deleted or its lock removed while it was being edited.
    case itemChanged
}

/// A locked item's decrypted content, kept in memory only while the security
/// session is unlocked and never written to disk.
nonisolated struct RevealedClip: Sendable {
    /// A copy of the item with `textContent` and `previewText` restored.
    let item: ClipItem
    /// The decrypted blob bytes (image, RTF/HTML), if the item has a blob.
    let blobData: Data?
    /// The original extension of the blob, used to pick the pasteboard type.
    let blobExtension: String?
    /// Whether the item has a sealed blob file that is missing or unreadable, so
    /// only its text could be decrypted.
    var blobMissing = false
}

extension ClipRepository {
    /// Locks an item: encrypts its text, preview and blob with the vault's public
    /// key (no prompt needed), clears the plaintext columns (which also removes the
    /// item from the search index) and deletes the plaintext blob file and its
    /// thumbnail. Nothing is deleted if the lock fails.
    /// Does nothing if the item is missing or already locked.
    /// - Parameters:
    ///   - itemId: The identifier of the item to lock.
    ///   - vault: The vault used for encryption.
    /// - Throws: A vault or database error, or a file error if the item's blob exists
    ///   but cannot be read, if the item cannot be locked; the item is left
    ///   unchanged in that case.
    func lock(itemId: String, vault: SecureVault) throws {
        guard let item = try queue.read({ try ClipItem.fetchOne($0, key: itemId) }),
              !item.isLocked else { return }

        let blobURL = item.blobPath.flatMap(BlobStore.absoluteURL(for:))
        let payload = LockedPayload(textContent: item.textContent,
                                    previewText: item.previewText,
                                    blobExtension: blobURL?.pathExtension)
        let secret = try vault.seal(JSONEncoder().encode(payload))
        // A blob that exists but cannot be read must stop the lock: carrying on would
        // delete the plaintext blob below without a sealed copy, losing the content.
        // A blob file that is already gone has nothing left to lose.
        var blobData: Data?
        if let blobURL, FileManager.default.fileExists(atPath: blobURL.path) {
            blobData = try Data(contentsOf: blobURL)
        }
        var sealedBlobPath: String?
        if let blobData {
            sealedBlobPath = try BlobStore().save(vault.seal(blobData), fileExtension: "sealed")
        }
        // The escrow copy lets backups include this item without Touch ID.
        let escrow: Data?
        do {
            escrow = try BackupEscrow.seal(EscrowPayload(
                textContent: item.textContent, previewText: item.previewText,
                blobData: blobData, blobExtension: blobData == nil ? nil : blobURL?.pathExtension))
        } catch {
            // Do not leave the sealed copy behind when the lock does not happen.
            if let sealedBlobPath { removeBlobFile(at: sealedBlobPath) }
            throw error
        }

        do {
            try queue.write { db in
                guard var current = try ClipItem.fetchOne(db, key: itemId) else { return }
                current.isLocked = true
                current.secret = secret
                current.escrow = escrow
                current.textContent = nil
                current.previewText = nil
                current.blobPath = sealedBlobPath
                // The plaintext hash would let short secrets be brute-forced; use a random one.
                current.contentHash = "locked:" + UUID().uuidString
                try current.update(db)
            }
        } catch {
            if let sealedBlobPath { removeBlobFile(at: sealedBlobPath) }
            throw error
        }
        if let path = item.blobPath { removeBlobFile(at: path) }
    }

    /// Replaces the content of a locked text, rich text or link item with edited
    /// text, encrypting it right away: the new text and RTF never reach the
    /// database or disk as plaintext. The escrow copy for backups is renewed and
    /// the old sealed blob is deleted. Sealing uses the vault's public key, so no
    /// Touch ID is needed here (the edited content was revealed with Touch ID).
    /// Does nothing if the item is missing or no longer locked.
    /// - Parameters:
    ///   - itemId: The identifier of the locked item.
    ///   - newText: The edited plain text.
    ///   - rtfData: The edited formatting as RTF, or `nil` for plain text; a text
    ///     or rich item becomes rich or text accordingly, as in `updateText`.
    ///   - vault: The vault used for encryption.
    /// - Throws: A vault, escrow, file or database error, or
    ///   `LockedEditError.itemChanged` if the item was deleted or unlocked meanwhile;
    ///   the item keeps its old content in every case.
    func updateLockedText(itemId: String, newText: String, rtfData: Data?,
                          vault: SecureVault) throws {
        guard let item = try queue.read({ try ClipItem.fetchOne($0, key: itemId) }),
              item.isLocked else { return }
        let preview = String(newText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
        let payload = LockedPayload(textContent: newText, previewText: preview,
                                    blobExtension: rtfData == nil ? nil : "rtf")
        let secret = try vault.seal(JSONEncoder().encode(payload))
        var sealedBlobPath: String?
        if let rtfData {
            sealedBlobPath = try BlobStore().save(vault.seal(rtfData), fileExtension: "sealed")
        }
        let escrow: Data?
        do {
            escrow = try BackupEscrow.seal(EscrowPayload(
                textContent: newText, previewText: preview,
                blobData: rtfData, blobExtension: rtfData == nil ? nil : "rtf"))
        } catch {
            if let sealedBlobPath { removeBlobFile(at: sealedBlobPath) }
            throw error
        }

        do {
            let updated = try queue.write { db -> Bool in
                guard var current = try ClipItem.fetchOne(db, key: itemId), current.isLocked else { return false }
                current.secret = secret
                current.escrow = escrow
                current.blobPath = sealedBlobPath
                if current.kind == .text || current.kind == .rich {
                    current.kind = rtfData == nil ? .text : .rich
                }
                current.lastUsedAt = Date()
                // As in `lock`: a random hash, so the content cannot be guessed from it.
                current.contentHash = "locked:" + UUID().uuidString
                try current.update(db)
                return true
            }
            // Deleted or unlocked while it was being edited: nothing was saved.
            guard updated else { throw LockedEditError.itemChanged }
        } catch {
            if let sealedBlobPath { removeBlobFile(at: sealedBlobPath) }
            throw error
        }
        if let path = item.blobPath { removeBlobFile(at: path) }
    }

    /// Locks every unlocked item assigned to the given board.
    /// - Parameters:
    ///   - boardId: The board whose items are locked.
    ///   - vault: The vault used for encryption.
    /// - Throws: The first error raised while locking an item.
    func lockAll(inBoard boardId: String, vault: SecureVault) throws {
        let ids = try queue.read { db in
            try String.fetchAll(db, sql: "SELECT id FROM clipItem WHERE boardId = ? AND isLocked = 0",
                                arguments: [boardId])
        }
        for id in ids {
            try lock(itemId: id, vault: vault)
        }
    }

    /// Decrypts a locked item's content in memory.
    /// - Parameters:
    ///   - item: The locked item to decrypt.
    ///   - vault: The vault used for decryption.
    ///   - context: An authenticated `LAContext` from `SecuritySession`.
    /// A sealed blob file that is missing or unreadable does not stop the text from
    /// being shown; the result reports it through `blobMissing` instead.
    /// - Returns: The decrypted content.
    /// - Throws: A vault error if decryption fails.
    func reveal(_ item: ClipItem, vault: SecureVault, context: LAContext) throws -> RevealedClip {
        var payload = LockedPayload()
        if let secret = item.secret {
            payload = try JSONDecoder().decode(LockedPayload.self,
                                               from: vault.open(secret, context: context))
        }
        var blobData: Data?
        var blobMissing = false
        if let url = item.blobPath.flatMap(BlobStore.absoluteURL(for:)) {
            if let sealed = try? Data(contentsOf: url) {
                blobData = try vault.open(sealed, context: context)
            } else {
                blobMissing = true
            }
        }
        var plain = item
        plain.textContent = payload.textContent
        plain.previewText = payload.previewText
        var revealed = RevealedClip(item: plain, blobData: blobData, blobExtension: payload.blobExtension)
        revealed.blobMissing = blobMissing
        return revealed
    }

    /// Removes the lock from an item: writes its decrypted content back as plaintext
    /// and deletes the encrypted blob file. No thumbnail is written for a restored
    /// plaintext image here: this runs on the main thread, and the UI creates a
    /// missing thumbnail lazily off the main thread.
    /// - Parameters:
    ///   - itemId: The identifier of the item to unlock.
    ///   - vault: The vault used for decryption.
    ///   - context: An authenticated `LAContext` from `SecuritySession`.
    /// - Throws: A vault or database error; the item stays locked in that case.
    func removeLock(itemId: String, vault: SecureVault, context: LAContext) throws {
        guard let item = try queue.read({ try ClipItem.fetchOne($0, key: itemId) }),
              item.isLocked else { return }
        let revealed = try reveal(item, vault: vault, context: context)

        var plainBlobPath: String?
        if let data = revealed.blobData {
            plainBlobPath = try BlobStore().save(data, fileExtension: revealed.blobExtension ?? "bin")
        }
        let text = revealed.item.textContent ?? ""
        let hashSource = text.isEmpty ? (revealed.blobData ?? Data()) : Data(text.utf8)

        do {
            try queue.write { db in
                guard var current = try ClipItem.fetchOne(db, key: itemId) else { return }
                current.isLocked = false
                current.secret = nil
                current.escrow = nil
                current.textContent = revealed.item.textContent
                current.previewText = revealed.item.previewText
                current.blobPath = plainBlobPath
                current.contentHash = SHA256.hash(data: hashSource)
                    .map { String(format: "%02x", $0) }.joined()
                try current.update(db)
            }
        } catch {
            if let plainBlobPath { removeBlobFile(at: plainBlobPath) }
            throw error
        }
        if let path = item.blobPath { removeBlobFile(at: path) }
    }

    /// Deletes a blob file given its stored relative path, together with the
    /// thumbnail saved next to it; missing files are ignored. Every place that
    /// deletes a blob goes through here, so no thumbnail is ever left behind and a
    /// locked item never keeps a plaintext thumbnail. Blobs that never have a
    /// thumbnail (RTF, sealed) make the thumbnail removal a no-op.
    /// - Parameter relativePath: The relative path stored in `ClipItem.blobPath`.
    fileprivate func removeBlobFile(at relativePath: String) {
        if let url = BlobStore.absoluteURL(for: relativePath) {
            try? FileManager.default.removeItem(at: url)
        }
        ThumbnailStore.remove(forBlobPath: relativePath)
        // The decoded thumbnail may still be in memory; drop it too, so a locked or
        // deleted image leaves no plaintext copy behind.
        ThumbnailCache.evict(relativePath)
    }
}

// MARK: - Backup support

extension ClipRepository {
    /// Reads every board and every item (locked items still encrypted) in one
    /// consistent snapshot, for writing a backup.
    /// - Returns: All boards in display order, and all items ordered by `createdAt`.
    /// - Throws: A database error if the read fails.
    func fetchAllForBackup() throws -> (boards: [Board], items: [ClipItem]) {
        try queue.read { db in
            // Ordered fully (id breaks ties), so equal data always yields the same
            // backup fingerprint.
            let boards = try Board.order(Column("sortOrder"), Column("createdAt"), Column("id")).fetchAll(db)
            let items = try ClipItem.order(Column("createdAt"), Column("id")).fetchAll(db)
            return (boards, items)
        }
    }

    /// Whether any stored item is locked.
    /// - Returns: `true` when at least one item has `isLocked` set.
    /// - Throws: A database error if the read fails.
    func hasLockedItems() throws -> Bool {
        try queue.read { db in
            try ClipItem.filter(Column("isLocked") == true).fetchCount(db) > 0
        }
    }

    /// Returns the locked items that have no escrow copy yet.
    /// - Returns: Locked items whose `escrow` is `nil`.
    /// - Throws: A database error if the read fails.
    func lockedItemsWithoutEscrow() throws -> [ClipItem] {
        try queue.read { db in
            try ClipItem.filter(Column("isLocked") == true && Column("escrow") == nil).fetchAll(db)
        }
    }

    /// Stores the escrow copy of a locked item.
    /// - Parameters:
    ///   - itemId: The identifier of the locked item.
    ///   - escrow: The escrow copy.
    /// - Throws: A database error if the write fails.
    func setEscrow(itemId: String, escrow: Data) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET escrow = ? WHERE id = ? AND isLocked = 1",
                           arguments: [escrow, itemId])
        }
    }

    /// Removes every escrow copy, e.g. when the backup password is removed.
    /// - Throws: A database error if the write fails.
    func clearAllEscrow() throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE clipItem SET escrow = NULL")
        }
    }

    /// Returns the identifiers of all stored boards and items, used to skip
    /// records that already exist when restoring a backup.
    /// - Returns: The set of board ids and the set of item ids.
    /// - Throws: A database error if the read fails.
    func existingIds() throws -> (boards: Set<String>, items: Set<String>) {
        try queue.read { db in
            let boards = try String.fetchSet(db, sql: "SELECT id FROM board")
            let items = try String.fetchSet(db, sql: "SELECT id FROM clipItem")
            return (boards, items)
        }
    }

    /// Inserts a board restored from a backup as-is (keeping its id).
    /// - Parameter board: The board to insert.
    /// - Throws: A database error if the write fails (e.g. the id already exists).
    func insertRestored(board: Board) throws {
        try queue.write { db in try board.insert(db) }
    }

    /// Inserts an item restored from a backup as-is (keeping its id and timestamps).
    /// Unlike `insert(_:)`, it does not deduplicate against the most recent item.
    /// - Parameter item: The item to insert.
    /// - Throws: A database error if the write fails (e.g. the id already exists).
    func insertRestored(item: ClipItem) throws {
        try queue.write { db in try item.insert(db) }
    }
}
