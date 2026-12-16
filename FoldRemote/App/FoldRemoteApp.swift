import SwiftUI
import LocalAuthentication

@main
struct FoldRemoteApp: App {
    @StateObject private var store = MacStore()
    @StateObject private var appLock = AppLock()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ZStack {
                MacListView()
                    .environmentObject(store)
                    .environmentObject(appLock)
                if appLock.isLocked {
                    LockedView { appLock.unlock() }
                }
            }
            .preferredColorScheme(.dark)
            .tint(Neon.cyan)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background { appLock.lockIfRequired() }
                if newPhase == .active, appLock.isLocked { appLock.unlock() }
            }
        }
    }
}

/// Optional Face ID / Touch ID gate in front of the saved Macs.
final class AppLock: ObservableObject {
    @Published private(set) var isLocked: Bool

    private var isEvaluating = false

    init() {
        isLocked = UserDefaults.standard.bool(forKey: SettingsKey.requireBiometrics)
    }

    func lockIfRequired() {
        if UserDefaults.standard.bool(forKey: SettingsKey.requireBiometrics) {
            isLocked = true
        }
    }

    func unlock() {
        guard isLocked, !isEvaluating else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // No passcode or biometrics set up on this device: nothing to check against.
            isLocked = false
            return
        }
        isEvaluating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Open FoldRemote") { success, _ in
            DispatchQueue.main.async {
                self.isEvaluating = false
                if success { self.isLocked = false }
            }
        }
    }
}

struct LockedView: View {
    let onUnlock: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            ZStack {
                TurningRing(shape: Circle(), lineWidth: 10).blur(radius: 12).opacity(0.8)
                TurningRing(shape: Circle(), lineWidth: 3)
                Image(systemName: "lock.fill").font(.system(size: 32, weight: .light))
            }
            .frame(width: 96, height: 96)
            Text("FoldRemote is locked").font(.title2.weight(.semibold))
            Button("Unlock", action: onUnlock).buttonStyle(NeonPillButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { StudioBackdrop() }
        .foregroundStyle(.white)
    }
}
