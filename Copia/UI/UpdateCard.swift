import SwiftUI

/// What the update card shows: one stage of finding, downloading and installing
/// a new Copia version.
enum UpdateCardState: Equatable {
    /// A check the user started is running.
    case checking
    /// A new version was found; the user decides whether to install it.
    /// - version: The new version, e.g. "1.2.0".
    /// - current: The running version.
    case available(version: String, current: String)
    /// The update is downloading.
    /// - version: The version being downloaded.
    /// - progress: 0…1, or `nil` while the size is not known yet.
    case downloading(version: String, progress: Double?)
    /// The download finished and the update is being unpacked and checked.
    case preparing(version: String)
    /// The update is ready; Copia restarts to finish installing it.
    case ready(version: String)
    /// The update is being installed; Copia quits and reopens by itself.
    case installing(version: String)
    /// A check the user started found no newer version.
    case upToDate(current: String)
    /// Checking, downloading or installing failed.
    case failed(message: String)
    /// Copia lacks the Accessibility permission it needs to paste.
    /// - paneName: The System Settings pane name on this macOS.
    /// - hint: What to try if Copia is already listed.
    case needsAccessibility(paneName: String, hint: String)
    /// The Accessibility permission was just granted.
    case accessibilityReady
    /// Shown once after an update: what is new in this version.
    /// - title: The card title, e.g. "Copia 1.2.0 Installed".
    /// - heading: The line above the list, e.g. "What's new:".
    /// - lines: One line per new feature or fix.
    /// - button: The label of the closing button.
    case whatsNew(title: String, heading: String, lines: [String], button: String)
}

/// The compact card that shows Copia's update progress in the top-right corner,
/// in place of Sparkle's standard windows.
struct UpdateCard: View {
    /// The stage to show.
    let state: UpdateCardState
    /// Called with the button the user pressed.
    let onAction: (UpdateCardAction) -> Void

    /// Creates the card.
    /// - Parameters:
    ///   - state: The stage to show.
    ///   - onAction: Called with the button the user pressed.
    init(state: UpdateCardState, onAction: @escaping (UpdateCardAction) -> Void = { _ in }) {
        self.state = state
        self.onAction = onAction
    }

    /// Whether the pointer is over the card (shows the hide button).
    @State private var isHovering = false

