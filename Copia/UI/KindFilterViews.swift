import AppKit
import SwiftUI

/// A filter token in the search bar; clicking it removes the filter.
struct FilterChip: View {
    /// The filter token this chip represents (kind, app, or board).
    let token: SearchToken
    /// Callback invoked when the chip is tapped, requesting removal of the filter.
    let onRemove: () -> Void

    /// Renders the chip as a capsule-shaped button with an icon and title.
    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 4) {
                chipIcon
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(background, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("Remove filter")
    }

    /// The leading icon for the chip, chosen by the token type: a symbol for
    /// kinds, the source app's icon for apps, and a colored dot for boards.
    @ViewBuilder
    private var chipIcon: some View {
        switch token {
        case .kind(let kind):
            Image(systemName: kind.iconName)
                .font(.system(size: 10, weight: .semibold))
        case .app(let bundleId, _):
            if let icon = Self.appIcon(bundleId: bundleId) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 14, height: 14)
            } else {
                Image(systemName: "app")
                    .font(.system(size: 10, weight: .semibold))
            }
        case .board(_, _, let colorHex):
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: 9, height: 9)
        }
    }

    /// The human-readable label shown on the chip for the current token.
    private var title: String {
        switch self.token {
        case .kind(let kind): kind.displayName
        case .app(_, let name): name
        case .board(_, let name, _): name
        }
    }

    /// The capsule background style: a tinted gradient for kinds, a neutral
    /// quaternary fill for apps and boards.
    private var background: AnyShapeStyle {
        switch token {
        case .kind(let kind): AnyShapeStyle(kind.tintColor.gradient)
        case .app, .board: AnyShapeStyle(.quaternary)
        }
    }

    /// The foreground (text/icon) color: white on tinted kind chips, primary
    /// on neutral app and board chips.
    private var foreground: Color {
        switch token {
        case .kind: .white
        case .app, .board: .primary
        }
    }

    /// Looks up the application icon for a given bundle identifier.
    /// - Parameter bundleId: The bundle identifier of the source application.
    /// - Returns: The app's icon, or `nil` if the application cannot be located.
    static func appIcon(bundleId: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId)
        else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

/// The filter popover: Type / App / Pinboard sections laid out as pills.
/// Only kinds and apps that have records in the database are listed.
struct FilterPopover: View {
    /// The panel view model providing available kinds, apps, boards, and the
    /// current set of active filters.
    @Bindable var model: PanelViewModel

    /// Adaptive grid layout used to lay out the filter pills within each section.
    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 8, alignment: .leading)]

    /// Renders the scrollable popover with Type, App, and Pinboard sections.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !model.availableKinds.isEmpty {
                    section("Type") {
                        ForEach(model.availableKinds, id: \.self) { kind in
                            pill(token: .kind(kind)) {
                                Image(systemName: kind.iconName)
                                    .foregroundStyle(kind.tintColor)
                                    .frame(width: 16)
                                Text(kind.displayName)
                            }
                        }
                    }
                }

                if !model.availableApps.isEmpty {
                    section("App") {
                        ForEach(model.availableApps) { app in
                            pill(token: .app(bundleId: app.bundleId, name: app.name)) {
                                if let icon = FilterChip.appIcon(bundleId: app.bundleId) {
                                    Image(nsImage: icon)
                                        .resizable()
                                        .frame(width: 16, height: 16)
                                } else {
                                    Image(systemName: "app").frame(width: 16)
                                }
                                Text(app.name)
                            }
                        }
                    }
                }

                if !model.boards.isEmpty {
                    section("Pinboard") {
                        ForEach(model.boards) { board in
                            pill(token: .board(id: board.id, name: board.name,
                                               colorHex: board.colorHex)) {
                                Circle()
                                    .fill(Color(hex: board.colorHex))
                                    .frame(width: 10, height: 10)
                                Text(board.name)
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .frame(width: 400)
        .frame(maxHeight: 420)
    }

    /// Builds a titled section containing a grid of filter pills.
    /// - Parameters:
    ///   - title: The section header text.
    ///   - content: The pills to display inside the section's grid.
    /// - Returns: A view laying out the header and its grid of pills.
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                content()
            }
        }
    }

    /// Builds a single toggleable filter pill; tapping it adds or removes the
    /// corresponding filter, and its appearance reflects the selected state.
    /// - Parameters:
    ///   - token: The filter token this pill toggles.
    ///   - label: The pill's content (icon and text).
    /// - Returns: A button styled as a capsule pill.
    private func pill(token: SearchToken,
                      @ViewBuilder label: () -> some View) -> some View {
        let isSelected = model.filters.contains(token)
        return Button {
            model.toggleFilter(token)
        } label: {
            HStack(spacing: 6) {
                label()
                    .lineLimit(1)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? AnyShapeStyle(.selection) : AnyShapeStyle(.quaternary.opacity(0.6)),
                        in: Capsule())
            .overlay(
                Capsule().stroke(isSelected ? Color.accentColor : .clear, lineWidth: 1.5)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
