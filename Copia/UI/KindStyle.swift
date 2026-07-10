import SwiftUI

/// Visual identity per kind: the card header, filter chips, and
/// popover all use the same mapping.
extension ClipKind {
    /// The localized, human-readable name shown in the UI for this clip kind.
    var displayName: String {
        switch self {
        case .text: "Text"
        case .rich: "Rich Text"
        case .image: "Image"
        case .url: "Link"
        case .file: "File"
        }
    }

    /// The SF Symbol name used to represent this clip kind.
    var iconName: String {
        switch self {
        case .text: "doc.text"
        case .rich: "doc.richtext"
        case .image: "photo"
        case .file: "folder"
        case .url: "link"
        }
    }

    /// The accent color associated with this clip kind, used for tinting icons
    /// and chip backgrounds.
    var tintColor: Color {
        switch self {
        case .text: Color(red: 0.95, green: 0.72, blue: 0.10)   // yellow
        case .rich: Color(red: 0.95, green: 0.45, blue: 0.15)   // orange
        case .image: Color(red: 0.93, green: 0.29, blue: 0.29)  // red
        case .url: Color(red: 0.30, green: 0.78, blue: 0.40)    // green
        case .file: Color(red: 0.25, green: 0.52, blue: 0.95)   // blue
        }
    }
}
