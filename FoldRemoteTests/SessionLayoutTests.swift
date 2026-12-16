import XCTest
@testable import FoldRemote

/// The promises of the session screen, checked for every pose and several devices.
final class SessionLayoutTests: XCTestCase {
    private struct Pose {
        var name: String
        var size: CGSize
        var fold: CGRect?
        var leading: CGFloat = 0
        var trailing: CGFloat = 0
        var camera: CGRect?

        var rail: CGRect? {
            SessionLayout.rail(container: size, leading: leading, trailing: trailing, camera: camera)
        }
    }

    // Sizes inside the safe area, in points. The Duo cameras were measured in the simulator.
    private let poses: [Pose] = [
        Pose(name: "Duo closed, upright", size: CGSize(width: 382, height: 644), trailing: 84,
             camera: CGRect(x: 400, y: 29, width: 37, height: 37)),
        Pose(name: "Duo closed, on its side", size: CGSize(width: 594, height: 432), trailing: 84,
             camera: CGRect(x: 612, y: 400, width: 37, height: 37)),
        Pose(name: "Duo closed, camera on the left", size: CGSize(width: 594, height: 432), leading: 84,
             camera: CGRect(x: -55, y: 29, width: 37, height: 37)),
        Pose(name: "Duo laptop", size: CGSize(width: 669, height: 917),
             fold: CGRect(x: 0, y: 455.5, width: 669, height: 40)),
        Pose(name: "Duo book", size: CGSize(width: 951, height: 635),
             fold: CGRect(x: 455.5, y: 0, width: 40, height: 635)),
        Pose(name: "Duo open, upright", size: CGSize(width: 669, height: 917)),
        Pose(name: "Duo open, on its side", size: CGSize(width: 951, height: 635)),
        Pose(name: "iPhone upright", size: CGSize(width: 402, height: 778)),
        Pose(name: "iPhone on its side", size: CGSize(width: 750, height: 382), leading: 62, trailing: 62),
        Pose(name: "Small iPhone upright", size: CGSize(width: 375, height: 647)),
        Pose(name: "Small iPhone on its side", size: CGSize(width: 667, height: 375)),
        Pose(name: "iPad upright", size: CGSize(width: 820, height: 1136)),
        Pose(name: "iPad on its side", size: CGSize(width: 1180, height: 776))
    ]

    private func forEveryCase(_ check: (Pose, SessionLayout, String) -> Void) {
        for pose in poses {
            for mode in LayoutMode.allCases {
                for wantsKeyboard in [true, false] {
                    for covered in [CGFloat(0), pose.size.height * 0.45] {
                        for aspect in [CGFloat(1.6), 16.0 / 9.0, 21.0 / 9.0, 4.0 / 3.0] {
                            let layout = SessionLayout.make(container: pose.size, fold: pose.fold, rail: pose.rail,
                                                            mode: mode, remoteAspect: aspect,
                                                            wantsKeyboard: wantsKeyboard, coveredHeight: covered)
                            check(pose, layout, "\(pose.name), \(mode), keyboard \(wantsKeyboard), covered \(covered), aspect \(aspect)")
                        }
                    }
                }
            }
        }
    }

    private func parts(_ layout: SessionLayout) -> [(String, CGRect)] {
        var result = [("picture", layout.picture), ("keys", layout.keys.frame), ("tools", layout.tools.frame)]
        if let trackpad = layout.trackpad { result.append(("trackpad", trackpad)) }
        if let keyboard = layout.keyboard { result.append(("keyboard", keyboard)) }
        return result
    }

    func testPartsNeverOverlap() {
        forEveryCase { _, layout, name in
            let all = parts(layout)
            for i in all.indices {
                for j in all.indices where j > i {
                    let shared = all[i].1.intersection(all[j].1)
                    XCTAssertTrue(shared.isNull || shared.width < 0.5 || shared.height < 0.5,
                                  "\(all[i].0) covers \(all[j].0): \(name)")
                }
            }
        }
    }

