import XCTest
@testable import Navaja

final class MouseScreenTests: XCTestCase {
    func testTopEdgeBelongsToTheScreenBelowIt() {
        let mac = NSRect(x: 0, y: 0, width: 1512, height: 982)
        let monitor = NSRect(x: 0, y: 982, width: 1920, height: 1080)
        let edge = NSPoint(x: 700, y: 982)
        XCTAssertTrue(mac.containsMouse(edge))
        XCTAssertFalse(monitor.containsMouse(edge))
        XCTAssertTrue(monitor.containsMouse(NSPoint(x: 700, y: 2062)))
    }
}
