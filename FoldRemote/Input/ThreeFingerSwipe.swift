import CoreGraphics

/// Decides when a three-finger movement is a swipe, and which way. Pure math, no UIKit.
///
/// It answers while the fingers still move, so the Mac reacts at once, and a slow swipe
/// counts as much as a fast one.
enum ThreeFingerSwipe {
    enum Direction: Equatable { case up, down, left, right }

    /// Travel that counts as a swipe while the fingers are down.
    static let travel: CGFloat = 26
    /// Less travel is enough when the fingers leave with speed: a short flick.
    static let flickTravel: CGFloat = 10
    static let flickSpeed: CGFloat = 250

    static func direction(translation: CGPoint, velocity: CGPoint = .zero, ended: Bool = false) -> Direction? {
        let distance = max(abs(translation.x), abs(translation.y))
        let speed = max(abs(velocity.x), abs(velocity.y))
        guard distance >= travel || (ended && distance >= flickTravel && speed >= flickSpeed) else { return nil }
        if abs(translation.x) > abs(translation.y) { return translation.x > 0 ? .right : .left }
        return translation.y > 0 ? .down : .up
    }
}
