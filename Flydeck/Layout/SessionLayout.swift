import CoreGraphics

/// Where every part of the session screen goes. Pure geometry, like `LayoutPlan`:
/// `LayoutPlan` decides which area shows the Mac and which area holds the controls,
/// `SessionLayout` places each single part inside those areas.
///
/// Every part has one frame, so when the device folds or turns, the same views move
/// to new frames instead of being replaced.
struct SessionLayout: Equatable {
    /// A block of equally sized buttons.
    struct Bar: Equatable {
        var frame: CGRect
        var columns: Int
    }

    /// What the key bar shows.
    enum KeySet: Equatable {
        /// Modifiers, basic keys, and one key for each common shortcut.
        case full
        /// The iPhone keyboard is open: it has Shift, Delete and Return, and room is short.
        case typing
        /// The Mac keyboard is on screen and has the modifiers.
        case shortcuts

        var count: Int { self == .full ? 14 : 8 }
    }

    /// Empty when the picture is hidden and only the controls are on screen.
    var picture: CGRect
    /// Nil when the picture itself is the trackpad.
    var trackpad: CGRect?
    var keyboard: CGRect?
    var keys: Bar
    var keySet: KeySet
    var tools: Bar
    /// True when there is a place for the Mac keyboard, so its button makes sense.
    var canShowKeyboard: Bool

    static let margin: CGFloat = 8
    static let gap: CGFloat = 4
    static let barHeight: CGFloat = 44
    static let minKeyWidth: CGFloat = 40
    static let minToolWidth: CGFloat = 44
    static let toolsPadding: CGFloat = 4
    static let minTrackpadHeight: CGFloat = 60
    /// Least useful height under the fold: one line of buttons and a small trackpad.
    static let minLowerPart: CGFloat = 140

    /// Number of buttons in the tool bar.
    static func toolCount(canShowKeyboard: Bool) -> Int { canShowKeyboard ? 6 : 5 }

    // MARK: - Side rail

    /// The free part of the strip beside the content, where iPhone Duo keeps its camera.
    /// Nil on devices whose safe area is the same on both sides.
    static func rail(container: CGSize, leading: CGFloat, trailing: CGFloat,
                     camera: CGRect?) -> CGRect? {
        let strip = max(leading, trailing)
        guard strip >= 64, min(leading, trailing) < 30 else { return nil }
        let width: CGFloat = 56
        // In line with the camera when there is one, otherwise in the middle of the strip.
        let range = trailing > leading ? container.width...(container.width + trailing) : -leading...0
        let middle = (range.lowerBound + range.upperBound) / 2
        let cameraX = camera.map(\.midX).flatMap { range.contains($0) ? $0 : nil } ?? middle
        let centerX = min(max(cameraX, range.lowerBound + width / 2), range.upperBound - width / 2)
        var top = margin
        var bottom = container.height - margin
        if let camera, camera.maxX > centerX - width / 2, camera.minX < centerX + width / 2 {
            let above = camera.minY - margin - top
            let below = bottom - camera.maxY - margin
            if below >= above { top = max(top, camera.maxY + margin) } else { bottom = min(bottom, camera.minY - margin) }
        }
        let needed = railHeight(canShowKeyboard: false)
        guard bottom - top >= needed else { return nil }
        return CGRect(x: centerX - width / 2, y: top, width: width, height: bottom - top)
    }

    static func railHeight(canShowKeyboard: Bool) -> CGFloat {
        let count = CGFloat(toolCount(canShowKeyboard: canShowKeyboard))
        return count * barHeight + (count - 1) * gap + 2 * toolsPadding
    }

    // MARK: - Whole screen

