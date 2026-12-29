import XCTest
@testable import GestureCore

final class GestureRecognizerTests: XCTestCase {
    typealias Point = (x: Double, y: Double)

    /// Lines start in the top third of a 130 x 80 mm trackpad.
    private var topZone: GestureRecognizer.Tuning {
        var t = GestureRecognizer.Tuning()
        t.lineMinimumY = 53
        t.listTravel = 84 // 12 mm per app with the default 7 apps
        return t
    }

    private func fingers(_ p: Point, count: Int) -> [Finger] {
        // Symmetric around p, so the centre does not depend on the count.
        (0..<count).map { Finger(id: Int32($0), x: p.x + (Double($0) - Double(count - 1) / 2) * 18, y: p.y) }
    }

    /// Plays positions at 100 Hz with sensor-like jitter, then lifts.
    private func play(_ r: GestureRecognizer, _ path: [Point], fingers n: Int = 2, from t0: Double = 0, lift: Bool = true) -> [GestureAction] {
        var t = t0, out: [GestureAction] = []
        func send(_ f: [Finger]) { out += r.process(f, at: t); t += 0.01 }
        for c in 1..<max(n, 2) where c < n { send(Array(fingers(path[0], count: n).prefix(c))) }
        for (i, p) in path.enumerated() {
            let j = 0.08 * (i % 2 == 0 ? 1.0 : -1.0)
            send(fingers((p.x + j, p.y - j), count: n))
        }
        if lift { for c in stride(from: n - 1, through: 0, by: -1) { send(Array(fingers(path[path.count - 1], count: n).prefix(c))) } }
        return out
    }

    private func line(_ a: Point, _ b: Point, _ seconds: Double) -> [Point] {
        let n = max(1, Int(seconds * 100))
        return (0...n).map { let k = Double($0) / Double(n); return (a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k) }
    }

    private func net(_ a: [GestureAction]) -> Int {
        a.reduce(0) { if case .step(let n) = $1 { return $0 + n } else { return $0 } }
    }

    // MARK: Our gestures

    func testThreeFingerTapGoesToPreviousApp() {
        let r = GestureRecognizer(tuning: topZone)
        for (i, y) in [70.0, 20].enumerated() {
            XCTAssertEqual(play(r, line((65, y), (65.5, y), 0.1), fingers: 3, from: Double(i)), [.previousApp])
        }
    }

    func testLineOpensAndStepsBothWays() {
        // The first app at 4 mm; the next 0.2 s (5 mm at this speed) do not count; then three steps of 12.
        for (sign, start) in [(1.0, 30.0), (-1.0, 100.0)] {
            let a = play(GestureRecognizer(tuning: topZone), line((start, 65), (start + sign * 50, 65), 2))
            XCTAssertEqual(a.first, .open)
            XCTAssertEqual(a.last, .commit)
            XCTAssertEqual(net(a), Int(sign) * 4)
            XCTAssertEqual(a.filter { $0 == .open || $0 == .commit }.count, 2)
        }
    }

    func testQuickLineMovesExactlyOneApp() {
        for length in [15.0, 40, 70] {
            XCTAssertEqual(play(GestureRecognizer(tuning: topZone), line((30, 65), (30 + length, 65), 0.15)), [.open, .step(1), .commit])
        }
    }

    func testSelectionWaitsForThePanel() {
        // A dash while the panel is still invisible, then a rest: nothing is caught up afterwards.
        let dash = line((30, 65), (80, 65), 0.15) + line((80, 65), (80, 65), 0.5)
        XCTAssertEqual(play(GestureRecognizer(tuning: topZone), dash, lift: false), [.open, .step(1)])
        // Moving on from there counts as usual.
        XCTAssertEqual(net(play(GestureRecognizer(tuning: topZone), dash + line((80, 65), (93, 65), 0.3))), 2)
    }

    func testInstantPanelCountsMovementFromTheStart() {
        var instant = topZone
        instant.panelDelay = 0
        // 4 mm opens on the first app, 46 more are three steps of 12, however fast.
        for seconds in [0.15, 1] {
            XCTAssertEqual(net(play(GestureRecognizer(tuning: instant), line((30, 65), (80, 65), seconds))), 4, "\(seconds) s")
        }
    }

    func testLineCanGoBackAndDriftVertically() {
        let there = line((30, 65), (90, 65), 1.2), back = line((90, 65), (54, 50), 0.8)
        let a = play(GestureRecognizer(tuning: topZone), there + back)
        XCTAssertLessThanOrEqual(abs(net(a) - 1), 1)
        XCTAssertEqual(a.last, .commit)
    }

