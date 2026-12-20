import AppKit
import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI

/// The first-launch welcome window: how to open Copia, the permission it needs
/// to paste (with a live status), and whether to open at login.
@MainActor
enum WelcomeWindow {
    /// The open window, if any.
    private static var window: NSWindow?

    /// Shows the welcome window on the first launch of a fresh install and
    /// records that the first-launch questions were asked.
    /// - Returns: `true` if the window was shown.
    @discardableResult
    static func showOnFirstLaunch() -> Bool {
        guard !Defaults[.didAskOpenAtLogin] else { return false }
        Defaults[.didAskOpenAtLogin] = true
        show()
        return true
    }

    /// Shows the welcome window (also from the status menu's "Welcome…").
    static func show() {
        if let window {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentRect: .zero,
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(white: 0.15, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        let hosting = NSHostingView(rootView: WelcomeView { close() })
        window.contentView = hosting
        window.setContentSize(hosting.fittingSize)
        window.center()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// Closes the window.
    private static func close() {
        window?.close()
        window = nil
    }
}

/// The welcome window's content.
struct WelcomeView: View {
    /// Called when the user presses "Get Started".
    let onDone: () -> Void

    /// Whether Copia may paste (Accessibility permission); refreshed every second.
    @State private var granted = AccessibilityGuide.isGranted
    /// The "Open at login" switch.
    @Default(.openAtLogin) private var openAtLogin
    /// Ticks once a second to refresh the permission status.
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Renders the window.
    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
            VStack(spacing: 6) {
                Text("Welcome to Copia").font(.system(size: 22, weight: .bold))
                Text("Everything you copy, one shortcut away.")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 10) {
                WelcomeStep(number: 1, done: false, title: "Open Copia anywhere",
                            detail: "Press the shortcut, pick a card with the arrow keys and press Return.") {
                    HStack(spacing: 4) {
                        ForEach(Array(shortcutKeys.enumerated()), id: \.offset) { _, key in
                            Keycap(label: key)
                        }
                    }
                }
                WelcomeStep(number: 2, done: granted, title: "Let Copia paste for you",
                            detail: granted
                                ? "Allowed. Copia pastes the card you pick into the app you were typing in."
                                : "macOS asks once. Turn on Copia in Privacy & Security › \(AccessibilityGuide.settingsPaneName). Without it, cards are only copied.") {
                    if granted {
                        Text("Allowed")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.green)
                    } else {
                        Button("Allow…") { AccessibilityGuide.openSettings() }
                            .buttonStyle(WelcomePillStyle(primary: true))
                    }
                }
                WelcomeStep(number: 3, done: false, title: "Open at login",
                            detail: "Start Copia with your Mac so your history is always there.") {
                    Toggle("", isOn: $openAtLogin)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .onChange(of: openAtLogin) { _, enabled in
                            LoginItemManager.setEnabled(enabled)
                        }
                }
            }
            HStack(alignment: .center) {
                Text(granted ? "You can change these later in Settings."
                             : AccessibilityGuide.troubleshootingHint)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 16)
                Button("Get Started", action: onDone)
                    .buttonStyle(WelcomePillStyle(primary: true))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 36)
        .padding(.bottom, 28)
        .frame(width: 520)
        .onReceive(tick) { _ in
            let now = AccessibilityGuide.isGranted
            if now != granted {
                granted = now
                if now { NotificationCenter.default.post(name: .accessibilityPermissionGranted, object: nil) }
            }
        }
    }

    /// The panel shortcut split into keys for the keycaps, e.g. ["⌘", "⇧", "V"].
    private var shortcutKeys: [String] {
        let text = KeyboardShortcuts.getShortcut(for: .togglePanel)?.description ?? "⌘⇧V"
        return text.map { String($0) }
    }
}

/// One numbered step of the welcome window, with a control on the right.
private struct WelcomeStep<Trailing: View>: View {
    /// The step number shown until the step is done.
    let number: Int
    /// Whether the step is done (shows a green check).
    let done: Bool
    /// The step's title.
    let title: String
    /// The explanation under the title.
    let detail: String
    /// The control on the right (keys, button, switch).
    @ViewBuilder let trailing: Trailing

    /// Renders the step.
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(done ? Color.green : Color.white.opacity(0.10))
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.black)
                } else {
                    Text("\(number)").font(.system(size: 12, weight: .semibold))
                }
            }
            .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)))
    }
}

/// A keyboard key drawn as a rounded cap.
private struct Keycap: View {
    /// The key's symbol, e.g. "⌘".
    let label: String

    /// Renders the key.
    var body: some View {
        Text(label)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .frame(minWidth: 26, minHeight: 26)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.15)))
    }
}

/// The capsule button style used in the welcome window.
private struct WelcomePillStyle: ButtonStyle {
    /// Whether this is the highlighted main button.
    let primary: Bool

    /// Draws the button.
    /// - Parameter configuration: The button's label and pressed state.
    /// - Returns: The styled button.
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: primary ? .semibold : .medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(primary ? Color.white.opacity(configuration.isPressed ? 0.7 : 0.9)
                                               : Color.white.opacity(0.08)))
            .foregroundStyle(primary ? Color.black : Color.primary)
    }
}