    /// - Parameters:
    ///   - container: the size the app has to draw in, inside the safe area.
    ///   - fold: the band of the fold, or nil when the device is flat, closed or not foldable.
    ///   - rail: the free strip beside the content, from `rail(...)`.
    ///   - wantsKeyboard: the user wants the Mac keyboard on screen.
    ///   - wantsTrackpad: show the trackpad next to the keyboard when there is little room.
    ///   - showsPicture: false when the user looks at the Mac's own screen.
    ///   - coveredHeight: how much of the container the iPhone keyboard covers.
    static func make(container: CGSize,
                     fold: CGRect? = nil,
                     rail: CGRect? = nil,
                     mode: LayoutMode,
                     remoteAspect: CGFloat,
                     wantsKeyboard: Bool,
                     wantsTrackpad: Bool = true,
                     showsPicture: Bool = true,
                     coveredHeight: CGFloat = 0) -> SessionLayout {
        let aspect = remoteAspect > 0 ? remoteAspect : 16.0 / 10.0
        var visible = CGSize(width: container.width, height: max(0, container.height - coveredHeight))
        // A fold too close to the iPhone keyboard leaves no usable lower part: stay above it.
        if coveredHeight > 0, let fold, fold.width >= fold.height, fold.maxY >= visible.height - minLowerPart {
            visible.height = min(visible.height, fold.minY)
        }
        // The rail must end above the iPhone keyboard too. Too short for the tools: no rail.
        var rail = rail
        if coveredHeight > 0, let full = rail {
            let height = min(full.maxY, visible.height - margin) - full.minY
            rail = height >= railHeight(canShowKeyboard: false)
                ? CGRect(x: full.minX, y: full.minY, width: full.width, height: height) : nil
        }
        if !showsPicture {
            return controlsOnly(visible: visible, fold: fold, rail: rail, wantsKeyboard: wantsKeyboard,
                                isTyping: coveredHeight > 0)
        }
        var plan = LayoutPlan.make(container: visible, fold: fold, mode: mode, remoteAspect: aspect)
        // The iPhone keyboard makes an upright screen look wide. Keep it stacked anyway.
        let foldStillUsable = fold.map { $0.width >= $0.height && $0.maxY < visible.height - minLowerPart } ?? false
        if coveredHeight > 0, mode != .screenOnly, container.height >= container.width, !foldStillUsable {
            let top = min(visible.width / aspect, visible.height * 0.6).rounded()
            plan = LayoutPlan(screen: CGRect(x: 0, y: 0, width: visible.width, height: top),
                              controls: CGRect(x: 0, y: top, width: visible.width, height: visible.height - top))
        }
        // Two keyboards at once are never useful.
        let keyboardAllowed = coveredHeight <= 0
        let plainKeys: KeySet = coveredHeight > 0 ? .typing : .full

        guard let area = plan.controls else {
            return pictureAsTrackpad(in: plan.screen, rail: rail, aspect: aspect, keySet: plainKeys)
        }
        if area.minX > plan.screen.minX {
            return sideBySide(screen: plan.screen, area: area, rail: rail, aspect: aspect,
                              wantsKeyboard: wantsKeyboard, allowsKeyboard: keyboardAllowed, plainKeys: plainKeys)
        }
        return stacked(screen: plan.screen, area: area, rail: rail, aspect: aspect,
                       wantsKeyboard: wantsKeyboard, allowsKeyboard: keyboardAllowed, plainKeys: plainKeys, wantsTrackpad: wantsTrackpad)
    }

    // MARK: - Controls only

    /// The iPhone as keyboard and trackpad for a Mac screen that is in front of the user.
    private static func controlsOnly(visible: CGSize, fold: CGRect?, rail: CGRect?, wantsKeyboard: Bool,
                                     isTyping: Bool) -> SessionLayout {
        let full = CGRect(origin: .zero, size: visible)
        // Two parts when a fold divides the screen, or when a wide screen has a keyboard to show.
        var first = full
        var second: CGRect?
        if let fold, fold.width < fold.height, fold.minX > 80, fold.maxX < full.maxX - 80 {
            first.size.width = fold.minX
            second = CGRect(x: fold.maxX, y: 0, width: full.maxX - fold.maxX, height: full.height)
        } else if let fold, fold.width >= fold.height, fold.minY > 80, fold.maxY < full.maxY - 80 {
            first.size.height = fold.minY
            second = CGRect(x: 0, y: fold.maxY, width: full.width, height: full.maxY - fold.maxY)
        } else if !isTyping, wantsKeyboard, full.width > full.height, full.width >= 560 {
            first.size.width = (full.width * 0.58).rounded()
            second = CGRect(x: first.maxX, y: 0, width: full.width - first.width, height: full.height)
        }
        let inner = first.insetBy(dx: margin, dy: margin)
        let canShowKeyboard = !isTyping && inner.height >= (second == nil ? 420 : 230)
        let showsKeyboard = wantsKeyboard && canShowKeyboard
        let keySet: KeySet = showsKeyboard ? .shortcuts : isTyping ? .typing : .full
        let top = bars(in: inner, keySet: keySet, rail: rail, canShowKeyboard: canShowKeyboard)
        var keys = top.keys.moved(y: inner.minY)
        var tools = rail == nil ? top.tools.moved(y: inner.minY) : top.tools
        let rest = below(top.height, in: inner)

        var keyboard: CGRect?
        var trackpad = rest
        if let second {
            trackpad = second.insetBy(dx: margin, dy: margin)
            if showsKeyboard {
                // Keys keep the shape of keys: the block stays in the middle of a tall part.
                let height = min(rest.height, 340)
                let free = ((rest.height - height) / 2).rounded()
                keyboard = CGRect(x: rest.minX, y: rest.minY + free, width: rest.width, height: height)
                keys.frame.origin.y += free
                if rail == nil { tools.frame.origin.y += free }
            } else {
                // Nothing else lives in this part: the keys take all of it.
                keys.frame.size.height = inner.maxY - keys.frame.minY
            }
        } else if showsKeyboard {
            let height = min((rest.height * 0.6).rounded(), 270)
            keyboard = CGRect(x: rest.minX, y: rest.minY, width: rest.width, height: height)
            trackpad = below(height, in: rest)
        }
        return SessionLayout(picture: .zero, trackpad: trackpad, keyboard: keyboard, keys: keys, keySet: keySet,
                             tools: tools, canShowKeyboard: canShowKeyboard)
    }

