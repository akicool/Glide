import CoreGraphics

/// On-screen windows, front to back.
public struct WindowStack {
    public struct Window {
        public let pid: Int32, layer: Int, frame: CGRect
        public init(pid: Int32, layer: Int, frame: CGRect) { self.pid = pid; self.layer = layer; self.frame = frame }
    }

    public let windows: [Window]
    public init(_ windows: [Window]) { self.windows = windows }

    /// Whether one of `pids` owns what the user sees at `point`. Overlays of other apps are looked
    /// through, because the Dock and the menu bar keep invisible windows across the whole screen.
    public func shows(_ pids: Set<Int32>, at point: CGPoint) -> Bool {
        for w in windows where w.frame.contains(point) {
            if pids.contains(w.pid) { return true }
            if w.layer <= 0 { return false } // an ordinary window or the desktop covers the rest
        }
        return false
    }
}
