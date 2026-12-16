import CoreGraphics

/// Four fingers sideways walk through the Mac's app switcher: Command stays down while the
/// fingers are on the glass, and every step is one Tab. Pure math, no UIKit.
enum AppSwitchDrag {
    /// Finger travel between two apps.
    static let stride: CGFloat = 48
    /// Closer than this to the start means: stay in the current app.
    static let rest: CGFloat = 6

    /// Which app is chosen, counted from the current one. Positive is to the right.
    static func position(travel: CGFloat) -> Int {
        guard abs(travel) >= rest else { return 0 }
        let steps = 1 + Int(abs(travel) / stride)
        return travel > 0 ? steps : -steps
    }
}
