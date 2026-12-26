import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Navaja

@MainActor
final class SecretClipboardTests: XCTestCase {
    private let pasteboard = NSPasteboard.withUniqueName()

    override func tearDown() async throws { pasteboard.releaseGlobally() }

    func testPasswordIsHiddenFromHistoriesAndClearedLater() async throws {
        SecretClipboard.copy("secreta", clearsLater: true, in: pasteboard, after: .milliseconds(100))
        XCTAssertEqual(pasteboard.string(forType: .string), "secreta")
        XCTAssertTrue(pasteboard.types?.contains(.init("org.nspasteboard.ConcealedType")) == true)
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    /// macOS los devuelve en el orden en que se escribieron.
    func testTheMarkIsThereBeforeThePassword() {
        SecretClipboard.copy("secreta", clearsLater: true, in: pasteboard)
        XCTAssertEqual(pasteboard.types?.first, .init("org.nspasteboard.ConcealedType"))
    }

    func testClearingDoesNotTouchWhatWasCopiedAfter() async throws {
        SecretClipboard.copy("secreta", clearsLater: true, in: pasteboard, after: .milliseconds(100))
        pasteboard.clearContents()
        pasteboard.setString("otra cosa", forType: .string)
        SecretClipboard.clearNow()
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(pasteboard.string(forType: .string), "otra cosa")
    }

    func testQuittingClearsThePasswordAtOnce() {
        SecretClipboard.copy("secreta", clearsLater: true, in: pasteboard)
        SecretClipboard.clearNow()
        XCTAssertNil(pasteboard.string(forType: .string))
    }

    func testUserNameStays() {
        SecretClipboard.copy("ana@example.com", clearsLater: false, in: pasteboard)
        SecretClipboard.clearNow()
        XCTAssertEqual(pasteboard.string(forType: .string), "ana@example.com")
    }

    /// Lo que hace ⌘C con texto seleccionado: `NSText.copy`, sin marcas.
    @objc private func copySelection() {
        pasteboard.clearContents()
        pasteboard.setString("seleccionada", forType: .string)
    }

    @objc private func cut(_ sender: Any?) { copySelection() }

    @objc private func doNothing() {}
    private var isVaultInFront = true

    func testSelectedTextIsAlsoCopiedAsASecret() throws {
        // Las órdenes de un menú las reparte la aplicación.
        _ = NSApplication.shared
        let copies = SelectionCopies(in: pasteboard) { [unowned self] in isVaultInFront }
        defer { copies.stop() }
        let menu = NSMenu()
        menu.addItem(withTitle: "Copiar", action: #selector(copySelection), keyEquivalent: "c").target = self
        menu.addItem(withTitle: "Otra cosa", action: #selector(doNothing), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Cortar", action: #selector(cut), keyEquivalent: "").target = self
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

        // Una orden que no copia no marca lo que ya hubiera.
        copySelection()
        menu.performActionForItem(at: 1)
        XCTAssertFalse(pasteboard.types?.contains(concealed) == true)

        let commandC = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0, context: nil,
                                        characters: "c", charactersIgnoringModifiers: "c", isARepeat: false, keyCode: UInt16(kVK_ANSI_C))
        XCTAssertTrue(menu.performKeyEquivalent(with: try XCTUnwrap(commandC)))
        XCTAssertEqual(pasteboard.string(forType: .string), "seleccionada")
        XCTAssertTrue(pasteboard.types?.contains(concealed) == true)
        SecretClipboard.clearNow()
        XCTAssertNil(pasteboard.string(forType: .string))

        // Lo cortado ya no está en la ficha: oculto sí, pero sin caducidad.
        menu.performActionForItem(at: 2)
        XCTAssertTrue(pasteboard.types?.contains(concealed) == true)
        SecretClipboard.clearNow()
        XCTAssertEqual(pasteboard.string(forType: .string), "seleccionada")

        isVaultInFront = false
        menu.performActionForItem(at: 0)
        XCTAssertFalse(pasteboard.types?.contains(concealed) == true)
    }

    func testGeneratedPasswordsHaveEveryKindOfCharacter() {
        for _ in 0..<200 {
            let password = PasswordGenerator.make()
            XCTAssertEqual(password.count, 20)
            XCTAssertTrue(password.contains(where: \.isLetter))
            XCTAssertTrue(password.contains(where: \.isNumber))
            XCTAssertTrue(password.contains { "!@#$%&*-_+=?".contains($0) })
            XCTAssertFalse(password.contains { "0O1lI".contains($0) })
        }
    }
}
