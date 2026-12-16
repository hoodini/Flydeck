/// The on-screen modifier keys. They work in two ways:
/// tap one and then a key (tap twice to lock it on), or hold one with a finger and press
/// keys with another, like on a real keyboard.
struct ModifierState: Equatable {
    /// On for the next key only.
    private(set) var armed: Set<Modifier> = []
    /// On until tapped again.
    private(set) var locked: Set<Modifier> = []
    private var underFinger: Set<Modifier> = []
    private var usedUnderFinger: Set<Modifier> = []

    mutating func press(_ modifier: Modifier) {
        underFinger.insert(modifier)
        usedUnderFinger.remove(modifier)
        if locked.remove(modifier) != nil { return }
        if armed.remove(modifier) != nil {
            locked.insert(modifier)
        } else {
            armed.insert(modifier)
        }
    }

    mutating func release(_ modifier: Modifier) {
        underFinger.remove(modifier)
        // It was held for other keys, so it ends with the finger instead of waiting for the next key.
        if usedUnderFinger.remove(modifier) != nil { armed.remove(modifier) }
    }

    /// The modifiers for a key that is pressed now. Armed ones are used up unless still held.
    mutating func useForKey() -> [Modifier] {
        let active = Modifier.allCases.filter { armed.contains($0) || locked.contains($0) }
        usedUnderFinger.formUnion(underFinger.intersection(active))
        armed.formIntersection(underFinger)
        return active
    }
}
