import SwiftUI
import RoyalVNCKit
import UIKit

/// The trackpad surface. Gestures:
///   1 finger drag ............ move the pointer
///   1 finger tap ............. click
///   2 finger tap ............. right click
///   hold, then drag .......... drag (left button held)
///   2 finger drag ............ scroll, with momentum after lifting
///   pinch .................... zoom the picture (local only)
///   3 finger swipe up ........ Mission Control
///   3 finger swipe down ...... windows of the current app
///   3 finger swipe left/right  switch desktop
///   3 finger tap ............. middle click
///   4 fingers left/right ..... walk through the open apps, lift to choose
struct TrackpadView: UIViewRepresentable {
    let session: RemoteSession
    /// Transparent when laid over the Mac picture (full-screen mode).
    var isOverlay: Bool = false
    var onFirstTouch: () -> Void = {}

    func makeUIView(context: Context) -> TrackpadUIView {
        let view = TrackpadUIView()
        view.session = session
        view.isOverlay = isOverlay
        view.onFirstTouch = onFirstTouch
        return view
    }

    func updateUIView(_ uiView: TrackpadUIView, context: Context) {
        uiView.session = session
        uiView.isOverlay = isOverlay
    }
}

final class TrackpadUIView: UIView, UIGestureRecognizerDelegate {
    weak var session: RemoteSession?
    var onFirstTouch: (() -> Void)?

    /// Light under the finger. Drawn only on the trackpad, never over the Mac picture.
    private let touchLight = CAGradientLayer()

    var isOverlay: Bool = false {
        didSet { applyAppearance() }
    }

    private enum TwoFingerMode { case undecided, scroll, zoom }

    private var isDragging = false
    private var lastDragLocation: CGPoint = .zero
    private var twoFingerMode: TwoFingerMode = .undecided
    private var zoomAtPinchStart: CGFloat = 1
    private var accumulatedTwoFingerTravel: CGFloat = 0

    private var momentumLink: CADisplayLink?
    private var momentumVelocity: CGPoint = .zero
    private var lastMomentumTimestamp: CFTimeInterval = 0

    private let clickHaptic = UIImpactFeedbackGenerator(style: .light)
    private let dragHaptic = UIImpactFeedbackGenerator(style: .medium)

    private var onePan: UIPanGestureRecognizer!
    private var twoPan: UIPanGestureRecognizer!
    private var pinch: UIPinchGestureRecognizer!
    private var hold: UILongPressGestureRecognizer!
    private var threePan: UIPanGestureRecognizer!
    private var hasSwiped = false
    private var fourPan: UIPanGestureRecognizer!
    /// Nil while the app switcher is closed.
    private var appPosition: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        installTouchLight()
        applyAppearance()
        installGestures()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    private func applyAppearance() {
        backgroundColor = isOverlay ? .clear : UIColor(Neon.panel)
        layer.cornerRadius = isOverlay ? 0 : 22
        layer.cornerCurve = .continuous
        layer.borderWidth = isOverlay ? 0 : 1
        layer.borderColor = UIColor(white: 1, alpha: 0.09).cgColor
        clipsToBounds = !isOverlay
        touchLight.isHidden = isOverlay
    }

    // MARK: - Touch light

    private func installTouchLight() {
        touchLight.type = .radial
        touchLight.colors = [UIColor(Neon.cyan).withAlphaComponent(0.50).cgColor,
                             UIColor(Neon.violetBright).withAlphaComponent(0.22).cgColor,
                             UIColor(Neon.violetBright).withAlphaComponent(0).cgColor]
        touchLight.locations = [0, 0.4, 1]
        touchLight.startPoint = CGPoint(x: 0.5, y: 0.5)
        touchLight.endPoint = CGPoint(x: 1, y: 1)
        touchLight.bounds = CGRect(x: 0, y: 0, width: 240, height: 240)
        touchLight.opacity = 0
        touchLight.actions = ["position": NSNull()]   // stays glued to the finger
        layer.addSublayer(touchLight)
    }

