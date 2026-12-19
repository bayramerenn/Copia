import AppKit
import XCTest
@testable import Copia

/// Tests how the panel is kept inside a screen's visible area.
@MainActor
final class PanelPlacementTests: XCTestCase {
    /// A 1440×860 visible area starting above a 40 pt Dock.
    private let visible = NSRect(x: 0, y: 40, width: 1440, height: 860)

    /// A frame already inside the area is left as it is.
    func testFrameInsideIsUnchanged() {
        let frame = NSRect(x: 100, y: 200, width: 600, height: 300)
        XCTAssertEqual(PanelController.clamp(frame, to: visible), frame)
    }

    /// A frame dragged below or past the edges is moved back fully inside.
    func testFrameOutsideIsMovedBackInside() {
        let below = PanelController.clamp(NSRect(x: -50, y: -120, width: 600, height: 300), to: visible)
        XCTAssertEqual(below, NSRect(x: 0, y: 40, width: 600, height: 300))
        let topRight = PanelController.clamp(NSRect(x: 1300, y: 800, width: 600, height: 300), to: visible)
        XCTAssertEqual(topRight, NSRect(x: 840, y: 600, width: 600, height: 300))
    }

    /// A frame larger than the area shrinks to it; one smaller than the minimum grows to it.
    func testSizeIsLimitedByAreaAndMinimum() {
        let huge = PanelController.clamp(NSRect(x: 0, y: 0, width: 3000, height: 2000), to: visible)
        XCTAssertEqual(huge, visible)
        let tiny = PanelController.clamp(NSRect(x: 10, y: 100, width: 50, height: 50), to: visible)
        XCTAssertEqual(tiny.size, PanelController.minimumSize)
    }
}
