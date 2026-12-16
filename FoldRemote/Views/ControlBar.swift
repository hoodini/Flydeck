import SwiftUI
import RoyalVNCKit

/// Lays out equally sized buttons in rows, following `SessionLayout.Bar`.
private struct ButtonGrid<Item, Content: View>: View {
    let items: [Item]
    let columns: Int
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        let rows = stride(from: 0, to: items.count, by: max(1, columns)).map { $0 }
        VStack(spacing: SessionLayout.gap) {
            ForEach(rows, id: \.self) { start in
                HStack(spacing: SessionLayout.gap) {
                    ForEach(start..<(start + columns), id: \.self) { index in
                        if index < items.count {
                            content(items[index])
                        } else {
                            Color.clear
                        }
                    }
                }
            }
        }
    }
}

/// The keys next to the trackpad: Mac modifiers, the most used keys, and one key for each of
/// the most used shortcuts. A keyboard on screen replaces the keys it already has.
struct KeyBar: View {
    @ObservedObject var session: RemoteSession
    let keySet: SessionLayout.KeySet
    let columns: Int

    private enum Item {
        case modifier(Modifier), special(SpecialKey), action(MacAction)
    }

    private var items: [Item] {
        switch keySet {
        case .full:
            return [.modifier(.command), .modifier(.option), .modifier(.control), .modifier(.shift),
                    .special(.escape), .special(.tab), .special(.delete),
                    .action(.switchLanguage), .action(.cut), .action(.copy), .action(.paste),
                    .action(.previousTab), .action(.nextTab), .special(.return)]
        case .typing:
            return [.modifier(.command), .modifier(.option), .modifier(.control), .special(.escape),
                    .special(.tab), .action(.switchLanguage), .action(.copy), .action(.paste)]
        case .shortcuts:
            return [.special(.escape), .special(.tab), .action(.switchLanguage), .action(.cut),
                    .action(.copy), .action(.paste), .action(.previousTab), .action(.nextTab)]
        }
    }

    var body: some View {
        ButtonGrid(items: items, columns: columns) { item in
            switch item {
            case .modifier(let modifier):
                KeyCap(label: modifier.symbol, systemImage: modifier.systemImage, spokenLabel: modifier.spokenLabel,
                       isActive: session.modifiers.armed.contains(modifier),
                       isLocked: session.modifiers.locked.contains(modifier),
                       onRelease: { session.modifierReleased(modifier) }) { session.modifierPressed(modifier) }
            case .special(let key):
                KeyCap(label: key.label, systemImage: key.systemImage, spokenLabel: key.spokenLabel) { session.tap(key.keyCode) }
            case .action(let action):
                KeyCap(label: action.title, systemImage: action.systemImage, caption: action.caption,
                       spokenLabel: action.title) { session.perform(action) }
            }
        }
    }
}

private extension MacAction {
    /// The short word under the symbol in the key bar.
    var caption: String? {
        switch self {
        case .switchLanguage: return "Lang"
        case .cut: return "Cut"
        case .copy: return "Copy"
        case .paste: return "Paste"
        case .previousTab, .nextTab: return "Tab"
        default: return nil
        }
    }
}

/// Everything that is not a key: the two keyboards, Mac actions, picture, session, and the way out.
/// A row, a block or a vertical rail beside the camera, depending on `columns`.
struct ToolsBar: View {
    @ObservedObject var session: RemoteSession
    @Binding var showsSoftwareKeyboard: Bool
    @Binding var showsMacKeyboard: Bool
    @Binding var layoutModeRaw: String
    @Binding var showsPicture: Bool
    let canShowKeyboard: Bool
    let columns: Int
    var onCompose: () -> Void
    var onUnlock: () -> Void
    var onDisconnect: () -> Void

    private enum Tool { case type, macKeyboard, actions, picture, session, disconnect }

    private var tools: [Tool] {
        canShowKeyboard ? [.type, .macKeyboard, .actions, .picture, .session, .disconnect]
                        : [.type, .actions, .picture, .session, .disconnect]
    }

    var body: some View {
        ButtonGrid(items: tools, columns: columns) { tool in
            switch tool {
            case .type:
                toggle("Type with the iPhone keyboard", "character.cursor.ibeam", isOn: $showsSoftwareKeyboard)
            case .macKeyboard:
                toggle("Mac keyboard", "keyboard", isOn: $showsMacKeyboard)
            case .actions:
                actionsMenu
            case .picture:
                pictureMenu
            case .session:
                sessionMenu
            case .disconnect:
                Button(action: onDisconnect) { icon("xmark") }
                    .accessibilityLabel("Disconnect")
            }
        }
        .padding(SessionLayout.toolsPadding)
        .neonGlass(cornerRadius: 26)
    }

    private func icon(_ systemImage: String, isOn: Bool = false) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(isOn ? Color.black : .white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Capsule().fill(.white).opacity(isOn ? 1 : 0).padding(2))
            .contentShape(Rectangle())
    }

    private func toggle(_ title: String, _ systemImage: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: { icon(systemImage, isOn: isOn.wrappedValue) }
            .accessibilityLabel(title)
            .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
    }

    private var actionsMenu: some View {
        Menu {
            Button(action: onCompose) { Label("Write or dictate text", systemImage: "waveform") }
            Section("Mac") {
                ForEach([MacAction.missionControl, .appExpose, .spotlight, .appSwitcher, .switchLanguage,
                         .spaceLeft, .spaceRight, .showDesktop]) { actionButton($0) }
            }
            Section("Edit") {
                ForEach([MacAction.copy, .paste, .cut, .undo, .selectAll, .closeWindow, .screenshot]) { actionButton($0) }
                Button { session.typeClipboard() } label: {
                    Label("Type iPhone clipboard", systemImage: "arrow.right.doc.on.clipboard")
                }
            }
        } label: { icon("macwindow.on.rectangle") }
            .accessibilityLabel("Mac actions")
    }

    private func actionButton(_ action: MacAction) -> some View {
        Button { session.perform(action) } label: { Label(action.title, systemImage: action.systemImage) }
    }

    private var pictureMenu: some View {
        Menu {
            Button { session.setZoom(1) } label: { Label("Fit whole screen", systemImage: "arrow.down.right.and.arrow.up.left") }
            Button { session.setZoom(2) } label: { Label("Zoom 2×", systemImage: "plus.magnifyingglass") }
            Button { session.setZoom(3.5) } label: { Label("Zoom 3.5×", systemImage: "plus.magnifyingglass") }
            Toggle(isOn: $showsPicture) { Label("Show the Mac screen", systemImage: "display") }
            Picker("Layout", selection: $layoutModeRaw) {
                ForEach(LayoutMode.allCases) { mode in
                    Text(mode.title).tag(mode.rawValue)
                }
            }
        } label: { icon("plus.magnifyingglass") }
            .accessibilityLabel("Picture and layout")
    }

    private var sessionMenu: some View {
        Menu {
            Button(action: onUnlock) { Label("Unlock Mac (type password)", systemImage: "faceid") }
            Button { session.perform(.lockScreen) } label: { Label("Lock Mac", systemImage: "lock") }
            Button { session.releaseAllInput() } label: { Label("Release all keys", systemImage: "hand.raised") }
        } label: { icon("lock") }
            .accessibilityLabel("Lock and unlock")
    }
}
