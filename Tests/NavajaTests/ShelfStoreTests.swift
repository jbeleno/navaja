import XCTest
@testable import Navaja

@MainActor
final class ShelfStoreTests: XCTestCase {
    private var root: URL!
    private var list: URL { root.appendingPathComponent("estante.json") }

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
    }

    private func file(_ name: String) throws -> URL {
        let url = root.appendingPathComponent(name)
        try Data("x".utf8).write(to: url)
        return url
    }

    func testRemembersWithoutRepeating() throws {
        let one = try file("uno.txt")
        let shelf = ShelfStore(storeURL: list)
        shelf.add([one, one])
        shelf.add([one])
        XCTAssertEqual(ShelfStore(storeURL: list).files, [one])
        shelf.remove(one)
        XCTAssertTrue(ShelfStore(storeURL: list).files.isEmpty)
    }

    func testForgetsWhatIsGoneButNotWhatIsOnADisconnectedDisk() throws {
        let one = try file("uno.txt")
        let onDisk = "/Volumes/Disco que no está \(UUID().uuidString)/foto.png"
        try JSONEncoder().encode([one.path, root.path + "/borrado.txt", onDisk]).write(to: list)
        let shelf = ShelfStore(storeURL: list)
        XCTAssertEqual(shelf.files, [one])
        XCTAssertEqual(try JSONDecoder().decode([String].self, from: Data(contentsOf: list)), [one.path, onDisk])
        shelf.clear()
        XCTAssertTrue(shelf.files.isEmpty)
        XCTAssertEqual(try JSONDecoder().decode([String].self, from: Data(contentsOf: list)), [onDisk])
    }

    /// Con el disco fuera no se sabe que es una carpeta, y su URL sale sin la barra del final.
    func testAFolderFromADisconnectedDiskIsNotRepeated() throws {
        let folder = "/Volumes/Disco que no está \(UUID().uuidString)/fotos"
        try JSONEncoder().encode([folder]).write(to: list)
        let shelf = ShelfStore(storeURL: list)
        shelf.add([URL(fileURLWithPath: folder, isDirectory: true)])
        XCTAssertEqual(try JSONDecoder().decode([String].self, from: Data(contentsOf: list)), [folder])
    }

    func testDamagedListStartsEmpty() throws {
        try Data("{roto".utf8).write(to: list)
        XCTAssertTrue(ShelfStore(storeURL: list).files.isEmpty)
    }
}