    /// Renders the card for the current stage.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            content
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 18)
        .frame(width: 340, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(white: 0.16)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        .environment(\.colorScheme, .dark)
        .onHover { isHovering = $0 }
    }

    /// The title row. Progress stages get a small × (faint, clearer while the
    /// pointer is over the card) that hides the card while the work goes on;
    /// cards that ask or tell something are closed with their own buttons.
    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            if isProgressStage {
                Button { onAction(.minimize) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Hide; the update continues")
                // Faint until the pointer is over the card, so it never disappears entirely
                // (hover tracking in a panel that is not key is not guaranteed).
                .opacity(isHovering ? 1 : 0.35)
            }
        }
    }

    /// Whether the card shows work in progress, which can be hidden while it runs.
    private var isProgressStage: Bool {
        switch state {
        case .downloading, .preparing, .installing: return true
        default: return false
        }
    }

    /// The card's title for the current stage.
    private var title: String {
        switch state {
        case .checking: return "Checking for Updates"
        case .available: return "Update Available"
        case .downloading: return "Downloading Update"
        case .preparing: return "Preparing Update"
        case .ready: return "Ready to Install"
        case .installing: return "Installing Update"
        case .upToDate: return "You're Up to Date"
        case .failed: return "Update Failed"
        case let .whatsNew(title, _, _, _): return title
        case .needsAccessibility: return "Allow Copia to Paste"
        case .accessibilityReady: return "Copia Can Paste Now"
        }
    }

    /// The message, progress and buttons for the current stage.
    @ViewBuilder
    private var content: some View {
        switch state {
        case .checking:
            message("Looking for a newer version of Copia.")
            progressBar(nil)
            buttons {
                Spacer()
                secondaryButton("Cancel") { onAction(.dismiss) }
            }
        case let .available(version, current):
            message("Copia \(version) is available. You have \(current).")
            buttons {
                Spacer()
                secondaryButton("Later") { onAction(.later) }
                primaryButton("Install") { onAction(.install) }
            }
        case let .downloading(version, progress):
            message("Copia \(version) is downloading.")
            progressBar(progress)
            caption(progress.map { "Downloading… \(Int(($0 * 100).rounded()))%" } ?? "Starting download…")
        case let .preparing(version):
            message("Copia \(version) is being prepared.")
            progressBar(nil)
            caption("Checking the update…")
        case let .ready(version):
            message("Copia \(version) is ready. Restart Copia to finish.")
            buttons {
                Spacer()
                secondaryButton("Later") { onAction(.later) }
                primaryButton("Restart Now") { onAction(.restart) }
            }
        case let .installing(version):
            message("Copia \(version) is being installed. Copia will reopen by itself.")
            progressBar(nil)
        case let .upToDate(current):
            message("Copia \(current) is the latest version.")
            buttons {
                Spacer()
                primaryButton("OK") { onAction(.dismiss) }
            }
        case let .needsAccessibility(paneName, hint):
            message("Copia pastes the card you pick into the app you were typing in. For that, macOS needs your permission once: turn on Copia in System Settings › Privacy & Security › \(paneName).")
            message("Until then, cards are only copied to the clipboard. \(hint)")
            buttons {
                Spacer()
                secondaryButton("Later") { onAction(.later) }
                primaryButton("Open System Settings") { onAction(.install) }
            }
        case .accessibilityReady:
            message("Pick a card and press Return: Copia pastes it where you were typing.")
            buttons {
                Spacer()
                primaryButton("OK") { onAction(.dismiss) }
            }
        case let .whatsNew(_, heading, lines, button):
            message(heading)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text("•")
                        Text(line).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.system(size: 13))
            .foregroundStyle(.primary.opacity(0.85))
            buttons {
                Spacer()
                primaryButton(button) { onAction(.dismiss) }
            }
        case let .failed(text):
            message(text)
            buttons {
                Spacer()
                primaryButton("OK") { onAction(.dismiss) }
            }
        }
    }

    /// The main sentence of a stage.
    /// - Parameter text: The sentence.
    /// - Returns: The styled text.
    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The small line under the progress bar.
    /// - Parameter text: The status text.
    /// - Returns: The styled text.
    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .monospacedDigit()
    }

    /// A thin rounded progress bar.
    /// - Parameter progress: 0…1, or `nil` for a moving bar of unknown length.
    /// - Returns: The bar.
    private func progressBar(_ progress: Double?) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                if let progress {
                    Capsule().fill(Color.white.opacity(0.85))
                        .frame(width: max(8, geometry.size.width * min(max(progress, 0), 1)))
                } else {
                    IndeterminateStripe(width: geometry.size.width)
                }
            }
        }
        .frame(height: 6)
        .clipShape(Capsule())
    }

    /// Lays out a row of buttons below the message.
    /// - Parameter content: The buttons and spacers.
    /// - Returns: The row.
    private func buttons<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) { content() }
            .padding(.top, 2)
    }

    /// A quiet button for secondary choices.
    /// - Parameters:
    ///   - title: The label.
    ///   - action: What it does.
    /// - Returns: The button.
    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }

    /// The highlighted button for the main choice.
    /// - Parameters:
    ///   - title: The label.
    ///   - action: What it does.
    /// - Returns: The button.
    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.9)))
                .foregroundStyle(Color.black)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.defaultAction)
    }
}

/// The buttons the user can press on the update card.
enum UpdateCardAction {
    /// Download and install the update.
    case install
    /// Ask again at the next check.
    case later
    /// Restart Copia to finish installing.
    case restart
    /// Close the card (up to date, error, or cancel a check).
    case dismiss
    /// Hide a progress card; the update keeps going.
    case minimize
}

/// The moving segment of a progress bar whose length is not known yet.
private struct IndeterminateStripe: View {
    /// The width of the bar it moves along.
    let width: CGFloat
    /// Whether the stripe has started moving.
    @State private var moving = false

    /// Renders the stripe and starts its back-and-forth motion.
    var body: some View {
        Capsule()
            .fill(Color.white.opacity(0.7))
            .frame(width: width * 0.3)
            .offset(x: moving ? width * 0.7 : 0)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: moving)
            .onAppear { moving = true }
    }
}