    func testPartsStayOnScreen() {
        forEveryCase { pose, layout, name in
            let bounds = CGRect(x: -pose.leading, y: 0,
                                width: pose.size.width + pose.leading + pose.trailing,
                                height: pose.size.height).insetBy(dx: -0.5, dy: -0.5)
            for (part, frame) in parts(layout) {
                XCTAssertTrue(bounds.contains(frame), "\(part) \(frame) leaves the screen: \(name)")
                XCTAssertGreaterThan(frame.width, 0, "\(part): \(name)")
                XCTAssertGreaterThan(frame.height, 0, "\(part): \(name)")
            }
        }
    }

    func testNothingTouchableIsOnTheFold() {
        for pose in poses {
            guard let fold = pose.fold else { continue }
            for wantsKeyboard in [true, false] {
                let layout = SessionLayout.make(container: pose.size, fold: fold, rail: nil, mode: .auto,
                                                remoteAspect: 1.6, wantsKeyboard: wantsKeyboard)
                for (part, frame) in parts(layout) {
                    XCTAssertFalse(frame.intersects(fold), "\(part) is on the fold: \(pose.name)")
                }
            }
        }
    }

    func testButtonsAreLargeEnoughToHit() {
        forEveryCase { _, layout, name in
            func cell(_ bar: SessionLayout.Bar, count: Int, padding: CGFloat) -> CGSize {
                let rows = (count + bar.columns - 1) / bar.columns
                let gap = SessionLayout.gap
                return CGSize(
                    width: (bar.frame.width - 2 * padding - CGFloat(bar.columns - 1) * gap) / CGFloat(bar.columns),
                    height: (bar.frame.height - 2 * padding - CGFloat(rows - 1) * gap) / CGFloat(rows))
            }
            let key = cell(layout.keys, count: layout.keySet.count, padding: 0)
            XCTAssertGreaterThanOrEqual(key.width, 40, "key: \(name)")
            XCTAssertGreaterThanOrEqual(key.height, 44, "key: \(name)")
            let tool = cell(layout.tools, count: SessionLayout.toolCount(canShowKeyboard: layout.canShowKeyboard),
                            padding: SessionLayout.toolsPadding)
            XCTAssertGreaterThanOrEqual(tool.width, 44, "tool: \(name)")
            XCTAssertGreaterThanOrEqual(tool.height, 43.5, "tool: \(name)")
        }
    }

    func testTheIPhoneKeyboardCoversNothing() {
        for pose in poses {
            for share in [0.35, 0.45, 0.5] {
                let covered = pose.size.height * share
                let layout = SessionLayout.make(container: pose.size, fold: pose.fold, rail: pose.rail, mode: .auto,
                                                remoteAspect: 1.6, wantsKeyboard: true, coveredHeight: covered)
                for (part, frame) in parts(layout) {
                    let name = "\(part): \(pose.name), \(share)"
                    XCTAssertLessThanOrEqual(frame.maxY, pose.size.height - covered + 0.5, name)
                    if let fold = pose.fold { XCTAssertFalse(frame.intersects(fold), "on the fold, \(name)") }
                }
                XCTAssertNil(layout.keyboard, pose.name)
                XCTAssertFalse(layout.canShowKeyboard, pose.name)
            }
        }
    }

    func testToolsAvoidTheCamera() {
        for pose in poses {
            guard let camera = pose.camera else { continue }
            XCTAssertNotNil(pose.rail, pose.name)
            for share in [0, 0.35, 0.45, 0.5] {
                let layout = SessionLayout.make(container: pose.size, rail: pose.rail, mode: .auto,
                                                remoteAspect: 1.6, wantsKeyboard: true,
                                                coveredHeight: pose.size.height * share)
                XCTAssertFalse(layout.tools.frame.intersects(camera), "\(pose.name), \(share)")
            }
        }
    }

    /// Typing on a device on its side must not shrink the Mac to a stamp.
    func testPictureStaysLargeWhileTyping() {
        // Visible heights as measured in the simulator: Duo 273 pt, iPhone 17 Pro 233 pt.
        for (pose, covered, least) in [(poses[2], 159.0, 400.0), (poses[8], 149.0, 360.0)] {
            let layout = SessionLayout.make(container: pose.size, rail: pose.rail, mode: .auto,
                                            remoteAspect: 1.6, wantsKeyboard: true, coveredHeight: covered)
            let shown = min(layout.picture.width, layout.picture.height * 1.6)
            XCTAssertGreaterThan(shown, least, pose.name)
        }
    }

