import XCTest
import RoyalVNCKit
@testable import FoldRemote

final class KeysymTests: XCTestCase {
    func testAsciiUsesItsOwnCode() {
        XCTAssertEqual(Keysym.rawValue(for: "a"), 0x61)
        XCTAssertEqual(Keysym.rawValue(for: "A"), 0x41)
        XCTAssertEqual(Keysym.rawValue(for: "~"), 0x7E)
    }

    func testLatin1UsesItsOwnCode() {
        XCTAssertEqual(Keysym.rawValue(for: "é"), 0xE9)
    }

    func testHebrewUsesTheUnicodeRange() {
        // Alef is U+05D0. X11 rule: 0x01000000 + code point.
        XCTAssertEqual(Keysym.rawValue(for: "א"), 0x0100_05D0)
    }

    func testNewlineBecomesReturnAndTabBecomesTab() {
        let codes = Keysym.codes(for: "a\n\tb")
        XCTAssertEqual(codes.map(\.rawValue),
                       [0x61, VNCKeyCode.return.rawValue, VNCKeyCode.tab.rawValue, 0x62])
    }

    func testEveryMacActionHasAKey() {
        for action in MacAction.allCases {
            XCTAssertNotEqual(action.chord.key.rawValue, 0, action.rawValue)
        }
    }
}
