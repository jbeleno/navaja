import XCTest
@testable import Navaja

@MainActor
final class PowerSourceWatchTests: XCTestCase {
    func testStopsWhenReleased() throws {
        var watch = PowerSourceWatch {}
        let source = try XCTUnwrap(watch?.source)
        XCTAssertTrue(CFRunLoopSourceIsValid(source))
        XCTAssertTrue(CFRunLoopContainsSource(CFRunLoopGetMain(), source, .defaultMode))
        watch = nil
        XCTAssertFalse(CFRunLoopSourceIsValid(source))
    }
}