    func testSteppingIsProportionalToTheNumberOfApps() {
        let path = line((20, 65), (100, 65), 2)
        func steps(_ apps: Int) -> Int {
            let r = GestureRecognizer(tuning: topZone)
            r.appCount = { apps }
            return net(play(r, path)) - 1 // without the opening one
        }
        // About 68 mm count; the whole list takes 84.
        for apps in [5, 10, 20, 30] {
            XCTAssertLessThanOrEqual(abs(Double(steps(apps)) - Double(apps) * 68 / 84), 1, "\(apps) apps")
        }
    }

    func testSpeedSetting() {
        typealias T = GestureRecognizer.Tuning
        XCTAssertEqual(T.listTravel(speed: 0), 140, accuracy: 0.01)
        XCTAssertEqual(T.listTravel(speed: 0.5), 70, accuracy: 0.01)
        XCTAssertEqual(T.listTravel(speed: 1), 35, accuracy: 0.01)
        XCTAssertEqual(T.listTravel(speed: 9), 35, accuracy: 0.01)
        var t = T()
        t.listTravel = 35
        XCTAssertEqual(t.step(appCount: 100), 2.5)
        t.listTravel = 140
        XCTAssertEqual(t.step(appCount: 1), 24)
        XCTAssertEqual(t.step(appCount: 0), 24)
    }

    func testWholeTrackpadOption() {
        XCTAssertGreaterThan(net(play(GestureRecognizer(), line((30, 15), (80, 15), 0.5))), 0)
    }

    func testMovementIsClaimedBeforeThePanelOpens() {
        let r = GestureRecognizer(tuning: topZone)
        XCTAssertEqual(play(r, line((30, 65), (33, 65), 0.1), lift: false), [])
        XCTAssertTrue(r.ownsMovement)
        XCTAssertFalse(r.isPanelOpen)
        XCTAssertEqual(r.process([], at: 1), [], "too short to do anything")
        XCTAssertFalse(r.ownsMovement)
    }

    func testGesturesCanBeTurnedOff() {
        let swipe = line((30, 65), (80, 65), 0.5), tap = line((65, 45), (65, 45), 0.1)
        var t = topZone
        t.tapEnabled = false
        XCTAssertEqual(play(GestureRecognizer(tuning: t), tap, fingers: 3), [])
        XCTAssertGreaterThan(net(play(GestureRecognizer(tuning: t), swipe)), 0)
        t.tapEnabled = true
        t.lineEnabled = false
        XCTAssertEqual(play(GestureRecognizer(tuning: t), swipe), [])
        XCTAssertEqual(play(GestureRecognizer(tuning: t), tap, fingers: 3), [.previousApp])
    }

    // MARK: Everything that belongs to macOS

    func testSystemSwipesAreIgnored() {
        let targets: [Point] = [(100, 65), (30, 65), (65, 20)]
        for n in 3...5 {
            for to in targets {
                for seconds in [0.08, 0.3, 1] {
                    let r = GestureRecognizer(tuning: topZone)
                    XCTAssertEqual(play(r, line((65, 65), to, seconds), fingers: n), [], "\(n) fingers to \(to)")
                    XCTAssertFalse(r.ownsMovement)
                }
            }
            XCTAssertEqual(play(GestureRecognizer(), line((65, 45), (65, 45), 1), fingers: n), [], "resting")
        }
        for n in [1, 2, 4, 5] {
            XCTAssertEqual(play(GestureRecognizer(), line((65, 45), (65, 45), 0.08), fingers: n), [], "\(n)-finger tap")
        }
    }

    func testScrollingIsLeftAlone() {
        let paths = [
            line((30, 40), (100, 40), 0.4),                                // sideways below the zone
            line((30, 50), (100, 70), 0.4),                                // drifting into the zone
            line((65, 75), (68, 10), 0.4),                                 // down from the zone
            line((65, 15), (65, 70), 0.4) + line((65, 70), (110, 70), 0.4), // up, then sideways in the zone
            line((50, 60), (80, 78), 0.3),                                 // diagonal in the zone
        ]
        for (i, path) in paths.enumerated() {
            let r = GestureRecognizer(tuning: topZone)
            XCTAssertEqual(play(r, path, lift: false), [], "path \(i)")
            XCTAssertFalse(r.ownsMovement, "path \(i)")
        }
    }

