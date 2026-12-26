import AppKit
import XCTest
@testable import Navaja

/// Un personaje inventado: dos fotogramas con un cuadrado que cambia de color.
enum SampleSprite {
    static func make(mirrors: Bool = false) -> CharacterSprite {
        let size = CGSize(width: 40, height: 40)
        let images = [CGColor(red: 1, green: 0.5, blue: 0, alpha: 1), CGColor(red: 0, green: 0.5, blue: 1, alpha: 1)].map { color in
            CGImage.drawing(size) {
                $0.setFillColor(color)
                $0.fill(CGRect(origin: .zero, size: size))
            }!
        }
        return CharacterSprite(idle: SpriteFrames(images: images, duration: 0.4), mirrors: mirrors)
    }

    /// El mismo, como fichero.
    static let gif: Data = {
        let data = NSMutableData()
        let images = make().idle.images
        let file = CGImageDestinationCreateWithData(data, "com.compuserve.gif" as CFString, images.count, nil)!
        for image in images {
            CGImageDestinationAddImage(file, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.2]] as CFDictionary)
        }
        CGImageDestinationFinalize(file)
        return data as Data
    }()
}

@MainActor
final class CharacterLayerViewTests: XCTestCase {
    private var window: NSWindow!
    private var view: CharacterLayerView!

    override func setUp() async throws {
        let frame = NSRect(x: 0, y: 0, width: 190 + 2 * NotchGeometry.mascotWing, height: 32)
        view = CharacterLayerView(frame: frame)
        window = NotchPanel(frame: frame.offsetBy(dx: 40_000, dy: 40_000))
        window.contentView = view
        window.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        view.setSprite(SampleSprite.make(), height: 28)
    }

    override func tearDown() async throws { window.orderOut(nil) }

    private func wait(_ seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds)) }

    private func assertAtHome(line: UInt = #line) {
        XCTAssertEqual(view.side, .right, line: line)
        XCTAssertEqual(view.body.position.x, view.spot(.right), line: line)
        XCTAssertFalse(view.isBusy, line: line)
    }

    func testWalksToTheOtherSideAndBack() async throws {
        assertAtHome()
        view.walk(to: .left, duration: 0.2)
        XCTAssertTrue(view.isBusy)
        try await wait(0.4)
        XCTAssertEqual(view.side, .left)
        XCTAssertEqual(view.body.position.x, view.spot(.left))
        let total = view.lead(friends: [SampleSprite.make()], speed: 900, friendHeight: 25)
        XCTAssertGreaterThan(total, 0.9)
        try await wait(total + 0.3)
        assertAtHome()
        XCTAssertEqual(view.layer?.sublayers?.count, 2, "El amigo se quita al salir")
    }

    func testMusicCutsAWalkAndItStaysHome() async throws {
        view.walk(to: .left, duration: 0.6)
        try await wait(0.2)
        view.returnHome()
        assertAtHome()
        try await wait(0.7)
        assertAtHome()
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()
        assertAtHome()
    }

    func testFightEndsAtHomeWithoutTheRival() async throws {
        await view.fight(rival: SampleSprite.make(), wins: false)
        assertAtHome()
        XCTAssertNil(view.fight)
    }

    func testFightCutHalfway() async throws {
        let fight = Task { await view.fight(rival: SampleSprite.make(), wins: true) }
        try await wait(1.2)
        XCTAssertNotNil(view.fight)
        view.returnHome()
        await fight.value
        assertAtHome()
    }

    func testStaysInsideItsWing() {
        XCTAssertGreaterThan(view.spot(.right), view.bounds.maxX - NotchGeometry.mascotWing)
        XCTAssertLessThanOrEqual(view.spot(.right) + view.body.bounds.width / 2, view.bounds.maxX)
        XCTAssertGreaterThanOrEqual(view.spot(.left) - view.body.bounds.width / 2, view.bounds.minX)
        XCTAssertLessThanOrEqual(view.body.bounds.height, view.bounds.height)
    }
}
