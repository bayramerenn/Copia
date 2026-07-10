import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Defaults

/// Writes a selected item to the pasteboard, returns focus to the previous app, and
/// synthesizes Cmd+V. Falls back to copy-only when Accessibility permission is missing.
@MainActor
final class Paster {
    /// Monitor notified of the app's own pasteboard writes so they are not re-captured.
    private let monitor: ClipboardMonitor
    /// Repository used to update an item's last-used timestamp when pasted.
    private let repository: ClipRepository

    /// Creates a paster wired to the given monitor and repository.
    /// - Parameters:
    ///   - monitor: Clipboard monitor to inform of self-writes.
    ///   - repository: Store used to record item usage.
    init(monitor: ClipboardMonitor, repository: ClipRepository) {
        self.monitor = monitor
        self.repository = repository
    }

    /// Writes the item to the pasteboard, brings `targetApp` to the front, and sends Cmd+V.
    ///
    /// Prompts for Accessibility permission and stops at copy-only if it is not granted.
    /// - Parameters:
    ///   - item: The clip to paste.
    ///   - targetApp: The application that should receive the paste.
    func paste(_ item: ClipItem, into targetApp: NSRunningApplication?) {
        writeToPasteboard(item)
        try? repository.touch(id: item.id)

        // With the "To clipboard" target, the item is only copied to the pasteboard; no Cmd+V is synthesized.
        guard Defaults[.pasteTarget] == .activeApp else {
            playPasteSound()
            return
        }

        targetApp?.activate()

        guard AXIsProcessTrusted() else {
            // Trigger the permission dialog; this time the item was only copied to the pasteboard.
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
            return
        }

        // Give the target app a small window to take focus.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            Self.synthesizeCmdV()
            self.playPasteSound()
        }
    }

    /// Plays a subtle sound on a successful paste when sound effects are enabled.
    private func playPasteSound() {
        guard Defaults[.soundEffects] else { return }
        NSSound(named: "Pop")?.play()
    }

    /// Copies the item to the pasteboard without pasting it and records its usage.
    /// - Parameter item: The clip to copy to the pasteboard.
    func copy(_ item: ClipItem) {
        writeToPasteboard(item)
        try? repository.touch(id: item.id)
    }

    /// Clears the pasteboard and writes the item's content according to its kind, then marks the write as self-originated.
    /// - Parameter item: The clip whose content is written to the pasteboard.
    private func writeToPasteboard(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        // When "Always paste as Plain Text" is on, the rich text format is dropped;
        // only the plain text representation is written to the pasteboard.
        let plainTextOnly = Defaults[.alwaysPlainText]

        switch item.kind {
        case .text, .url:
            pasteboard.setString(item.textContent ?? "", forType: .string)

        case .rich:
            if !plainTextOnly,
               let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path),
               let data = try? Data(contentsOf: url) {
                let type: NSPasteboard.PasteboardType = path.hasSuffix(".rtf") ? .rtf : .html
                pasteboard.setData(data, forType: type)
            }
            pasteboard.setString(item.textContent ?? "", forType: .string)

        case .image:
            if let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path),
               let data = try? Data(contentsOf: url) {
                pasteboard.setData(data, forType: .png)
            }

        case .file:
            let urls = (item.textContent ?? "")
                .split(separator: "\n")
                .map { URL(fileURLWithPath: String($0)) }
            pasteboard.writeObjects(urls as [NSURL])
        }

        monitor.markOwnChange()
    }

    /// Synthesizes a Cmd+V key press using CGEvent.
    private static func synthesizeCmdV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey = CGKeyCode(kVK_ANSI_V)

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false)
        keyUp?.flags = .maskCommand

        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
