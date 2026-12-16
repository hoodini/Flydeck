import Foundation
import UIKit
import RoyalVNCKit

/// The four Mac modifier keys.
enum Modifier: String, CaseIterable, Identifiable, Hashable {
    case command, option, control, shift

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .command: return "⌘"
        case .option: return "⌥"
        case .control: return "⌃"
        case .shift: return "⇧"
        }
    }

    /// RoyalVNCKit remaps command/option to the Apple Remote Desktop variants by itself
    /// when the server is a Mac, so the generic codes are correct here.
    var keyCode: VNCKeyCode {
        switch self {
        case .command: return .command
        case .option: return .option
        case .control: return .control
        case .shift: return .shift
        }
    }
}

/// Keys that have no printable character.
enum SpecialKey: String, CaseIterable, Identifiable {
    case escape, tab, delete, forwardDelete, `return`, space
    case left, right, up, down
    case home, end, pageUp, pageDown
    case f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12

    var id: String { rawValue }

    var label: String {
        switch self {
        case .escape: return "esc"
        case .tab: return "⇥"
        case .delete: return "⌫"
        case .forwardDelete: return "⌦"
        case .return: return "⏎"
        case .space: return "␣"
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        case .home: return "↖"
        case .end: return "↘"
        case .pageUp: return "⇞"
        case .pageDown: return "⇟"
        default: return rawValue.uppercased()
        }
    }

    var keyCode: VNCKeyCode {
        switch self {
        case .escape: return .escape
        case .tab: return .tab
        case .delete: return .delete
        case .forwardDelete: return .forwardDelete
        case .return: return .return
        case .space: return .space
        case .left: return .leftArrow
        case .right: return .rightArrow
        case .up: return .upArrow
        case .down: return .downArrow
        case .home: return .home
        case .end: return .end
        case .pageUp: return .pageUp
        case .pageDown: return .pageDown
        case .f1: return .f1
        case .f2: return .f2
        case .f3: return .f3
        case .f4: return .f4
        case .f5: return .f5
        case .f6: return .f6
        case .f7: return .f7
        case .f8: return .f8
        case .f9: return .f9
        case .f10: return .f10
        case .f11: return .f11
        case .f12: return .f12
        }
    }
}

/// Ready-made Mac actions, sent as the default macOS keyboard shortcuts.
enum MacAction: String, CaseIterable, Identifiable {
    case missionControl, appExpose, spaceLeft, spaceRight
    case spotlight, appSwitcher, showDesktop
    case switchLanguage, previousTab, nextTab
    case copy, paste, cut, undo, selectAll
    case closeWindow, quitApp, screenshot, lockScreen

    var id: String { rawValue }

    var title: String {
        switch self {
        case .missionControl: return "Mission Control"
        case .appExpose: return "App windows"
        case .spaceLeft: return "Desktop to the left"
        case .spaceRight: return "Desktop to the right"
        case .spotlight: return "Spotlight"
        case .appSwitcher: return "Switch app"
        case .showDesktop: return "Show desktop"
        case .switchLanguage: return "Switch language"
        case .previousTab: return "Previous tab"
        case .nextTab: return "Next tab"
        case .copy: return "Copy"
        case .paste: return "Paste"
        case .cut: return "Cut"
        case .undo: return "Undo"
        case .selectAll: return "Select all"
        case .closeWindow: return "Close window"
        case .quitApp: return "Quit app"
        case .screenshot: return "Screenshot tool"
        case .lockScreen: return "Lock screen"
        }
    }

    var systemImage: String {
        switch self {
        case .missionControl: return "rectangle.3.group"
        case .appExpose: return "macwindow.on.rectangle"
        case .spaceLeft: return "arrow.left.to.line"
        case .spaceRight: return "arrow.right.to.line"
        case .spotlight: return "magnifyingglass"
        case .appSwitcher: return "square.on.square"
        case .showDesktop: return "desktopcomputer"
        case .switchLanguage: return "globe"
        case .previousTab: return "chevron.left.square"
        case .nextTab: return "chevron.right.square"
        case .copy: return "doc.on.doc"
        case .paste: return "doc.on.clipboard"
        case .cut: return "scissors"
        case .undo: return "arrow.uturn.backward"
        case .selectAll: return "selection.pin.in.out"
        case .closeWindow: return "xmark.square"
        case .quitApp: return "power"
        case .screenshot: return "camera.viewfinder"
        case .lockScreen: return "lock"
        }
    }

