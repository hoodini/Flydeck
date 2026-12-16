import Foundation
import UIKit
import IOSurface
import RoyalVNCKit

/// Receives high-frequency updates (new picture, pointer moved, zoom changed) directly,
/// without going through SwiftUI, so the screen stays smooth.
protocol SessionDisplay: AnyObject {
    func sessionDidRender(_ picture: IOSurface)
    func sessionViewportChanged()
}

/// One live connection to one Mac: owns the VNC connection, the pointer position,
/// and everything that is sent to the Mac (mouse, wheel, keys, text).
final class RemoteSession: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case connecting
        case connected
        case reconnecting(attempt: Int)
        case failed(String)
        case ended
    }

    let mac: SavedMac

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var framebufferSize: CGSize = .zero
    /// The on-screen modifier keys.
    @Published private(set) var modifiers = ModifierState()

    weak var display: SessionDisplay?

    /// Local zoom of the picture. 1 = whole Mac screen fits.
    private(set) var zoom: CGFloat = 1
    private(set) var engine = PointerEngine()

    var pointer: CGPoint { engine.position }

    // User settings.
    var naturalScrolling: Bool { UserDefaults.standard.object(forKey: SettingsKey.naturalScrolling) as? Bool ?? true }
    var pointerSpeed: CGFloat { CGFloat(UserDefaults.standard.object(forKey: SettingsKey.pointerSpeed) as? Double ?? 1.0) }

    private var connection: VNCConnection?
    private var wantsConnection = false
    private var reconnectAttempt = 0
    private let maxReconnectAttempts = 6

    private var heldKeys: [UInt32: VNCKeyCode] = [:]
    private var heldButtons: Set<Int> = []

    // Pictures. Updates arrive on the library's thread, are drawn on `renderQueue` and shown on main.
    // At most one picture is on its way to the screen, so a busy Mac never builds up a queue.
    private let renderQueue = DispatchQueue(label: "ai.yuv.foldremote.render", qos: .userInteractive)
    private let renderLock = NSLock()
    private var frames: FrameStore?
    private var pictureOnItsWay = false
    private var updateWaiting = false
    private var drawsPictures = true

    init(mac: SavedMac) {
        self.mac = mac
        super.init()
    }

    // MARK: - Connection lifecycle

    func start() {
        wantsConnection = true
        reconnectAttempt = 0
        openConnection(isReconnect: false)
    }

    /// Ends the session for good (user tapped Disconnect or left the screen).
    func stop() {
        wantsConnection = false
        releaseAllInput()
        let closing = connection
        if phase == .connected, UserDefaults.standard.bool(forKey: SettingsKey.lockOnDisconnect) {
            perform(.lockScreen)
            // Give the lock shortcut a moment to leave before the connection closes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { closing?.disconnect() }
        } else {
            closing?.disconnect()
        }
        phase = .ended
    }

    /// Called when the app returns to the foreground.
    func resumeIfNeeded() {
        guard wantsConnection else { return }
        switch phase {
        case .failed, .idle:
            reconnectAttempt = 0
            openConnection(isReconnect: true)
        default:
            break
        }
    }

    private func openConnection(isReconnect: Bool) {
        connection?.delegate = nil
        connection = nil
        setFrames(nil)
        heldKeys.removeAll()
        heldButtons.removeAll()

        let settings = VNCConnection.Settings(
            isDebugLoggingEnabled: false,
            hostname: mac.host.trimmingCharacters(in: .whitespacesAndNewlines),
            port: UInt16(clamping: mac.port),
            isShared: true,
            isScalingEnabled: false,
            useDisplayLink: false,
            inputMode: .forwardKeyboardShortcutsEvenIfInUseLocally,
            isClipboardRedirectionEnabled: UserDefaults.standard.bool(forKey: SettingsKey.shareClipboard),
            colorDepth: .depth24Bit,
            frameEncodings: .default
        )
        let newConnection = VNCConnection(settings: settings)
        newConnection.delegate = self
        connection = newConnection
        phase = isReconnect ? .reconnecting(attempt: max(reconnectAttempt, 1)) : .connecting
        newConnection.connect()
    }

    private func scheduleReconnect() {
        guard wantsConnection else { return }
        guard reconnectAttempt < maxReconnectAttempts else {
            phase = .failed("Lost the connection to \(mac.displayName). Check that the Mac is awake and reachable.")
            return
        }
        reconnectAttempt += 1
        let attempt = reconnectAttempt
        phase = .reconnecting(attempt: attempt)
        let delay = min(Double(attempt) * 1.5, 8)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.wantsConnection, self.phase == .reconnecting(attempt: attempt) else { return }
            self.openConnection(isReconnect: true)
        }
    }

    // MARK: - Pointer

    /// Finger moved on the trackpad by (dx, dy) view points.
    func movePointer(dx: CGFloat, dy: CGFloat) {
        guard phase == .connected else { return }
        engine.sensitivity = pointerSpeed
        // Slower pointer while zoomed in, so small targets are easy to hit.
        let pixelsPerPoint = max(0.6, 1.6 / zoom.squareRoot())
        engine.move(dx: dx, dy: dy, pixelsPerPoint: pixelsPerPoint)
        sendPointerPosition()
    }

    /// Jump the pointer to an exact place on the Mac screen (direct touch on the picture).
    func setPointer(to point: CGPoint) {
        guard phase == .connected else { return }
        engine.setPosition(point)
        sendPointerPosition()
    }

    private func sendPointerPosition() {
        connection?.mouseMove(x: engine.wireX, y: engine.wireY)
        display?.sessionViewportChanged()
    }

    func mouseDown(_ button: VNCMouseButton = .left) {
        guard phase == .connected else { return }
        heldButtons.insert(button.rawValue)
        connection?.mouseButtonDown(button, x: engine.wireX, y: engine.wireY)
    }

    func mouseUp(_ button: VNCMouseButton = .left) {
        guard heldButtons.remove(button.rawValue) != nil else { return }
        connection?.mouseButtonUp(button, x: engine.wireX, y: engine.wireY)
    }

    func click(_ button: VNCMouseButton = .left) {
        guard phase == .connected else { return }
        withStickyModifiers {
            connection?.mouseButtonDown(button, x: engine.wireX, y: engine.wireY)
            connection?.mouseButtonUp(button, x: engine.wireX, y: engine.wireY)
        }
    }

    /// Two-finger drag on the trackpad by (dx, dy) view points.
    func scroll(dx: CGFloat, dy: CGFloat) {
        guard phase == .connected else { return }
        for steps in engine.scroll(dx: dx, dy: dy, natural: naturalScrolling) {
            let wheel: VNCMouseWheel
            switch steps.direction {
            case .up: wheel = .up
            case .down: wheel = .down
            case .left: wheel = .left
            case .right: wheel = .right
            }
            connection?.mouseWheel(wheel, x: engine.wireX, y: engine.wireY, steps: UInt32(steps.count))
        }
    }

    func endScroll() {
        engine.resetScroll()
    }

    // MARK: - Zoom (local only, the Mac is not affected)

    func setZoom(_ newZoom: CGFloat) {
        let clamped = min(max(newZoom, 1), 8)
        guard clamped != zoom else { return }
        zoom = clamped
        display?.sessionViewportChanged()
    }

    // MARK: - Keyboard

    func keyDown(_ key: VNCKeyCode) {
        guard phase == .connected else { return }
        heldKeys[key.rawValue] = key
        connection?.keyDown(key)
    }

    func keyUp(_ key: VNCKeyCode) {
        guard heldKeys.removeValue(forKey: key.rawValue) != nil else { return }
        connection?.keyUp(key)
    }

    /// Press and release one key, with any armed on-screen modifiers held around it.
    func tap(_ key: VNCKeyCode) {
        guard phase == .connected else { return }
        withStickyModifiers {
            connection?.keyDown(key)
            connection?.keyUp(key)
        }
    }

    /// Text typed on the iPhone keyboard.
    func type(_ text: String) {
        guard phase == .connected else { return }
        for key in Keysym.codes(for: text) {
            tap(key)
        }
    }

    /// Types the saved Mac password followed by Return. Used to unlock the Mac's lock screen.
    /// The caller must confirm the user's identity (Face ID / Touch ID) first.
    func typeSavedPassword() {
        guard phase == .connected, let password = KeychainStore.password(for: mac.id), !password.isEmpty else { return }
        for key in Keysym.codes(for: password) {
            connection?.keyDown(key)
            connection?.keyUp(key)
        }
        connection?.keyDown(.return)
        connection?.keyUp(.return)
    }

    /// Types whatever text is on the iPhone clipboard into the Mac.
    func typeClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else { return }
        type(text)
    }

    /// Press a full shortcut such as Control + Up.
    func perform(_ action: MacAction) {
        guard phase == .connected else { return }
        let chord = action.chord
        for modifier in chord.modifiers { connection?.keyDown(modifier.keyCode) }
        connection?.keyDown(chord.key)
        connection?.keyUp(chord.key)
        for modifier in chord.modifiers.reversed() { connection?.keyUp(modifier.keyCode) }
    }

    // MARK: - App switcher
    // Command is held like a real key, so losing the session or the app also lets it go.

    func beginAppSwitch() { keyDown(.command) }

    func stepAppSwitch(forward: Bool) {
        guard phase == .connected else { return }
        if !forward { connection?.keyDown(.shift) }
        connection?.keyDown(.tab)
        connection?.keyUp(.tab)
        if !forward { connection?.keyUp(.shift) }
    }

    func endAppSwitch() { keyUp(.command) }

    // MARK: - On-screen modifiers

    func modifierPressed(_ modifier: Modifier) { modifiers.press(modifier) }
    func modifierReleased(_ modifier: Modifier) { modifiers.release(modifier) }

    private func withStickyModifiers(_ body: () -> Void) {
        var next = modifiers
        let active = next.useForKey()
        for modifier in active { connection?.keyDown(modifier.keyCode) }
        body()
        for modifier in active.reversed() { connection?.keyUp(modifier.keyCode) }
        if next != modifiers { modifiers = next }   // no screen refresh for plain typing
    }

    /// Never leave a key or a mouse button "stuck down" on the Mac.
    func releaseAllInput() {
        for key in heldKeys.values { connection?.keyUp(key) }
        heldKeys.removeAll()
        for raw in heldButtons {
            if let button = VNCMouseButton(rawValue: raw) {
                connection?.mouseButtonUp(button, x: engine.wireX, y: engine.wireY)
            }
        }
        heldButtons.removeAll()
        modifiers = ModifierState()
    }

    // MARK: - Rendering

    private func setFrames(_ store: FrameStore?) {
        renderLock.lock()
        frames = store
        renderLock.unlock()
    }

    private func currentFrames() -> FrameStore? {
        renderLock.lock()
        defer { renderLock.unlock() }
        return frames
    }

    /// Shows the newest picture as soon as the previous one has reached the screen.
    private func scheduleRender() {
        renderLock.lock()
        guard drawsPictures else {
            renderLock.unlock()
            return
        }
        guard !pictureOnItsWay else {
            updateWaiting = true
            renderLock.unlock()
            return
        }
        pictureOnItsWay = true
        updateWaiting = false
        renderLock.unlock()

        renderQueue.async { [weak self] in
            guard let self else { return }
            let picture = self.currentFrames()?.nextPicture()
            DispatchQueue.main.async {
                if let picture { self.display?.sessionDidRender(picture) }
                self.renderLock.lock()
                self.pictureOnItsWay = false
                let again = self.updateWaiting
                self.renderLock.unlock()
                if again { self.scheduleRender() }
            }
        }
    }

    /// No drawing while the picture is hidden. The newest one appears as soon as it is back.
    func setDrawsPictures(_ draws: Bool) {
        renderLock.lock()
        let changed = draws != drawsPictures
        drawsPictures = draws
        renderLock.unlock()
        if changed, draws { scheduleRender() }
    }

    private func adopt(_ newFramebuffer: VNCFramebuffer) {
        setFrames(FrameStore(framebuffer: newFramebuffer))
        let size = newFramebuffer.cgSize
        DispatchQueue.main.async {
            self.framebufferSize = size
            self.engine.setBounds(size)
            self.display?.sessionViewportChanged()
        }
    }
}

