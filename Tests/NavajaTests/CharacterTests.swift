import AppKit
import XCTest
@testable import Navaja

@MainActor
final class CharacterTests: XCTestCase {
    /// Lo guardado cuando solo había Pokémon se sigue leyendo, con la misma clave de experiencia.
    func testReadsOldPokemonLine() throws {
        let old = Data(#"{"dex":[4,5,6],"names":["Charmander","Charmeleon","Charizard"]}"#.utf8)
        let line = try JSONDecoder().decode(CharacterLine.self, from: old)
        XCTAssertEqual(line, CharacterCatalog.defaultLine)
        XCTAssertEqual(line.id, "4")
        XCTAssertEqual(try JSONDecoder().decode(CharacterLine.self, from: JSONEncoder().encode(line)), line)
    }

    func testCatalogIsConsistent() {
        let lines = CharacterCatalog.featured
        XCTAssertEqual(Set(lines.map(\.id)).count, lines.count)
        for line in lines {
            XCTAssertEqual(line.forms.count, line.names.count)
            XCTAssertLessThanOrEqual(line.forms.count, line.evolutionLevels.count)
            XCTAssertLessThanOrEqual(line.forms.count, MascotCompanion.rotationMinutes(line).count)
            XCTAssertTrue(line.forms.allSatisfy { $0.source != nil })
        }
        XCTAssertEqual(Set(lines.flatMap(\.forms).map(\.cacheName)).count, lines.flatMap(\.forms).count)
    }

    func testCacheNameStaysInItsFolder() {
        XCTAssertFalse(SpriteID.petdex("../../x/sprite.webp").cacheName.contains("/"))
        XCTAssertFalse(SpriteID.petdex("../../x/sprite.webp").cacheName.contains("."))
    }

    func testRotationNeverRepeatsInARow() {
        let memes = CharacterCatalog.lines(in: .memes)
        var previous: CharacterLine?
        for hour in 0..<200 {
            let (line, _) = MascotCompanion.rotation(at: Date(timeIntervalSince1970: Double(hour) * 3600), among: memes)
            XCTAssertTrue(memes.contains(line))
            XCTAssertNotEqual(line, previous)
            previous = line
        }
    }

    func testFindsGifInPage() {
        let html = #"<meta property="og:image" content="https://media1.tenor.com/m/abc/cat-dance.gif">"#
        XCTAssertEqual(GifLibrary.gifLink(inPage: html)?.absoluteString, "https://media1.tenor.com/m/abc/cat-dance.gif")
        XCTAssertNil(GifLibrary.gifLink(inPage: "<html>nada</html>"))
    }

    /// Descarga y pinta el catálogo entero al tamaño del notch:
    /// `NAVAJA_RENDER=<carpeta> swift test --filter CharacterTests/testRenderCatalog`.
    func testRenderCatalog() async throws {
        guard let folder = ProcessInfo.processInfo.environment["NAVAJA_RENDER"] else { throw XCTSkip("Solo con NAVAJA_RENDER") }
        let store = SpriteStore()
        let forms = CharacterCatalog.featured.flatMap { line in zip(line.forms, line.names).map { ($0, $1) } }
        await withTaskGroup(of: Void.self) { group in
            for (form, _) in forms { group.addTask { await store.prefetch(form) } }
        }
        let columns = 12, cell = CGSize(width: 200, height: 92)
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat((forms.count + columns - 1) / columns))
        var sprites: [CharacterSprite?] = []
        var slowest = 0.0
        for (form, name) in forms {
            let sprite = await store.sprite(for: form)
            XCTAssertNotNil(sprite, name)
            let start = CACurrentMediaTime()
            sprites.append(sprite?.fitted(height: 30, maxWidth: 44, scale: 2))
            slowest = max(slowest, CACurrentMediaTime() - start)
        }
        print("AJUSTE MÁS LENTO: \(Int(slowest * 1000)) ms de \(forms.count) formas")
        let image = CGImage.drawing(size) { context in
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            for (index, sprite) in sprites.enumerated() {
                let origin = CGPoint(x: CGFloat(index % columns) * cell.width, y: size.height - CGFloat(index / columns + 1) * cell.height)
                (forms[index].1 as NSString).draw(at: NSPoint(x: origin.x + 4, y: origin.y + 72), withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.white])
                guard let sprite else { continue }
                var x = origin.x + 4
                for frames in [sprite.idle, sprite.actions[.runRight], sprite.actions[.jump]].compactMap({ $0 }) {
                    let picture = frames.images[frames.images.count / 2]
                    context.draw(picture, in: CGRect(x: x, y: origin.y + 4, width: CGFloat(picture.width), height: CGFloat(picture.height)))
                    x += CGFloat(picture.width) + 4
                }
            }
        }
        let png = NSBitmapImageRep(cgImage: try XCTUnwrap(image)).representation(using: .png, properties: [:])
        try png?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("personajes.png"))
    }

    /// Una pelea y un desfile sobre un notch negro de mentira, foto a foto.
    func testRenderFight() async throws {
        guard let folder = ProcessInfo.processInfo.environment["NAVAJA_RENDER"] else { throw XCTSkip("Solo con NAVAJA_RENDER") }
        let store = SpriteStore()
        _ = NSApplication.shared.setActivationPolicy(.accessory)
        let screen = try XCTUnwrap(NSScreen.screens.first)
        let size = CGSize(width: 190 + 2 * NotchGeometry.mascotWing, height: 32)
        let scene = NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY, width: size.width, height: size.height)
        let panel = NotchPanel(frame: scene)
        let view = CharacterLayerView(frame: NSRect(origin: .zero, size: size))
        let content = NSView(frame: NSRect(origin: .zero, size: size))
        content.wantsLayer = true
        content.layer?.backgroundColor = .black
        content.addSubview(view)
        panel.contentView = content
        panel.orderFrontRegardless()
        defer { panel.orderOut(nil) }

        func sprite(_ group: CharacterGroup, _ name: String) async throws -> CharacterSprite {
            let line = try XCTUnwrap(CharacterCatalog.lines(in: group).first { $0.names.contains(name) })
            let loaded = await store.sprite(for: line.forms[line.names.firstIndex(of: name)!])
            return try XCTUnwrap(loaded)
        }
        let goku = try await sprite(.dragonBall, "Goku Super Saiyan"), broly = try await sprite(.dragonBall, "Broly")
        let pikachu = try await sprite(.pokemon, "Pikachu"), gengar = try await sprite(.pokemon, "Gengar")
        for (name, hero, rival, wins) in [("pelea", goku, broly, true), ("pelea-pokemon", pikachu, gengar, false)] {
            view.setSprite(hero, height: 30)
            let start = CACurrentMediaTime()
            let fight = Task { await view.fight(rival: rival, wins: wins) }
            for index in 0..<13 {
                try await Task.sleep(for: .seconds(max(0, Double(index) * 0.42 + 0.3 - (CACurrentMediaTime() - start))))
                try await capture(scene, to: "\(folder)/\(name)-\(String(format: "%02d", index)).png")
            }
            await fight.value
            print("DURACIÓN \(name): \(CACurrentMediaTime() - start)")
            XCTAssertFalse(view.isBusy)
            XCTAssertEqual(view.body.position.x, view.spot(.right))
        }
        // Cortada a medias (empieza la música): vuelve a su sitio.
        let cut = Task { await view.fight(rival: gengar, wins: true) }
        try await Task.sleep(for: .seconds(1.3))
        view.returnHome()
        await cut.value
        XCTAssertFalse(view.isBusy)
        XCTAssertEqual(view.body.position.x, view.spot(.right))

        view.setSprite(goku, height: 30)
        view.walk(to: .left, duration: 1)
        try await Task.sleep(for: .seconds(1.2))
        _ = view.lead(friends: [broly, pikachu], speed: 70, friendHeight: 28)
        for index in 0..<4 {
            try await Task.sleep(for: .seconds(0.6))
            try await capture(scene, to: "\(folder)/desfile-\(index).png")
        }
    }

    /// Lo que depende de internet: buscar en la galería y añadir por enlace.
    func testSearchAndLink() async throws {
        guard ProcessInfo.processInfo.environment["NAVAJA_RENDER"] != nil else { throw XCTSkip("Solo con NAVAJA_RENDER") }
        let store = SpriteStore()
        let found = await PetdexGallery.search("goku")
        XCTAssertGreaterThan(found.count, 5)
        XCTAssertEqual(found.first?.names[0].lowercased().contains("goku"), true)
        for link in ["https://raw.githubusercontent.com/jmhobbs/cultofthepartyparrot.com/HEAD/parrots/hd/parrot.gif", "https://giphy.com/gifs/cat-computer-typing-JIX9t2j0ZTN9S"] {
            let line = try await GifLibrary.add(link: link)
            defer { try? FileManager.default.removeItem(at: GifLibrary.ownFolder.appendingPathComponent(line.names[0] + ".gif")) }
            let loaded = await store.sprite(for: line.forms[0])
            let sprite = try XCTUnwrap(loaded)
            print("GIF \(line.names[0]): \(sprite.idle.images.count) fotogramas, opaco \(sprite.isOpaque)")
        }
    }

    private func capture(_ rect: NSRect, to path: String) async throws {
        let mainHeight = try XCTUnwrap(NSScreen.screens.first).frame.height
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-R", "\(Int(rect.minX)),\(Int(mainHeight - rect.maxY)),\(Int(rect.width)),\(Int(rect.height))", path]
        try process.run()
    }
}
