import XCTest
@testable import FoldRemote

final class LayoutPlanTests: XCTestCase {
    private let macAspect: CGFloat = 16.0 / 10.0

    func testTabletopPosePutsPictureAboveTheFoldAndTrackpadBelow() {
        let container = CGSize(width: 700, height: 760)
        let fold = CGRect(x: 0, y: 370, width: 700, height: 20)
        let plan = LayoutPlan.make(container: container, fold: fold, mode: .auto, remoteAspect: macAspect)
        XCTAssertEqual(plan.screen, CGRect(x: 0, y: 0, width: 700, height: 370))
        XCTAssertEqual(plan.controls, CGRect(x: 0, y: 390, width: 700, height: 370))
    }

    func testNothingIsPlacedOnTheFold() {
        let container = CGSize(width: 700, height: 760)
        let fold = CGRect(x: 0, y: 370, width: 700, height: 20)
        let plan = LayoutPlan.make(container: container, fold: fold, mode: .split, remoteAspect: macAspect)
        XCTAssertFalse(plan.screen.intersects(fold))
        XCTAssertFalse(plan.controls!.intersects(fold))
    }

    func testBookPosePutsPictureLeftAndTrackpadRight() {
        let container = CGSize(width: 760, height: 700)
        let fold = CGRect(x: 370, y: 0, width: 20, height: 700)
        let plan = LayoutPlan.make(container: container, fold: fold, mode: .auto, remoteAspect: macAspect)
        XCTAssertEqual(plan.screen, CGRect(x: 0, y: 0, width: 370, height: 700))
        XCTAssertEqual(plan.controls, CGRect(x: 390, y: 0, width: 370, height: 700))
    }

    func testNormalIPhoneUprightSplitsTopAndBottom() {
        let container = CGSize(width: 400, height: 800)
        let plan = LayoutPlan.make(container: container, fold: nil, mode: .auto, remoteAspect: macAspect)
        XCTAssertEqual(plan.screen.height, 250, accuracy: 0.5)   // 400 / 1.6
        XCTAssertEqual(plan.controls?.minY ?? 0, 250, accuracy: 0.5)
        XCTAssertEqual(plan.controls?.maxY ?? 0, 800, accuracy: 0.5)
    }

    func testNormalIPhoneOnItsSideUsesThePictureAsTrackpad() {
        let container = CGSize(width: 850, height: 390)
        let plan = LayoutPlan.make(container: container, fold: nil, mode: .auto, remoteAspect: macAspect)
        XCTAssertTrue(plan.screenIsTrackpad)
        XCTAssertEqual(plan.screen.size, container)
    }

    func testFullScreenModeAlwaysWins() {
        let container = CGSize(width: 700, height: 760)
        let fold = CGRect(x: 0, y: 370, width: 700, height: 20)
        let plan = LayoutPlan.make(container: container, fold: fold, mode: .screenOnly, remoteAspect: macAspect)
        XCTAssertTrue(plan.screenIsTrackpad)
    }

    func testViewportFitsWholeScreenAtZoomOne() {
        let viewport = Viewport.make(viewSize: CGSize(width: 400, height: 300),
                                     remoteSize: CGSize(width: 1600, height: 1000),
                                     zoom: 1, pointer: .zero)
        XCTAssertEqual(viewport.scale, 0.25, accuracy: 0.0001)
        XCTAssertEqual(viewport.imageFrame, CGRect(x: 0, y: 25, width: 400, height: 250))
    }

    func testZoomedViewportKeepsPointerVisible() {
        let viewSize = CGSize(width: 400, height: 300)
        let pointer = CGPoint(x: 1500, y: 900)
        let viewport = Viewport.make(viewSize: viewSize,
                                     remoteSize: CGSize(width: 1600, height: 1000),
                                     zoom: 4, pointer: pointer)
        let onScreen = viewport.viewPoint(forRemote: pointer)
        XCTAssertTrue(CGRect(origin: .zero, size: viewSize).contains(onScreen))
    }

    func testViewAndRemotePointsRoundTrip() {
        let viewport = Viewport.make(viewSize: CGSize(width: 400, height: 300),
                                     remoteSize: CGSize(width: 1600, height: 1000),
                                     zoom: 2.5, pointer: CGPoint(x: 800, y: 500))
        let remote = CGPoint(x: 812, y: 477)
        let back = viewport.remotePoint(forView: viewport.viewPoint(forRemote: remote))
        XCTAssertEqual(back.x, remote.x, accuracy: 0.001)
        XCTAssertEqual(back.y, remote.y, accuracy: 0.001)
    }
}
