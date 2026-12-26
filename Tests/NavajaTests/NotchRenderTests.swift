import AppKit
import SwiftUI
import XCTest
@testable import Navaja

/// Dibuja las secciones del notch con datos inventados y las guarda como PNG:
/// `NAVAJA_RENDER=/ruta swift test --filter NotchRenderTests`.
/// Pinta su propio fondo, así que la captura no enseña lo que haya detrás.
/// `NAVAJA_SCREEN` elige la pantalla por nombre y `NAVAJA_SIN_PERSONAJE=1` pone la
/// carita en vez del personaje: así se hacen las fotos del README, que no puede
/// llevar dibujos ajenos. El espejo se queda fuera para no encender la cámara.
@MainActor
final class NotchRenderTests: XCTestCase {
    func testRenderSections() async throws {
        guard let folder = ProcessInfo.processInfo.environment["NAVAJA_RENDER"] else {
            throw XCTSkip("Solo con NAVAJA_RENDER")
        }
        let name = ProcessInfo.processInfo.environment["NAVAJA_SCREEN"]
        let screen = try XCTUnwrap(NSScreen.screens.first { name == nil || $0.localizedName == name })
        _ = NSApplication.shared.setActivationPolicy(.accessory)

        let scene = NSRect(x: screen.frame.midX - 340, y: screen.frame.midY, width: 680, height: 320)
        let backdrop = NotchPanel(frame: scene)
        backdrop.level = NSWindow.Level(rawValue: backdrop.level.rawValue - 1)

        let model = NotchModel(geometry: NotchGeometry(screenFrame: scene, notchSize: CGSize(width: 190, height: 32)))
        let store = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-render-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: store) }
        let clips = ClipStore(root: store)
        clips.saveItems(["Mesa para cuatro, a las 8", "https://example.com/receta-de-pandebono-con-queso", "Los colores del cartel: #FF6B4A y #2D9CDB"].map(ClipItem.text))
        let history = ClipboardHistory(store: clips)
        let shelf = ShelfStore(storeURL: store.appendingPathComponent("estante.json"))
        shelf.add(["Package.swift", "README.md", "build.sh"].map { URL(fileURLWithPath: FileManager.default.currentDirectoryPath + "/" + $0) })
        let music = NowPlayingService(track: .init(
            player: .spotify, isPlaying: false, title: "Una canción con un título larguísimo, que no cabe entera",
            artist: "Los Inventados", album: "Disco de mentira", artworkURL: nil, position: 83, duration: 214))
        // Días y horas fijos: la foto sale igual a cualquier hora.
        let today = Calendar.current.startOfDay(for: Date())
        let reminders = RemindersService(book: MemoryReminders([
            ("Regar las plantas", -30.0), ("Comprar café", 0), ("Llamar a la abuela", 23.95), ("Sacar la basura", 23.96),
            ("Estirar diez minutos", 23.97), ("Cargar los audífonos", 23.98),
        ].map { title, hours in .init(id: title, title: title, due: today.addingTimeInterval(hours * 3600), hasTime: hours > 0) }))
        let keepAwake = KeepAwake(power: PowerStatus { PowerReading(isPluggedIn: false, percent: 64, minutesLeft: 190) })
        let defaults = UserDefaults.standard
        let savedMascot = ["mascota.linea", "mascota.cadaHora"].map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in savedMascot { defaults.set(value, forKey: key) } }
        if ProcessInfo.processInfo.environment["NAVAJA_SIN_PERSONAJE"] != nil {
            defaults.set("", forKey: "mascota.linea")
            defaults.set(false, forKey: "mascota.cadaHora")
        }
        let services = NotchServices(history: history, keepAwake: keepAwake, actions: .none, music: music, reminders: reminders, shelf: shelf)
        let panel = NotchPanel(frame: scene)
        panel.contentView = FirstMouseHostingView(rootView: NotchRootView(model: model, services: services, collapse: {}))

        for (backdropName, view) in [("color", AnyView(ColorBackdrop())), ("blanco", AnyView(PageBackdrop()))] {
            backdrop.contentView = NSHostingView(rootView: view)
            backdrop.orderFrontRegardless()
            panel.orderFrontRegardless()
            model.isExpanded = true
            for tab in NotchModel.leftTabs + NotchModel.rightTabs where tab != .mirror {
                model.tab = tab
                services.activity.show(tab, in: model)
                try await Task.sleep(for: .seconds(tab == .system ? 4.5 : 0.7))
                try capture(scene, to: "\(folder)/\(backdropName)-\(tab).png")
            }
            model.tab = .navaja
            for level in [NotchOpacity.range.lowerBound, 1] {
                UserDefaults.standard.set(level, forKey: NotchOpacity.key)
                try await Task.sleep(for: .seconds(0.6))
                try capture(scene, to: "\(folder)/\(backdropName)-opacidad-\(Int(level * 100)).png")
            }
            UserDefaults.standard.removeObject(forKey: NotchOpacity.key)
            model.tab = .energy
            keepAwake.start(.hour1)
            try await Task.sleep(for: .seconds(0.7))
            try capture(scene, to: "\(folder)/\(backdropName)-despierto.png")
            keepAwake.stop()
            model.isExpanded = false
            try await Task.sleep(for: .seconds(0.7))
            try capture(scene, to: "\(folder)/\(backdropName)-cerrado.png")
        }
        panel.contentView = NSHostingView(rootView: EnergyTab(keepAwake: keepAwake, power: keepAwake.power, isConfirmingLid: true)
            .foregroundStyle(.white)
            .frame(width: 504, height: 143, alignment: .top)
            .padding(28)
            .background(NotchStyle.ink))
        try await Task.sleep(for: .seconds(0.7))
        try capture(scene, to: "\(folder)/aviso-tapa.png")
        panel.orderOut(nil)
        backdrop.orderOut(nil)
    }

    private func capture(_ rect: NSRect, to path: String) throws {
        let mainHeight = try XCTUnwrap(NSScreen.screens.first).frame.height
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-R", "\(Int(rect.minX)),\(Int(mainHeight - rect.maxY)),\(Int(rect.width)),\(Int(rect.height))", path]
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }
}

private struct ColorBackdrop: View {
    var body: some View {
        LinearGradient(colors: [.orange, .pink, .blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct PageBackdrop: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<12, id: \.self) { _ in Text("Texto negro sobre una página blanca, lo peor para el cristal. Texto negro.").lineLimit(1) }
        }
        .foregroundStyle(.black)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }
}
