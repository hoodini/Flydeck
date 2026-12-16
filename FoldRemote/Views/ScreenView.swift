import SwiftUI
import IOSurface
import RoyalVNCKit
import UIKit

/// Shows the live Mac picture, the pointer arrow, and handles direct touches on the picture.
struct ScreenView: UIViewRepresentable {
    let session: RemoteSession
    /// When true, touching the picture acts on that exact spot of the Mac screen.
    var directTouchEnabled: Bool

    func makeUIView(context: Context) -> ScreenUIView {
        let view = ScreenUIView()
        view.attach(to: session)
        view.directTouchEnabled = directTouchEnabled
        return view
    }

    func updateUIView(_ uiView: ScreenUIView, context: Context) {
        uiView.attach(to: session)
        uiView.directTouchEnabled = directTouchEnabled
    }

    static func dismantleUIView(_ uiView: ScreenUIView, coordinator: ()) {
        uiView.detach()
    }
}

final class ScreenUIView: UIView, SessionDisplay, UIGestureRecognizerDelegate {
    private weak var session: RemoteSession?

    var directTouchEnabled = true {
        didSet {
            tapRecognizer?.isEnabled = directTouchEnabled
            holdRecognizer?.isEnabled = directTouchEnabled
            pinchRecognizer?.isEnabled = directTouchEnabled
        }
    }

    private let imageLayer = CALayer()
    private let cursorLayer = CAShapeLayer()
    private var viewport = Viewport(imageFrame: .zero, scale: 1)

    private var tapRecognizer: UITapGestureRecognizer?
    private var holdRecognizer: UILongPressGestureRecognizer?
    private var pinchRecognizer: UIPinchGestureRecognizer?
    private var zoomAtPinchStart: CGFloat = 1
    private var isDragging = false
    private var latestPicture: IOSurface?
    private var hasRevealed = false
    private var isRevealing = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous

        imageLayer.contentsGravity = .resize
        imageLayer.cornerRadius = 10
        imageLayer.cornerCurve = .continuous
        imageLayer.masksToBounds = true
        imageLayer.magnificationFilter = .linear
        imageLayer.minificationFilter = .trilinear
        imageLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer.addSublayer(imageLayer)

