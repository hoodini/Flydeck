import Foundation

/// The keys that switch the typing language on the Mac. macOS lets people swap them with
/// Spotlight's, so whichever the language does not use belongs to Spotlight.
enum LanguageShortcut: String, CaseIterable, Identifiable {
    case commandSpace, controlSpace

    var id: String { rawValue }

    var title: String { self == .commandSpace ? "⌘ Space" : "⌃ Space" }
    var modifier: Modifier { self == .commandSpace ? .command : .control }
    var spotlightModifier: Modifier { self == .commandSpace ? .control : .command }

    static let standard = LanguageShortcut.commandSpace

    static var current: LanguageShortcut {
        UserDefaults.standard.string(forKey: SettingsKey.languageShortcut).flatMap(Self.init) ?? standard
    }
}