    /// Modifiers held while `key` is pressed.
    var chord: (modifiers: [Modifier], key: VNCKeyCode) {
        switch self {
        case .missionControl: return ([.control], .upArrow)
        case .appExpose: return ([.control], .downArrow)
        case .spaceLeft: return ([.control], .leftArrow)
        case .spaceRight: return ([.control], .rightArrow)
        case .spotlight: return ([LanguageShortcut.current.spotlightModifier], .space)
        case .appSwitcher: return ([.command], .tab)
        case .showDesktop: return ([], .f11)
        case .switchLanguage: return ([LanguageShortcut.current.modifier], .space)
        case .previousTab: return ([.control, .shift], .tab)
        case .nextTab: return ([.control], .tab)
        case .copy: return ([.command], Keysym.code(for: "c"))
        case .paste: return ([.command], Keysym.code(for: "v"))
        case .cut: return ([.command], Keysym.code(for: "x"))
        case .undo: return ([.command], Keysym.code(for: "z"))
        case .selectAll: return ([.command], Keysym.code(for: "a"))
        case .closeWindow: return ([.command], Keysym.code(for: "w"))
        case .quitApp: return ([.command], Keysym.code(for: "q"))
        case .screenshot: return ([.command, .shift], Keysym.code(for: "5"))
        case .lockScreen: return ([.command, .control], Keysym.code(for: "q"))
        }
    }
}

/// Converts characters into X11 "keysyms", the key numbers the VNC protocol uses.
enum Keysym {
    /// Rule of the X11 standard: ASCII and Latin-1 characters use their own code,
    /// every other Unicode character uses 0x01000000 + its Unicode code point.
    static func rawValue(for scalar: Unicode.Scalar) -> UInt32 {
        let value = scalar.value
        if value >= 0x20 && value <= 0x7E { return value }
        if value >= 0xA0 && value <= 0xFF { return value }
        return 0x0100_0000 | value
    }

    static func code(for character: Character) -> VNCKeyCode {
        let scalar = character.unicodeScalars.first ?? " "
        return VNCKeyCode(rawValue(for: scalar))
    }

    /// Splits text into key presses. Newlines become Return, tabs become Tab.
    static func codes(for text: String) -> [VNCKeyCode] {
        var result: [VNCKeyCode] = []
        for character in text {
            if character.isNewline {
                result.append(.return)
            } else if character == "\t" {
                result.append(.tab)
            } else {
                for scalar in character.unicodeScalars {
                    result.append(VNCKeyCode(rawValue(for: scalar)))
                }
            }
        }
        return result
    }
}

/// Maps keys of a physical keyboard paired with the iPhone to VNC key codes.
enum HardwareKeyMap {
    static func modifier(for usage: UIKeyboardHIDUsage) -> VNCKeyCode? {
        switch usage {
        case .keyboardLeftGUI: return .command
        case .keyboardRightGUI: return .rightCommand
        case .keyboardLeftAlt: return .option
        case .keyboardRightAlt: return .rightOption
        case .keyboardLeftControl: return .control
        case .keyboardRightControl: return .rightControl
        case .keyboardLeftShift: return .shift
        case .keyboardRightShift: return .rightShift
        default: return nil
        }
    }

    static func special(for usage: UIKeyboardHIDUsage) -> VNCKeyCode? {
        switch usage {
        case .keyboardEscape: return .escape
        case .keyboardTab: return .tab
        case .keyboardDeleteOrBackspace: return .delete
        case .keyboardDeleteForward: return .forwardDelete
        case .keyboardReturnOrEnter, .keypadEnter: return .return
        case .keyboardSpacebar: return .space
        case .keyboardLeftArrow: return .leftArrow
        case .keyboardRightArrow: return .rightArrow
        case .keyboardUpArrow: return .upArrow
        case .keyboardDownArrow: return .downArrow
        case .keyboardHome: return .home
        case .keyboardEnd: return .end
        case .keyboardPageUp: return .pageUp
        case .keyboardPageDown: return .pageDown
        case .keyboardF1: return .f1
        case .keyboardF2: return .f2
        case .keyboardF3: return .f3
        case .keyboardF4: return .f4
        case .keyboardF5: return .f5
        case .keyboardF6: return .f6
        case .keyboardF7: return .f7
        case .keyboardF8: return .f8
        case .keyboardF9: return .f9
        case .keyboardF10: return .f10
        case .keyboardF11: return .f11
        case .keyboardF12: return .f12
        default: return nil
        }
    }

    /// Key code for any physical key, or nil if the key cannot be mapped.
    static func keyCode(for key: UIKey) -> VNCKeyCode? {
        if let modifier = modifier(for: key.keyCode) { return modifier }
        if let special = special(for: key.keyCode) { return special }
        // Use the character without modifiers so that Cmd+C sends "c" plus a held Command.
        guard let character = key.charactersIgnoringModifiers.lowercased().first else { return nil }
        return Keysym.code(for: character)
    }
}
