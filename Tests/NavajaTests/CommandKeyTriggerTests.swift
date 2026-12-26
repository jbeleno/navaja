import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Navaja

/// Con teclas inventadas, sin escuchar el teclado del Mac.
@MainActor
final class CommandKeyTriggerTests: XCTestCase {
    private var log: [String] = []
    private lazy var trigger = CommandKeyTrigger(actions: .init(
        holdBegan: { [weak self] in self?.log.append("abre") },
        holdEnded: { [weak self] in self?.log.append("cierra") },
        toggle: { [weak self] in self?.log.append("fijo") }
    ))

    private func send(_ type: NSEvent.EventType, _ flags: NSEvent.ModifierFlags, key: Int) throws {
        trigger.handle(try XCTUnwrap(NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(key)
        )))
    }

    private func command(_ isDown: Bool) throws { try send(.flagsChanged, isDown ? .command : [], key: kVK_Command) }

    func testTapAndHoldShowsThemUntilReleased() async throws {
        try command(true)
        try command(false)
        try command(true)
        try await eventually { log == ["abre"] }
        // Probar uno de los atajos que se están viendo no los cierra.
        try send(.keyDown, .command, key: kVK_ANSI_C)
        XCTAssertEqual(log, ["abre"])
        try command(false)
        XCTAssertEqual(log, ["abre", "cierra"])
    }

    func testAShortcutRightAfterATapDoesNotShowThem() async throws {
        try command(true)
        try command(false)
        try command(true)
        try send(.keyDown, .command, key: kVK_ANSI_C)
        try await Task.sleep(for: .milliseconds(300))
        try command(false)
        XCTAssertEqual(log, [])
    }
}
