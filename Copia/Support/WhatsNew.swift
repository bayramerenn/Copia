import AppKit
import Defaults

/// Shows, once after Copia was updated, what is new in the running version.
///
/// The notes ship inside the app (`Resources/WhatsNew.json`, keyed by version,
/// in English and Turkish), so showing them needs no network. Every release must
/// have them; `scripts/release.sh` refuses to publish a version without both.
@MainActor
enum WhatsNew {
    /// The window that shows the card; kept alive while it is on screen.
    private static var window: UpdateCardWindow?

    /// The notes for one version in both languages, as stored in `WhatsNew.json`.
    private struct Notes: Decodable {
        /// The English lines.
        let en: [String]
        /// The Turkish lines.
        let tr: [String]
    }

    /// Shows the "what's new" card if Copia was updated since it last ran, and
    /// records the running version.
    ///
    /// Must run before Sparkle starts, because a fresh install is recognised by
    /// Sparkle never having run (`SUHasLaunchedBefore`): then nothing is shown.
    /// Installs from before this feature have no recorded version but have run
    /// Sparkle, so they count as updated.
    static func showIfUpdated() {
        guard let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        else { return }
        let previous = Defaults[.lastLaunchedVersion]
        Defaults[.lastLaunchedVersion] = current
        let isFreshInstall = previous == nil
            && !UserDefaults.standard.bool(forKey: "SUHasLaunchedBefore")
        guard !isFreshInstall, previous != current, let lines = lines(for: current) else { return }

        let turkish = prefersTurkish
        let card = UpdateCard(state: .whatsNew(
            title: turkish ? "Copia \(current) yüklendi" : "Copia \(current) Installed",
            heading: turkish ? "Yenilikler:" : "What's new:",
            lines: lines,
            button: turkish ? "Tamam" : "OK"
        )) { _ in
            window?.close()
            window = nil
        }
        let window = UpdateCardWindow()
        self.window = window
        window.show(card, focus: true)
    }

    /// The notes for a version in the user's language.
    /// - Parameter version: A version such as "1.2.0".
    /// - Returns: The lines, or `nil` if the app has no notes for that version.
    static func lines(for version: String) -> [String]? {
        guard let url = Bundle.main.url(forResource: "WhatsNew", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONDecoder().decode([String: Notes].self, from: data),
              let notes = all[version]
        else { return nil }
        let lines = prefersTurkish ? notes.tr : notes.en
        return lines.isEmpty ? nil : lines
    }

    /// Whether the user's first preferred language is Turkish.
    private static var prefersTurkish: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("tr") ?? false
    }
}
