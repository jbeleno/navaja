import XCTest
@testable import Navaja

/// Lo que mandan los scripts de fuera con `open navaja://…`: es un contrato.
final class LinksTests: XCTestCase {
    private func notice(_ query: String) -> MonitorNotice? {
        URL(string: "navaja://aviso?\(query)").flatMap(MonitorNotice.init(url:))
    }

    func testNoticeKinds() {
        XCTAssertEqual(notice("texto=x&tipo=caida")?.kind, .down)
        XCTAssertEqual(notice("texto=x&tipo=rojo")?.kind, .alert)
        XCTAssertEqual(notice("texto=x&tipo=vuelve")?.kind, .recovered)
        // Ante la duda, lo más llamativo.
        XCTAssertEqual(notice("texto=x")?.kind, .down)
        XCTAssertEqual(notice("texto=x&tipo=otro")?.kind, .down)
        XCTAssertEqual(notice("tipo=rojo&texto=La%20web%20no%20responde%20%C2%B7%20503")?.text, "La web no responde · 503")
    }

    func testWhatIsNotANotice() throws {
        XCTAssertNil(notice("tipo=rojo"))
        XCTAssertNil(notice("texto=&tipo=rojo"))
        XCTAssertNil(MonitorNotice(url: try XCTUnwrap(URL(string: "navaja://mascota?texto=x"))))
        XCTAssertNil(MonitorNotice(url: try XCTUnwrap(URL(string: "https://aviso?texto=x"))))
    }

    func testMascotCommands() throws {
        func commands(_ link: String) throws -> [MascotCommand] { MascotCommand.all(in: try XCTUnwrap(URL(string: link))) }
        XCTAssertEqual(try commands("navaja://mascota?reaccion=love&xp=50"), [.react(.love), .experience(50)])
        XCTAssertEqual(try commands("navaja://mascota?paseo&pelea=1"), [.parade, .fight])
        XCTAssertEqual(try commands("navaja://mascota?reaccion=nada&xp=mucho"), [])
        XCTAssertEqual(try commands("navaja://aviso?paseo"), [])
    }
}
