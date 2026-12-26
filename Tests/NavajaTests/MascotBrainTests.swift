import AppKit
import XCTest
@testable import Navaja

/// La mascota entera, sin red, sin audio y con sus preferencias en un cajón de usar y tirar.
@MainActor
final class MascotBrainTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private var history: ClipboardHistory!
    private var idle: TimeInterval = 0
    private var battery = 80
    private let music = NowPlayingService()
    private var wasReduced: (() -> Bool)!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-mascota-\(UUID().uuidString)")
        defaults = .temporary(in: root)
        history = ClipboardHistory(store: ClipStore(root: root))
        wasReduced = Motion.isReduced
        Motion.isReduced = { false }
    }

    override func tearDown() async throws {
        Motion.isReduced = wasReduced
        try? FileManager.default.removeItem(at: root)
    }

    private func makeBrain(rotates: Bool = false) -> (brain: MascotBrain, senses: MascotSenses) {
        let companion = MascotCompanion(defaults: defaults)
        companion.rotates = rotates
        let power = PowerStatus { [weak self] in PowerReading(isPluggedIn: false, percent: self?.battery) }
        let senses = MascotSenses(music: music, keepAwake: KeepAwake(power: power), history: history) { [weak self] in self?.idle ?? 0 }
        let sprites = SpriteStore(root: root) { _ in SampleSprite.gif }
        return (MascotBrain(senses: senses, companion: companion, sprites: sprites, beatTap: nil), senses)
    }

    private func addView(to brain: MascotBrain) -> (CharacterLayerView, NSWindow) {
        let frame = NSRect(x: 0, y: 0, width: 190 + 2 * NotchGeometry.mascotWing, height: 32)
        let view = CharacterLayerView(frame: frame)
        let window = NotchPanel(frame: frame.offsetBy(dx: 40_000, dy: 40_000))
        window.contentView = view
        window.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
        brain.register(view)
        return (view, window)
    }

    private func play(_ playing: Bool) {
        music.apply(.init(player: .spotify, isPlaying: playing, title: "a", artist: "b", album: "c", position: 0, duration: 60, positionDate: Date()), denied: false)
    }

    func testMoodOrder() {
        var now = MascotConditions()
        XCTAssertEqual(now.mood, .happy)
        now.isTired = true
        XCTAssertEqual(now.mood, .tired)
        now.isHot = true
        XCTAssertEqual(now.mood, .hot)
        now.isKeptAwake = true
        XCTAssertEqual(now.mood, .coffee)
        now.isMusicPlaying = true
        XCTAssertEqual(now.mood, .dancing)
        now.isAsleep = true
        XCTAssertEqual(now.mood, .sleeping)
    }

    func testFallsAsleepWithoutUseAndWakesWithTheMouse() {
        let (brain, senses) = makeBrain()
        idle = 100
        senses.checkIdle()
        XCTAssertEqual(brain.mood, .happy)
        idle = 241
        senses.checkIdle()
        XCTAssertEqual(brain.mood, .sleeping)
        brain.mouseMoved(to: .zero)
        XCTAssertNotEqual(brain.mood, .sleeping)
    }

    func testLowBatteryMakesItTired() {
        battery = 15
        XCTAssertEqual(makeBrain().brain.mood, .tired)
    }

    func testUsingTheMacGivesOnePointPerMinute() {
        let (brain, senses) = makeBrain()
        for _ in 0..<4 { senses.checkIdle() }
        XCTAssertEqual(brain.companion.xp, 2)
    }

    func testMusicMakesItDanceAndBringsItHome() async throws {
        let (brain, _) = makeBrain()
        let (view, window) = addView(to: brain)
        defer { window.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(300))
        brain.startFight()
        try await Task.sleep(for: .milliseconds(900))
        XCTAssertTrue(brain.stage.leftWingOpen)
        XCTAssertTrue(view.isBusy)
        play(true)
        XCTAssertEqual(brain.mood, .dancing)
        XCTAssertFalse(brain.stage.leftWingOpen)
        XCTAssertFalse(view.isBusy)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertFalse(brain.stage.leftWingOpen, "La pelea cortada no vuelve a abrir el ala")
        play(false)
        XCTAssertNotEqual(brain.mood, .dancing)
    }

    /// Cambia de forma aunque no haya ninguna pantalla con notch, y después sigue ganando experiencia.
    func testEvolvesAndKeepsGoing() async throws {
        let (brain, _) = makeBrain()
        brain.addExperience(700)
        XCTAssertEqual(brain.companion.level, 8)
        try await Task.sleep(for: .milliseconds(300))
        brain.addExperience(10)
        XCTAssertEqual(brain.companion.xp, 710)
    }

    /// Con «reducir movimiento» cambia de forma de una vez, sin parpadeo ni saltos.
    func testReducedMotionStaysStill() async throws {
        Motion.isReduced = { true }
        let (brain, _) = makeBrain()
        let (view, window) = addView(to: brain)
        defer { window.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertNotNil(view.character)
        XCTAssertNil(view.sprite.animation(forKey: "idle"))
        brain.react(.joy)
        XCTAssertNil(view.body.animation(forKey: "hop"))
        brain.addExperience(700)
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertFalse(view.isBusy)
        brain.addExperience(10)
        XCTAssertEqual(brain.companion.xp, 710)
    }

    func testExperienceHasACeiling() {
        let companion = MascotCompanion(defaults: defaults)
        companion.rotates = false
        companion.gain(.max)
        companion.gain(.max)
        XCTAssertEqual(companion.xp, MascotCompanion.maxXP)
        XCTAssertEqual(MascotCompanion(defaults: defaults).xp, MascotCompanion.maxXP)
    }

    func testEachLineKeepsItsExperience() {
        let companion = MascotCompanion(defaults: defaults)
        companion.rotates = false
        companion.gain(250)
        let first = companion.line
        companion.choose(CharacterCatalog.lines(in: .memes).first)
        XCTAssertEqual(companion.xp, 0)
        companion.choose(first)
        XCTAssertEqual(companion.xp, 250)
        companion.choose(nil)
        XCTAssertNil(MascotCompanion(defaults: defaults).line)
    }

    /// Buscar por nombre otra forma del mismo no cambia de línea, pero sí de dibujo.
    func testChoosingAnotherFormOfTheSameOneChangesTheDrawing() async throws {
        let companion = MascotCompanion(defaults: defaults)
        let line = try XCTUnwrap(CharacterCatalog.defaultLine.forms.count > 1 ? CharacterCatalog.defaultLine : nil)
        companion.choose(line)
        let sprites = SpriteStore(root: root) { _ in SampleSprite.gif }
        let wardrobe = CharacterWardrobe(companion: companion, stage: MascotStage(), sprites: sprites)
        wardrobe.load()
        try await eventually { wardrobe.form == line.forms[0] }
        companion.choose(line, stage: 1)
        wardrobe.load()
        try await eventually { wardrobe.form == line.forms[1] }
    }

    private final class Network: @unchecked Sendable { var isUp = false }
    private final class Counter: @unchecked Sendable { var count = 0 }

    /// Al iniciar sesión sin red todavía: la carita, y el personaje en cuanto se pueda.
    func testWithoutNetworkTheFaceStandsInUntilTheDrawingArrives() async throws {
        let companion = MascotCompanion(defaults: defaults)
        companion.choose(CharacterCatalog.defaultLine)
        let network = Network()
        let stage = MascotStage()
        let wardrobe = CharacterWardrobe(companion: companion, stage: stage,
                                         sprites: SpriteStore(root: root) { _ in network.isUp ? SampleSprite.gif : nil }, firstRetry: .milliseconds(20))
        wardrobe.load()
        try await eventually { stage.isCharacterMissing }
        network.isUp = true
        try await eventually { !stage.isCharacterMissing }
        let view = CharacterLayerView(frame: .zero)
        wardrobe.dress(view)
        XCTAssertNotNil(view.character)
        companion.choose(nil)
        wardrobe.load()
        XCTAssertFalse(stage.isCharacterMissing)
    }

    /// Una hoja que se descarga y no se entiende no se pide para siempre.
    func testStopsAskingForADrawingItCannotRead() async throws {
        let companion = MascotCompanion(defaults: defaults)
        companion.choose(CharacterLine(forms: [.petdex("curated/raro/hoja.webp")], names: ["Raro"], group: .dragonBall))
        let asked = Counter()
        let wardrobe = CharacterWardrobe(companion: companion, stage: MascotStage(),
                                         sprites: SpriteStore(root: root) { _ in asked.count += 1; return Data("no es una imagen".utf8) },
                                         firstRetry: .milliseconds(1))
        wardrobe.load()
        try await eventually { asked.count == 5 }
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(asked.count, 5)
    }

    func testPokemonNamesTheWayTheAPIWritesThem() {
        for (name, slug) in [("Mr. Mime", "mr-mime"), ("Flabébé", "flabebe"), ("Farfetch’d", "farfetchd"), (" gengar ", "gengar"), ("Type: Null", "type-null"), ("94", "94")] {
            XCTAssertEqual(PokeAPI.slug(name), slug)
        }
    }

    /// Con un diálogo abierto las tareas del hilo principal siguen: borrar la contraseña, bloquear la bóveda.
    func testADialogDoesNotStopTheRest() async {
        var ran = false
        let ranWhileOpen = await CharacterPicker.onRunLoop {
            Task { ran = true }
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            return ran
        }
        XCTAssertTrue(ranWhileOpen)
    }

    /// Lo que se descarga roto no se queda guardado como bueno.
    func testBrokenDownloadIsAskedAgain() async {
        let id = SpriteID.pokemon(4)
        let broken = SpriteStore(root: root) { _ in Data("<html>".utf8) }
        let first = await broken.sprite(for: id)
        XCTAssertNil(first)
        XCTAssertFalse(broken.isOnDisk(id))
        let second = await SpriteStore(root: root) { _ in SampleSprite.gif }.sprite(for: id)
        XCTAssertNotNil(second)
    }
}
