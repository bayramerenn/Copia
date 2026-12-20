---
purpose: Explains how the floating panel opens, how it is driven from the keyboard and how the selected item is pasted into the previous app.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-21
---

# Panel and pasting

The panel is a full-width window that opens at the bottom of the screen, with cards scrolling horizontally (a Paste.app-style drawer). The hard part is this: the panel must receive the keyboard but must not steal focus from the app the user is working in. Otherwise the paste goes to the wrong place.

## Parts

- `Copia/UI/ClipboardPanel.swift`: `ClipboardPanel` (NSPanel subclass, catches keys) and `PanelController` (toggle, position, paste flow).
- `Copia/UI/PanelViewModel.swift`: list, selection, search, filters, boards, lock state.
- `Copia/UI/PanelView.swift`, `Copia/UI/ClipCardView.swift`: SwiftUI view and cards.
- `Copia/Clipboard/Paster.swift`: writing to the clipboard and generating Cmd+V.

## Non-activating panel

The panel is built with the `.nonactivatingPanel` style: it can be the key window (receives the keyboard) but does not bring the Copia app to the front. When opening, the frontmost app is stored as `previousApp`. When pasting, the panel is hidden and focus is given back with `previousApp.activate()`. Rationale: [[non-activating-panel]].

- The panel appears on all desktops and above full-screen apps. Until the user moves or resizes it, it opens full width along the bottom edge of the screen with the cursor, 328 pt tall (the owner's chosen size, 2026-12-20). Once moved or resized, it opens where the user left it; after a drag or resize it is pulled back inside the screen (down to the bottom and side edges, so it may cover the Dock, and up to the menu bar). Settings › General › Reset Panel Position returns to the default. The minimum size is 380×260.
- Clicking outside the panel (on another app) closes it. It does not close while the editor is open or while Touch ID is being asked.
- If "Touch ID to open" is on, the target app is saved **before** Touch ID is asked, because the prompt can change the frontmost app.

## Pasting (Paster)

1. The item is written to the clipboard according to its type, then `markOwnChange()` (see [[clipboard-capture]]).
2. The item's "last used" time is updated.
3. The target app is brought to the front, 0.15 s is waited, and Cmd+V is pressed with CGEvent.

Generating Cmd+V needs the **Accessibility permission** (renamed by Apple: "Device Control and Data Access" in macOS 27.0–27.2, "System & App Protection Override" from 27.3, which also lets the user allow only chosen apps). Without it the item is only copied to the clipboard. Since 2026-12-21 Copia says so plainly (`Copia/Support/AccessibilityGuide.swift`): a card in the top-right corner at launch and after a paste that could only copy, an orange banner in the panel, a button in Settings, and step 2 of the first-launch welcome window; each opens the right System Settings pane and notices the grant without a restart. The owner's report that triggered this: Copia was listed and switched on but could not paste, because the entry belonged to an older, differently signed build; removing it with – and adding it again fixed it, and the card says so. Cmd+V is also not sent with the "To clipboard" setting or when the target is Finder (Finder turns pasting into file creation).

Locked items are written with the decrypted content and the "concealed" marker, and the clipboard is cleared after 60 s if wanted. For a concealed locked item the first Return/click only shows the content with Touch ID and does not paste; the user must see what they are going to paste first. Details: [[locked-items]].

## Keyboard

Because SwiftUI swallows some keys, keys are caught in `ClipboardPanel.sendEvent` before they reach SwiftUI (arrows/Tab navigation, Return paste, Esc, ⌘ shortcuts). Every other key flows to the search field; so starting to type in the panel searches directly.

- **Rule:** While a popover, a rename or the editor is open, keys pass through untouched (`isModalOpen` / `editingItem`). When adding a new popover or confirmation window, do not forget to set `isModalOpen`; otherwise the keys go to the panel.
- ⌫ first deletes the search text, and if that is empty the last filter token; it **does not delete a card**. Only ⌘⌫ deletes a card. Why: a ⌫ pressed by mistake on an empty search used to delete a card without confirmation, and the risk grew once boards started holding lasting information (2026-12-18).
- "Clear History…" in the panel asks for confirmation first and deletes only cards that are not pinned and not assigned to a board.
- Esc: first clears the search and filters, closes the panel if they are empty.

## Mouse wheel

The card list and the board strip scroll only sideways. The vertical movement of the mouse wheel is caught in `ClipboardPanel.sendEvent` and the horizontally scrolling area under the cursor is scrolled directly by that amount (2026-12-19).

- Trackpad and Magic Mouse scrolls always carry a gesture phase and pass through untouched; a vertical scroll with no phase counts as a mouse wheel. The "precise" flag is not checked, because smooth-scrolling drivers such as Logitech Options+ also send precise events (the owner's mouse gives ~103 points per click).
- Why we do not modify the event itself: copying the vertical event to the horizontal axis worked on a plain wheel but macOS ignored Logitech's precise events; when the owner tested it, nothing scrolled.

## Search tokens and cards

- The tokens in the search bar (`Copia/UI/SearchToken.swift`) are kind, app and board filters. Within the same category they combine with OR, across categories and with text with AND. The filter menu lists only the kinds and apps that actually exist in the database.
- Search and filters reset on every open. The list loads in pages of 50: when 10 cards from the end (by scrolling or arrow key) the next page is added; search and board views work this way too (`PanelViewModel.loadMoreIfNeeded`). Until 2026-12-19 the list was cut off at 50 and old cards could only be reached by search.
- The counter at the right of the top strip shows the real total of the current view (including pages not yet loaded): "items" in history, "results" when there is a search or filter.
- A card's header color comes from its kind (`Copia/UI/KindStyle.swift`). A card can be dragged into another app; a locked card is not dragged out, it can only be dropped on a board inside the panel ([[boards]]).
- Cards can be given a title by hand; an empty title removes the title.

## Editor

Text, rich text and URL cards can be edited (except locked ones). The editor opens in a separate window in `Copia/UI/EditItemSheet.swift` (bold/italic/underline/strikethrough, character-word-line counter). If formatting is added, the item is saved as rich text. Note: this window brings Copia to the front (`NSApp.activate`); it is the one deliberate exception to the panel's "do not steal focus" rule.

**Related pages:** [[architecture]] · [[clipboard-capture]] · [[settings-and-shortcuts]] · [[boards]] · [[locked-items]] · [[storage-and-search]] · [[non-activating-panel]] · [[sandbox-disabled]]
