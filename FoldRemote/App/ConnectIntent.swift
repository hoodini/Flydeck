import AppIntents

/// A wish to connect that came from outside the home screen: Siri, Shortcuts, the Action
/// button, or the "connect when the app opens" setting. The home screen acts on it.
@MainActor
final class LaunchRequest: ObservableObject {
    static let shared = LaunchRequest()

    @Published var wantsConnection = UserDefaults.standard.bool(forKey: SettingsKey.connectAtLaunch)
}

struct ConnectIntent: AppIntent {
    static let title: LocalizedStringResource = "Connect to my Mac"
    static let description = IntentDescription("Opens the Mac you used last.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        LaunchRequest.shared.wantsConnection = true
        return .result()
    }
}

struct FoldRemoteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ConnectIntent(),
                    phrases: ["Connect to my Mac with \(.applicationName)", "Open my Mac in \(.applicationName)"],
                    shortTitle: "Connect to my Mac", systemImageName: "desktopcomputer")
    }
}
