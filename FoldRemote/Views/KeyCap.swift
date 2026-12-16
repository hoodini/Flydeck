import SwiftUI
import UIKit

/// One key. Fires on touch-down like a real keyboard, with a light tap.
/// With a caption, the symbol sits above a word that says what the key does.
/// An armed modifier glows with the neon outline, a locked one is solid white.
struct KeyCap: View {
    let label: String
    var systemImage: String?
    var caption: String?
    var spokenLabel: String?
    var isActive = false
    var isLocked = false
    var onRelease: () -> Void = {}
    let action: () -> Void

    @GestureState private var isPressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)

    var body: some View {
        face
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(isLocked ? Color.black : .white)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .overlay(shape.strokeBorder(Neon.gradient, lineWidth: 1.5).opacity(isPressed || isActive ? 1 : 0))
            .shadow(color: Neon.violetBright.opacity(isActive ? 0.55 : 0), radius: 8)
            .scaleEffect(isPressed && !reduceMotion ? 0.93 : 1)
            // Instant on the way down, soft on the way back.
            .animation(isPressed ? nil : .spring(duration: 0.28, bounce: 0.3), value: isPressed)
            .animation(.easeOut(duration: 0.15), value: isActive)
            .animation(.easeOut(duration: 0.15), value: isLocked)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($isPressed) { _, pressed, _ in pressed = true })
            .onChange(of: isPressed) { _, pressed in
                if pressed { press() } else { onRelease() }
            }
            .onDisappear { if isPressed { onRelease() } }
            .accessibilityElement()
            .accessibilityLabel(spokenLabel ?? label)
            .accessibilityValue(isLocked ? "Locked" : isActive ? "On" : "")
            .accessibilityAddTraits(.isKeyboardKey)
            .accessibilityAction {
                action()
                onRelease()
            }
    }

    @ViewBuilder
    private var face: some View {
        if let systemImage, let caption {
            VStack(spacing: 2) {
                Image(systemName: systemImage).font(.system(size: 15, weight: .medium)).frame(height: 18)
                Text(caption).font(.system(size: 10, weight: .semibold)).foregroundStyle(Neon.secondaryText)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 2)
        } else if let systemImage {
            Image(systemName: systemImage).font(.system(size: 16, weight: .medium))
        } else {
            Text(label)
                .font(.system(size: 17, weight: .medium))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 5)
        }
    }

    private var fill: Color {
        if isLocked { return .white }
        return isPressed || isActive ? Color(hex: 0x2A2A58) : Neon.panelRaised
    }

    private func press() {
        if UserDefaults.standard.object(forKey: SettingsKey.haptics) as? Bool ?? true {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        action()
    }
}

extension Modifier {
    var systemImage: String { rawValue }          // "command", "option", "control", "shift"
    var spokenLabel: String { rawValue.capitalized }
}

extension SpecialKey {
    /// A symbol where the plain character is too small to read.
    var systemImage: String? {
        switch self {
        case .tab: return "arrow.right.to.line"
        case .delete: return "delete.left"
        case .forwardDelete: return "delete.right"
        case .return: return "return"
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .home: return "arrow.up.left"
        case .end: return "arrow.down.right"
        case .pageUp: return "arrow.up.to.line"
        case .pageDown: return "arrow.down.to.line"
        default: return nil
        }
    }

    var spokenLabel: String {
        switch self {
        case .escape: return "Escape"
        case .forwardDelete: return "Forward delete"
        case .pageUp: return "Page up"
        case .pageDown: return "Page down"
        default: return rawValue.capitalized
        }
    }
}
