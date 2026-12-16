import SwiftUI

/// Links the App Store asks for, and the licences of the code inside the app.
struct AboutSection: View {
    private static let repository = "https://github.com/hoodini/Flydeck"

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        Section {
            link("Guide and help", "\(Self.repository)/blob/main/docs/GUIDE.md")
            link("Privacy policy", "\(Self.repository)/blob/main/PRIVACY.md")
            link("Source code", Self.repository)
            NavigationLink("Third-party licences") { ThirdPartyNoticesView() }
            link("Made by YUV.AI", "https://yuv.ai")
            LabeledContent("Version", value: version)
        } header: {
            Text("About")
        } footer: {
            Text("Screen Sharing protects your sign-in, but the picture and the keys travel without encryption. Use a Wi-Fi you trust, and a VPN away from home.")
        }
    }

    private func link(_ title: String, _ address: String) -> some View {
        Link(title, destination: URL(string: address)!)
    }
}

private struct ThirdPartyNoticesView: View {
    private var text: String {
        guard let url = Bundle.main.url(forResource: "ThirdPartyNotices", withExtension: "txt") else { return "" }
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.footnote)
                .foregroundStyle(Neon.secondaryText)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
        }
        .background { StudioBackdrop() }
        .navigationTitle("Third-party licences")
        .navigationBarTitleDisplayMode(.inline)
    }
}
