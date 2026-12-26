import XCTest
@testable import Navaja

final class CommandTapsTests: XCTestCase {
    private var taps = CommandTaps()
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func down(_ time: TimeInterval) -> CommandTaps.Step { taps.down(at: start + time) }
    private func up(_ time: TimeInterval, wasHeld: Bool = false) { taps.up(at: start + time, wasHeld: wasHeld) }

    func testThreeQuickTapsToggleAndStartOver() {
        XCTAssertEqual(down(0), .none); up(0.1)
        XCTAssertEqual(down(0.3), .hold); up(0.4)
        XCTAssertEqual(down(0.6), .toggle)
        XCTAssertFalse(taps.isDown)
        up(0.7)
        XCTAssertEqual(down(0.8), .none)
    }

    func testTapAndHold() {
        XCTAssertEqual(down(0), .none); up(0.1)
        XCTAssertEqual(down(0.3), .hold); up(2, wasHeld: true)
        XCTAssertEqual(down(2.1), .none)
    }

    func testSlowTapsOrLongPressesDoNotCount() {
        XCTAssertEqual(down(0), .none); up(0.1)
        XCTAssertEqual(down(0.6), .none); up(1.5)
        XCTAssertEqual(down(1.6), .none)
    }

    /// ⌘C entre medias: copiar no es tocar.
    func testAnotherKeyStartsOver() {
        XCTAssertEqual(down(0), .none); up(0.1)
        taps.reset()
        XCTAssertEqual(down(0.2), .none)
    }
}