        cursorLayer.path = Self.arrowPath()
        cursorLayer.fillColor = UIColor.white.cgColor
        cursorLayer.strokeColor = UIColor.black.cgColor
        cursorLayer.lineWidth = 1.2
        cursorLayer.lineJoin = .round
        cursorLayer.shadowColor = UIColor.black.cgColor
        cursorLayer.shadowOpacity = 0.45
        cursorLayer.shadowRadius = 2
        cursorLayer.shadowOffset = CGSize(width: 0, height: 1)
        cursorLayer.actions = ["position": NSNull()]
        cursorLayer.isHidden = true
        layer.addSublayer(cursorLayer)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)
        tapRecognizer = tap

        let hold = UILongPressGestureRecognizer(target: self, action: #selector(handleHold(_:)))
        hold.minimumPressDuration = 0.28
        addGestureRecognizer(hold)
        holdRecognizer = hold

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        addGestureRecognizer(pinch)
        pinchRecognizer = pinch
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// A classic pointer arrow whose tip is at (0, 0).
    private static func arrowPath() -> CGPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 0, y: 17))
        path.addLine(to: CGPoint(x: 4.2, y: 13.2))
        path.addLine(to: CGPoint(x: 7.2, y: 19.6))
        path.addLine(to: CGPoint(x: 9.8, y: 18.4))
        path.addLine(to: CGPoint(x: 6.9, y: 12.2))
        path.addLine(to: CGPoint(x: 12.4, y: 12.2))
        path.close()
        return path.cgPath
    }

    func attach(to newSession: RemoteSession) {
        guard session !== newSession else { return }
        session = newSession
        newSession.display = self
        sessionViewportChanged()
    }

    func detach() {
        if session?.display === self {
            session?.display = nil
        }
        session = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        sessionViewportChanged()
    }

    // MARK: - SessionDisplay

    func sessionDidRender(_ picture: IOSurface) {
        latestPicture = picture
        if !hasRevealed {
            hasRevealed = true
            reveal()
        }
        if !isRevealing { imageLayer.contents = picture }
        if cursorLayer.isHidden {
            cursorLayer.isHidden = false
            sessionViewportChanged()
        }
    }

    func sessionViewportChanged() {
        guard let session else { return }
        // While a finger drags directly on the picture, the picture must not slide under it.
        if !isDragging {
            viewport = Viewport.make(viewSize: bounds.size,
                                     remoteSize: session.framebufferSize,
                                     zoom: session.zoom,
                                     pointer: session.pointer)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        imageLayer.frame = viewport.imageFrame
        cursorLayer.position = viewport.viewPoint(forRemote: session.pointer)
        CATransaction.commit()
    }

    // MARK: - First picture

    /// The first picture of a session is born from large blocks that sharpen, while a thin
    /// light crosses it. About half a second, once; after that frames go straight to the screen.
    private func reveal() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        isRevealing = true
        imageLayer.magnificationFilter = .nearest
        imageLayer.minificationFilter = .nearest
        showBlocks([16, 28, 48, 88, 160][...])
        sweepLight()
    }

    private func showBlocks(_ columns: ArraySlice<Int>) {
        guard let next = columns.first else {
            isRevealing = false
            imageLayer.magnificationFilter = .linear
            imageLayer.minificationFilter = .trilinear
            imageLayer.contents = latestPicture
            return
        }
        if let image = latestPicture?.image, let blocks = Self.blocks(of: image, columns: next) {
            imageLayer.contents = blocks
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.075) { [weak self] in
            self?.showBlocks(columns.dropFirst())
        }
    }

    private static func blocks(of image: CGImage, columns: Int) -> CGImage? {
        guard image.width > 0 else { return nil }
        let rows = max(1, columns * image.height / image.width)
        guard let context = CGContext(data: nil, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: columns, height: rows))
        return context.makeImage()
    }

    private func sweepLight() {
        let sweep = CAGradientLayer()
        sweep.colors = [UIColor(Neon.cyan).withAlphaComponent(0).cgColor, UIColor(Neon.cyan).withAlphaComponent(0.55).cgColor,
                        UIColor(Neon.violetBright).withAlphaComponent(0.55).cgColor,
                        UIColor(Neon.violetBright).withAlphaComponent(0).cgColor]
        sweep.startPoint = CGPoint(x: 0, y: 0.5)
        sweep.endPoint = CGPoint(x: 1, y: 0.5)
        let width = bounds.width * 0.4
        sweep.frame = CGRect(x: -width, y: 0, width: width, height: max(bounds.height, bounds.width))
        layer.addSublayer(sweep)
        let cross = CABasicAnimation(keyPath: "transform.translation.x")
        cross.fromValue = 0
        cross.toValue = bounds.width + width
        cross.duration = 0.7
        cross.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        CATransaction.begin()
        CATransaction.setCompletionBlock { sweep.removeFromSuperlayer() }
        sweep.add(cross, forKey: nil)
        CATransaction.commit()
    }

    // MARK: - Direct touch on the picture

    private func remotePoint(for recognizer: UIGestureRecognizer) -> CGPoint? {
        let location = recognizer.location(in: self)
        guard viewport.imageFrame.contains(location) else { return nil }
        return viewport.remotePoint(forView: location)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended, let point = remotePoint(for: recognizer) else { return }
        session?.setPointer(to: point)
        session?.click(.left)
    }

    @objc private func handleHold(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            guard let point = remotePoint(for: recognizer) else { return }
            session?.setPointer(to: point)
            session?.mouseDown(.left)
            isDragging = true
        case .changed:
            guard isDragging else { return }
            let location = recognizer.location(in: self)
            session?.setPointer(to: viewport.remotePoint(forView: location))
        case .ended, .cancelled, .failed:
            if isDragging {
                session?.mouseUp(.left)
                isDragging = false
                sessionViewportChanged()
            }
        default:
            break
        }
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        switch recognizer.state {
        case .began:
            zoomAtPinchStart = session?.zoom ?? 1
        case .changed:
            session?.setZoom(zoomAtPinchStart * recognizer.scale)
        default:
            break
        }
    }
}