    // MARK: - Picture is the trackpad

    /// The keys get their own room next to or below the picture, whichever leaves the
    /// picture larger. They never cover the Mac screen.
    private static func pictureAsTrackpad(in full: CGRect, rail: CGRect?, aspect: CGFloat,
                                          keySet: KeySet) -> SessionLayout {
        func fittedWidth(_ size: CGSize) -> CGFloat { min(size.width, size.height * aspect) }

        // Below the picture.
        let rowArea = CGRect(x: full.minX + margin, y: 0, width: full.width - 2 * margin, height: 0)
        let rows = bars(in: rowArea, keySet: keySet, rail: rail, canShowKeyboard: false)
        let belowSize = CGSize(width: full.width, height: max(0, full.height - rows.height - 2 * margin))

        // Beside the picture.
        let columnWidth: CGFloat = 2 * minToolWidth + gap + 2 * toolsPadding
        let keysHeight = height(rows: (keySet.count + 1) / 2)
        let toolsHeight = rail == nil ? height(rows: 3) + 2 * toolsPadding : 0
        let columnHeight = keysHeight + (rail == nil ? margin + toolsHeight : 0)
        let besideSize = CGSize(width: max(0, full.width - columnWidth - 2 * margin), height: full.height)

        if columnHeight <= full.height, fittedWidth(besideSize) > fittedWidth(belowSize) {
            let x = full.maxX - columnWidth - margin
            let top = full.minY + (full.height - columnHeight) / 2
            let keys = Bar(frame: CGRect(x: x, y: top, width: columnWidth, height: keysHeight), columns: 2)
            let tools = rail.map { railBar($0, canShowKeyboard: false) }
                ?? Bar(frame: CGRect(x: x, y: top + keysHeight + margin, width: columnWidth, height: toolsHeight), columns: 2)
            return SessionLayout(picture: CGRect(origin: full.origin, size: besideSize),
                                 trackpad: nil, keyboard: nil, keys: keys, keySet: keySet,
                                 tools: tools, canShowKeyboard: false)
        }
        // Too low for one column (iPhone keyboard open, no rail): the tools get their own,
        // one button wide when it fits, otherwise two.
        let toolColumns = railHeight(canShowKeyboard: false) <= full.height ? 1 : 2
        let toolsWidth = toolColumns == 1 ? minToolWidth + 2 * toolsPadding : columnWidth
        let tallTools = toolColumns == 1 ? railHeight(canShowKeyboard: false) : height(rows: 3) + 2 * toolsPadding
        let wideSize = CGSize(width: max(0, besideSize.width - toolsWidth - margin), height: full.height)
        if rail == nil, columnHeight > full.height, max(tallTools, keysHeight) <= full.height,
           fittedWidth(wideSize) > fittedWidth(belowSize) {
            let x = full.minX + wideSize.width + margin
            let keys = Bar(frame: CGRect(x: x, y: full.minY + (full.height - keysHeight) / 2,
                                         width: columnWidth, height: keysHeight), columns: 2)
            let tools = Bar(frame: CGRect(x: x + columnWidth + margin, y: full.minY + (full.height - tallTools) / 2,
                                          width: toolsWidth, height: tallTools), columns: toolColumns)
            return SessionLayout(picture: CGRect(origin: full.origin, size: wideSize),
                                 trackpad: nil, keyboard: nil, keys: keys, keySet: keySet,
                                 tools: tools, canShowKeyboard: false)
        }
        let y = full.minY + belowSize.height + margin
        return SessionLayout(picture: CGRect(origin: full.origin, size: belowSize),
                             trackpad: nil, keyboard: nil,
                             keys: rows.keys.moved(y: y), keySet: keySet,
                             tools: rail == nil ? rows.tools.moved(y: y) : rows.tools,
                             canShowKeyboard: false)
    }

