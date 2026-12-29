import XCTest
@testable import GestureCore

final class SwitcherListTests: XCTestCase {
    func testFirstStepGoesToPreviousAppAndBack() {
        var list = SwitcherList(recent: [1, 2, 3])
        list.open(running: [3, 2, 1], frontmost: 1)
        XCTAssertEqual(list.items, [1, 2, 3])
        list.step(1)
        XCTAssertEqual(list.selected, 2)
        list.activated(2)
        list.open(running: [3, 2, 1], frontmost: 2)
        XCTAssertEqual(list.items, [2, 1, 3])
        list.step(1)
        XCTAssertEqual(list.selected, 1)
    }

    func testWrapsBothWays() {
        var list = SwitcherList(recent: [1, 2, 3])
        list.open(running: [1, 2, 3], frontmost: 1)
        list.step(-1)
        XCTAssertEqual(list.selected, 3)
        list.step(1)
        XCTAssertEqual(list.selected, 1)
    }

    func testQuitAndNewApps() {
        var list = SwitcherList(recent: [1, 2, 3])
        list.open(running: [1, 3, 4], frontmost: 3)
        XCTAssertEqual(list.items, [3, 1, 4])
    }

    func testFrontmostOutsideTheList() {
        var list = SwitcherList(recent: [1, 2])
        list.open(running: [1, 2], frontmost: 99) // a menu bar app or a launcher
        XCTAssertNil(list.selected)
        list.step(1)
        XCTAssertEqual(list.selected, 1)
    }

    func testNoApps() {
        var list = SwitcherList()
        list.open(running: [], frontmost: nil)
        list.step(1)
        XCTAssertNil(list.selected)
    }
}
