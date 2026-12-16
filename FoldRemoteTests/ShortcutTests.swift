import XCTest
@testable import FoldRemote

final class ShortcutTests: XCTestCase {
    func testASlowSwipeCounts() {
        XCTAssertEqual(ThreeFingerSwipe.direction(translation: CGPoint(x: -30, y: 8)), .left)
        XCTAssertEqual(ThreeFingerSwipe.direction(translation: CGPoint(x: 30, y: 8)), .right)
        XCTAssertEqual(ThreeFingerSwipe.direction(translation: CGPoint(x: 5, y: -30)), .up)
        XCTAssertEqual(ThreeFingerSwipe.direction(translation: CGPoint(x: 5, y: 30)), .down)
    }

    func testAShortFlickCountsOnlyWhenTheFingersLeave() {
        let move = CGPoint(x: 0, y: -14), speed = CGPoint(x: 0, y: -600)
        XCTAssertNil(ThreeFingerSwipe.direction(translation: move, velocity: speed))
        XCTAssertEqual(ThreeFingerSwipe.direction(translation: move, velocity: speed, ended: true), .up)
    }

    func testRestingFingersDoNothing() {
        XCTAssertNil(ThreeFingerSwipe.direction(translation: CGPoint(x: 6, y: 5), velocity: CGPoint(x: 900, y: 0), ended: true))
        XCTAssertNil(ThreeFingerSwipe.direction(translation: CGPoint(x: 20, y: 5), velocity: .zero, ended: true))
    }

    /// Language and Spotlight must never send the same keys.
    func testLanguageAndSpotlightUseDifferentKeys() {
        for shortcut in LanguageShortcut.allCases {
            XCTAssertNotEqual(shortcut.modifier, shortcut.spotlightModifier)
        }
        XCTAssertEqual(LanguageShortcut.commandSpace.modifier, .command)
    }

    func testTapArmsThenLocksThenTurnsOff() {
        var keys = ModifierState()
        keys.press(.command); keys.release(.command)
        XCTAssertEqual(keys.armed, [.command])
        keys.press(.command); keys.release(.command)
        XCTAssertEqual(keys.locked, [.command])
        XCTAssertTrue(keys.armed.isEmpty)
        keys.press(.command); keys.release(.command)
        XCTAssertEqual(keys, ModifierState())
    }

    func testTappedModifierServesOneKey() {
        var keys = ModifierState()
        keys.press(.command); keys.release(.command)
        XCTAssertEqual(keys.useForKey(), [.command])
        XCTAssertEqual(keys.useForKey(), [])
    }

    func testHeldModifierServesEveryKeyUntilTheFingerLeaves() {
        var keys = ModifierState()
        keys.press(.command)
        XCTAssertEqual(keys.useForKey(), [.command])
        XCTAssertEqual(keys.useForKey(), [.command])
        keys.release(.command)
        XCTAssertEqual(keys.useForKey(), [])
        XCTAssertEqual(keys, ModifierState())
    }

    func testTwoModifiersTogether() {
        var keys = ModifierState()
        keys.press(.command); keys.press(.shift)
        XCTAssertEqual(Set(keys.useForKey()), [.command, .shift])
        keys.release(.shift)
        XCTAssertEqual(keys.useForKey(), [.command])
        keys.release(.command)
        XCTAssertEqual(keys, ModifierState())
    }

    func testFourFingersWalkThroughTheApps() {
        XCTAssertEqual(AppSwitchDrag.position(travel: 2), 0)
        XCTAssertEqual(AppSwitchDrag.position(travel: 12), 1)
        XCTAssertEqual(AppSwitchDrag.position(travel: 60), 2)
        XCTAssertEqual(AppSwitchDrag.position(travel: 100), 3)
        XCTAssertEqual(AppSwitchDrag.position(travel: -12), -1)
        XCTAssertEqual(AppSwitchDrag.position(travel: -60), -2)
    }
}
