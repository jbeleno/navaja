import AppKit
import Carbon.HIToolbox
import XCTest
@testable import Navaja

/// No le quita el teclado a quien esté usando el Mac mientras corren las pruebas.
private final class QuietPanel: NotchPanel {
    override func makeKey() {}
    override var isKeyWindow: Bool { hasKeyboard }
}

/// El notch de una pantalla que no existe, muy lejos de las de verdad.
@MainActor
final class NotchWindowControllerTests: XCTestCase {
    private var root: URL!
    private var services: NotchServices!
    private var controller: NotchWindowController!
    private var panel: NotchPanel!
    private let reminders = MemoryReminders()
    private let geometry = NotchGeometry(screenFrame: NSRect(x: 40_000, y: 40_000, width: 1500, height: 900), notchSize: CGSize(width: 190, height: 32))

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        services = .isolated(in: root, reminders: RemindersService(book: reminders))
        controller = NotchWindowController(geometry: geometry, services: services) { frame in
            panel = QuietPanel(frame: frame)
            return panel
        }
    }

    override func tearDown() async throws {
        controller.close()
        try? FileManager.default.removeItem(at: root)
    }

    private var onNotch: NSPoint { NSPoint(x: geometry.screenFrame.midX, y: geometry.screenFrame.maxY - 10) }
    private var farAway: NSPoint { NSPoint(x: geometry.screenFrame.minX, y: geometry.screenFrame.minY) }

    private func wait(_ milliseconds: Int) async throws { try await Task.sleep(for: .milliseconds(milliseconds)) }

    func testOpensAfterAMomentOnTheNotch() async throws {
        controller.mouseMoved(to: onNotch)
        XCTAssertFalse(controller.model.isExpanded)
        try await eventually { controller.model.isExpanded }
        XCTAssertTrue(controller.isTracking)
    }

    func testPassingByDoesNotOpenIt() async throws {
        controller.mouseMoved(to: onNotch)
        controller.mouseMoved(to: farAway)
        try await wait(250)
        XCTAssertFalse(controller.model.isExpanded)
    }

    func testCollapsingStopsWatchingTheMouseAndMeasuring() async throws {
        controller.expand(tab: .system)
        try await eventually { services.system.isRunning }
        controller.collapse()
        // Repetirlo (la pantalla se apaga justo al cerrarse) no puede dejar nada en marcha.
        controller.collapse()
        try await eventually { !services.system.isRunning && !controller.isTracking }
    }

    func testClosingWhileOpenLeavesNothingRunning() async throws {
        controller.expand(tab: .system)
        try await eventually { services.system.isRunning }
        controller.close()
        try await wait(300)
        XCTAssertFalse(services.system.isRunning)
        XCTAssertFalse(controller.isTracking)
    }

    func testClosingJustBeforeItOpensDoesNotOpenIt() async throws {
        controller.mouseMoved(to: onNotch)
        controller.close()
        try await wait(300)
        XCTAssertFalse(controller.model.isExpanded)
        XCTAssertFalse(controller.isTracking)
    }

    func testNoticeGoesAwayAndOpenNotchDoesNotShowIt() async throws {
        XCTAssertTrue(controller.showNotice("Copiado", kind: .brightness))
        XCTAssertEqual(controller.model.notice?.text, "Copiado")
        try await eventually { controller.model.notice == nil }
        controller.expand()
        XCTAssertFalse(controller.showNotice("Copiado", kind: .copied))
    }

    // MARK: - Teclado

    private func press(_ code: Int, _ flags: CGEventFlags = []) throws {
        let key = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: true))
        key.flags = flags
        panel.sendEvent(try XCTUnwrap(NSEvent(cgEvent: key)))
    }

    func testTheKeyboardOpensMovesAndCloses() async throws {
        controller.model.tab = .music
        controller.toggleWithKeyboard()
        XCTAssertTrue(controller.model.isExpanded)
        XCTAssertTrue(panel.hasKeyboard)
        try press(kVK_LeftArrow)
        XCTAssertEqual(controller.model.tab, .navaja)
        try press(kVK_RightArrow)
        try press(kVK_RightArrow)
        XCTAssertEqual(controller.model.tab, .reminders)
        try press(kVK_ANSI_7)
        XCTAssertEqual(controller.model.tab, .system)
        // ⌘7 y las teclas que no son suyas no hacen nada.
        try press(kVK_ANSI_1, .maskCommand)
        try press(kVK_ANSI_9)
        XCTAssertEqual(controller.model.tab, .system)
        // El ratón no lo cierra; Esc, sí, y suelta el teclado.
        controller.mouseMoved(to: farAway)
        try await wait(400)
        XCTAssertTrue(controller.model.isExpanded)
        try press(kVK_Escape)
        XCTAssertFalse(controller.model.isExpanded)
        XCTAssertFalse(panel.hasKeyboard)
        XCTAssertFalse(panel.canBecomeKey)
    }

    func testTheShortcutAgainOrAClickElsewhereClosesIt() {
        controller.toggleWithKeyboard()
        controller.toggleWithKeyboard()
        XCTAssertFalse(controller.model.isExpanded)
        controller.toggleWithKeyboard()
        panel.resignKey()
        XCTAssertFalse(controller.model.isExpanded)
    }

    func testOpenedWithTheMouseItDoesNotTakeTheKeyboardUntilYouWrite() {
        controller.expand(tab: .reminders)
        XCTAssertFalse(panel.hasKeyboard)
        controller.model.isWriting = true
        XCTAssertTrue(panel.hasKeyboard)
        controller.model.tab = .music
        XCTAssertFalse(panel.hasKeyboard)
        controller.model.tab = .reminders
        controller.model.isWriting = true
        controller.collapse()
        controller.expand()
        XCTAssertFalse(panel.hasKeyboard)
    }

    func testWritingAReminderKeepsLettersInTheField() async throws {
        controller.model.tab = .reminders
        controller.toggleWithKeyboard()
        try await wait(300)
        try press(kVK_Return)
        try await eventually { panel.firstResponder is NSText }
        // La tecla llega al campo, que sin el foco de verdad no la escribe.
        try press(kVK_ANSI_7)
        (panel.firstResponder as? NSTextView)?.insertText("7", replacementRange: NSRange(location: 0, length: 0))
        try await eventually { services.reminders.draft == "7" }
        XCTAssertEqual(controller.model.tab, .reminders)
        (panel.firstResponder as? NSTextView)?.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        try await eventually { !reminders.list.isEmpty }
        // Sigue escribiendo: se pueden apuntar varios seguidos.
        XCTAssertTrue(controller.model.isWriting)
        XCTAssertEqual(reminders.list.map(\.title), ["7"])
    }

    // MARK: - Abrir y cerrar a medias

    func testComingBackWhileItClosesReopensAtOnce() async throws {
        controller.expand(tab: .system)
        try await eventually { services.system.isRunning }
        controller.collapse()
        try await wait(60)
        controller.mouseMoved(to: onNotch)
        XCTAssertTrue(controller.model.isExpanded)
        // El ratón de verdad está en otro sitio y lo cerraría.
        controller.model.isAdjusting = true
        // Y vuelve a medir: la pestaña no se queda parada con lo último.
        try await eventually("mide otra vez") { services.system.isRunning }
        try await wait(700)
        XCTAssertTrue(controller.model.isExpanded)
        XCTAssertTrue(services.system.isRunning)
        XCTAssertTrue(controller.isTracking)
    }

    /// Dos pantallas: el ratón pasa de una a otra y la primera se cierra después de abrirse la segunda.
    func testClosingOneNotchDoesNotStopWhatTheOtherShows() {
        let other = NotchModel(geometry: geometry)
        services.activity.show(.system, in: other)
        controller.expand(tab: .system)
        controller.collapse()
        XCTAssertTrue(services.system.isRunning)
        services.activity.show(nil, in: other)
        XCTAssertFalse(services.system.isRunning)
    }

    /// Lo normal al pulsar algo copiado: se cierra y sale «Copiado».
    func testANoticeRightAfterClosingLeavesNothingRunning() async throws {
        controller.expand(tab: .navaja)
        controller.collapse()
        XCTAssertTrue(controller.showNotice("Copiado", kind: .copied))
        try await eventually { !controller.isTracking }
    }

    /// Con el ratón parado encima, Esc no puede reabrirlo.
    func testClosedUnderTheMouseItStaysClosedUntilTheMouseComesBack() async throws {
        controller.mouseMoved(to: onNotch)
        controller.toggleWithKeyboard()
        try press(kVK_Escape)
        controller.mouseMoved(to: onNotch)
        XCTAssertFalse(controller.model.isExpanded)
        controller.mouseMoved(to: farAway)
        controller.mouseMoved(to: onNotch)
        XCTAssertTrue(controller.model.isExpanded)
    }

    func testALongNoticeGetsTwoLinesAndTimeToReadIt() {
        XCTAssertGreaterThan(geometry.noticeSize(for: String(repeating: "a", count: 90)).height, geometry.noticeSize(for: "Copiado").height)
        XCTAssertEqual(Toast.Kind.copied.duration(for: "Copiado"), .milliseconds(1800))
        XCTAssertEqual(Toast.Kind.copied.duration(for: String(repeating: "a", count: 90)), .milliseconds(4500))
        XCTAssertEqual(Toast.Kind.down.duration(for: "corto"), .seconds(8))
    }

    /// La cámara no se toca: solo si la pestaña sigue queriéndola cuando llega el permiso.
    func testMirrorForgetsTheCameraWhenTheTabGoesAway() {
        let mirror = MirrorCamera()
        XCTAssertFalse(mirror.isWanted)
        if mirror.access != .granted { mirror.start(); XCTAssertTrue(mirror.isWanted) }
        mirror.stop()
        XCTAssertFalse(mirror.isWanted)
    }
}
