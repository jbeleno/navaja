import XCTest
@testable import Navaja

/// Lo que se guarda en una ficha y cómo sale en la copia legible y en el CSV.
final class VaultContentTests: XCTestCase {
    private var full: VaultEntry {
        VaultEntry(title: "Banco <b>", link: "banco.example/a?b=1&c=2", username: "ana", password: "a\"b,c", blocks: [
            .newText("línea 1\nlínea 2"),
            NoteBlock(kind: .list, title: "Códigos", items: ["111", ""]),
            NoteBlock(kind: .table, title: "Cuentas", rows: [["Nombre", "Número"], ["Ahorros"]]),
        ])
    }

    func testReadsNotesFromTheFirstVersions() throws {
        let json = """
        {"id":"00000000-0000-0000-0000-000000000001","title":"Wi-Fi","link":"","username":"","password":"x","notes":"en la nevera","updatedAt":0}
        """
        let entry = try JSONDecoder().decode(VaultEntry.self, from: Data(json.utf8))
        XCTAssertEqual(entry.blocks.map(\.text), ["en la nevera"])
        XCTAssertEqual(try JSONDecoder().decode(VaultEntry.self, from: JSONEncoder().encode(entry)), entry)
    }

    func testSearchIgnoresAccentsAndNeverLooksInThePassword() {
        let entry = VaultEntry(title: "Cámara", link: "", username: "ana", password: "tesoro", blocks: [.newText("código 42")])
        XCTAssertTrue(entry.matches(["camara", "ANA", "codigo"]))
        XCTAssertFalse(entry.matches(["tesoro"]))
        XCTAssertTrue(entry.matches([]))
    }

    func testLinkWithoutSchemeOpensWithHTTPS() {
        XCTAssertEqual(full.url?.absoluteString, "https://banco.example/a?b=1&c=2")
        XCTAssertEqual(full.host, "banco.example")
        XCTAssertNil(VaultEntry.empty().url)
    }

    func testReadableCopyEscapesWhatYouWrote() {
        let html = VaultExporter.html([full])
        XCTAssertTrue(html.contains("<h2>Banco &lt;b&gt;</h2>"))
        XCTAssertTrue(html.contains("<code>a&quot;b,c</code>"))
        XCTAssertTrue(html.contains("href=\"https://banco.example/a?b=1&amp;c=2\""))
        XCTAssertTrue(html.contains("<p>línea 1<br>línea 2</p>"))
        XCTAssertTrue(html.contains("<ul><li>111</li></ul>"))
        XCTAssertTrue(html.contains("<tr><td>Ahorros</td><td></td></tr>"))
    }

    func testPasswordsCSVQuotesEveryField() {
        XCTAssertEqual(PasswordsExporter.csv([full]), """
        "Title","URL","Username","Password","Notes","OTPAuth"
        "Banco <b>","https://banco.example/a?b=1&c=2","ana","a""b,c","línea 1
        línea 2

        Códigos
        • 111

        Cuentas
        Nombre | Número
        Ahorros | ",""

        """)
    }

    func testPastedTables() {
        XCTAssertEqual(NoteBlock.table(fromPasted: "a\tb\n1\t2\n")?.rows, [["a", "b"], ["1", "2"]])
        XCTAssertEqual(NoteBlock.table(fromPasted: "a;b;c\n1;2")?.rows, [["a", "b", "c"], ["1", "2", ""]])
        XCTAssertNil(NoteBlock.table(fromPasted: " \n"))
    }
}