// MARK: - VNCConnectionDelegate
// These callbacks arrive on a background thread; anything touching UI state hops to main.

extension RemoteSession: VNCConnectionDelegate {
    func connection(_ connection: VNCConnection,
                    stateDidChange connectionState: VNCConnection.ConnectionState) {
        let status = connectionState.status
        let error = connectionState.error
        DispatchQueue.main.async {
            guard connection === self.connection else { return }
            switch status {
            case .connecting:
                break
            case .connected:
                self.reconnectAttempt = 0
                self.phase = .connected
            case .disconnecting:
                break
            case .disconnected:
                self.connection?.delegate = nil
                self.connection = nil
                guard self.wantsConnection else {
                    self.phase = .ended
                    return
                }
                if let vncError = error as? VNCError, vncError.isAuthenticationError {
                    self.wantsConnection = false
                    self.phase = .failed("The Mac refused the login for \"\(self.mac.username)\". Check the user name and password.")
                } else {
                    self.scheduleReconnect()
                }
            @unknown default:
                break
            }
        }
    }

    func connection(_ connection: VNCConnection,
                    credentialFor authenticationType: VNCAuthenticationType,
                    completion: @escaping (VNCCredential?) -> Void) {
        let password = KeychainStore.password(for: mac.id) ?? ""
        if authenticationType.requiresUsername {
            completion(VNCUsernamePasswordCredential(username: mac.username, password: password))
        } else if authenticationType.requiresPassword {
            completion(VNCPasswordCredential(password: password))
        } else {
            completion(nil)
        }
    }

