import SwiftUI

/// Home screen: saved Macs, Macs found on the Wi-Fi, and settings.
struct MacListView: View {
    @EnvironmentObject private var store: MacStore
    @EnvironmentObject private var appLock: AppLock
    @ObservedObject private var launch = LaunchRequest.shared
    @StateObject private var discovery = MacDiscovery()
    /// Held without observing it: only `HingeSeam` follows the hinge live.
    @State private var posture = FoldPosture()
    @Namespace private var transition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var editing: SavedMac?
    @State private var connectingTo: SavedMac?
    @State private var showsSettings = false
    @State private var hasArrived = false

    private static let headerHeight: CGFloat = 56

    private var unsaved: [DiscoveredMac] {
        discovery.macs.filter { found in !store.macs.contains { $0.host == found.host } }
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let fold = FoldGeometry.activeFoldRect(in: proxy)
                let layout = HomeLayout.make(container: proxy.size, fold: fold)
                ZStack(alignment: .topLeading) {
                    if let fold {
                        HingeSeam(posture: posture, fold: fold)
                            .placed(fold)
                            .transition(.opacity)
                    }
                    pane {
                        header
                        macs(isWide: layout.usesWideCards(macCount: store.macs.count))
                        if layout.nearby == nil { nearby.padding(.top, 20) }
                    }
                    // Cards that scroll towards a fold fade out before it.
                    .mask {
                        VStack(spacing: 0) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: layout.isStacked ? 28 : 0)
                        }
                        .ignoresSafeArea()
                    }
                    .placed(layout.macs)

                    if let frame = layout.nearby {
                        pane {
                            // Beside the Macs, start level with the first card.
                            if !layout.isStacked { Color.clear.frame(height: Self.headerHeight) }
                            nearby
                        }
                        .placed(frame)
                        .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : Neon.move, value: layout)
            }
            .background { StudioBackdrop() }
            .trackingFoldPosture(posture)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                        .tint(.white)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = SavedMac() } label: { Label("Add a Mac", systemImage: "plus") }
                        .tint(.white)
                }
            }
            .sheet(item: $editing) { mac in
                EditMacView(mac: mac)
            }
            .sheet(isPresented: $showsSettings) {
                SettingsView()
            }
            .fullScreenCover(item: $connectingTo) { mac in
                ZStack {
                    SessionView(mac: mac)
                    // This cover lies above the app's own lock screen, so it needs one too.
                    if appLock.isLocked { LockedView { appLock.unlock() } }
                }
                .zoomsFrom(id: mac.id, in: transition)
                .onAppear { UserDefaults.standard.set(mac.id.uuidString, forKey: SettingsKey.lastMac) }
            }
            .onAppear {
                discovery.start()
                withAnimation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.18)) { hasArrived = true }
            }
            .onDisappear { discovery.stop() }
            .onAppear(perform: connectIfAsked)
            .onChange(of: launch.wantsConnection) { connectIfAsked() }
            .onChange(of: appLock.isLocked) { connectIfAsked() }
        }
    }

    /// Siri, Shortcuts or the launch setting asked for the last Mac. Never before Face ID.
    private func connectIfAsked() {
        guard launch.wantsConnection, !appLock.isLocked else { return }
        launch.wantsConnection = false
        guard connectingTo == nil else { return }
        let last = UserDefaults.standard.string(forKey: SettingsKey.lastMac)
        guard let mac = store.macs.first(where: { $0.id.uuidString == last }) ?? store.macs.first else { return }
        editing = nil
        showsSettings = false
        connectingTo = mac
    }

    private func pane<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12, content: content)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .offset(y: hasArrived || reduceMotion ? 0 : 28)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var header: some View {
        (Text("Fold").foregroundStyle(.white) + Text("Remote").foregroundStyle(Neon.gradient))
            .font(.system(size: 38, weight: .semibold))
            .tracking(-1.4)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(height: Self.headerHeight - 12, alignment: .center)
            .padding(.leading, 4)
            .accessibilityLabel("FoldRemote")
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - My Macs

    @ViewBuilder
    private func macs(isWide: Bool) -> some View {
        if store.macs.isEmpty {
            WelcomeCard { editing = SavedMac() }
        } else {
            // A single Mac gets the whole width; more of them share it.
            let column = store.macs.count == 1
                ? GridItem(.flexible())
                : GridItem(.adaptive(minimum: isWide ? 370 : 290), spacing: 16)
            LazyVGrid(columns: [column], alignment: .leading, spacing: 16) {
                ForEach(store.macs) { mac in
                    MacCard(mac: mac,
                            isNearby: discovery.macs.contains { $0.host == mac.host },
                            isMain: mac.id == store.macs.first?.id,
                            isWide: isWide,
                            transition: transition,
                            onConnect: { connectingTo = mac },
                            onEdit: { editing = mac },
                            onDelete: { withAnimation(Neon.move) { store.delete(mac) } })
                }
            }
        }
    }

    // MARK: - On this Wi-Fi

    private var nearby: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Found on this Wi-Fi")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            if unsaved.isEmpty {
                HStack(spacing: 14) {
                    TurningRing(shape: Circle(), lineWidth: 2.5).frame(width: 26, height: 26)
                    Text("Looking for other Macs with Screen Sharing on.")
                        .font(.subheadline)
                        .foregroundStyle(Neon.secondaryText)
                }
                .padding(.horizontal, 4)
                .frame(minHeight: 52)
            }
            ForEach(unsaved) { found in
                Button {
                    editing = SavedMac(name: found.name, host: found.host, port: found.port)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "desktopcomputer")
                            .font(.system(size: 20, weight: .light))
                            .frame(width: 28)
                        Text(found.name)
                            .font(.body.weight(.medium))
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text("Add").font(.subheadline.weight(.semibold)).foregroundStyle(Neon.cyanText)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 60)
                    .contentShape(Rectangle())
                }
                .buttonStyle(CardButtonStyle(cornerRadius: 20))
                .accessibilityLabel("Add \(found.name)")
            }
        }
        .animation(reduceMotion ? nil : Neon.move, value: unsaved.map(\.id))
    }
}

