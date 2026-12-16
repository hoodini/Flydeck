import XCTest
@testable import FoldRemote

final class PointerEngineTests: XCTestCase {
    func testPointerStartsInTheMiddle() {
        var engine = PointerEngine()
        engine.setBounds(CGSize(width: 1000, height: 600))
        XCTAssertEqual(engine.position, CGPoint(x: 500, y: 300))
    }

    func testPointerNeverLeavesTheScreen() {
        var engine = PointerEngine()
        engine.setBounds(CGSize(width: 1000, height: 600))
        engine.move(dx: -100_000, dy: -100_000)
        XCTAssertEqual(engine.position, .zero)
        engine.move(dx: 100_000, dy: 100_000)
        XCTAssertEqual(engine.position, CGPoint(x: 999, y: 599))
        XCTAssertEqual(engine.wireX, 999)
        XCTAssertEqual(engine.wireY, 599)
    }

    func testFastMovementTravelsFurtherPerPoint() {
        var slow = PointerEngine()
        slow.setBounds(CGSize(width: 4000, height: 4000))
        var fast = slow
        // Same total finger travel (20 points): ten small steps versus one quick flick.
        for _ in 0..<10 { slow.move(dx: 2, dy: 0) }
        fast.move(dx: 20, dy: 0)
        XCTAssertGreaterThan(fast.position.x, slow.position.x)
    }

    func testNaturalScrollFingersUpScrollsDown() {
        var engine = PointerEngine()
        let steps = engine.scroll(dx: 0, dy: -28, natural: true)
        XCTAssertEqual(steps, [PointerEngine.WheelSteps(direction: .down, count: 2)])
    }

    func testReversedScrollFingersUpScrollsUp() {
        var engine = PointerEngine()
        let steps = engine.scroll(dx: 0, dy: -28, natural: false)
        XCTAssertEqual(steps, [PointerEngine.WheelSteps(direction: .up, count: 2)])
    }

    func testSmallScrollsAddUpInsteadOfBeingLost() {
        var engine = PointerEngine()
        XCTAssertTrue(engine.scroll(dx: 0, dy: 6, natural: true).isEmpty)
        XCTAssertTrue(engine.scroll(dx: 0, dy: 6, natural: true).isEmpty)
        let steps = engine.scroll(dx: 0, dy: 6, natural: true)
        XCTAssertEqual(steps, [PointerEngine.WheelSteps(direction: .up, count: 1)])
    }

    func testHorizontalScroll() {
        var engine = PointerEngine()
        let steps = engine.scroll(dx: 30, dy: 0, natural: true)
        XCTAssertEqual(steps, [PointerEngine.WheelSteps(direction: .left, count: 2)])
    }
}