    func testExcludedAppKeepsItsSwipes() {
        let r = GestureRecognizer()
        var asked = 0
        r.mayClaimLine = { asked += 1; return false }
        XCTAssertEqual(play(r, line((30, 65), (100, 65), 0.5), lift: false), [])
        XCTAssertFalse(r.ownsMovement, "the app must receive the scroll")
        XCTAssertEqual(asked, 1, "the check is too slow to repeat on every frame")
        _ = r.process([], at: 1)
        XCTAssertEqual(play(r, line((65, 45), (65, 45), 0.1), fingers: 3, from: 2), [.previousApp], "taps still work")
        r.mayClaimLine = { true }
        XCTAssertGreaterThan(net(play(r, line((30, 65), (100, 65), 0.5), from: 3)), 0)
    }

    /// Moves two fingers independently, by the given amounts in mm.
    private func playTwo(_ a: Point, by da: Point, _ b: Point, by db: Point, seconds: Double = 0.4) -> [GestureAction] {
        let r = GestureRecognizer(), n = Int(seconds * 100)
        var out: [GestureAction] = []
        for i in 0...n {
            let k = Double(i) / Double(n)
            out += r.process([Finger(id: 1, x: a.x + da.x * k, y: a.y + da.y * k),
                              Finger(id: 2, x: b.x + db.x * k, y: b.y + db.y * k)], at: Double(i) / 100)
        }
        return out + r.process([], at: seconds + 0.01)
    }

    func testSpreadingAndPinchingAreIgnored() {
        let l: Point = (50, 45), r: Point = (70, 45)
        for seconds in [0.1, 0.4, 1.5] {
            // Real pinches are uneven, so the midpoint drifts sideways.
            for (da, db) in [(-20.0, 20.0), (-25, 10), (-10, 25), (0, 30), (-30, 0), (3, 30), (8, -8), (2, -16), (18, 0)] {
                for dy in [0.0, 8, -8] {
                    XCTAssertEqual(playTwo(l, by: (da, -dy), r, by: (db, dy), seconds: seconds), [], "\(da) \(db) dy \(dy) in \(seconds) s")
                }
            }
            // Thumb below, finger above.
            XCTAssertEqual(playTwo((50, 30), by: (-6, -10), (65, 60), by: (14, 12), seconds: seconds), [])
        }
    }

    func testUnevenLineStillWorks() {
        let l: Point = (30, 45), r: Point = (50, 47)
        for (da, db) in [(40.0, 40.0), (44, 36), (36, 44), (46, 34)] {
            XCTAssertGreaterThan(net(playTwo(l, by: (da, 3), r, by: (db, -2))), 1, "\(da) \(db)")
        }
    }

    func testOneFingerMayStartSlightlyEarlier() {
        let rec = GestureRecognizer()
        var out: [GestureAction] = []
        for i in 0...60 {
            let x = Double(i) * 0.7
            out += rec.process([Finger(id: 1, x: 30 + x, y: 45), Finger(id: 2, x: 50 + max(0, x - 2.5), y: 45)], at: Double(i) / 100)
        }
        XCTAssertGreaterThan(net(out), 1)
    }

    func testPinchAndRotationAreIgnored() {
        let r = GestureRecognizer()
        for i in 0...200 {
            let a = Double(i) * 3 * .pi / 180, d = 10 + Double(i) * 0.1
            XCTAssertEqual(r.process([Finger(id: 1, x: 65 + d * cos(a), y: 45 + d * sin(a)),
                                      Finger(id: 2, x: 65 - d * cos(a), y: 45 - d * sin(a))], at: Double(i) / 100), [])
        }
        XCTAssertFalse(r.ownsMovement)
    }

    // MARK: Safety

    func testThirdFingerCancels() {
        let r = GestureRecognizer(tuning: topZone), swipe = line((30, 65), (80, 65), 0.5)
        _ = play(r, swipe, lift: false)
        XCTAssertTrue(r.isPanelOpen)
        XCTAssertEqual(r.process(fingers((80, 65), count: 3), at: 1), [.cancel])
        XCTAssertEqual(play(r, swipe, from: 1.1), [], "blocked until lift")
        XCTAssertGreaterThan(net(play(r, swipe, from: 5)), 0)
    }

    func testAbortReleasesCmd() {
        let r = GestureRecognizer(tuning: topZone)
        _ = play(r, line((30, 65), (80, 65), 0.5), lift: false)
        XCTAssertEqual(r.abort(), [.cancel])
        XCTAssertEqual(r.abort(), [])
        XCTAssertEqual(r.process([], at: 2), [])
    }
}
