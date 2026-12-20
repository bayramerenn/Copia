import AppKit
import Sparkle
import SwiftUI

/// Sparkle's user interface for Copia: instead of Sparkle's standard windows,
/// every stage of an update (found, downloading, preparing, ready, installing)
/// is shown on one compact card in the top-right corner of the screen.
///
/// Sparkle calls these methods on the main thread.
@MainActor
final class UpdateDriver: NSObject, @preconcurrency SPUUserDriver {
    /// The floating window that shows the card.
    private let window = UpdateCardWindow()

    /// The version being offered or installed, shown on the card.
    private var version = ""
    /// The download size Sparkle expects, in bytes; 0 while unknown.
    private var expectedLength: UInt64 = 0
    /// The bytes downloaded so far.
    private var receivedLength: UInt64 = 0

    /// What to do when the user presses a button on the current card.
    private var pendingAction: ((UpdateCardAction) -> Void)?

    /// The running app's version, e.g. "1.1.0".
    private var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// Shows a card and remembers how to answer its buttons.
    /// - Parameters:
    ///   - state: The stage to show.
    ///   - focus: Whether to bring the card back if the user had hidden it.
    ///   - action: What the buttons do; `nil` for cards without buttons.
    private func show(_ state: UpdateCardState, focus: Bool = true,
                      action: ((UpdateCardAction) -> Void)? = nil) {
        pendingAction = action
        window.show(UpdateCard(state: state) { [weak self] pressed in
            self?.handle(pressed)
        }, focus: focus)
    }

    /// Routes a button press: "–" only hides the card, the others go to Sparkle.
    /// - Parameter action: The button the user pressed.
    private func handle(_ action: UpdateCardAction) {
        if action == .minimize {
            window.minimize()
            return
        }
        let reply = pendingAction
        pendingAction = nil
        window.close()
        reply?(action)
    }

    // MARK: SPUUserDriver

    /// Answers Sparkle's request to check automatically: yes, without the system
    /// profile. Not shown, because `SUEnableAutomaticChecks` is set in Info.plist.
    /// - Parameters:
    ///   - request: Sparkle's permission request.
    ///   - reply: Receives the answer.
    func show(_ request: SPUUpdatePermissionRequest,
              reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    /// Shows that a check the user started is running.
    /// - Parameter cancellation: Cancels the check.
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        show(.checking) { _ in cancellation() }
    }