/// Shown until the first Mac is saved.
private struct WelcomeCard: View {
    let onAdd: () -> Void

    private let steps = [
        "On the Mac: System Settings \u{2192} General \u{2192} Sharing \u{2192} turn on Screen Sharing.",
        "Add the Mac. On the same Wi-Fi it appears by itself.",
        "Away from home: install Tailscale (or your own VPN) on both devices and use the Mac's address there."
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Control your Mac from here").font(.title2.weight(.semibold)).foregroundStyle(.white)
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text("\(index + 1)").font(.headline.monospacedDigit()).foregroundStyle(Neon.cyanText)
                        .frame(minWidth: 14, alignment: .leading)
                    Text(step).font(.subheadline).foregroundStyle(Neon.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Button("Add a Mac", action: onAdd).buttonStyle(NeonPillButtonStyle()).padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Neon.panel))
    }
}

extension View {
    /// Sheets with a form: studio black behind, panels for the groups.
    func studioForm() -> some View {
        scrollContentBackground(.hidden)
            .background { StudioBackdrop() }
            .toolbarBackground(.hidden, for: .navigationBar)
    }
}

/// Add or edit one Mac.
struct EditMacView: View {
    @EnvironmentObject private var store: MacStore
    @Environment(\.dismiss) private var dismiss

