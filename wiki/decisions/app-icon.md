---
purpose: Records why Copia's app icon is a "C" made of metal cards on a black background.
type: decision
status: active
date: 2026-12-20
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-20
---
# App icon

**Decision:** The icon shows brushed metal cards arranged along an arc to form a "C" on a dark graphite background. One of the cards has a small orange light. The owner generated the image with Gemini; Claude cut out the gray background, placed the icon on Apple's grid (an 824-pixel body on a 1024 canvas) and produced all the sizes. Files: `Copia/Assets.xcassets/AppIcon.appiconset/`.

**Why:**
- The cards stand for the clipboard history, the "C" for the name Copia. It still reads as a "C" at a small size (32 pixels).
- Black and metal give the feel of a simple, privacy-focused tool and stand out among the colorful icons in the Dock.

**Rejected options:**
- Purple or pastel gradient icons: the owner didn't want them because AI output always looks like that.
- A translucent stack of frosted-glass cards: too ordinary, falls apart at a small size.
- The five color directions Claude drew (Graphite, Cobalt, Cream, Emerald, Signal): the owner picked the metal version from Gemini.

**Menu bar icon (2026-12-20):** A one-color silhouette extracted from the logo's cards; it ships as a template image named `MenuBarIcon`, and macOS tints it itself for light and dark menu bars. The colored logo was not used because it turns into a black square at 18 pixels and menu bar icons are single-color. If the image is not found, the old system icon (`doc.on.clipboard`) appears.

**Related pages:** [[product]], [[menu-bar-agent]], [[open-source-copia]]
