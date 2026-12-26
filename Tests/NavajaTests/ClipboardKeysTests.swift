import AppKit
import Carbon.HIToolbox
import SwiftUI
import XCTest
@testable import Navaja

/// Las teclas del panel, tal como llegan a su ventana (fuera de pantalla y sin el foco).
@MainActor
final class ClipboardKeysTests: XCTestCase {
    private let pasteboard = NSPasteboard.withUniqueName()
    private var root: URL!
    private var history: ClipboardHistory!
    private var browser: ClipboardBrowser!
    private var window: NSPanel!
    private var picked: [String] = []

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        history = ClipboardHistory(store: ClipStore(root: root), pasteboard: pasteboard)
        for text in ["tres", "dos", "uno"] {
            pasteboard.clearContents()
            pasteboard.setString(text, forType: .string)
            history.poll()
        }
        browser = ClipboardBrowser(history: history)
        window = NSPanel(contentRect: NSRect(x: 40_000, y: 40_000, width: 780, height: 520), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: ClipboardView(browser: browser) { [weak self] item, paste in
            self?.picked.append((item.text ?? "") + (paste ? " (pegar)" : ""))
        })
        window.orderFrontRegardless()
        try await Task.sleep(for: .milliseconds(200))
    }

    override func tearDown() async throws {
        window.orderOut(nil)
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: root)
    }

    /// Como las manda el teclado de verdad, con los caracteres que pone macOS.
    private func press(_ code: Int, _ modifiers: CGEventFlags) async throws -> Bool {
        let key = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true))
        key.flags = modifiers
        let event = try XCTUnwrap(NSEvent(cgEvent: key))
        let handled = window.performKeyEquivalent(with: event)
        try await Task.sleep(for: .milliseconds(80))
        return handled
    }

    func testEverythingWorksWithoutTheMouse() async throws {
        var handled = try await press(kVK_ANSI_2, .maskCommand)
        XCTAssertTrue(handled)
        handled = try await press(kVK_Return, .maskAlternate)
        XCTAssertTrue(handled)
        XCTAssertEqual(picked, ["dos", "uno (pegar)"])

        handled = try await press(kVK_ANSI_P, .maskCommand)
        XCTAssertTrue(handled)
        XCTAssertEqual(history.items.filter(\.isPinned).map(\.text), ["uno"])

        handled = try await press(kVK_Delete, .maskCommand)
        XCTAssertTrue(handled)
        XCTAssertEqual(history.items.map(\.text), ["dos", "tres"])
        handled = try await press(kVK_ANSI_Z, .maskCommand)
        XCTAssertTrue(handled)
        XCTAssertEqual(history.items.count, 3)
        // Sin nada que deshacer, ⌘Z es del buscador.
        handled = try await press(kVK_ANSI_Z, .maskCommand)
        XCTAssertFalse(handled)

        handled = try await press(kVK_Tab, .maskControl)
        XCTAssertTrue(handled)
        XCTAssertEqual(browser.filter, .pinned)
        handled = try await press(kVK_Tab, [.maskControl, .maskShift])
        XCTAssertTrue(handled)
        XCTAssertEqual(browser.filter, .all)
    }
}