    @State var mac: SavedMac
    @State private var password = ""
    @State private var portText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Mac") {
                    field("Name") { TextField("Name", text: $mac.name, prompt: hint("Optional")) }
                    field("Address") {
                        TextField("Address", text: $mac.host, prompt: hint("IP or host name"))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                    }
                    field("Port") {
                        TextField("Port", text: $portText, prompt: hint("5900")).keyboardType(.numberPad)
                    }
                }
                .listRowBackground(Neon.panelRaised)
                Section {
                    field("User name") {
                        TextField("Mac user name", text: $mac.username, prompt: hint("On the Mac"))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    field("Password") {
                        SecureField("Mac password", text: $password, prompt: hint("On the Mac"))
                    }
                } header: {
                    Text("Mac account")
                } footer: {
                    Text("The password is kept only in this device's Keychain and is sent only to your Mac. Leave it empty to keep the saved one.")
                }
                .listRowBackground(Neon.panelRaised)
            }
            .studioForm()
            .navigationTitle(mac.host.isEmpty ? "Add a Mac" : mac.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        mac.host = mac.host.trimmingCharacters(in: .whitespacesAndNewlines)
                        mac.port = Int(portText) ?? 5900
                        store.save(mac, password: password)
                        dismiss()
                    }
                    .disabled(mac.host.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { portText = mac.port == 5900 ? "" : String(mac.port) }
        }
    }

    /// The label stays visible after the field is filled.
    private func field<Field: View>(_ label: String, @ViewBuilder input: () -> Field) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .foregroundStyle(Neon.secondaryText)
                .frame(width: 92, alignment: .leading)
                .accessibilityHidden(true)
            input().foregroundStyle(.white)
        }
    }

    private func hint(_ text: String) -> Text {
        Text(text).foregroundStyle(Neon.secondaryText.opacity(0.6))
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage(SettingsKey.pointerSpeed) private var pointerSpeed = 1.0
    @AppStorage(SettingsKey.naturalScrolling) private var naturalScrolling = true
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.directTouch) private var directTouch = true
    @AppStorage(SettingsKey.layoutMode) private var layoutModeRaw = LayoutMode.auto.rawValue
    @AppStorage(SettingsKey.languageShortcut) private var languageShortcut = LanguageShortcut.standard
    @AppStorage(SettingsKey.requireBiometrics) private var requireBiometrics = false
    @AppStorage(SettingsKey.lockOnDisconnect) private var lockOnDisconnect = false
    @AppStorage(SettingsKey.shareClipboard) private var shareClipboard = false
    @AppStorage(SettingsKey.connectAtLaunch) private var connectAtLaunch = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Trackpad") {
                    VStack(alignment: .leading) {
                        Text("Pointer speed")
                        Slider(value: $pointerSpeed, in: 0.4...2.5) {
                            Text("Pointer speed")
                        } minimumValueLabel: {
                            Image(systemName: "tortoise").foregroundStyle(Neon.secondaryText)
                        } maximumValueLabel: {
                            Image(systemName: "hare").foregroundStyle(Neon.secondaryText)
                        }
                    }
                    Toggle("Natural scrolling", isOn: $naturalScrolling)
                    Toggle("Tap feedback (haptics)", isOn: $haptics)
                    Toggle("Tap directly on the Mac picture", isOn: $directTouch)
                }
                .listRowBackground(Neon.panelRaised)
                Section {
                    Picker("Switch language with", selection: $languageShortcut) {
                        ForEach(LanguageShortcut.allCases) { Text($0.title).tag($0) }
                    }
                } header: {
                    Text("Keyboard")
                } footer: {
                    Text("Use the same keys as your Mac: System Settings, Keyboard, Keyboard Shortcuts, Input Sources. The Spotlight button uses the other one.")
                }
                .listRowBackground(Neon.panelRaised)
                Section {
                    Toggle("Connect when the app opens", isOn: $connectAtLaunch)
                } header: {
                    Text("Connection")
                } footer: {
                    Text("Opens the Mac you used last. Siri can do it too: \"Connect to my Mac with FoldRemote\".")
                }
                .listRowBackground(Neon.panelRaised)
                Section("Layout") {
                    Picker("Arrangement", selection: $layoutModeRaw) {
                        ForEach(LayoutMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                }
                .listRowBackground(Neon.panelRaised)
                Section {
                    Toggle("Require Face ID / Touch ID to open", isOn: $requireBiometrics)
                    Toggle("Lock the Mac when I disconnect", isOn: $lockOnDisconnect)
                    Toggle("Share clipboard with the Mac", isOn: $shareClipboard)
                } header: {
                    Text("Privacy")
                } footer: {
                    Text("FoldRemote has no account, no analytics and no servers. It talks only to your Mac.")
                }
                .listRowBackground(Neon.panelRaised)
                AboutSection()
                    .listRowBackground(Neon.panelRaised)
            }
            .tint(Neon.cyan)
            .studioForm()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
