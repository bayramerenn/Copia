import Foundation

/// Filter tokens that can be added to the search bar.
enum SearchToken: Hashable, Identifiable {
    /// Filters results by clip content type.
    case kind(ClipKind)
    /// Filters results by source application (bundle identifier and display name).
    case app(bundleId: String, name: String)
    /// Filters results by pinboard/category (identifier, name, and color).
    case board(id: String, name: String, colorHex: String)

    /// A stable, unique identifier derived from the token's case and payload.
    var id: String {
        switch self {
        case .kind(let kind): "kind-\(kind.rawValue)"
        case .app(let bundleId, _): "app-\(bundleId)"
        case .board(let id, _, _): "board-\(id)"
        }
    }
}

/// A source application shown in the popover's App section.
struct AppInfo: Hashable, Identifiable {
    /// The bundle identifier of the source application.
    let bundleId: String
    /// The display name of the source application.
    let name: String
    /// A stable identifier for the app, equal to its bundle identifier.
    var id: String { bundleId }
}