    // MARK: - Picture and controls side by side (book pose, large screen on its side)

    private static func sideBySide(screen: CGRect, area: CGRect, rail: CGRect?, aspect: CGFloat,
                                   wantsKeyboard: Bool, allowsKeyboard: Bool, plainKeys: KeySet) -> SessionLayout {
        let inner = area.insetBy(dx: margin, dy: margin)
        let natural = (screen.width / aspect).rounded()
        // Room left under the picture: a place for the Mac keyboard.
        let spare = screen.height - natural - 2 * margin
        let canShowKeyboard = allowsKeyboard && spare >= barHeight + margin + 170
        let showsKeyboard = wantsKeyboard && canShowKeyboard

        guard showsKeyboard else {
            let top = bars(in: inner, keySet: plainKeys, rail: rail, canShowKeyboard: canShowKeyboard)
            let trackpad = below(top.height, in: inner)
            guard trackpad.height >= minTrackpadHeight else {
                return pictureAsTrackpad(in: screen.union(area), rail: rail, aspect: aspect, keySet: plainKeys)
            }
            return SessionLayout(picture: screen,
                                 trackpad: trackpad,
                                 keyboard: nil,
                                 keys: top.keys.moved(y: inner.minY), keySet: plainKeys,
                                 tools: rail == nil ? top.tools.moved(y: inner.minY) : top.tools,
                                 canShowKeyboard: canShowKeyboard)
        }

        let deckHeight = min(spare, 340)
        let free = spare - deckHeight
        let picture = CGRect(x: screen.minX, y: screen.minY + free / 2, width: screen.width, height: natural)
        let deck = CGRect(x: screen.minX + margin, y: picture.maxY + margin,
                          width: screen.width - 2 * margin, height: deckHeight)
        let keys = Bar(frame: CGRect(x: deck.minX, y: deck.minY, width: deck.width, height: barHeight),
                       columns: KeySet.shortcuts.count)
        let keyboard = below(barHeight, in: deck)
        let tools: Bar
        let trackpad: CGRect
        if let rail {
            tools = railBar(rail, canShowKeyboard: true)
            trackpad = inner
        } else {
            tools = toolsBar(x: inner.minX, y: inner.minY, width: inner.width, canShowKeyboard: true)
            trackpad = below(tools.frame.height, in: inner)
        }
        return SessionLayout(picture: picture, trackpad: trackpad, keyboard: keyboard,
                             keys: keys, keySet: .shortcuts, tools: tools, canShowKeyboard: true)
    }

    // MARK: - Picture above, controls below (laptop pose, anything upright)

    private static func stacked(screen: CGRect, area: CGRect, rail: CGRect?, aspect: CGFloat,
                                wantsKeyboard: Bool, allowsKeyboard: Bool, plainKeys: KeySet,
                                wantsTrackpad: Bool) -> SessionLayout {
        let inner = area.insetBy(dx: margin, dy: margin)
        let roomForBoth = inner.height >= 360
        let canShowKeyboard = allowsKeyboard && inner.height >= 230
        let showsKeyboard = wantsKeyboard && canShowKeyboard
        let keySet: KeySet = showsKeyboard ? .shortcuts : plainKeys
        let top = bars(in: inner, keySet: keySet, rail: rail, canShowKeyboard: canShowKeyboard)
        let rest = below(top.height, in: inner)

        // The iPhone keyboard leaves almost nothing: use the picture as the trackpad.
        guard rest.height >= minTrackpadHeight else {
            let full = CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: area.maxY - screen.minY)
            return pictureAsTrackpad(in: full, rail: rail, aspect: aspect, keySet: plainKeys)
        }

