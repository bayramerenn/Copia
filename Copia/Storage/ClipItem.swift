import Foundation
import GRDB

/// The kind of a clipboard item.
nonisolated enum ClipKind: String, Codable, Sendable {
    /// Plain text content.
    case text
    /// Rich (formatted) text content, e.g. RTF.
    case rich
    /// An image payload.
    case image
    /// A file reference.
    case file
    /// A URL.
    case url
}

/// A single clipboard record stored in the database.
nonisolated struct ClipItem: Codable, Sendable, Identifiable, Equatable,
                             FetchableRecord, PersistableRecord {
    /// Unique identifier of the item.
    var id: String
    /// The kind of content this item holds.
    var kind: ClipKind
    /// Text content, when the item is text-based; otherwise `nil`.
    var textContent: String?
    /// Relative path to the on-disk blob for large payloads (image/file/rich); otherwise `nil`.
    var blobPath: String?
    /// A short preview of the content shown in the UI.
    var previewText: String?
    /// Bundle identifier of the source application, if known.
    var sourceAppId: String?
    /// Display name of the source application, if known.
    var sourceAppName: String?
    /// Hash of the content, used to deduplicate consecutive identical copies.
    var contentHash: String
    /// Whether the item is pinned.
    var isPinned: Bool
    /// Timestamp of when the item was first captured.
    var createdAt: Date
    /// Timestamp of when the item was last used or copied.
    var lastUsedAt: Date
    /// The category (board) it is assigned to; when `nil`, it appears only in history.
    var boardId: String?
    /// A user-given title (e.g. "Client A – DB host"), shown in the card header and
    /// searchable. Not encrypted, even for locked items; `nil` when untitled.
    var title: String?
    /// Whether the item is locked: its content is encrypted and needs Touch ID to read.
    var isLocked: Bool = false
    /// The encrypted `LockedPayload` (text and preview) of a locked item; `nil` otherwise.
    var secret: Data?
    /// The escrow copy of a locked item's content, sealed to the backup escrow key
    /// (see `BackupEscrow`); `nil` for unlocked items or when backups are not set up.
    var escrow: Data?

    /// Name of the database table backing this record.
    static let databaseTableName = "clipItem"
}
