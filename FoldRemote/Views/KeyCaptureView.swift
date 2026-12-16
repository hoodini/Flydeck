import SwiftUI
import RoyalVNCKit
import UIKit

/// Invisible view that receives keyboard input and forwards it to the Mac.
/// - iPhone on-screen keyboard: text arrives through `insertText` / `deleteBackward`.
/// - Physical keyboard paired with the iPhone: every key press and release is forwarded
///   as-is, so shortcuts such as Cmd+Tab work and nothing is typed twice.
struct KeyCapture: UIViewRepresentable {
    let session: RemoteSession
    /// Whether the iPhone on-screen keyboard should be visible.
    var showsSoftwareKeyboard: Bool
    /// True while another text field needs the keyboard.
    var isPaused = false

    func makeUIView(context: Context) -> KeyCaptureUIView {
        let view = KeyCaptureUIView()
        view.session = session
        return view
    }

    func updateUIView(_ uiView: KeyCaptureUIView, context: Context) {
        uiView.session = session
        guard !isPaused else { return }
        uiView.setSoftwareKeyboardVisible(showsSoftwareKeyboard)
    }

    static func dismantleUIView(_ uiView: KeyCaptureUIView, coordinator: ()) {
        uiView.resignFirstResponder()
    }
}

final class KeyCaptureUIView: UIView, UIKeyInput {
    weak var session: RemoteSession?

    private var softwareKeyboardVisible = false
    /// An empty input view keeps this view first responder (so a physical keyboard still
    /// works) while the on-screen keyboard stays hidden.
    private let emptyInputView = UIView(frame: .zero)

    // UITextInputTraits: plain typing, no corrections, because the Mac decides what the text means.
    var autocorrectionType: UITextAutocorrectionType = .no
    var autocapitalizationType: UITextAutocapitalizationType = .none
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    var smartInsertDeleteType: UITextSmartInsertDeleteType = .no
    var keyboardAppearance: UIKeyboardAppearance = .dark

    override var canBecomeFirstResponder: Bool { true }

    /// While a text view is active, iOS takes three-finger swipes for undo and redo.
    /// Here they belong to the Mac.
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    override var inputView: UIView? {
        softwareKeyboardVisible ? nil : emptyInputView
    }

    func setSoftwareKeyboardVisible(_ visible: Bool) {
        let changed = visible != softwareKeyboardVisible
        softwareKeyboardVisible = visible
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil else { return }
            if !self.isFirstResponder {
                self.becomeFirstResponder()
            } else if changed {
                self.reloadInputViews()
            }
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            DispatchQueue.main.async { [weak self] in self?.becomeFirstResponder() }
        }
    }

    // MARK: - UIKeyInput (on-screen keyboard)

    var hasText: Bool { true }

    func insertText(_ text: String) {
        session?.type(text)
    }

    func deleteBackward() {
        session?.tap(.delete)
    }

    // MARK: - Physical keyboard

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var unhandled = Set<UIPress>()
        for press in presses {
            if let key = press.key, let code = HardwareKeyMap.keyCode(for: key) {
                session?.keyDown(code)
            } else {
                unhandled.insert(press)
            }
        }
        if !unhandled.isEmpty { super.pressesBegan(unhandled, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var unhandled = Set<UIPress>()
        for press in presses {
            if let key = press.key, let code = HardwareKeyMap.keyCode(for: key) {
                session?.keyUp(code)
            } else {
                unhandled.insert(press)
            }
        }
        if !unhandled.isEmpty { super.pressesEnded(unhandled, with: event) }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        // The system took the keys away (for example Cmd+Tab to another app): release everything.
        session?.releaseAllInput()
        super.pressesCancelled(presses, with: event)
    }
}
