import XCTest
@testable import GestureCore

final class WindowStackTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    private let center = CGPoint(x: 700, y: 500)

    func testOverlayAboveOrdinaryWindows() { // LaunchOS over a browser, under the Dock's invisible window
        let s = WindowStack([.init(pid: 1, layer: 20, frame: screen), .init(pid: 7, layer: 18, frame: screen), .init(pid: 2, layer: 0, frame: screen)])
        XCTAssertTrue(s.shows([7], at: center))
    }

    func testCoveredWindowDoesNotCount() {
        let s = WindowStack([.init(pid: 2, layer: 0, frame: screen), .init(pid: 7, layer: 0, frame: screen)])
        XCTAssertFalse(s.shows([7], at: center))
        XCTAssertTrue(s.shows([2], at: center))
    }

    func testOnlyWindowsUnderThePointerCount() {
        let s = WindowStack([.init(pid: 7, layer: 0, frame: CGRect(x: 0, y: 0, width: 100, height: 100)), .init(pid: 2, layer: 0, frame: screen)])
        XCTAssertFalse(s.shows([7], at: center))
        XCTAssertTrue(s.shows([7], at: CGPoint(x: 50, y: 50)))
    }

    func testEmpty() { XCTAssertFalse(WindowStack([]).shows([7], at: center)) }
}
