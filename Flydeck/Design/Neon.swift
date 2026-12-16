import SwiftUI
import UIKit

/// Colours and surfaces of YUV.AI's "Neon Studio" design system (v5):
/// a black studio lit by cyan and violet. The gradient is an accent, never a background.
enum Neon {
    static let background = Color(hex: 0x08080C)
    static let panel = Color(hex: 0x14141B)
    static let panelRaised = Color(hex: 0x1D1D26)
    static let violet = Color(hex: 0x4645AA)
    static let violetBright = Color(hex: 0x7A6BFF)
    static let cyan = Color(hex: 0x17BCCF)
    static let cyanText = Color(hex: 0x5DE1EE)
    static let secondaryText = Color(hex: 0xB9B9C9)

    static let gradient = LinearGradient(colors: [cyan, violetBright], startPoint: .leading, endPoint: .trailing)
    static let ring = AngularGradient(colors: [cyan, violet, violetBright, violet, cyan], center: .center)

    /// Parts of the session screen move with this when the device folds or turns.
    static let move = Animation.spring(duration: 0.5, bounce: 0.14)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// The studio behind everything: black, with violet light from above and cyan from below.
struct StudioBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            let reach = max(proxy.size.width, proxy.size.height)
            ZStack {
                Neon.background
                RadialGradient(colors: [Neon.violet.opacity(0.42), .clear],
                               center: UnitPoint(x: 0.15, y: 0.0), startRadius: 0, endRadius: reach * 0.75)
                RadialGradient(colors: [Neon.cyan.opacity(0.16), .clear],
                               center: UnitPoint(x: 1.0, y: 1.0), startRadius: 0, endRadius: reach * 0.6)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Liquid Glass on iOS 26 and later, dark blurred glass before that.
    @ViewBuilder
    func neonGlass(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(Neon.panel.opacity(0.55)), in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        }
    }

    /// Puts the view exactly at `frame` of its container.
    func placed(_ frame: CGRect) -> some View {
        self.frame(width: max(0, frame.width), height: max(0, frame.height))
            .position(x: frame.midX, y: frame.midY)
    }
}

/// The one main button of a screen: a white pill in front of a slowly turning neon ring.
struct NeonPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 26)
            .frame(minHeight: 48)
            .background(Capsule().fill(.white))
            .background(TurningRing(shape: Capsule(), lineWidth: 6).blur(radius: 5).padding(-3))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

/// A neon outline whose light travels around the shape, one turn every 5 seconds.
struct TurningRing<S: InsettableShape>: View {
    let shape: S
    var lineWidth: CGFloat = 3
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5) / 5
            shape.strokeBorder(
                AngularGradient(colors: [Neon.cyan, Neon.violet, Neon.violetBright, Neon.violet, Neon.cyan],
                                center: .center, angle: .degrees(reduceMotion ? 0 : turn * 360)),
                lineWidth: lineWidth)
        }
        .accessibilityHidden(true)
    }
}

/// A line of light along the fold. It is born when the device starts to fold and gets
/// longer and brighter the more it is folded. The only view that follows the hinge live.
struct HingeSeam: View {
    @ObservedObject var posture: FoldPosture
    let fold: CGRect

    var body: some View {
        let isHorizontal = fold.width >= fold.height
        // 180 degrees is flat; from 90 degrees on the light is at full strength.
        let strength = min(1, max(0, (180 - posture.angleDegrees) / 90))
        let line = Capsule()
            .fill(LinearGradient(colors: [Neon.cyan.opacity(0), Neon.cyan, Neon.violetBright, Neon.violetBright.opacity(0)],
                                 startPoint: isHorizontal ? .leading : .top,
                                 endPoint: isHorizontal ? .trailing : .bottom))
        ZStack {
            line.frame(width: isHorizontal ? nil : 10, height: isHorizontal ? 10 : nil)
                .blur(radius: 10)
                .opacity(0.8)
            line.frame(width: isHorizontal ? nil : 2, height: isHorizontal ? 2 : nil)
        }
        .scaleEffect(x: isHorizontal ? 0.25 + 0.7 * strength : 1,
                     y: isHorizontal ? 1 : 0.25 + 0.7 * strength)
        .opacity(0.25 + 0.75 * strength)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
