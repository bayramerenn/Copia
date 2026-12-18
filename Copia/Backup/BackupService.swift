import CommonCrypto
import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// Errors thrown by `BackupService`.
nonisolated enum BackupError: Error, LocalizedError {
    /// The iCloud Drive folder (CloudDocs) does not exist on this Mac.
    case iCloudUnavailable
    /// Locked items exist, but no authenticated `LAContext` was supplied to decrypt them.
    case authenticationRequired
    /// Decryption failed: the password is wrong or the file was tampered with.
    case wrongPassword
    /// The file is not a Copia backup, is truncated, or has an unknown version.
    case malformedFile

    /// A short, user-facing description of the error.
    var errorDescription: String? {
        switch self {
        case .iCloudUnavailable:
            return "iCloud Drive is not available. Turn on iCloud Drive in System Settings."
        case .authenticationRequired:
            return "Authentication is required to back up locked items."
        case .wrongPassword:
            return "The backup password is incorrect, or the file is damaged."
        case .malformedFile:
            return "This file is not a valid Copia backup."
        }
    }
}

/// The outcome of a restore.
nonisolated struct RestoreSummary: Sendable {
    /// Number of boards inserted.
    let boards: Int
    /// Number of items inserted.
    let items: Int
    /// Number of boards and items skipped because a record with the same id already exists.
    let skipped: Int
}

/// The outcome of a backup attempt.
nonisolated struct BackupResult: Sendable {
    /// The new backup file, or `nil` when nothing changed since the previous backup
    /// and no file was written.
    let url: URL?
    /// The fingerprint of the backed-up content; pass it to the next backup to skip
    /// it when nothing has changed.
    let fingerprint: String
}

/// One clipboard item as stored in a backup: every `ClipItem` field except the
/// machine-bound `secret` and the local `blobPath`, with plaintext content
/// (decrypted for locked items) and the blob bytes inlined.
nonisolated struct BackupItem: Codable, Sendable {
    /// Unique identifier of the item.
    var id: String
    /// The kind of content this item holds.
    var kind: ClipKind
    /// Plaintext text content, if any.
    var textContent: String?
    /// Plaintext preview text, if any.
    var previewText: String?
    /// Bundle identifier of the source application, if known.
    var sourceAppId: String?
    /// Display name of the source application, if known.
    var sourceAppName: String?
    /// The content hash stored with the item (informational; recomputed on restore).
    var contentHash: String
    /// Whether the item is pinned.
    var isPinned: Bool
    /// Timestamp of when the item was first captured.
    var createdAt: Date
    /// Timestamp of when the item was last used.
    var lastUsedAt: Date
    /// The board the item belongs to, if any.
    var boardId: String?
    /// The user-given title, if any.
    var title: String?
    /// Whether the item was locked; restored items with this flag are re-locked.
    var isLocked: Bool
    /// The plaintext blob bytes (image, RTF/HTML, ...), if the item has a blob.
    var blobData: Data?
    /// The blob's file extension (without the dot), if the item has a blob.
    var blobExtension: String?
    /// For a locked item backed up without Touch ID: its escrow copy (see
    /// `BackupEscrow`). The plaintext fields and `blobData` are then empty.
    var escrow: Data?
}

/// The JSON document encrypted inside a backup file.
nonisolated struct BackupPayload: Codable, Sendable {
    /// The payload format version: 1 (plaintext items only) or 2 (escrow copies allowed).
    var version: Int = 2
    /// When the backup was created.
    var createdAt: Date
    /// All boards.
    var boards: [Board]
    /// All items, with plaintext content or an escrow copy.
    var items: [BackupItem]
    /// The password-wrapped escrow private key; present when any item carries an
    /// escrow copy.
    var escrowKey: Data?
}

