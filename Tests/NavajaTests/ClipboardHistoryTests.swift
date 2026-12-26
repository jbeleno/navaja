import AppKit
import XCTest
@testable import Navaja

@MainActor
final class ClipboardHistoryTests: XCTestCase {
    private let pasteboard = NSPasteboard.withUniqueName()
    private var root: URL!
    private var history: ClipboardHistory!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        history = reopened()
    }

    private func reopened(access: ClipboardHistory.Access = .allowed) -> ClipboardHistory {
        ClipboardHistory(store: ClipStore(root: root), pasteboard: pasteboard,
                         recognizeText: { _ in "Factura número 42" }, currentAccess: { _ in access })
    }

    override func tearDown() async throws {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: root)
    }

    @discardableResult
    private func copy(_ text: String, hidden: String? = nil) -> Task<Void, Never>? {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let hidden { pasteboard.setString("", forType: .init(hidden)) }
        return history.poll()
    }

    private func copyImage() -> Task<Void, Never>? {
        let image = NSImage(size: NSSize(width: 40, height: 20), flipped: false) { NSColor.red.setFill(); $0.fill(); return true }
        pasteboard.clearContents()
        pasteboard.setData(image.tiffRepresentation, forType: .tiff)
        return history.poll()
    }

    func testRepeatedTextGoesUpInsteadOfRepeating() {
        copy("uno")
        copy("dos")
        copy("uno")
        history.poll()
        XCTAssertEqual(history.items.map(\.text), ["uno", "dos"])
        XCTAssertEqual(reopened().items, history.items)
    }

    func testWhatPasswordManagersMarkIsNeverKept() {
        copy("secreta", hidden: "org.nspasteboard.ConcealedType")
        copy("de paso", hidden: "org.nspasteboard.TransientType")
        copy("de 1Password", hidden: "com.agilebits.onepassword")
        copy("  \n ")
        XCTAssertTrue(history.items.isEmpty)
    }

    func testVaultPasswordNeverEntersTheHistory() {
        SecretClipboard.copy("secreta", clearsLater: true, in: pasteboard)
        history.poll()
        SecretClipboard.clearNow()
        history.poll()
        XCTAssertTrue(history.items.isEmpty)
    }

    func testImageKeepsItsPlaceWhenATextIsCopiedWhileItIsConverted() async throws {
        copy("antes")
        let conversion = try XCTUnwrap(copyImage())
        copy("después")
        await conversion.value
        XCTAssertEqual(history.items.map { $0.text ?? "imagen" }, ["después", "imagen", "antes"])
        let file = try XCTUnwrap(history.items[1].imageFile)
        XCTAssertNotNil(history.store.pngData(named: file))
    }

    func testKeepsTheLastThousand() {
        for number in 0..<1003 { copy("\(number)") }
        XCTAssertEqual(history.items.count, 1000)
        XCTAssertEqual(history.items.first?.text, "1002")
        XCTAssertEqual(history.items.last?.text, "3")
    }

    func testKeepsTheLastTwoHundredImages() throws {
        let store = ClipStore(root: root)
        let images = (0...200).map { ClipItem.image(file: "\($0).png", date: Date(timeIntervalSinceNow: -Double($0))) }
        for image in images { try Data("png".utf8).write(to: root.appendingPathComponent("imagenes/\(image.imageFile!)")) }
        store.saveItems(images)
        history = reopened()
        copy("una más")
        XCTAssertEqual(history.items.count, 201)
        XCTAssertNotNil(store.pngData(named: "199.png"))
        XCTAssertNil(store.pngData(named: "200.png"))
    }

    func testRemovedStaysRemovedAfterReopening() {
        copy("una clave sin querer")
        copy("otra cosa")
        history.remove(history.items[1])
        XCTAssertEqual(reopened().items.map(\.text), ["otra cosa"])
    }

    func testPinnedSurvivesTheLimitClearingAndCopyingItAgain() throws {
        copy("fija")
        history.togglePin(history.items[0])
        for number in 0..<1000 { copy("\(number)") }
        XCTAssertEqual(history.items.count, 1001)
        XCTAssertEqual(history.items.last?.text, "fija")
        copy("fija")
        XCTAssertEqual(history.items.first?.text, "fija")
        XCTAssertTrue(history.items[0].isPinned)
        history.clear()
        XCTAssertEqual(reopened().items.map(\.text), ["fija"])
    }

    /// Lo apartado por ilegible sigue en claro: borrar el historial se lo lleva también.
    func testClearingLeavesNothingReadableOnDisk() throws {
        copy("una clave copiada sin querer")
        let list = root.appendingPathComponent("historial.json")
        let written = try XCTUnwrap(String(data: Data(contentsOf: list), encoding: .utf8))
        try Data(written.replacingOccurrences(of: "]", with: #",{"kind":"vídeo"}]"#).utf8).write(to: list)
        history = reopened()
        XCTAssertEqual(history.items.count, 1)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path).count, 3)

        history.clear()
        for file in try FileManager.default.subpathsOfDirectory(atPath: root.path) {
            let data = FileManager.default.contents(atPath: root.appendingPathComponent(file).path)
            XCTAssertNil(data?.range(of: Data("sin querer".utf8)), file)
        }
    }

    func testRemovedGoesBackToItsPlaceWithItsImage() async throws {
        copy("antes")
        await copyImage()?.value
        copy("después")
        let image = history.items[1]
        history.remove(image)
        history.remove(history.items[0])
        XCTAssertEqual(history.items.map(\.text), ["antes"])
        history.undoRemove()
        history.undoRemove()
        XCTAssertFalse(history.canUndo)
        XCTAssertEqual(history.items.map { $0.text ?? "imagen" }, ["después", "imagen", "antes"])
        XCTAssertNotNil(history.store.pngData(named: try XCTUnwrap(image.imageFile)))
        history.remove(image)
        history.forgetRemoved()
        XCTAssertNil(history.undoRemove())
        XCTAssertNil(history.store.pngData(named: try XCTUnwrap(image.imageFile)))
    }

    /// Con la lista llena, soltar uno antiguo lo saca: que no sea para siempre.
    func testUnpinningAnOldOneCanBeUndone() {
        copy("fija")
        history.togglePin(history.items[0])
        for number in 0..<1000 { copy("\(number)") }
        history.togglePin(history.items[1000])
        XCTAssertEqual(history.items.count, 1000)
        XCTAssertTrue(history.canUndo)
        history.undoRemove()
        XCTAssertEqual(history.items.last?.text, "fija")
        XCTAssertEqual(history.items.last?.isPinned, true)
    }

    func testImagesFromBeforeAreReadToo() async throws {
        await copyImage()?.value
        let list = root.appendingPathComponent("historial.json")
        let old = try String(contentsOf: list, encoding: .utf8).replacingOccurrences(of: #","recognizedText":"Factura número 42""#, with: "")
            .replacingOccurrences(of: #""recognizedText":"Factura número 42","#, with: "")
        try old.write(to: list, atomically: true, encoding: .utf8)
        history = reopened()
        XCTAssertNil(history.items[0].recognizedText)
        await history.readPendingImages(pause: .zero).value
        XCTAssertEqual(history.items[0].recognizedText, "Factura número 42")
        XCTAssertEqual(reopened().items, history.items)
    }

    func testUndoDoesNotRepeatWhatWasCopiedAgain() {
        copy("uno")
        copy("dos")
        history.remove(history.items[1])
        copy("uno")
        history.undoRemove()
        XCTAssertEqual(history.items.map(\.text), ["uno", "dos"])
    }

    func testImageIsFoundByTheTextInside() async throws {
        await copyImage()?.value
        XCTAssertEqual(history.items[0].recognizedText, "Factura número 42")
        var index = ClipIndex()
        XCTAssertEqual(index.search(reopened().items, tokens: ["numero", "FACTURA"]).count, 1)
        XCTAssertTrue(index.search(history.items, tokens: ["recibo"]).isEmpty)
    }

    func testHugeTextIsNotKept() {
        copy(String(repeating: "a", count: ClipboardHistory.maxTextBytes + 1))
        XCTAssertTrue(history.items.isEmpty)
        copy(String(repeating: "a", count: ClipboardHistory.maxTextBytes))
        XCTAssertEqual(history.items.count, 1)
    }

    func testWithoutPermissionItSaysSoAndKeepsNothing() {
        history = reopened(access: .denied)
        XCTAssertEqual(history.access, .denied)
        copy("no se ve")
        XCTAssertTrue(history.items.isEmpty)
    }

    /// macOS no escribe dos veces igual el PNG de una imagen sRGB: volver a leerla daba otro elemento.
    func testCopyingAnImageAgainFromTheHistoryDoesNotDuplicateIt() async throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0.2, blue: 0.4, alpha: 0.5))
        context.fillEllipse(in: CGRect(x: 20, y: 20, width: 200, height: 150))
        let image = NSBitmapImageRep(cgImage: try XCTUnwrap(context.makeImage()))
        pasteboard.clearContents()
        pasteboard.setData(image.tiffRepresentation, forType: .tiff)
        await history.poll()?.value
        history.togglePin(history.items[0])
        for _ in 0..<2 {
            history.copyToPasteboard(history.items[0])
            await history.poll()?.value
        }
        XCTAssertEqual(history.items.count, 1)
        XCTAssertTrue(history.items[0].isPinned)
    }
}
