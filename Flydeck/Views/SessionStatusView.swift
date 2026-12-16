import SwiftUI

/// Shown over the session while it connects, reconnects, or has failed.
struct SessionStatusView: View {
    let macName: String
    let phase: RemoteSession.Phase
    var onRetry: () -> Void
    var onClose: () -> Void

    private var title: String {
        switch phase {
        case .reconnecting: return "Reconnecting"
        case .failed: return "Not connected"
        default: return "Connecting"
        }
    }

    private var detail: String {
        switch phase {
        case .reconnecting(let attempt): return "\(macName) - attempt \(attempt)"
        case .failed(let message): return message
        default: return macName
        }
    }

    private var hasFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                if !hasFailed {
                    TurningRing(shape: Circle(), lineWidth: 10).blur(radius: 12).opacity(0.8)
                    TurningRing(shape: Circle(), lineWidth: 3)
                }
                Image(systemName: hasFailed ? "wifi.exclamationmark" : "desktopcomputer")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.white)
            }
            .frame(width: 96, height: 96)

            VStack(spacing: 6) {
                Text(title).font(.title2.weight(.semibold)).foregroundStyle(.white)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Neon.secondaryText)
                    .multilineTextAlignment(.center)
            }
            if hasFailed {
                Button("Try again", action: onRetry).buttonStyle(NeonPillButtonStyle())
            }
            Button(hasFailed ? "Close" : "Cancel", action: onClose)
                .font(.body.weight(.medium))
                .foregroundStyle(Neon.secondaryText)
                .frame(minWidth: 88, minHeight: 44)
        }
        .padding(28)
        .frame(maxWidth: 360)
        .neonGlass(cornerRadius: 28)
        .padding(20)
        .accessibilityElement(children: .contain)
    }
}
