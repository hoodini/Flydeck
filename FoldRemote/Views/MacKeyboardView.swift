import SwiftUI
import RoyalVNCKit

/// A Mac keyboard drawn by the app, for the bottom half of the screen.
/// Unlike the iPhone keyboard it has real Mac modifier keys and never covers the picture.
struct MacKeyboardView: View {
    @ObservedObject var session: RemoteSession
    @State private var showsSymbols = false

    private enum Key: Hashable {
        case character(String, shifted: String)
        case special(SpecialKey)
        case modifier(Modifier)
        case symbolsToggle
    }

    private static func letters(_ text: String) -> [Key] {
        text.map { .character(String($0), shifted: String($0).uppercased()) }
    }

    private static let letterRows: [[Key]] = [
        [.character("1", shifted: "!"), .character("2", shifted: "@"), .character("3", shifted: "#"),
         .character("4", shifted: "$"), .character("5", shifted: "%"), .character("6", shifted: "^"),
         .character("7", shifted: "&"), .character("8", shifted: "*"), .character("9", shifted: "("),
         .character("0", shifted: ")"), .special(.delete)],
        letters("qwertyuiop"),
        letters("asdfghjkl") + [.special(.return)],
        [.modifier(.shift)] + letters("zxcvbnm") + [.character(",", shifted: "<"), .character(".", shifted: ">")]
    ]

    private static let symbolRows: [[Key]] = [
        [.character("-", shifted: "_"), .character("=", shifted: "+"), .character("[", shifted: "{"),
         .character("]", shifted: "}"), .character("\\", shifted: "|"), .character(";", shifted: ":"),
         .character("'", shifted: "\""), .character("/", shifted: "?"), .character("`", shifted: "~"),
         .special(.delete)],
        [.special(.f1), .special(.f2), .special(.f3), .special(.f4), .special(.f5), .special(.f6)],
        [.special(.f7), .special(.f8), .special(.f9), .special(.f10), .special(.f11), .special(.f12)],
        [.modifier(.shift), .special(.home), .special(.end), .special(.pageUp), .special(.pageDown),
         .special(.forwardDelete), .special(.return)]
    ]

    private static let bottomRow: [Key] = [
        .symbolsToggle, .modifier(.control), .modifier(.option), .modifier(.command),
        .special(.space),
        .special(.left), .special(.down), .special(.up), .special(.right)
    ]

    private var shiftActive: Bool {
        session.modifiers.armed.contains(.shift) || session.modifiers.locked.contains(.shift)
    }

    var body: some View {
        GeometryReader { proxy in
            let rows = (showsSymbols ? Self.symbolRows : Self.letterRows) + [Self.bottomRow]
            let spacing: CGFloat = 4
            let rowHeight = max(24, (proxy.size.height - spacing * CGFloat(rows.count - 1)) / CGFloat(rows.count))
            VStack(spacing: spacing) {
                ForEach(rows.indices, id: \.self) { rowIndex in
                    HStack(spacing: spacing) {
                        ForEach(rows[rowIndex], id: \.self) { key in
                            keyButton(key)
                                .frame(width: key == .special(.space) ? max(84, proxy.size.width * 0.3) : nil)
                        }
                    }
                    .frame(height: rowHeight)
                }
            }
        }
    }

    @ViewBuilder
    private func keyButton(_ key: Key) -> some View {
        switch key {
        case .character(let normal, let shifted):
            KeyCap(label: shiftActive ? shifted : normal) {
                // The Mac applies Shift itself: send the base character with Shift held.
                session.tap(Keysym.code(for: Character(normal)))
            }
        case .special(let special):
            KeyCap(label: special == .space ? "" : special.label, systemImage: special.systemImage,
                   spokenLabel: special.spokenLabel) {
                session.tap(special.keyCode)
            }
        case .modifier(let modifier):
            KeyCap(label: modifier.symbol, systemImage: modifier.systemImage, spokenLabel: modifier.spokenLabel,
                   isActive: session.modifiers.armed.contains(modifier),
                   isLocked: session.modifiers.locked.contains(modifier),
                   onRelease: { session.modifierReleased(modifier) }) {
                session.modifierPressed(modifier)
            }
        case .symbolsToggle:
            KeyCap(label: showsSymbols ? "ABC" : "#+=", spokenLabel: showsSymbols ? "Letters" : "Symbols",
                   isActive: showsSymbols) {
                showsSymbols.toggle()
            }
        }
    }
}