    private func moveLight(to point: CGPoint) {
        guard !isOverlay else { return }
        touchLight.position = point
        touchLight.opacity = 1
    }

    private func fadeLight() {
        touchLight.opacity = 0
    }

    /// A ring that opens from the point of a click.
    private func ripple(at point: CGPoint) {
        guard !isOverlay, !UIAccessibility.isReduceMotionEnabled else { return }
        let ring = CAShapeLayer()
        ring.path = UIBezierPath(ovalIn: CGRect(x: -44, y: -44, width: 88, height: 88)).cgPath
        ring.position = point
        ring.fillColor = nil
        ring.strokeColor = UIColor(Neon.cyanText).cgColor
        ring.lineWidth = 2
        ring.opacity = 0
        layer.addSublayer(ring)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.25
        grow.toValue = 1
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.9
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = 0.45
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setCompletionBlock { ring.removeFromSuperlayer() }
        ring.add(group, forKey: nil)
        CATransaction.commit()
    }

    private var hapticsEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.haptics) as? Bool ?? true
    }

    // MARK: - Gesture setup

    private func installGestures() {
        onePan = UIPanGestureRecognizer(target: self, action: #selector(handleOnePan(_:)))
        onePan.minimumNumberOfTouches = 1
        onePan.maximumNumberOfTouches = 1
        onePan.delegate = self
        addGestureRecognizer(onePan)

        twoPan = UIPanGestureRecognizer(target: self, action: #selector(handleTwoPan(_:)))
        twoPan.minimumNumberOfTouches = 2
        twoPan.maximumNumberOfTouches = 2
        twoPan.delegate = self
        addGestureRecognizer(twoPan)

        pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        addGestureRecognizer(pinch)

        hold = UILongPressGestureRecognizer(target: self, action: #selector(handleHold(_:)))
        hold.minimumPressDuration = 0.28
        hold.allowableMovement = 8
        hold.numberOfTouchesRequired = 1
        hold.delegate = self
        addGestureRecognizer(hold)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.numberOfTouchesRequired = 1
        tap.delegate = self
        addGestureRecognizer(tap)

        let twoFingerTap = UITapGestureRecognizer(target: self, action: #selector(handleTwoFingerTap(_:)))
        twoFingerTap.numberOfTouchesRequired = 2
        twoFingerTap.delegate = self
        addGestureRecognizer(twoFingerTap)

        threePan = UIPanGestureRecognizer(target: self, action: #selector(handleThreePan(_:)))
        threePan.minimumNumberOfTouches = 3
        threePan.maximumNumberOfTouches = 3
        threePan.delegate = self
        addGestureRecognizer(threePan)

        let threeFingerTap = UITapGestureRecognizer(target: self, action: #selector(handleThreeFingerTap(_:)))
        threeFingerTap.numberOfTouchesRequired = 3
        threeFingerTap.delegate = self
        addGestureRecognizer(threeFingerTap)

        fourPan = UIPanGestureRecognizer(target: self, action: #selector(handleFourPan(_:)))
        fourPan.minimumNumberOfTouches = 4
        fourPan.delegate = self
        addGestureRecognizer(fourPan)
    }

    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // Fingers never land at the same instant: the first two may already be scrolling.
        for many in [threePan, fourPan] where gestureRecognizer === many || other === many { return true }
        let pair: Set<ObjectIdentifier> = [ObjectIdentifier(gestureRecognizer), ObjectIdentifier(other)]
        let scrollAndZoom: Set<ObjectIdentifier> = [ObjectIdentifier(twoPan), ObjectIdentifier(pinch)]
        let moveAndHold: Set<ObjectIdentifier> = [ObjectIdentifier(onePan), ObjectIdentifier(hold)]
        return pair == scrollAndZoom || pair == moveAndHold
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        stopMomentum()   // a new touch always stops coasting, like a real trackpad
        super.touchesBegan(touches, with: event)
        onFirstTouch?()
        onFirstTouch = nil
        if event?.allTouches?.count == touches.count { hasSwiped = false }
        if let touch = touches.first { moveLight(to: touch.location(in: self)) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        fadeLight()
    }

    /// Called for every gesture: the light follows the fingers and goes out with them.
    private func updateLight(_ recognizer: UIGestureRecognizer) {
        switch recognizer.state {
        case .began, .changed: moveLight(to: recognizer.location(in: self))
        default: fadeLight()
        }
    }

    // MARK: - Pointer

    @objc private func handleOnePan(_ recognizer: UIPanGestureRecognizer) {
        updateLight(recognizer)
        guard !isDragging else { return }   // the hold gesture is moving the pointer
        guard recognizer.state == .changed else { return }
        let delta = recognizer.translation(in: self)
        recognizer.setTranslation(.zero, in: self)
        session?.movePointer(dx: delta.x, dy: delta.y)
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        session?.click(.left)
        fadeLight()
        ripple(at: recognizer.location(in: self))
        if hapticsEnabled { clickHaptic.impactOccurred() }
    }

    @objc private func handleTwoFingerTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        session?.click(.right)
        fadeLight()
        ripple(at: recognizer.location(in: self))
        if hapticsEnabled { clickHaptic.impactOccurred() }
    }

    @objc private func handleThreeFingerTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        session?.click(.middle)
        fadeLight()
        ripple(at: recognizer.location(in: self))
        if hapticsEnabled { clickHaptic.impactOccurred() }
    }

    @objc private func handleHold(_ recognizer: UILongPressGestureRecognizer) {
        updateLight(recognizer)
        let location = recognizer.location(in: self)
        switch recognizer.state {
        case .began:
            isDragging = true
            lastDragLocation = location
            session?.mouseDown(.left)
            if hapticsEnabled { dragHaptic.impactOccurred() }
        case .changed:
            session?.movePointer(dx: location.x - lastDragLocation.x, dy: location.y - lastDragLocation.y)
            lastDragLocation = location
        case .ended, .cancelled, .failed:
            if isDragging {
                session?.mouseUp(.left)
                isDragging = false
            }
        default:
            break
        }
    }

    // MARK: - Two fingers: scroll or zoom
    // Both recognizers run together. The first clear movement decides which one acts,
    // so a scroll never zooms by accident and a pinch never scrolls.

    @objc private func handleTwoPan(_ recognizer: UIPanGestureRecognizer) {
        updateLight(recognizer)
        switch recognizer.state {
        case .began:
            twoFingerMode = .undecided
            accumulatedTwoFingerTravel = 0
        case .changed:
            let delta = recognizer.translation(in: self)
            recognizer.setTranslation(.zero, in: self)
            if twoFingerMode == .undecided {
                accumulatedTwoFingerTravel += abs(delta.x) + abs(delta.y)
                if accumulatedTwoFingerTravel > 10 { twoFingerMode = .scroll }
            }
            if twoFingerMode == .scroll {
                session?.scroll(dx: delta.x, dy: delta.y)
            }
        case .ended:
            if twoFingerMode == .scroll {
                startMomentum(velocity: recognizer.velocity(in: self))
            }
            twoFingerMode = .undecided
        case .cancelled, .failed:
            session?.endScroll()
            twoFingerMode = .undecided
        default:
            break
        }
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        updateLight(recognizer)
        switch recognizer.state {
        case .began:
            zoomAtPinchStart = session?.zoom ?? 1
        case .changed:
            if twoFingerMode == .undecided, abs(recognizer.scale - 1) > 0.07 {
                twoFingerMode = .zoom
            }
            if twoFingerMode == .zoom {
                session?.setZoom(zoomAtPinchStart * recognizer.scale)
            }
        default:
            break
        }
    }

    // MARK: - Scroll momentum

    private func startMomentum(velocity: CGPoint) {
        guard abs(velocity.x) > 120 || abs(velocity.y) > 120 else {
            session?.endScroll()
            return
        }
        momentumVelocity = velocity
        lastMomentumTimestamp = 0
        let link = CADisplayLink(target: self, selector: #selector(stepMomentum(_:)))
        link.add(to: .main, forMode: .common)
        momentumLink = link
    }

    @objc private func stepMomentum(_ link: CADisplayLink) {
        if lastMomentumTimestamp == 0 {
            lastMomentumTimestamp = link.timestamp
            return
        }
        let elapsed = link.timestamp - lastMomentumTimestamp
        lastMomentumTimestamp = link.timestamp
        session?.scroll(dx: momentumVelocity.x * elapsed, dy: momentumVelocity.y * elapsed)
        let decay = pow(0.95, elapsed * 60)   // loses 5% of its speed per 1/60 s
        momentumVelocity.x *= decay
        momentumVelocity.y *= decay
        if abs(momentumVelocity.x) < 25 && abs(momentumVelocity.y) < 25 {
            stopMomentum()
        }
    }

    private func stopMomentum() {
        guard momentumLink != nil else { return }
        momentumLink?.invalidate()
        momentumLink = nil
        momentumVelocity = .zero
        session?.endScroll()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            stopMomentum()
            closeAppSwitcher()
            if isDragging {
                session?.mouseUp(.left)
                isDragging = false
            }
        }
    }

    // MARK: - Three finger swipes

    @objc private func handleThreePan(_ recognizer: UIPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            hasSwiped = false
            // Whatever the first fingers started is not what was meant.
            cancel([onePan, twoPan, pinch, hold])
            swipeIfClear(recognizer)
        case .changed, .ended:
            swipeIfClear(recognizer)
        default:
            break
        }
    }

    private func cancel(_ recognizers: [UIGestureRecognizer]) {
        for recognizer in recognizers {
            recognizer.isEnabled = false
            recognizer.isEnabled = true
        }
    }

    // MARK: - Four fingers: the Mac's app switcher

    @objc private func handleFourPan(_ recognizer: UIPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            cancel([onePan, twoPan, pinch, hold, threePan])
            let travel = recognizer.translation(in: self)
            // A third finger that already switched the desktop has had its turn.
            guard abs(travel.x) > abs(travel.y), !hasSwiped else { return }
            session?.beginAppSwitch()
            appPosition = 0
            followAppSwitch(recognizer)
        case .changed:
            followAppSwitch(recognizer)
        case .ended, .cancelled, .failed:
            closeAppSwitcher()
        default:
            break
        }
    }

    private func followAppSwitch(_ recognizer: UIPanGestureRecognizer) {
        guard let current = appPosition else { return }
        let wanted = AppSwitchDrag.position(travel: recognizer.translation(in: self).x)
        guard wanted != current else { return }
        for _ in 0..<abs(wanted - current) { session?.stepAppSwitch(forward: wanted > current) }
        appPosition = wanted
        if hapticsEnabled { clickHaptic.impactOccurred() }
    }

    private func closeAppSwitcher() {
        guard appPosition != nil else { return }
        appPosition = nil
        session?.endAppSwitch()
    }

    /// One swipe per touch, as soon as the direction is clear.
    private func swipeIfClear(_ recognizer: UIPanGestureRecognizer) {
        guard !hasSwiped, let direction = ThreeFingerSwipe.direction(
            translation: recognizer.translation(in: self), velocity: recognizer.velocity(in: self),
            ended: recognizer.state == .ended) else { return }
        hasSwiped = true
        switch direction {
        case .up: session?.perform(.missionControl)
        case .down: session?.perform(.appExpose)
        // Fingers move left -> the desktop on the right slides in, as on a real Mac trackpad.
        case .left: session?.perform(.spaceRight)
        case .right: session?.perform(.spaceLeft)
        }
        if hapticsEnabled { clickHaptic.impactOccurred() }
    }
}
