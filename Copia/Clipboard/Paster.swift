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

    /// Pasteboard type that tells other clipboard managers not to record the content.
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    /// How long a locked item stays on the pasteboard before it is cleared.
    private static let lockedClearDelay: TimeInterval = 60
    /// Whether the Accessibility permission dialog was already shown since launch;
    /// it is shown once, not on every paste.
    private var didPromptForAccessibility = false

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
    /// Stops at copy-only if Accessibility permission is not granted, asking for it
    /// at most once per launch.
    /// Does nothing for a locked item without its decrypted content: nothing would
    /// be written, and Cmd+V would paste whatever the pasteboard already holds.
    /// - Parameters:
    ///   - item: The clip to paste.
    ///   - targetApp: The application that should receive the paste.
    ///   - revealed: The decrypted content when `item` is locked; `nil` otherwise.
    func paste(_ item: ClipItem, into targetApp: NSRunningApplication?,
               revealed: RevealedClip? = nil) {
        guard Self.canWrite(item, revealed: revealed) else { return }
        writeToPasteboard(item, revealed: revealed)
        try? repository.touch(id: item.id)

        // With the "To clipboard" target, the item is only copied to the pasteboard; no Cmd+V is synthesized.
        // The same applies when Finder is the target: Finder turns a paste into a
        // "Pasted …" file in the open folder, which is never what the user meant.
        guard Defaults[.pasteTarget] == .activeApp,
              targetApp?.bundleIdentifier != "com.apple.finder" else {
            playPasteSound()
            return
        }

        targetApp?.activate()

        guard AXIsProcessTrusted() else {
            // The item was only copied to the pasteboard. Ask for the permission once
            // per launch; asking on every paste was intrusive, and Settings has a
            // button to grant it later.
            if !didPromptForAccessibility {
                didPromptForAccessibility = true
                let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                AXIsProcessTrustedWithOptions(options)
            }
            return
        }

        // Give the target app a small window to take focus.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            Self.synthesizeCmdV()
            self.playPasteSound()
        }
    }

    /// Whether the item's content is available to write: always for unlocked items,
    /// and for locked ones only with their decrypted content.
    /// - Parameters:
    ///   - item: The clip about to be written.
    ///   - revealed: The decrypted content when `item` is locked; `nil` otherwise.
    /// - Returns: `false` for a locked item that has not been revealed.
    private static func canWrite(_ item: ClipItem, revealed: RevealedClip?) -> Bool {
        !item.isLocked || revealed != nil
    }

    /// Plays a subtle sound on a successful paste when sound effects are enabled.
    private func playPasteSound() {
        guard Defaults[.soundEffects] else { return }
        NSSound(named: "Pop")?.play()
    }

    /// Copies the item to the pasteboard without pasting it and records its usage.
    /// Does nothing for a locked item without its decrypted content.
    /// - Parameters:
    ///   - item: The clip to copy to the pasteboard.
    ///   - revealed: The decrypted content when `item` is locked; `nil` otherwise.
    func copy(_ item: ClipItem, revealed: RevealedClip? = nil) {
        guard Self.canWrite(item, revealed: revealed) else { return }
        writeToPasteboard(item, revealed: revealed)
        try? repository.touch(id: item.id)
    }

    /// Clears the pasteboard and writes the item's content according to its kind, then marks the write as self-originated.
    ///
    /// Locked items are written from their decrypted content, marked as concealed so
    /// other clipboard managers skip them, and (if enabled) cleared again shortly after.
    /// A locked item without decrypted content is never written.
    /// - Parameters:
    ///   - item: The clip whose content is written to the pasteboard.
    ///   - revealed: The decrypted content when `item` is locked; `nil` otherwise.
    private func writeToPasteboard(_ item: ClipItem, revealed: RevealedClip?) {
        if item.isLocked && revealed == nil { return }
        let item = revealed?.item ?? item
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        // When "Always paste as Plain Text" is on, the rich text format is dropped;
        // only the plain text representation is written to the pasteboard.
        let plainTextOnly = Defaults[.alwaysPlainText]

        switch item.kind {
        case .text, .url:
            pasteboard.setString(item.textContent ?? "", forType: .string)

        case .rich:
            if !plainTextOnly, let data = blobData(of: item, revealed: revealed) {
                let ext = revealed?.blobExtension ?? item.blobPath.map { ($0 as NSString).pathExtension }
                let type: NSPasteboard.PasteboardType = ext == "rtf" ? .rtf : .html
                pasteboard.setData(data, forType: type)
            }
            pasteboard.setString(item.textContent ?? "", forType: .string)

        case .image:
            if let data = blobData(of: item, revealed: revealed) {
                pasteboard.setData(data, forType: .png)
            }

        case .file:
            let urls = (item.textContent ?? "")
                .split(separator: "\n")
                .map { URL(fileURLWithPath: String($0)) }
            pasteboard.writeObjects(urls as [NSURL])
        }

        if revealed != nil {
            pasteboard.setData(Data(), forType: Self.concealedType)
        }
        monitor.markOwnChange()
        if revealed != nil && Defaults[.clearLockedPaste] {
            scheduleClear(ifStill: pasteboard.changeCount)
        }
    }

    /// Returns the item's blob bytes: the decrypted data for a revealed locked item,
    /// otherwise the contents of its blob file.
    /// - Parameters:
    ///   - item: The clip whose blob is read.
    ///   - revealed: The decrypted content when the item is locked.
    /// - Returns: The blob bytes, or `nil` if the item has none.
    private func blobData(of item: ClipItem, revealed: RevealedClip?) -> Data? {
        if let revealed { return revealed.blobData }
        guard let path = item.blobPath, let url = BlobStore.absoluteURL(for: path) else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Clears the pasteboard after a delay, unless something else was copied meanwhile.
    /// - Parameter changeCount: The pasteboard change count right after the locked item was written.
    private func scheduleClear(ifStill changeCount: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.lockedClearDelay) { [weak self] in
            let pasteboard = NSPasteboard.general
            guard pasteboard.changeCount == changeCount else { return }
            pasteboard.clearContents()
            self?.monitor.markOwnChange()
        }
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
