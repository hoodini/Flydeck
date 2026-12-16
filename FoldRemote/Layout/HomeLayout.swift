import CoreGraphics

/// Where the two groups of the home screen go: the user's Macs, and the Macs found nearby.
/// Pure geometry, like `SessionLayout`.
struct HomeLayout: Equatable {
    /// The user's Macs. The whole screen when there is only one pane.
    var macs: CGRect
    /// Macs found on the Wi-Fi. Nil when they follow in the same scrolling column.
    var nearby: CGRect?
    /// The panes are above each other, on both sides of a fold.
    var isStacked = false

    /// Low and wide: a card shows its picture beside the text instead of above it.
    /// With several Macs two upright cards next to each other show more of them.
    func usesWideCards(macCount: Int) -> Bool {
        if macCount > 1, macs.width >= 620, macs.height >= 340 { return false }
        return macs.height < 380 ? macs.width >= 380 : macs.height < 480 && macs.width >= 480
    }

    static func make(container: CGSize, fold: CGRect? = nil) -> HomeLayout {
        let full = CGRect(origin: .zero, size: container)
        if let fold, fold.width >= fold.height {
            return HomeLayout(
                macs: CGRect(x: 0, y: 0, width: full.width, height: max(0, fold.minY)),
                nearby: CGRect(x: 0, y: fold.maxY, width: full.width, height: max(0, full.height - fold.maxY)),
                isStacked: true)
        }
        if let fold {
            return HomeLayout(
                macs: CGRect(x: 0, y: 0, width: max(0, fold.minX), height: full.height),
                nearby: CGRect(x: fold.maxX, y: 0, width: max(0, full.width - fold.maxX), height: full.height))
        }
        guard full.width > full.height, full.width >= 560 else { return HomeLayout(macs: full) }
        let width = (full.width * 0.56).rounded()
        return HomeLayout(macs: CGRect(x: 0, y: 0, width: width, height: full.height),
                          nearby: CGRect(x: width, y: 0, width: full.width - width, height: full.height))
    }
}
