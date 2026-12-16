import SwiftUI

// ---------------------------------------------------------------------------------------
// THIS IS THE ONLY FILE THAT USES THE iPHONE DUO APIs (iOS 27.1 SDK).
//
// `onHingeChange` and `reservedRegions` were checked against the iOS 27.3 SDK (Xcode 27.3).
// If a later SDK changes them and this file stops compiling:
//   1. Check the exact signature in Apple's "Prepare your app for iPhone Duo" documentation
//      and fix it here, or
//   2. Remove FOLD_APIS from SWIFT_ACTIVE_COMPILATION_CONDITIONS in project.yml.
//      The app then builds everywhere and falls back to a plain split layout.
// Nothing outside this file needs to change in either case.
// ---------------------------------------------------------------------------------------

/// The physical pose of the device, as far as the app needs to know it.
final class FoldPosture: ObservableObject {
    enum Status: String {
        /// Not a folding device, or the system has not reported yet.
        case notFoldable
        case closed
        case partiallyOpen
        case fullyOpen
    }

    @Published var status: Status = .notFoldable
    /// Opening angle in degrees. 0 when unknown.
    @Published var angleDegrees: Double = 0
}

extension View {
    /// Keeps `posture` up to date with the hinge. Does nothing on devices without a hinge.
    func trackingFoldPosture(_ posture: FoldPosture) -> some View {
        modifier(FoldPostureModifier(posture: posture))
    }
}

private struct FoldPostureModifier: ViewModifier {
    /// Written to, never read here, so a moving hinge does not redraw the session screen.
    let posture: FoldPosture

    func body(content: Content) -> some View {
        #if FOLD_APIS
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                guard let hinge = context.hinge else {
                    posture.status = .notFoldable
                    posture.angleDegrees = 0
                    return
                }
                switch hinge.status {
                case .closed:
                    posture.status = .closed
                case .partiallyOpen:
                    posture.status = .partiallyOpen
                case .fullyOpen:
                    posture.status = .fullyOpen
                default:
                    posture.status = .fullyOpen
                }
                posture.angleDegrees = hinge.angle.degrees
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

enum FoldGeometry {
    /// The band covered by the fold, in the coordinate space of `proxy`, or nil when
    /// there is no active fold (normal iPhone, Duo closed, Duo fully flat).
    static func activeFoldRect(in proxy: GeometryProxy) -> CGRect? {
        #if FOLD_APIS
        if #available(iOS 27.1, *) {
            let regions = proxy.reservedRegions(kind: .division, options: .includeInactive)
            if let active = regions.first(where: { $0.isActive }) {
                return active.frame
            }
        }
        #endif
        return nil
    }

    /// The camera cut-out in window coordinates, or nil when there is none.
    /// `proxy` must belong to a view that reaches the edges of the screen.
    static func cameraRect(in proxy: GeometryProxy) -> CGRect? {
        #if FOLD_APIS
        if #available(iOS 27.1, *) {
            let regions = proxy.reservedRegions(kind: .occlusion, options: .includeInactive)
            let origin = proxy.frame(in: .global).origin
            return regions.first?.frame.offsetBy(dx: origin.x, dy: origin.y)
        }
        #endif
        return nil
    }
}
