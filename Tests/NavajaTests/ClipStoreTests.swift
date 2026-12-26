import XCTest
@testable import Navaja

@MainActor
final class ClipStoreTests: XCTestCase {
    private var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func stored(_ data: Data, in store: ClipStore) -> String? {
        ClipStore.encode(data).flatMap { store.save($0) ? $0.name : nil }
    }

    private func pixel(_ color: NSColor, width: Int = 1, height: Int = 1) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.setColor(color, atX: 0, y: 0)
        return rep.representation(using: .png, properties: [:])!
    }

    func testDamagedListKeepsImagesAndIsSetAside() throws {
        let store = ClipStore(root: root)
        let image = try XCTUnwrap(stored(pixel(NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1)), in: store))
        let list = root.appendingPathComponent("historial.json")
        try Data("{roto".utf8).write(to: list)

        let items = store.loadItems()
        store.removeUnusedImages(keeping: items)

        XCTAssertEqual(items.map(\.imageFile), [image])
        XCTAssertNotNil(store.pngData(named: image))
        XCTAssertFalse(FileManager.default.fileExists(atPath: list.path))
        let files = try FileManager.default.contentsOfDirectory(atPath: root.path)
        XCTAssertEqual(files.filter { $0.precomposedStringWithCanonicalMapping.hasPrefix("historial-dañado-") }.count, 1)
    }

    func testMissingListKeepsTheImages() throws {
        let store = ClipStore(root: root)
        let image = try XCTUnwrap(stored(pixel(.red), in: store))
        XCTAssertEqual(store.loadItems().map(\.imageFile), [image])
    }

    /// Sin permiso no se sabe qué imágenes hay: que no salgan de la lista, que después se borrarían de verdad.
    func testImagesItCannotLookAtStayInTheList() throws {
        let store = ClipStore(root: root)
        let image = try XCTUnwrap(stored(pixel(.red), in: store))
        store.saveItems([.text("hola"), .image(file: image)])
        let folder = root.appendingPathComponent("imagenes").path
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: folder)
        let items = store.loadItems()
        store.removeUnusedImages(keeping: items)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder)
        XCTAssertEqual(items.map(\.imageFile), [nil, image])
        XCTAssertNotNil(store.pngData(named: image))
    }

    /// Sin sitio para la nueva entera, sigue la de antes.
    func testTheListIsReplacedWholeOrNotAtAll() throws {
        let store = ClipStore(root: root)
        store.saveItems([.text("de antes")])
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: root.path)
        store.saveItems([.text("nueva")])
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
        XCTAssertEqual(store.loadItems().map(\.text), ["de antes"])
    }

    func testImageSizeIsTheRealOneNotTheThumbnail() throws {
        let store = ClipStore(root: root)
        let name = try XCTUnwrap(stored(pixel(.red, width: 3000, height: 1000), in: store))
        XCTAssertEqual(store.image(named: name, size: .preview)?.representations.first?.pixelsWide, 1400)
        XCTAssertEqual(store.pixelSize(of: name), CGSize(width: 3000, height: 1000))
    }

    /// Lo que guardó una versión anterior, sin los campos de ahora.
    func testReadsListsFromOlderVersions() throws {
        let store = ClipStore(root: root)
        let id = UUID()
        let old = #"[{"id":"\#(id.uuidString)","kind":"text","text":"de antes","date":788000000}]"#
        try Data(old.utf8).write(to: root.appendingPathComponent("historial.json"))
        let items = store.loadItems()
        XCTAssertEqual(items.map(\.id), [id])
        XCTAssertEqual(items.first?.isPinned, false)
        store.saveItems(items)
        XCTAssertEqual(store.loadItems(), items)
    }

    func testOneUnreadableItemDoesNotTakeTheRestWithIt() throws {
        let store = ClipStore(root: root)
        let image = try XCTUnwrap(stored(pixel(.red), in: store))
        let list = #"[{"id":"\#(UUID().uuidString)","kind":"text","text":"bien","date":1},{"kind":"vídeo"},7]"#
        try Data(list.utf8).write(to: root.appendingPathComponent("historial.json"))
        let items = store.loadItems()
        XCTAssertEqual(items.map(\.text), [nil, "bien"])
        XCTAssertEqual(items.first?.imageFile, image)
        let files = try FileManager.default.contentsOfDirectory(atPath: root.path)
        XCTAssertEqual(files.filter { $0.precomposedStringWithCanonicalMapping.hasPrefix("historial-dañado-") }.count, 1)
        XCTAssertTrue(files.contains("historial.json"))
    }

    func testReadableListStillPrunesUnusedImages() throws {
        let store = ClipStore(root: root)
        let kept = try XCTUnwrap(stored(pixel(NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1)), in: store))
        let unused = try XCTUnwrap(stored(pixel(NSColor(deviceRed: 0, green: 0, blue: 1, alpha: 1)), in: store))
        store.saveItems([.text("hola"), .image(file: kept)])

        let items = store.loadItems()
        store.removeUnusedImages(keeping: items)

        XCTAssertEqual(items.count, 2)
        XCTAssertNotNil(store.pngData(named: kept))
        XCTAssertNil(store.pngData(named: unused))
    }
}
