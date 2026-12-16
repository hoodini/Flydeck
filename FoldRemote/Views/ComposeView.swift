import SwiftUI

/// Write or dictate with everything the iPhone keyboard offers (microphone, corrections, any
/// language), read it once more, and only then send it to the Mac.
struct ComposeView: View {
    let session: RemoteSession
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKey.returnAfterText) private var returnAfterText = false
    @State private var text = ""
    @FocusState private var isFocused: Bool

    /// On iPad a sheet with a fixed height never finishes its layout once the keyboard
    /// appears (iPadOS 27.3) and the app freezes, so there it opens at full height.
    private var detents: Set<PresentationDetent> {
        UIDevice.current.userInterfaceIdiom == .pad ? [.large] : [.height(270), .large]
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Write, or tap the microphone", text: $text, axis: .vertical)
                    .font(.title3)
                    .lineLimit(2...6)
                    .focused($isFocused)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Neon.panelRaised))
                Toggle("Press Return after the text", isOn: $returnAfterText)
                    .font(.subheadline)
                    .tint(Neon.cyan)
                Spacer(minLength: 0)
            }
            .padding(16)
            .foregroundStyle(.white)
            .background { StudioBackdrop() }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationTitle("Send text to the Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        session.type(text)
                        if returnAfterText { session.tap(.return) }
                        dismiss()
                    }
                    .disabled(text.isEmpty)
                }
            }
        }
        .presentationDetents(detents)
        .onAppear { isFocused = true }
    }
}
