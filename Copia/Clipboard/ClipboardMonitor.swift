import AppKit
import Foundation

/// Captures new copies by polling `NSPasteboard.general.changeCount` at short intervals,
/// since macOS provides no clipboard-change notification.
@MainActor
final class ClipboardMonitor: NSObject {
    /// Reads pasteboard contents into `ClipItem` values.
    private let reader: PasteboardReader
    /// Persists captured clips.
    private let repository: ClipRepository
    /// The repeating timer that drives polling; nil when stopped.
    private var timer: Timer?
    /// The last observed pasteboard change count, used to detect changes.
    private var lastChangeCount: Int

    /// Marks the app's own pasteboard write as already seen so it is not re-captured,
    /// while still catching the next genuine copy.
    func markOwnChange() {
        lastChangeCount = NSPasteboard.general.changeCount
    }

    /// Reads the current pasteboard state immediately, catching fresh copies that fall
    /// within the 0.4s polling gap (called just before the panel opens).
    func checkNow() {
        tick()
    }

    /// Callback invoked whenever a new item is stored, so the UI can refresh.
    var onNewItem: (() -> Void)?

    /// Creates a monitor with the given reader and repository, seeding the change count from the current pasteboard.
    /// - Parameters:
    ///   - reader: Reader that converts pasteboard contents into clip items.
    ///   - repository: Store where captured clips are inserted.
    init(reader: PasteboardReader, repository: ClipRepository) {
        self.reader = reader
        self.repository = repository
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    /// Starts polling the pasteboard every 0.4 seconds; a no-op if already running.
    func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.4,
                          target: self,
                          selector: #selector(tick),
                          userInfo: nil,
                          repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Stops polling and tears down the timer.
    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Polling step: if the change count advanced, reads the new pasteboard item and inserts it.
    @objc private func tick() {
        let pasteboard = NSPasteboard.general
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count

        let sourceApp = NSWorkspace.shared.frontmostApplication
        guard let item = reader.read(from: pasteboard, sourceApp: sourceApp) else { return }

        do {
            try repository.insert(item)
            onNewItem?()
        } catch {
            NSLog("Copia: failed to save pasteboard item: \(error)")
        }
    }
}