        var trackpad: CGRect? = rest
        var keyboard: CGRect?
        if showsKeyboard {
            if roomForBoth && wantsTrackpad {
                // Like a laptop: keyboard first, trackpad under it.
                let keyboardHeight = min((rest.height * 0.6).rounded(), 270)
                keyboard = CGRect(x: rest.minX, y: rest.minY, width: rest.width, height: keyboardHeight)
                trackpad = below(keyboardHeight, in: rest)
            } else {
                // No room for both: touching the picture moves the pointer.
                keyboard = rest
                trackpad = nil
            }
        }
        return SessionLayout(picture: screen, trackpad: trackpad, keyboard: keyboard,
                             keys: top.keys.moved(y: inner.minY), keySet: keySet,
                             tools: rail == nil ? top.tools.moved(y: inner.minY) : top.tools,
                             canShowKeyboard: canShowKeyboard)
    }

    // MARK: - Bars

    private struct Bars {
        var keys: Bar
        var tools: Bar
        var height: CGFloat
    }

    /// Keys and tools on one line when they fit, otherwise on two. Placed from y = 0.
    private static func bars(in area: CGRect, keySet: KeySet, rail: CGRect?, canShowKeyboard: Bool) -> Bars {
        let keyCount = keySet.count
        func keyBar(width: CGFloat) -> Bar {
            let fits = Int((width + gap) / (minKeyWidth + gap))
            let rows = (keyCount + max(1, fits) - 1) / max(1, fits)
            return Bar(frame: CGRect(x: area.minX, y: 0, width: width, height: height(rows: rows)),
                       columns: (keyCount + rows - 1) / rows)
        }
        if let rail {
            let keys = keyBar(width: area.width)
            return Bars(keys: keys, tools: railBar(rail, canShowKeyboard: canShowKeyboard), height: keys.frame.height)
        }
        let toolCount = CGFloat(toolCount(canShowKeyboard: canShowKeyboard))
        let toolsWidth = toolCount * minToolWidth + (toolCount - 1) * gap + 2 * toolsPadding
        let minKeysWidth = CGFloat(keyCount) * minKeyWidth + CGFloat(keyCount - 1) * gap
        if minKeysWidth + margin + toolsWidth <= area.width {
            let keys = keyBar(width: area.width - margin - toolsWidth)
            var tools = toolsBar(x: area.maxX - toolsWidth, y: 0, width: toolsWidth, canShowKeyboard: canShowKeyboard)
            tools.frame.origin.y = 0
            var tall = keys
            tall.frame.size.height = tools.frame.height
            return Bars(keys: tall, tools: tools, height: tools.frame.height)
        }
        let tools = toolsBar(x: area.minX, y: 0, width: area.width, canShowKeyboard: canShowKeyboard)
        var keys = keyBar(width: area.width)
        keys.frame.origin.y = tools.frame.height + margin
        return Bars(keys: keys, tools: tools, height: keys.frame.maxY)
    }

    private static func toolsBar(x: CGFloat, y: CGFloat, width: CGFloat, canShowKeyboard: Bool) -> Bar {
        let count = toolCount(canShowKeyboard: canShowKeyboard)
        let fits = Int((width - 2 * toolsPadding + gap) / (minToolWidth + gap))
        let columns = fits >= count ? count : max(1, (count + 1) / 2)
        let rows = (count + columns - 1) / columns
        return Bar(frame: CGRect(x: x, y: y, width: width, height: height(rows: rows) + 2 * toolsPadding),
                   columns: columns)
    }

    /// The tools in the side strip, one under the other, in the middle of the free part.
    private static func railBar(_ rail: CGRect, canShowKeyboard: Bool) -> Bar {
        let wanted = railHeight(canShowKeyboard: canShowKeyboard)
        let height = min(wanted, rail.height)
        return Bar(frame: CGRect(x: rail.minX, y: rail.minY + (rail.height - height) / 2,
                                 width: rail.width, height: height), columns: 1)
    }

    private static func height(rows: Int) -> CGFloat {
        CGFloat(rows) * barHeight + CGFloat(max(0, rows - 1)) * gap
    }

    /// What is left of `rect` under a block of the given height.
    private static func below(_ used: CGFloat, in rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: rect.minY + used + margin,
               width: rect.width, height: max(0, rect.height - used - margin))
    }
}

private extension SessionLayout.Bar {
    func moved(y: CGFloat) -> SessionLayout.Bar {
        SessionLayout.Bar(frame: frame.offsetBy(dx: 0, dy: y), columns: columns)
    }
}