/// Writes password-encrypted backups of all boards and items to iCloud Drive and
/// restores them, possibly on another Mac.
///
/// File layout: `magic "COPIABK1" (8 bytes) | salt (16 bytes) | PBKDF2 iterations
/// (UInt32, big-endian) | AES-GCM combined box`. The key is PBKDF2-HMAC-SHA256 of
/// the password (32 bytes). The 28-byte header is authenticated as additional data,
/// so tampering with the salt or iteration count is detected like a wrong password.
nonisolated struct BackupService: Sendable {
    /// The 8-byte magic that starts every backup file.
    private static let magic = Data("COPIABK1".utf8)
    /// Length of the random PBKDF2 salt in bytes.
    private static let saltLength = 16
    /// PBKDF2 iteration count used for new backups.
    private static let iterations: UInt32 = 600_000
    /// Upper bound accepted when reading a file, to refuse absurd work factors.
    private static let maxIterations: UInt32 = 50_000_000
    /// Total header length: magic, salt and iteration count.
    private static let headerLength = 8 + 16 + 4
    /// The payload version this build writes.
    private static let payloadVersion = 2
    /// The payload versions this build can read.
    private static let readableVersions: Set<Int> = [1, 2]
    /// File extension of backup files.
    private static let fileExtension = "copiabackup"
    /// Backups newer than this many seconds are all kept (24 hours).
    private static let keepAllWindow: TimeInterval = 24 * 60 * 60
    /// For older backups, the number of most recent days that keep one backup each.
    private static let keepDailyCount = 7

    /// The repository holding boards and items.
    private let repository: ClipRepository
    /// The vault used to decrypt locked items on backup and re-lock them on restore.
    private let vault: SecureVault

    /// Creates a backup service.
    /// - Parameters:
    ///   - repository: The repository to back up from and restore into.
    ///   - vault: The vault for decrypting and re-locking locked items.
    init(repository: ClipRepository, vault: SecureVault) {
        self.repository = repository
        self.vault = vault
    }

    // MARK: Location

    /// The backup folder, `~/Library/Mobile Documents/com~apple~CloudDocs/Copia Backups`,
    /// created on demand.
    /// - Returns: The folder URL, or `nil` if the iCloud Drive (CloudDocs) folder does not
    ///   exist or the backup folder cannot be created.
    static func backupDirectory() -> URL? {
        let fm = FileManager.default
        let cloudDocs = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: cloudDocs.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }
        let dir = cloudDocs.appendingPathComponent("Copia Backups", isDirectory: true)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return nil
        }
        return dir
    }

    // MARK: Backup

    /// Whether a backup needs an authenticated context: some locked items have no
    /// escrow copy (or no escrow key is set up), so they must be decrypted.
    /// - Returns: `true` when a backup cannot be made without Touch ID.
    /// - Throws: A database error if the read fails.
    func needsAuthentication() throws -> Bool {
        guard BackupEscrow.isConfigured else { return try repository.hasLockedItems() }
        return try !repository.lockedItemsWithoutEscrow().isEmpty
    }

    /// Creates escrow copies for locked items that lack one (items locked before
    /// the backup password was set). Needs an authenticated context to decrypt them.
    /// - Parameter context: An authenticated `LAContext` from `SecuritySession`.
    /// - Returns: The number of escrow copies created.
    /// - Throws: A database, vault or encoding error.
    @discardableResult
    func createMissingEscrow(context: LAContext) throws -> Int {
        guard BackupEscrow.isConfigured else { return 0 }
        var created = 0
        for item in try repository.lockedItemsWithoutEscrow() {
            let revealed = try repository.reveal(item, vault: vault, context: context)
            let payload = EscrowPayload(textContent: revealed.item.textContent,
                                        previewText: revealed.item.previewText,
                                        blobData: revealed.blobData,
                                        blobExtension: revealed.blobExtension)
            guard let escrow = try BackupEscrow.seal(payload) else { break }
            try repository.setEscrow(itemId: item.id, escrow: escrow)
            created += 1
        }
        return created
    }

    /// Writes a new encrypted backup file to the backup directory, then thins out
    /// older backup files there (see `backupsToDelete(among:now:)`).
    ///
    /// When the content is unchanged since the backup that produced
    /// `previousFingerprint` (and a backup file still exists), nothing is written:
    /// identical backups would only push older, different ones out of the seven
    /// that are kept. Locked items are compared through their escrow copies, so
    /// the check needs no Touch ID. Using an item (its `lastUsedAt`) does not
    /// count as a change.
    /// - Parameters:
    ///   - password: The password the backup is encrypted with.
    ///   - context: An authenticated `LAContext`, required when locked items lack
    ///     a usable escrow copy.
    ///   - previousFingerprint: The fingerprint of the last backup, or `nil` to always write.
    /// - Returns: The new file's URL (or `nil` when skipped) and the content fingerprint.
    /// - Throws: `BackupError.iCloudUnavailable` if iCloud Drive is missing,
    ///   `BackupError.authenticationRequired` if locked items must be decrypted and
    ///   `context` is `nil`, or a database, vault, encoding or file error.
    func backup(password: String, context: LAContext?, previousFingerprint: String?) throws -> BackupResult {
        guard let directory = Self.backupDirectory() else { throw BackupError.iCloudUnavailable }

        let snapshot = try repository.fetchAllForBackup()
        // Escrow copies are only usable together with the wrapped escrow key.
        let escrowKey = BackupEscrow.wrappedPrivateKey()
        let needsDecryption = snapshot.items.contains { $0.isLocked && ($0.escrow == nil || escrowKey == nil) }
        if context == nil, needsDecryption {
            throw BackupError.authenticationRequired
        }

        var items: [BackupItem] = []
        items.reserveCapacity(snapshot.items.count)
        for item in snapshot.items {
            items.append(try backupItem(for: item, escrowUsable: escrowKey != nil, context: context))
        }
        let usesEscrow = items.contains { $0.escrow != nil }
        let payload = BackupPayload(version: Self.payloadVersion, createdAt: Date(),
                                    boards: snapshot.boards, items: items,
                                    escrowKey: usesEscrow ? escrowKey : nil)

        let fingerprint = try Self.fingerprint(of: payload)
        if fingerprint == previousFingerprint, Self.hasBackupFiles(in: directory) {
            return BackupResult(url: nil, fingerprint: fingerprint)
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let plaintext = try encoder.encode(payload)
        let fileData = try Self.encrypt(plaintext, password: password)

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = directory.appendingPathComponent(
            "Copia-\(formatter.string(from: payload.createdAt)).\(Self.fileExtension)")

        try fileData.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)

        pruneOldBackups(in: directory)
        return BackupResult(url: url, fingerprint: fingerprint)
    }

    /// Computes a stable fingerprint of a payload's content: SHA-256 of its JSON with
    /// sorted keys, ignoring when the backup was made and when items were last used.
    /// - Parameter payload: The payload to fingerprint.
    /// - Returns: The hex-encoded SHA-256 digest.
    /// - Throws: An encoding error.
    private static func fingerprint(of payload: BackupPayload) throws -> String {
        var normalized = payload
        normalized.createdAt = Date(timeIntervalSince1970: 0)
        normalized.items = payload.items.map { item in
            var item = item
            item.lastUsedAt = Date(timeIntervalSince1970: 0)
            return item
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        return SHA256.hash(data: try encoder.encode(normalized))
            .map { String(format: "%02x", $0) }.joined()
    }

    /// Whether the directory holds at least one backup file.
    /// - Parameter directory: The backup directory.
    /// - Returns: `true` if a `.copiabackup` file exists there.
    private static func hasBackupFiles(in directory: URL) -> Bool {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return files.contains { $0.pathExtension == fileExtension }
    }

    /// Converts a stored item into its backup form. A locked item is stored as its
    /// escrow copy when one is usable; otherwise it is decrypted.
    /// - Parameters:
    ///   - item: The stored item.
    ///   - escrowUsable: Whether the escrow key exists, so escrow copies can be restored.
    ///   - context: An authenticated context, needed only for locked items without
    ///     a usable escrow copy.
    /// - Returns: The backup item with plaintext content and inlined blob bytes, or
    ///   with an escrow copy.
    /// - Throws: `BackupError.authenticationRequired` if the item must be decrypted
    ///   and `context` is `nil`, or a vault error if decryption fails.
    private func backupItem(for item: ClipItem, escrowUsable: Bool, context: LAContext?) throws -> BackupItem {
        var text = item.textContent
        var preview = item.previewText
        var blobData: Data?
        var blobExtension: String?
        var escrow: Data?

        if item.isLocked, escrowUsable, let itemEscrow = item.escrow {
            escrow = itemEscrow
        } else if item.isLocked {
            guard let context else { throw BackupError.authenticationRequired }
            let revealed = try repository.reveal(item, vault: vault, context: context)
            text = revealed.item.textContent
            preview = revealed.item.previewText
            blobData = revealed.blobData
            blobExtension = revealed.blobExtension
        } else if let path = item.blobPath, let url = BlobStore.absoluteURL(for: path) {
            // A missing blob file is tolerated: the item is backed up without it.
            blobData = try? Data(contentsOf: url)
            if blobData != nil {
                blobExtension = url.pathExtension.isEmpty ? nil : url.pathExtension
            }
        }

        return BackupItem(id: item.id, kind: item.kind, textContent: text, previewText: preview,
                          sourceAppId: item.sourceAppId, sourceAppName: item.sourceAppName,
                          contentHash: item.contentHash, isPinned: item.isPinned,
                          createdAt: item.createdAt, lastUsedAt: item.lastUsedAt,
                          boardId: item.boardId, title: item.title, isLocked: item.isLocked,
                          blobData: blobData, blobExtension: blobExtension, escrow: escrow)
    }

    /// Thins out the backup files in the directory (see `backupsToDelete(among:now:)`).
    /// - Parameter directory: The backup directory.
    private func pruneOldBackups(in directory: URL) {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return }
        for name in Self.backupsToDelete(among: files.map(\.lastPathComponent), now: Date()) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }

    /// Decides which backup files to delete. Every backup from the last 24 hours
    /// is kept; of the older ones, only the newest backup of each day is kept, for
    /// the seven most recent such days. The rule counts days that have backups,
    /// not calendar days, so the newest backups survive however old they are.
    /// Files that are not named like a Copia backup are never deleted.
    /// - Parameters:
    ///   - fileNames: The names of the files in the backup directory.
    ///   - now: The current time.
    /// - Returns: The names of the backup files to delete.
    static func backupsToDelete(among fileNames: [String], now: Date) -> [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmmss"

        // (name, date, day) of every recognizable backup, newest first.
        let backups: [(name: String, date: Date, day: Substring)] = fileNames.compactMap { name in
            guard name.hasPrefix("Copia-"), name.hasSuffix("." + fileExtension) else { return nil }
            let stamp = name.dropFirst("Copia-".count).dropLast(fileExtension.count + 1)
            guard let date = formatter.date(from: String(stamp)) else { return nil }
            return (name, date, stamp.prefix(8))
        }
        .sorted { $0.date > $1.date }

        var keptDays: [Substring] = []
        var toDelete: [String] = []
        for backup in backups where now.timeIntervalSince(backup.date) > keepAllWindow {
            if keptDays.contains(backup.day) {
                toDelete.append(backup.name)      // An older backup of a day already kept.
            } else if keptDays.count < keepDailyCount {
                keptDays.append(backup.day)       // The newest backup of this day.
            } else {
                toDelete.append(backup.name)      // Beyond the seven kept days.
            }
        }
        return toDelete
    }

    // MARK: Restore

    /// Restores boards and items from a backup file, merging with existing data:
    /// boards and items whose id already exists are skipped. Items that were
    /// locked are re-locked with this Mac's vault right after insertion.
    /// - Parameters:
    ///   - url: The backup file to read.
    ///   - password: The password the backup was encrypted with.
    /// - Returns: How many boards and items were inserted or skipped.
    /// - Throws: `BackupError.malformedFile` if the file is not a valid backup,
    ///   `BackupError.wrongPassword` if decryption fails, or a database, vault or
    ///   file error. Records restored before an error stay restored.
    func restore(from url: URL, password: String) throws -> RestoreSummary {
        let fileData = try Self.readCoordinated(url)
        let plaintext = try Self.decrypt(fileData, password: password)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let payload: BackupPayload
        do {
            payload = try decoder.decode(BackupPayload.self, from: plaintext)
        } catch {
            throw BackupError.malformedFile
        }
        guard Self.readableVersions.contains(payload.version) else { throw BackupError.malformedFile }

        // Open escrow copies with the escrow key carried by the backup.
        var escrowPrivateKey: P256.KeyAgreement.PrivateKey?
        if payload.items.contains(where: { $0.escrow != nil }) {
            guard let wrapped = payload.escrowKey else { throw BackupError.malformedFile }
            escrowPrivateKey = try BackupEscrow.privateKey(fromWrapped: wrapped, password: password)
            // On a Mac without backups set up (e.g. a new Mac), adopt the password and
            // escrow key, so re-locked items get escrow copies and backups continue.
            if BackupPasswordStore.load() == nil, !BackupEscrow.isConfigured {
                try BackupEscrow.adopt(wrapped: wrapped, password: password)
                BackupPasswordStore.save(password)
            }
        }

        let existing = try repository.existingIds()
        var boardsInserted = 0
        var itemsInserted = 0
        var skipped = 0

        for board in payload.boards {
            if existing.boards.contains(board.id) {
                skipped += 1
            } else {
                try repository.insertRestored(board: board)
                boardsInserted += 1
            }
        }
        let knownBoards = existing.boards.union(payload.boards.map(\.id))

        for backupItem in payload.items {
            if existing.items.contains(backupItem.id) {
                skipped += 1
                continue
            }
            var plainItem = backupItem
            if let escrow = backupItem.escrow, let escrowPrivateKey {
                let content = try BackupEscrow.open(escrow, with: escrowPrivateKey)
                plainItem.textContent = content.textContent
                plainItem.previewText = content.previewText
                plainItem.blobData = content.blobData
                plainItem.blobExtension = content.blobExtension
                plainItem.escrow = nil
            }
            try restoreItem(plainItem, knownBoards: knownBoards)
            itemsInserted += 1
        }

        return RestoreSummary(boards: boardsInserted, items: itemsInserted, skipped: skipped)
    }

    /// Inserts one backup item (writing its blob file) and re-locks it if it was locked.
    /// If re-locking fails, the plaintext item is deleted again before rethrowing,
    /// so a formerly locked item never stays readable without authentication.
    /// - Parameters:
    ///   - backupItem: The item from the backup.
    ///   - knownBoards: Ids of boards that exist after restoring boards; a reference to
    ///     any other board is cleared.
    /// - Throws: A blob, database or vault error.
    private func restoreItem(_ backupItem: BackupItem, knownBoards: Set<String>) throws {
        var blobPath: String?
        if let data = backupItem.blobData {
            blobPath = try BlobStore().save(data, fileExtension: backupItem.blobExtension ?? "bin")
        }
        let text = backupItem.textContent ?? ""
        let hashSource = text.isEmpty ? (backupItem.blobData ?? Data()) : Data(text.utf8)
        let hash = SHA256.hash(data: hashSource).map { String(format: "%02x", $0) }.joined()

        let item = ClipItem(
            id: backupItem.id,
            kind: backupItem.kind,
            textContent: backupItem.textContent,
            blobPath: blobPath,
            previewText: backupItem.previewText,
            sourceAppId: backupItem.sourceAppId,
            sourceAppName: backupItem.sourceAppName,
            contentHash: hash,
            isPinned: backupItem.isPinned,
            createdAt: backupItem.createdAt,
            lastUsedAt: backupItem.lastUsedAt,
            boardId: backupItem.boardId.flatMap { knownBoards.contains($0) ? $0 : nil },
            title: backupItem.title,
            isLocked: false,
            secret: nil
        )

        do {
            try repository.insertRestored(item: item)
        } catch {
            if let blobPath, let blobURL = BlobStore.absoluteURL(for: blobPath) {
                try? FileManager.default.removeItem(at: blobURL)
            }
            throw error
        }

        if backupItem.isLocked {
            do {
                try repository.lock(itemId: item.id, vault: vault)
            } catch {
                try? repository.delete(item)
                throw error
            }
        }
    }

    /// Reads a file through `NSFileCoordinator`, which asks iCloud Drive to download
    /// the file first if it has been evicted from local storage.
    /// - Parameter url: The file to read.
    /// - Returns: The file's bytes.
    /// - Throws: A coordination or file read error.
    private static func readCoordinated(_ url: URL) throws -> Data {
        var coordinationError: NSError?
        var result: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(
            readingItemAt: url, options: [], error: &coordinationError
        ) { readURL in
            result = Result { try Data(contentsOf: readURL) }
        }
        if let coordinationError { throw coordinationError }
        return try result.get()
    }

    // MARK: Crypto

    /// Encrypts plaintext with a password-derived key into the backup file format.
    /// - Parameters:
    ///   - plaintext: The bytes to encrypt.
    ///   - password: The password to derive the key from.
    /// - Returns: The complete file contents (header followed by the AES-GCM box).
    /// - Throws: An error if random bytes, key derivation or encryption fail.
    static func encrypt(_ plaintext: Data, password: String) throws -> Data {
        var salt = Data(count: saltLength)
        let status = salt.withUnsafeMutableBytes {
            SecRandomCopyBytes(kSecRandomDefault, saltLength, $0.baseAddress!)
        }
        guard status == errSecSuccess else { throw CocoaError(.fileWriteUnknown) }

        var header = magic
        header.append(salt)
        withUnsafeBytes(of: iterations.bigEndian) { header.append(contentsOf: $0) }

        let key = try deriveKey(password: password, salt: salt, iterations: iterations)
        guard let box = try AES.GCM.seal(plaintext, using: key, authenticating: header).combined else {
            throw CocoaError(.fileWriteUnknown)
        }
        return header + box
    }

    /// Decrypts a backup file's contents.
    /// - Parameters:
    ///   - fileData: The complete file contents.
    ///   - password: The password to derive the key from.
    /// - Returns: The decrypted JSON payload.
    /// - Throws: `BackupError.malformedFile` for a bad magic, truncated file or
    ///   invalid iteration count; `BackupError.wrongPassword` if authentication fails.
    static func decrypt(_ fileData: Data, password: String) throws -> Data {
        let data = Data(fileData) // Rebase indices to 0.
        // A GCM box holds at least a 12-byte nonce and a 16-byte tag.
        guard data.count >= headerLength + 28, data.prefix(magic.count) == magic else {
            throw BackupError.malformedFile
        }
        let header = data.prefix(headerLength)
        let salt = data.subdata(in: magic.count ..< magic.count + saltLength)
        let iterationBytes = data.subdata(in: magic.count + saltLength ..< headerLength)
        let rounds = iterationBytes.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard rounds > 0, rounds <= maxIterations else { throw BackupError.malformedFile }

        let key = try deriveKey(password: password, salt: salt, iterations: rounds)
        let box: AES.GCM.SealedBox
        do {
            box = try AES.GCM.SealedBox(combined: data.subdata(in: headerLength ..< data.count))
        } catch {
            throw BackupError.malformedFile
        }
        do {
            return try AES.GCM.open(box, using: key, authenticating: header)
        } catch {
            throw BackupError.wrongPassword
        }
    }

    /// Derives a 256-bit key with PBKDF2-HMAC-SHA256.
    /// - Parameters:
    ///   - password: The password (UTF-8 encoded).
    ///   - salt: The random salt.
    ///   - iterations: The PBKDF2 iteration count.
    /// - Returns: The derived symmetric key.
    /// - Throws: `CocoaError` if CommonCrypto reports a failure.
    private static func deriveKey(password: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
        let passwordBytes = [CChar](password.utf8CString.dropLast()) // Drop the NUL terminator.
        let saltBytes = [UInt8](salt)
        var derived = [UInt8](repeating: 0, count: 32)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passwordBytes, passwordBytes.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            iterations,
            &derived, derived.count
        )
        guard status == Int32(kCCSuccess) else { throw CocoaError(.featureUnsupported) }
        return SymmetricKey(data: derived)
    }
}
