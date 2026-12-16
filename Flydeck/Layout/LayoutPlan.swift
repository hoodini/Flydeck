import CoreGraphics

/// How the user wants the session screen arranged.
enum LayoutMode: String, CaseIterable, Identifiable {
    /// Decide from the device pose and screen shape.
    case auto
    /// Mac screen in one part, trackpad and keys in the other.
    case split
    /// Mac screen everywhere; the picture itself is the trackpad.
    case screenOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Automatic"
        case .split: return "Screen + trackpad"
        case .screenOnly: return "Full screen"
        }
    }
}

/// Where the Mac picture and the controls go inside the available area.
/// Pure geometry, no UIKit, so every device pose can be unit-tested.
struct LayoutPlan: Equatable {
    /// Rectangle for the Mac picture.
    var screen: CGRect
    /// Rectangle for the trackpad + key bar. Nil when the picture is the trackpad.
    var controls: CGRect?

    var screenIsTrackpad: Bool { controls == nil }

    /// - Parameters:
    ///   - container: the size the app has to draw in.
    ///   - fold: the band covered by the fold when the device is partly folded, in the
    ///           container's coordinates. Nil on normal iPhones and when the Duo is flat or closed.
    ///   - remoteAspect: width / height of the Mac screen.
    static func make(container: CGSize,
                     fold: CGRect?,
                     mode: LayoutMode,
                     remoteAspect: CGFloat) -> LayoutPlan {
        let full = CGRect(origin: .zero, size: container)
        guard container.width > 0, container.height > 0 else {
            return LayoutPlan(screen: full, controls: nil)
        }
        if mode == .screenOnly {
            return LayoutPlan(screen: full, controls: nil)
        }

        // 1. Partly folded: the fold decides. Nothing is drawn on the fold itself.
        if let fold, fold.width > 0 || fold.height > 0 {
            let foldIsHorizontal = fold.width >= fold.height
            if foldIsHorizontal, fold.minY > 80, fold.maxY < container.height - 80 {
                // Tabletop pose: picture above the fold, trackpad below it.
                let top = CGRect(x: 0, y: 0, width: container.width, height: fold.minY)
                let bottom = CGRect(x: 0, y: fold.maxY, width: container.width,
                                    height: container.height - fold.maxY)
                return LayoutPlan(screen: top, controls: bottom)
            }
            if !foldIsHorizontal, fold.minX > 80, fold.maxX < container.width - 80 {
                // Book pose: picture on the left of the fold, trackpad on the right.
                let left = CGRect(x: 0, y: 0, width: fold.minX, height: container.height)
                let right = CGRect(x: fold.maxX, y: 0, width: container.width - fold.maxX,
                                   height: container.height)
                return LayoutPlan(screen: left, controls: right)
            }
        }

        let aspect = remoteAspect > 0 ? remoteAspect : 16.0 / 10.0
        let isPortrait = container.height >= container.width

        // 2. Tall area (normal iPhone upright, Duo closed, Duo open upright):
        //    picture on top at its natural height, the rest is trackpad.
        if isPortrait {
            let natural = container.width / aspect
            let screenHeight = min(max(natural, container.height * 0.30), container.height * 0.55)
            let top = CGRect(x: 0, y: 0, width: container.width, height: screenHeight)
            let bottom = CGRect(x: 0, y: screenHeight, width: container.width,
                                height: container.height - screenHeight)
            return LayoutPlan(screen: top, controls: bottom)
        }

        // 3. Wide area.
        let isShortLandscape = container.height < 500
        if mode == .auto && isShortLandscape {
            // Normal iPhone on its side: no room for two parts, so the picture is the trackpad.
            return LayoutPlan(screen: full, controls: nil)
        }
        if isShortLandscape {
            // User asked for a split on a short wide screen: side by side.
            let screenWidth = (container.width * 0.62).rounded()
            let left = CGRect(x: 0, y: 0, width: screenWidth, height: container.height)
            let right = CGRect(x: screenWidth, y: 0, width: container.width - screenWidth,
                               height: container.height)
            return LayoutPlan(screen: left, controls: right)
        }
        // Large wide area (Duo open on its side, iPad): side by side, the same arrangement as
        // the book pose, so folding only moves the dividing line. The picture gets more room.
        let controlsWidth = min(max((container.width * 0.37).rounded(), 300), 420)
        let left = CGRect(x: 0, y: 0, width: container.width - controlsWidth, height: container.height)
        let right = CGRect(x: left.maxX, y: 0, width: controlsWidth, height: container.height)
        return LayoutPlan(screen: left, controls: right)
    }
}

/// Where the Mac picture is drawn inside its rectangle, taking zoom into account.
/// The zoomed picture follows the pointer so the pointer is always visible.
struct Viewport: Equatable {
    /// Frame of the whole (possibly zoomed) Mac picture in view coordinates.
    var imageFrame: CGRect
    /// View points per Mac pixel.
    var scale: CGFloat

    static func make(viewSize: CGSize, remoteSize: CGSize, zoom: CGFloat, pointer: CGPoint) -> Viewport {
        guard viewSize.width > 0, viewSize.height > 0,
              remoteSize.width > 0, remoteSize.height > 0 else {
            return Viewport(imageFrame: .zero, scale: 1)
        }
        let fit = min(viewSize.width / remoteSize.width, viewSize.height / remoteSize.height)
        let scale = fit * max(zoom, 1)
        let content = CGSize(width: remoteSize.width * scale, height: remoteSize.height * scale)

        func origin(view: CGFloat, content: CGFloat, pointer: CGFloat) -> CGFloat {
            if content <= view {
                return (view - content) / 2          // smaller than the view: center it
            }
            let wanted = pointer * scale - view / 2  // keep the pointer in the middle
            let offset = min(max(wanted, 0), content - view)
            return -offset
        }

        let x = origin(view: viewSize.width, content: content.width, pointer: pointer.x)
        let y = origin(view: viewSize.height, content: content.height, pointer: pointer.y)
        return Viewport(imageFrame: CGRect(origin: CGPoint(x: x, y: y), size: content), scale: scale)
    }

    /// Mac pixel -> point in the view.
    func viewPoint(forRemote point: CGPoint) -> CGPoint {
        CGPoint(x: imageFrame.minX + point.x * scale, y: imageFrame.minY + point.y * scale)
    }

    /// Point in the view -> Mac pixel.
    func remotePoint(forView point: CGPoint) -> CGPoint {
        guard scale > 0 else { return .zero }
        return CGPoint(x: (point.x - imageFrame.minX) / scale, y: (point.y - imageFrame.minY) / scale)
    }
}