    func connection(_ connection: VNCConnection,
                    didCreateFramebuffer framebuffer: VNCFramebuffer) {
        adopt(framebuffer)
    }

    func connection(_ connection: VNCConnection,
                    didResizeFramebuffer framebuffer: VNCFramebuffer) {
        adopt(framebuffer)
    }

    func connection(_ connection: VNCConnection,
                    didUpdateFramebuffer framebuffer: VNCFramebuffer,
                    x: UInt16, y: UInt16,
                    width: UInt16, height: UInt16) {
        // Must happen here and now: after this call the library starts writing the next update.
        guard let frames = currentFrames(), frames.framebuffer === framebuffer else { return }
        frames.take(x: Int(x), y: Int(y), width: Int(width), height: Int(height))
        scheduleRender()
    }

    func connection(_ connection: VNCConnection,
                    didUpdateCursor cursor: VNCCursor) {
        // The app draws its own pointer arrow, so the remote cursor image is not needed.
    }
}

enum SettingsKey {
    static let naturalScrolling = "naturalScrolling"
    static let pointerSpeed = "pointerSpeed"
    static let layoutMode = "layoutMode"
    static let requireBiometrics = "requireBiometrics"
    static let lockOnDisconnect = "lockOnDisconnect"
    static let shareClipboard = "shareClipboard"
    static let haptics = "haptics"
    static let directTouch = "directTouch"
    static let languageShortcut = "languageShortcut"
    static let connectAtLaunch = "connectAtLaunch"
    static let lastMac = "lastMac"
    static let returnAfterText = "returnAfterText"
}