    func testEqualSafeAreasHaveNoRail() {
        XCTAssertNil(SessionLayout.rail(container: CGSize(width: 750, height: 382), leading: 62, trailing: 62, camera: nil))
    }

    func testLaptopPoseHasKeyboardAboveTrackpad() throws {
        let pose = poses[3]
        let layout = SessionLayout.make(container: pose.size, fold: pose.fold, mode: .auto,
                                        remoteAspect: 1.6, wantsKeyboard: true)
        let keyboard = try XCTUnwrap(layout.keyboard)
        let trackpad = try XCTUnwrap(layout.trackpad)
        XCTAssertLessThan(layout.picture.maxY, pose.fold!.minY + 0.5)
        XCTAssertGreaterThan(keyboard.minY, pose.fold!.maxY)
        XCTAssertGreaterThan(trackpad.minY, keyboard.maxY)
        XCTAssertGreaterThanOrEqual(trackpad.height, 110)
    }

    /// Opening a folded book flat must move the parts, not rearrange them.
    func testBookAndFlatUseTheSameArrangement() throws {
        for wantsKeyboard in [true, false] {
            let book = SessionLayout.make(container: poses[4].size, fold: poses[4].fold, mode: .auto,
                                          remoteAspect: 1.6, wantsKeyboard: wantsKeyboard)
            let flat = SessionLayout.make(container: poses[6].size, mode: .auto,
                                          remoteAspect: 1.6, wantsKeyboard: wantsKeyboard)
            for layout in [book, flat] {
                let trackpad = try XCTUnwrap(layout.trackpad)
                XCTAssertGreaterThanOrEqual(trackpad.minX, layout.picture.maxX)
            }
            XCTAssertEqual(book.keyboard == nil, flat.keyboard == nil)
            XCTAssertGreaterThan(flat.picture.width, book.picture.width)
        }
    }

    /// Without the picture: nothing overlaps, leaves the screen, lies on the fold or gets too small.
    func testControlsOnlyWorkInEveryPose() {
        for pose in poses {
            for wantsKeyboard in [true, false] {
                for covered in [CGFloat(0), pose.size.height * 0.45] {
                    let layout = SessionLayout.make(container: pose.size, fold: pose.fold, rail: pose.rail, mode: .auto,
                                                    remoteAspect: 1.6, wantsKeyboard: wantsKeyboard,
                                                    showsPicture: false, coveredHeight: covered)
                    let name = "\(pose.name), keyboard \(wantsKeyboard), covered \(covered)"
                    let all = parts(layout).filter { $0.0 != "picture" }
                    let bounds = CGRect(x: -pose.leading, y: 0, width: pose.size.width + pose.leading + pose.trailing,
                                        height: pose.size.height - covered).insetBy(dx: -0.5, dy: -0.5)
                    for (index, part) in all.enumerated() {
                        XCTAssertTrue(bounds.contains(part.1), "\(part) leaves the screen: \(name)")
                        if let fold = pose.fold {
                            let shared = part.1.intersection(fold)
                            XCTAssertTrue(shared.isNull || shared.width < 0.5 || shared.height < 0.5, "\(part) on the fold: \(name)")
                        }
                        for other in all.dropFirst(index + 1) {
                            let shared = part.1.intersection(other.1)
                            XCTAssertTrue(shared.isNull || shared.width < 0.5 || shared.height < 0.5, "\(part) covers \(other): \(name)")
                        }
                    }
                    XCTAssertEqual(layout.picture, .zero)
                    XCTAssertGreaterThanOrEqual(layout.trackpad?.height ?? 0, SessionLayout.minTrackpadHeight, name)
                    if let keyboard = layout.keyboard { XCTAssertGreaterThanOrEqual(keyboard.height, 120, name) }
                    let columns = CGFloat(layout.keys.columns)
                    let keyWidth = (layout.keys.frame.width - (columns - 1) * SessionLayout.gap) / columns
                    XCTAssertGreaterThanOrEqual(keyWidth, 39.5, "keys: \(name)")
                }
            }
        }
    }
}
