import AppKit
import XCTest
@testable import Navaja

@MainActor
final class ClipboardBrowserTests: XCTestCase {
    private let pasteboard = NSPasteboard.withUniqueName()
    private var root: URL!
    private var history: ClipboardHistory!
    private var browser: ClipboardBrowser!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        history = ClipboardHistory(store: ClipStore(root: root), pasteboard: pasteboard)
        for text in ["Una Canción\n  muy   larga", "https://example.com/cancion", "tres", "dos", "uno"] { copy(text) }
        browser = ClipboardBrowser(history: history)
    }

    override func tearDown() async throws {
        pasteboard.releaseGlobally()
        try? FileManager.default.removeItem(at: root)
    }

    private func copy(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        history.poll()
    }

    func testSearchNeedsEveryWordAndIgnoresAccents() {
        browser.query = "cancion"
        XCTAssertEqual(browser.results.count, 2)
        browser.query = "LARGÁ cancion"
        XCTAssertEqual(browser.results.count, 1)
        browser.query = "cancion corta"
        XCTAssertTrue(browser.results.isEmpty)
        XCTAssertNil(browser.selected)
        var index = ClipIndex()
        XCTAssertEqual(index.search([.image(file: "a.png")], tokens: ["IMAGEN"]).count, 1)
    }

    func testFiltersGoAround() {
        browser.nextFilter(-1)
        XCTAssertEqual(browser.filter, .images)
        browser.nextFilter(1)
        XCTAssertEqual(browser.filter, .all)
        browser.filter = .links
        XCTAssertEqual(browser.results.map(\.text), ["https://example.com/cancion"])
        browser.filter = .text
        XCTAssertEqual(browser.results.count, 4)
    }

    func testPinnedKeepTheOrderInWhichTheyWerePinned() {
        browser.move(2)
        browser.togglePin()
        browser.move(-2)
        browser.togglePin()
        copy("tres")
        browser.filter = .pinned
        XCTAssertEqual(browser.results.map(\.text), ["tres", "uno"])
        XCTAssertEqual(browser.item(number: 2)?.text, "uno")
        XCTAssertNil(browser.item(number: 3))
    }

    func testRemovingSelectsTheNextOneAndUndoGoesBack() {
        browser.move(1)
        XCTAssertEqual(browser.selected?.text, "dos")
        browser.removeSelected()
        XCTAssertEqual(browser.selected?.text, "tres")
        browser.undoRemove()
        XCTAssertEqual(browser.selected?.text, "dos")
        XCTAssertEqual(browser.results.count, 5)
    }

    func testCopyingSomethingNewDoesNotMoveTheSelection() {
        browser.move(1)
        copy("nuevo")
        XCTAssertEqual(browser.results.first?.text, "nuevo")
        XCTAssertEqual(browser.selected?.text, "dos")
    }

    func testSnippetStartsNearWhatWasSearched() {
        XCTAssertEqual(ClipSearch.snippet("Una Canción\n  muy   larga", tokens: []), "Una Canción muy larga")
        let far = String(repeating: "x ", count: 60) + "aguja y más"
        XCTAssertTrue(ClipSearch.snippet(far, tokens: ["aguja"]).hasPrefix("…"))
        XCTAssertTrue(ClipSearch.snippet(far, tokens: ["aguja"]).contains("aguja y más"))
    }

    func testOnlyATextThatIsAllLinkIsALink() {
        XCTAssertTrue(ClipItem.text(" https://example.com/a?b=c \n").isLink)
        XCTAssertFalse(ClipItem.text("mira https://example.com").isLink)
        XCTAssertFalse(ClipItem.text("https:").isLink)
        XCTAssertFalse(ClipItem.text("file:///etc/hosts").isLink)
    }
}