    /// Offers a found update. An update that is already downloaded goes straight
    /// to "Ready to Install".
    /// - Parameters:
    ///   - appcastItem: The new version.
    ///   - state: Whether it is downloaded or installing already.
    ///   - reply: Receives install or dismiss.
    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState,
                         reply: @escaping (SPUUserUpdateChoice) -> Void) {
        version = appcastItem.displayVersionString
        let answer: (UpdateCardAction) -> Void = { action in
            reply(action == .install || action == .restart ? .install : .dismiss)
        }
        switch state.stage {
        case .notDownloaded:
            show(.available(version: version, current: currentVersion), action: answer)
        case .downloaded, .installing:
            show(.ready(version: version), action: answer)
        @unknown default:
            show(.available(version: version, current: currentVersion), action: answer)
        }
    }

    /// Release notes are not shown, so their download is ignored.
    /// - Parameter downloadData: The downloaded notes.
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}

    /// Release notes are not shown, so a failed download is ignored.
    /// - Parameter error: The download error.
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}

    /// Tells the user who checked by hand that Copia is up to date.
    /// - Parameters:
    ///   - error: Sparkle's reason (no newer version, or the OS is too old for it).
    ///   - acknowledgement: Must be called when the user closes the card.
    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        show(.upToDate(current: currentVersion)) { _ in acknowledgement() }
    }

    /// Shows an error while checking, downloading or installing.
    /// - Parameters:
    ///   - error: What went wrong.
    ///   - acknowledgement: Must be called when the user closes the card.
    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        let message = "The update could not be completed. Check your internet connection and try again later."
        NSLog("Copia: update failed: \(error.localizedDescription)")
        show(.failed(message: message)) { _ in acknowledgement() }
    }

    /// Starts showing download progress.
    /// - Parameter cancellation: Cancels the download (not offered on the card).
    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        expectedLength = 0
        receivedLength = 0
        show(.downloading(version: version, progress: nil), focus: false)
    }

    /// Records the download size so progress can be shown as a percentage.
    /// - Parameter expectedContentLength: The size in bytes.
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expectedLength = expectedContentLength
        receivedLength = 0
    }

    /// Advances the progress bar.
    /// - Parameter length: The bytes received since the last call.
    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedLength += length
        let progress = expectedLength > 0 ? Double(receivedLength) / Double(expectedLength) : nil
        show(.downloading(version: version, progress: progress.map { min($0, 1) }), focus: false)
    }

    /// Shows that the download is being unpacked and checked.
    func showDownloadDidStartExtractingUpdate() {
        show(.preparing(version: version), focus: false)
    }

    /// Unpacking progress is short; the moving bar is enough.
    /// - Parameter progress: 0…1.
    func showExtractionReceivedProgress(_ progress: Double) {}

    /// Asks whether to restart now to finish the update.
    /// - Parameter reply: Receives install (restart now) or dismiss (later).
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        show(.ready(version: version)) { action in
            reply(action == .restart || action == .install ? .install : .dismiss)
        }
    }

    /// Shows that the update is being installed; Copia quits and reopens.
    /// - Parameters:
    ///   - applicationTerminated: Whether Copia has quit already.
    ///   - retryTerminatingApplication: Asks Copia to quit again.
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool,
                              retryTerminatingApplication: @escaping () -> Void) {
        show(.installing(version: version))
        if !applicationTerminated { retryTerminatingApplication() }
    }

    /// The new version is running; nothing more to show.
    /// - Parameters:
    ///   - relaunched: Whether Copia was reopened.
    ///   - acknowledgement: Must be called to finish.
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        window.close()
        acknowledgement()
    }

    /// Brings a hidden card back, e.g. when the user chooses "Check for Updates…"
    /// while an update is under way.
    func showUpdateInFocus() {
        window.reveal()
    }

    /// Sparkle finished or cancelled the update; closes the card.
    func dismissUpdateInstallation() {
        pendingAction = nil
        window.close()
    }
}

/// The borderless, non-activating window that holds the update card in the
/// top-right corner of the main screen, under the menu bar.
@MainActor
final class UpdateCardWindow {
    /// The panel, created on first use.
    private lazy var panel: NSPanel = {
        let panel = KeyablePanel(contentRect: .zero,
                                 styleMask: [.nonactivatingPanel, .borderless],
                                 backing: .buffered, defer: true)
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }()

    /// Whether the user hid the card with "–"; progress updates then stay hidden.
    private var isHiddenByUser = false

    /// Shows a card, resized to fit and pinned to the top-right corner.
    /// - Parameters:
    ///   - card: The card to show.
    ///   - focus: Whether to show it even if the user had hidden the card.
    func show(_ card: UpdateCard, focus: Bool) {
        let hosting = NSHostingView(rootView: card)
        let size = hosting.fittingSize
        panel.contentView = hosting
        if focus { isHiddenByUser = false }
        guard !isHiddenByUser, let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let margin: CGFloat = 12
        panel.setFrame(NSRect(x: visible.maxX - size.width - margin,
                              y: visible.maxY - size.height - margin,
                              width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
    }

    /// Hides the card at the user's request ("–"); progress updates stay hidden
    /// until a stage that needs an answer.
    func minimize() {
        isHiddenByUser = true
        panel.orderOut(nil)
    }

    /// Closes the card after the user answered it or the update ended.
    func close() {
        isHiddenByUser = false
        panel.orderOut(nil)
    }

    /// Shows the card again if it has content.
    func reveal() {
        isHiddenByUser = false
        if panel.contentView != nil { panel.orderFrontRegardless() }
    }
}

/// A panel that can take keyboard focus (for the Return-key default button)
/// without activating Copia.
private final class KeyablePanel: NSPanel {
    /// Lets the card's buttons respond to the keyboard.
    override var canBecomeKey: Bool { true }
}
