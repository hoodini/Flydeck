import SwiftUI

/// One saved Mac: a small lit screen, its name, and the way in.
struct MacCard: View {
    let mac: SavedMac
    /// The Mac answers on this Wi-Fi right now.
    let isNearby: Bool
    /// The main card of the screen carries the turning ring.
    let isMain: Bool
    let isWide: Bool
    let transition: Namespace.ID
    let onConnect: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var asksToDelete = false

    var body: some View {
        Button(action: onConnect) {
            let layout = isWide
                ? AnyLayout(HStackLayout(spacing: 20))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            layout {
                MacScreenArt(seed: mac.id)
                    .zoomSource(id: mac.id, in: transition)
                    .frame(minWidth: isWide ? 150 : nil, maxWidth: isWide ? 320 : .infinity)
                details
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(CardButtonStyle())
        .accessibilityLabel("Connect to \(mac.displayName)")
        .accessibilityValue(isNearby ? "On this Wi-Fi" : "")
        .accessibilityAction(named: "Edit", onEdit)
        .accessibilityAction(named: "Delete") { asksToDelete = true }
        .overlay(alignment: .topTrailing) { menu.padding(isWide ? 8 : 18) }
        .contextMenu { actions }
        .confirmationDialog("Delete \(mac.displayName)?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
        } message: {
            Text("Its saved password is deleted from this device too.")
        }
    }

    private var details: some View {
        let layout = isWide
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(mac.displayName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(isWide ? 2 : 1)
                HStack(spacing: 6) {
                    if isNearby {
                        Circle().fill(Neon.cyan).frame(width: 7, height: 7)
                            .shadow(color: Neon.cyan, radius: 4)
                    }
                    Text(isNearby ? "On this Wi-Fi" : mac.name.isEmpty ? "Screen Sharing" : mac.host)
                        .lineLimit(1)
                }
                .font(.subheadline)
                .foregroundStyle(isNearby ? Neon.cyanText : Neon.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ConnectPill(hasRing: isMain)
        }
        .padding(.horizontal, 6)
        .padding(.bottom, isWide ? 0 : 4)
    }

    private var menu: some View {
        Menu { actions } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Neon.panel.opacity(0.6)))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Options for \(mac.displayName)")
    }

    @ViewBuilder
    private var actions: some View {
        Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
            .tint(.white)
        Button(role: .destructive) { asksToDelete = true } label: { Label("Delete", systemImage: "trash") }
            .tint(.red)
    }
}

/// Looks like the main button; the whole card is what gets tapped.
private struct ConnectPill: View {
    let hasRing: Bool

    var body: some View {
        Text("Connect")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(hasRing ? .black : .white)
            .padding(.horizontal, 20)
            .frame(minHeight: 42)
            .background(Capsule().fill(hasRing ? .white : Neon.panelRaised))
            .background {
                if hasRing { TurningRing(shape: Capsule(), lineWidth: 6).blur(radius: 5).padding(-3) }
            }
            .fixedSize()
    }
}

/// A panel that sinks a little and lights its edge while it is touched.
struct CardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 26
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .background(shape.fill(Neon.panel))
            .overlay(shape.strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .overlay(shape.strokeBorder(Neon.gradient, lineWidth: 1.5).opacity(configuration.isPressed ? 1 : 0))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.2), value: configuration.isPressed)
    }
}

/// A drawn Mac desktop in studio light. Each Mac gets its own light, always the same one.
/// It is never a picture of the real screen: nothing from the Mac is stored on the iPhone.
struct MacScreenArt: View {
    let seed: UUID

    private func value(_ byte: UInt8, _ range: ClosedRange<Double>) -> Double {
        range.lowerBound + Double(byte) / 255 * (range.upperBound - range.lowerBound)
    }

    var body: some View {
        let bytes = seed.uuid
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(colors: [Color(hex: 0x2A2A58), Neon.background],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Ellipse().fill(Neon.violetBright)
                    .frame(width: size.width * 0.9, height: size.height * 0.5)
                    .rotationEffect(.degrees(value(bytes.0, -50 ... -15)))
                    .position(x: size.width * value(bytes.1, 0.15...0.5), y: size.height * value(bytes.2, 0.3...0.7))
                    .blur(radius: size.width * 0.11)
                Ellipse().fill(Neon.cyan)
                    .frame(width: size.width * 0.8, height: size.height * 0.28)
                    .rotationEffect(.degrees(value(bytes.3, -45 ... -10)))
                    .position(x: size.width * value(bytes.4, 0.55...0.9), y: size.height * value(bytes.5, 0.5...0.9))
                    .blur(radius: size.width * 0.09)
                // Menu bar and Dock, so it reads as a Mac at a glance.
                VStack {
                    Rectangle().fill(.white.opacity(0.16)).frame(height: max(5, size.height * 0.045))
                    Spacer()
                    HStack(spacing: size.width * 0.012) {
                        ForEach(0..<7, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: size.width * 0.01, style: .continuous)
                                .fill(.white.opacity(0.5))
                                .frame(width: size.width * 0.04, height: size.width * 0.04)
                        }
                    }
                    .padding(size.width * 0.012)
                    .background(RoundedRectangle(cornerRadius: size.width * 0.02, style: .continuous).fill(.white.opacity(0.18)))
                    .padding(.bottom, size.height * 0.035)
                }
            }
            .drawingGroup()
        }
        .aspectRatio(16 / 10, contentMode: .fit)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

extension View {
    /// The card's screen grows into the session on iOS 18 and later.
    @ViewBuilder
    func zoomSource(id: UUID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace) {
                $0.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        } else {
            self
        }
    }

    /// Opens from the card with this id. A swipe must never close the screen:
    /// the same movement drives the pointer.
    @ViewBuilder
    func zoomsFrom(id: UUID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            navigationTransition(.zoom(sourceID: id, in: namespace))
                .interactiveDismissDisabled()
        } else {
            self
        }
    }
}
