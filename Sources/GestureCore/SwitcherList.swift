/// Apps in most-recently-used order and the current selection, like the system app switcher.
public struct SwitcherList {
    private var recent: [Int32]
    public private(set) var items: [Int32] = []
    public private(set) var selection: Int?

    /// `recent` is the best guess of the order at launch, most recent first.
    public init(recent: [Int32] = []) { self.recent = recent }

    public mutating func activated(_ pid: Int32) {
        recent.removeAll { $0 == pid }
        recent.insert(pid, at: 0)
    }

    /// Starts a selection over the running apps, on the one in front.
    public mutating func open(running: [Int32], frontmost: Int32?) {
        let alive = Set(running)
        if let frontmost, alive.contains(frontmost) { activated(frontmost) }
        recent.removeAll { !alive.contains($0) }
        let known = Set(recent)
        items = recent + running.filter { !known.contains($0) }
        // Nothing is selected if the frontmost app is not listed, so the first step lands on the first item.
        selection = frontmost.flatMap { items.firstIndex(of: $0) }
    }

    /// Moves the selection, wrapping around at both ends.
    public mutating func step(_ n: Int) {
        guard !items.isEmpty else { return }
        let from = selection ?? (n > 0 ? -1 : 0)
        selection = ((from + n) % items.count + items.count) % items.count
    }

    public var selected: Int32? { selection.map { items[$0] } }
}
