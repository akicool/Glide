import Foundation

public enum GestureAction: Equatable {
    case previousApp     // a single quick Cmd+Tab
    case open            // hold Cmd
    case step(Int)       // +1 = Tab, -1 = Shift+Tab
    case commit          // release Cmd, selecting the app
    case cancel          // Esc, then release Cmd
}

/// A finger position in millimetres, origin bottom-left.
public struct Finger: Equatable {
    public var id: Int32
    public var x: Double
    public var y: Double
    public init(id: Int32, x: Double, y: Double) { self.id = id; self.x = x; self.y = y }
}

/// Turns trackpad frames into app switcher actions: a three-finger tap, and a horizontal line
/// drawn with two fingers. Swipes with three or more fingers are never claimed. A line is claimed
/// only if it starts at or above `lineMinimumY`, so ordinary scrolling keeps working below that.
public final class GestureRecognizer {
    public struct Tuning {
        public var tapEnabled = true
        public var lineEnabled = true
        public var tapDuration = 0.3        // s, first finger down to last finger up
        public var tapMovement = 3.0        // mm, any finger
        public var lineMinimumY = 0.0       // mm from the bottom edge; 0 = the whole trackpad
        public var lineClaimDistance = 2.0  // mm before deciding between a line and a scroll
        /// Fingers sliding together keep their distance. More change than this share of the travel is a pinch.
        public var lineMaxSpread = 0.6
        public var lineUndecidedLimit = 6.0 // mm of movement after which an unclear start is given up
        public var lineOpenDistance = 4.0  // mm before the panel opens
        /// mm of travel that covers the whole list, so more apps means proportionally faster stepping.
        public var listTravel = 70.0
        /// s, how long macOS waits before drawing the app switcher. Movement during this time is
        /// not counted, so the selection does not run ahead of what is on screen.
        public var panelDelay = 0.2
        public init() {}

        /// Maps a 0...1 speed setting to `listTravel`: 140 mm when slow, 70 in the middle, 35 when fast.
        public static func listTravel(speed: Double) -> Double { 140 * pow(0.25, min(1, max(0, speed))) }

        /// mm of travel per app. Limited so that a short list is not sluggish and a long one stays controllable.
        public func step(appCount: Int) -> Double { min(24, max(2.5, listTravel / Double(max(1, appCount)))) }
    }

    private typealias Point = (x: Double, y: Double)
    /// `claimed` is a line too short to open the panel. `ignoring` lasts until every finger is up.
    private enum Phase { case idle, tracking, claimed, open, ignoring }

    public var tuning: Tuning
    /// Asked once each time the panel opens.
    public var appCount: () -> Int = { 7 }
    /// Asked once per touch, when a line is about to be claimed; false leaves the movement to the app.
    public var mayClaimLine: () -> Bool = { true }

    private var phase = Phase.idle

    // Whole touch, from first finger down to last finger up.
    private var touchStart: Double?
    private var maxFingers = 0
    private var landing: [Int32: Point] = [:]
    private var moved = false

    // Two-finger line.
    private var ids: Set<Int32> = []
    private var start: Point = (0, 0)
    private var startGap: Point = (0, 0)    // from one finger to the other
    private var anchor = 0.0
    private var openTime = 0.0
    private var step = 0.0

    public init(tuning: Tuning = Tuning()) { self.tuning = tuning }

    /// True while the app switcher panel is showing.
    public var isPanelOpen: Bool { phase == .open }

    /// True while the movement is ours, so the page must not scroll with it.
    public var ownsMovement: Bool { phase == .claimed || phase == .open }

    /// Call when frames stop arriving (sleep, disconnected device, app quitting).
    public func abort() -> [GestureAction] {
        let wasOpen = isPanelOpen
        phase = .ignoring
        moved = true // the rest of this touch is not a tap either
        return wasOpen ? [.cancel] : []
    }

    public func process(_ fingers: [Finger], at time: Double) -> [GestureAction] {
        if fingers.isEmpty {
            var actions: [GestureAction] = isPanelOpen ? [.commit] : []
            if tuning.tapEnabled, let start = touchStart, maxFingers == 3, !moved, time - start <= tuning.tapDuration {
                actions.append(.previousApp)
            }
            phase = .idle
            touchStart = nil
            maxFingers = 0
            landing = [:]
            moved = false
            return actions
        }

        if touchStart == nil { touchStart = time }
        maxFingers = max(maxFingers, fingers.count)
        for f in fingers {
            let from = landing[f.id] ?? (f.x, f.y)
            landing[f.id] = from
            if hypot(f.x - from.x, f.y - from.y) > tuning.tapMovement { moved = true }
        }

        if fingers.count > 2 {
            // Three or more fingers belong to macOS, unless this turns out to be a tap.
            let wasOpen = isPanelOpen
            if wasOpen { moved = true }
            phase = .ignoring
            return wasOpen ? [.cancel] : []
        }

        switch phase {
        case .ignoring:
            return []
        case .idle:
            if tuning.lineEnabled, fingers.count == 2 { begin(fingers) }
            return []
        case .tracking, .claimed:
            guard fingers.count == 2 else { phase = .idle; return [] }
            guard Set(fingers.map(\.id)) == ids else { begin(fingers); return [] }
        case .open:
            guard fingers.count == 2, Set(fingers.map(\.id)) == ids else {
                phase = .ignoring
                return [.commit]
            }
        }
        return advance(to: Self.center(fingers), gap: Self.gap(fingers), at: time)
    }

    private static func center(_ f: [Finger]) -> Point {
        (f.reduce(0) { $0 + $1.x } / Double(f.count), f.reduce(0) { $0 + $1.y } / Double(f.count))
    }

    private static func gap(_ f: [Finger]) -> Point {
        let (a, b) = f[0].id < f[1].id ? (f[0], f[1]) : (f[1], f[0])
        return (b.x - a.x, b.y - a.y)
    }

    private func begin(_ fingers: [Finger]) {
        ids = Set(fingers.map(\.id))
        start = Self.center(fingers)
        startGap = Self.gap(fingers)
        phase = start.y >= tuning.lineMinimumY ? .tracking : .ignoring
    }

    private func advance(to p: Point, gap: Point, at time: Double) -> [GestureAction] {
        let dx = p.x - start.x, dy = p.y - start.y
        if phase != .open {
            let travel = hypot(dx, dy), spread = hypot(gap.x - startGap.x, gap.y - startGap.y)
            // Checked until the panel opens, because a pinch can begin like a line.
            if spread > tuning.lineMaxSpread * travel {
                if max(travel, spread) >= tuning.lineUndecidedLimit { phase = .ignoring }
                return []
            }
            guard travel >= tuning.lineClaimDistance else { return [] }
            // Decided once per touch: a scroll never turns into a line halfway.
            guard abs(dx) > 2 * abs(dy) else { phase = .ignoring; return [] }
            if phase == .tracking {
                guard mayClaimLine() else { phase = .ignoring; return [] }
                phase = .claimed
            }
            guard abs(dx) >= tuning.lineOpenDistance else { return [] }
            phase = .open
            anchor = p.x
            openTime = time
            step = tuning.step(appCount: appCount())
            return [.open, .step(dx > 0 ? 1 : -1)]
        }
        if time - openTime < tuning.panelDelay {
            anchor = p.x
            return []
        }
        let count = Int((p.x - anchor) / step)
        guard count != 0 else { return [] }
        anchor += Double(count) * step
        return Array(repeating: .step(count > 0 ? 1 : -1), count: abs(count))
    }
}
