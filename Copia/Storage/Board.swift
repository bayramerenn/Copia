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
