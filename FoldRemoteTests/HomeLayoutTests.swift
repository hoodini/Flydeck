import XCTest
@testable import FoldRemote

final class HomeLayoutTests: XCTestCase {
    func testPanesStayOffTheFold() throws {
        let laptop = CGRect(x: 0, y: 400, width: 669, height: 40)
        let book = CGRect(x: 455.5, y: 0, width: 40, height: 580)
        for (size, fold) in [(CGSize(width: 669, height: 860), laptop), (CGSize(width: 951, height: 580), book)] {
            let layout = HomeLayout.make(container: size, fold: fold)
            let nearby = try XCTUnwrap(layout.nearby)
            for pane in [layout.macs, nearby] {
                XCTAssertFalse(pane.intersects(fold))
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(pane))
                XCTAssertGreaterThan(pane.width, 300)
                XCTAssertGreaterThan(pane.height, 300)
            }
        }
    }

    func testOnePaneUprightTwoOnTheSide() {
        for size in [CGSize(width: 382, height: 600), CGSize(width: 402, height: 720),
                     CGSize(width: 669, height: 860), CGSize(width: 820, height: 1080)] {
            XCTAssertNil(HomeLayout.make(container: size).nearby, "\(size)")
        }
        for size in [CGSize(width: 594, height: 432), CGSize(width: 750, height: 330),
                     CGSize(width: 951, height: 580), CGSize(width: 1180, height: 730)] {
            XCTAssertNotNil(HomeLayout.make(container: size).nearby, "\(size)")
        }
    }

    /// A picture above its text must fit under the title without scrolling.
    func testFirstCardFitsTheHeight() {
        // Measured in the simulator: 372 points above the fold, under the toolbar.
        let laptopFold = CGRect(x: 0, y: 372, width: 669, height: 40)
        let layouts = [
            HomeLayout.make(container: CGSize(width: 382, height: 600)),
            HomeLayout.make(container: CGSize(width: 594, height: 432)),
            HomeLayout.make(container: CGSize(width: 750, height: 330)),
            HomeLayout.make(container: CGSize(width: 951, height: 580)),
            HomeLayout.make(container: CGSize(width: 669, height: 860)),
            HomeLayout.make(container: CGSize(width: 669, height: 860), fold: laptopFold)
        ]
        for layout in layouts {
            for count in [1, 3] {
                let isWide = layout.usesWideCards(macCount: count)
                let width = layout.macs.width - 32
                let columns = count == 1 ? 1 : max(1, ((width + 16) / ((isWide ? 370 : 290) + 16)).rounded(.down))
                let cardWidth = (width - (columns - 1) * 16) / columns
                if layout.isStacked && count > 1 { XCTAssertEqual(columns, 2) }
                let card = isWide ? 224 : (cardWidth - 24) / 1.6 + 92
                XCTAssertLessThanOrEqual(56 + card, layout.macs.height, "\(layout), \(count) Macs")
            }
        }
    }
}
