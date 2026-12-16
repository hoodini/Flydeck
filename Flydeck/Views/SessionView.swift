import SwiftUI
import RoyalVNCKit
import Combine
import LocalAuthentication

struct SessionView: View {
    @StateObject private var session: RemoteSession
    /// Held without observing it: only `HingeSeam` follows the hinge live.
    @State private var posture = FoldPosture()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage(SettingsKey.layoutMode) private var layoutModeRaw = LayoutMode.auto.rawValue
    @AppStorage(SettingsKey.directTouch) private var directTouch = true
    @AppStorage("showsMacKeyboard") private var showsMacKeyboard = true
    @AppStorage("trackpadHintSeen") private var trackpadHintSeen = false

    @State private var showsSoftwareKeyboard = false
    @State private var showsComposer = false
    @State private var showsPicture = true
    /// False while the screen opens: the safe area still changes then (the status bar hides),
    /// and the parts should simply be in place, not fly there.
    @State private var isSettled = false
    /// The camera cut-out in window coordinates. Nil on devices without one.
    @State private var camera: CGRect?
    /// Top edge of the iPhone keyboard in window coordinates. Nil while it is hidden.
    @State private var keyboardTop: CGFloat?

    init(mac: SavedMac) {
        _session = StateObject(wrappedValue: RemoteSession(mac: mac))
    }

    private var layoutMode: LayoutMode { LayoutMode(rawValue: layoutModeRaw) ?? .auto }

    var body: some View {
        GeometryReader { proxy in
            let fold = FoldGeometry.activeFoldRect(in: proxy)
            let layout = makeLayout(in: proxy, fold: fold)
            ZStack(alignment: .topLeading) {
                StudioBackdrop()

                if let fold {
                    HingeSeam(posture: posture, fold: fold)
                        .placed(fold)
                        .transition(.opacity)
                }

                // One view for the Mac picture in every pose: it moves, it is never rebuilt.
                ScreenView(session: session, directTouchEnabled: directTouch && layout.trackpad != nil)
                    .placed(layout.picture)
                    .opacity(showsPicture ? 1 : 0)
                    .accessibilityHidden(!showsPicture)

                trackpad(layout: layout)

                if let keyboard = layout.keyboard {
                    MacKeyboardView(session: session)
                        .placed(keyboard)
                        .transition(.scale(scale: 0.94).combined(with: .opacity))
                }

                KeyBar(session: session, keySet: layout.keySet, columns: layout.keys.columns)
                    .placed(layout.keys.frame)

                ToolsBar(session: session,
                         showsSoftwareKeyboard: $showsSoftwareKeyboard,
                         showsMacKeyboard: $showsMacKeyboard,
                         layoutModeRaw: $layoutModeRaw,
                         showsPicture: $showsPicture,
                         canShowKeyboard: layout.canShowKeyboard,
                         columns: layout.tools.columns,
                         onCompose: { showsComposer = true },
                         onUnlock: unlockMac,
                         onDisconnect: { dismiss() })
                    .placed(layout.tools.frame)

                // Receives the iPhone keyboard and any physical keyboard. Takes no space.
                KeyCapture(session: session, showsSoftwareKeyboard: showsSoftwareKeyboard,
                           isPaused: showsComposer)
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                    .allowsHitTesting(false)

                statusOverlay(fold: fold, size: proxy.size)
            }
            .animation(reduceMotion || !isSettled ? nil : Neon.move, value: layout)
        }
        .ignoresSafeArea(.keyboard)
        // Asked from a view that fills the whole screen: the system only reports regions
        // that touch the asking view, and the camera lies outside the safe area.
        .background {
            Color.clear
                .onGeometryChange(for: CGRect?.self) { FoldGeometry.cameraRect(in: $0) } action: { camera = $0 }
                .ignoresSafeArea()
        }
        .trackingFoldPosture(posture)
        .sheet(isPresented: $showsComposer) { ComposeView(session: session) }
        .onChange(of: showsPicture) { _, shows in session.setDrawsPictures(shows) }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            session.start()
        }
        .task {
            try? await Task.sleep(for: .seconds(0.8))
            isSettled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            session.stop()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                session.resumeIfNeeded()
            case .background, .inactive:
                session.releaseAllInput()
            @unknown default:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            keyboardTop = frame.height > 0 ? frame.minY : nil
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardTop = nil
        }
    }

    // MARK: - Layout

    private func makeLayout(in proxy: GeometryProxy, fold: CGRect?) -> SessionLayout {
        let remote = session.framebufferSize
        let insets = proxy.safeAreaInsets
        let origin = proxy.frame(in: .global).origin
        var covered: CGFloat = 0
        if showsSoftwareKeyboard, !showsComposer, let keyboardTop {
            covered = max(0, proxy.frame(in: .global).maxY - keyboardTop)
        }
        return SessionLayout.make(
            container: proxy.size,
            fold: fold,
            rail: SessionLayout.rail(container: proxy.size, leading: insets.leading, trailing: insets.trailing,
                                     camera: camera?.offsetBy(dx: -origin.x, dy: -origin.y)),
            mode: layoutMode,
            remoteAspect: remote.height > 0 ? remote.width / remote.height : 16.0 / 10.0,
            wantsKeyboard: showsMacKeyboard,
            showsPicture: showsPicture,
            coveredHeight: covered)
    }

    /// The trackpad surface, or a clear one over the picture when there is no room for it.
    private func trackpad(layout: SessionLayout) -> some View {
        TrackpadView(session: session, isOverlay: layout.trackpad == nil,
                     onFirstTouch: { trackpadHintSeen = true })
            .overlay {
                if layout.trackpad != nil, !trackpadHintSeen { TrackpadHint() }
            }
            .placed(layout.trackpad ?? layout.picture)
    }

    // MARK: - Status

    /// On a folded device the card sits on one half, never across the fold.
    @ViewBuilder
    private func statusOverlay(fold: CGRect?, size: CGSize) -> some View {
        switch session.phase {
        case .connected, .ended:
            EmptyView()
        default:
            ZStack {
                Neon.background.opacity(0.72).ignoresSafeArea()
                SessionStatusView(macName: session.mac.displayName, phase: session.phase,
                                  onRetry: { session.start() }, onClose: { dismiss() })
                    .placed(statusArea(fold: fold, size: size))
            }
            .transition(.opacity)
        }
    }

    private func statusArea(fold: CGRect?, size: CGSize) -> CGRect {
        guard let fold else { return CGRect(origin: .zero, size: size) }
        return fold.width >= fold.height
            ? CGRect(x: 0, y: 0, width: size.width, height: fold.minY)
            : CGRect(x: 0, y: 0, width: fold.minX, height: size.height)
    }

    // MARK: - Unlock

    /// Types the saved Mac password at the Mac's lock screen, after Face ID / Touch ID.
    private func unlockMac() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication,
                               localizedReason: "Type your Mac password on \(session.mac.displayName)") { success, _ in
            guard success else { return }
            DispatchQueue.main.async {
                session.typeSavedPassword()
            }
        }
    }
}

/// Teaches the gestures once. Disappears with the first touch, for good.
private struct TrackpadHint: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "hand.draw").font(.system(size: 26, weight: .light)).foregroundStyle(Neon.cyanText)
            Text("Slide to move, tap to click").font(.subheadline.weight(.medium)).foregroundStyle(.white)
            Text("Two fingers scroll. Hold to drag.").font(.footnote).foregroundStyle(Neon.secondaryText)
        }
        .minimumScaleFactor(0.7)
        .padding(8)
        .allowsHitTesting(false)
    }
}
