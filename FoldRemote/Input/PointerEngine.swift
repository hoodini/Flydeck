import CoreGraphics

/// Pure pointer math: where the Mac pointer is, how finger movement maps to pointer
/// movement, and how finger scrolling turns into wheel steps.
/// No UIKit and no networking here, so it is fully unit-testable.
struct PointerEngine {
    /// Size of the remote screen in pixels.
    var bounds: CGSize = .zero
    /// Pointer position in remote-screen pixels.
    private(set) var position: CGPoint = .zero

    /// 1.0 = default speed. User-adjustable.
    var sensitivity: CGFloat = 1.0
    /// Finger travel (in points) needed for one wheel step.
    var pointsPerScrollStep: CGFloat = 14

    private var scrollRemainder: CGPoint = .zero

    enum WheelDirection: Equatable { case up, down, left, right }

    struct WheelSteps: Equatable {
        var direction: WheelDirection
        var count: Int
    }

    mutating func setBounds(_ newBounds: CGSize) {
        let isFirstSize = bounds == .zero
        bounds = newBounds
        if isFirstSize {
            position = CGPoint(x: newBounds.width / 2, y: newBounds.height / 2)
        } else {
            position = clamp(position)
        }
    }

    mutating func setPosition(_ point: CGPoint) {
        position = clamp(point)
    }

    /// Moves the pointer by a finger delta given in view points.
    /// `pixelsPerPoint` converts trackpad points into remote pixels so the pointer
    /// feels the same on a 4K screen and on a small one.
    /// Fast movements are amplified (acceleration), slow ones stay precise.
    @discardableResult
    mutating func move(dx: CGFloat, dy: CGFloat, pixelsPerPoint: CGFloat = 1.6) -> CGPoint {
        let magnitude = (dx * dx + dy * dy).squareRoot()
        let acceleration = 1 + min(magnitude / 6, 3) * 0.5
        let gain = sensitivity * pixelsPerPoint * acceleration
        position = clamp(CGPoint(x: position.x + dx * gain, y: position.y + dy * gain))
        return position
    }

    /// Accumulates a two-finger drag and returns whole wheel steps to send.
    /// `natural` = content follows the fingers (fingers up -> page moves up -> scroll down).
    mutating func scroll(dx: CGFloat, dy: CGFloat, natural: Bool) -> [WheelSteps] {
        scrollRemainder.x += dx
        scrollRemainder.y += dy
        var result: [WheelSteps] = []

        let verticalSteps = Int(scrollRemainder.y / pointsPerScrollStep)
        if verticalSteps != 0 {
            scrollRemainder.y -= CGFloat(verticalSteps) * pointsPerScrollStep
            let fingersMovedDown = verticalSteps > 0
            let direction: WheelDirection = (fingersMovedDown == natural) ? .up : .down
            result.append(WheelSteps(direction: direction, count: abs(verticalSteps)))
        }

        let horizontalSteps = Int(scrollRemainder.x / pointsPerScrollStep)
        if horizontalSteps != 0 {
            scrollRemainder.x -= CGFloat(horizontalSteps) * pointsPerScrollStep
            let fingersMovedRight = horizontalSteps > 0
            let direction: WheelDirection = (fingersMovedRight == natural) ? .left : .right
            result.append(WheelSteps(direction: direction, count: abs(horizontalSteps)))
        }
        return result
    }

    mutating func resetScroll() {
        scrollRemainder = .zero
    }

    /// Pointer position as the unsigned 16-bit pixel coordinates VNC expects.
    var wireX: UInt16 { UInt16(clamping: Int(position.x.rounded())) }
    var wireY: UInt16 { UInt16(clamping: Int(position.y.rounded())) }

    private func clamp(_ point: CGPoint) -> CGPoint {
        guard bounds.width > 0, bounds.height > 0 else { return .zero }
        return CGPoint(x: min(max(point.x, 0), bounds.width - 1),
                       y: min(max(point.y, 0), bounds.height - 1))
    }
}
