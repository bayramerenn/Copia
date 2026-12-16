import Foundation
import GRDB

/// A user-created category (pinboard). Items are assigned to a board by
/// dragging and dropping.
nonisolated struct Board: Codable, Sendable, Identifiable, Equatable,
                          FetchableRecord, PersistableRecord {
    /// Unique identifier of the board.
    var id: String
    /// Display name of the board.
    var name: String
    /// The board's color as a hex string (without a leading "#").
    var colorHex: String
    /// Timestamp of when the board was created.
    var createdAt: Date
    /// Whether the board is secure: items dropped on it are locked automatically.
    var isSecure: Bool = false
    /// Position of the board in the header strip; lower values come first.
    /// Set by dragging chips; boards with equal values fall back to `createdAt`.
    var sortOrder: Int = 0

    /// Name of the database table backing this record.
    static let databaseTableName = "board"

    /// The color palette offered when creating a board.
    static let palette: [String] = [
        "E14C4C", // red
        "F2762E", // orange
        "F2B01B", // yellow
        "4DC766", // green
        "3F84F2", // blue
        "9B4FF2", // purple
        "F24F9E", // pink
        "8E8E93", // gray
    ]
}

extension Board {
    /// Keys used to encode and decode a board (database columns and backup fields).
    enum CodingKeys: String, CodingKey {
        /// The `id` field.
        case id
        /// The `name` field.
        case name
        /// The `colorHex` field.
        case colorHex
        /// The `createdAt` field.
        case createdAt
        /// The `isSecure` field.
        case isSecure
        /// The `sortOrder` field.
        case sortOrder
    }

    /// Decodes a board from a database row or a backup file. `isSecure` and
    /// `sortOrder` are optional so backups written before those fields existed
    /// still restore.
    /// - Parameter decoder: The decoder to read from.
    /// - Throws: A decoding error if a required field is missing or malformed.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        colorHex = try container.decode(String.self, forKey: .colorHex)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        isSecure = try container.decodeIfPresent(Bool.self, forKey: .isSecure) ?? false
        sortOrder = try container.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
    }
}
