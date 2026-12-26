import AppKit

/// Un notch por pantalla (el real en el MacBook, una pestaña en las demás),
/// con la música, los recordatorios y el estante compartidos entre todos.
@MainActor
final class NotchCenter {
    private let services: NotchServices
    private var controllers: [NotchWindowController] = []
    private var monitors: [Any] = []
    private var isMousePending = false
    private static let enabledKey = "notchEnabled"

    private var mascot: MascotBrain { services.mascot }

    init(services: NotchServices) {
        self.services = services
    }

    var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
        rebuild()
    }

    func start() {
        rebuild()
        // Mover el ratón no necesita permisos, a diferencia del teclado.
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.mouseMoved() }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.mouseMoved() }
            return event
        }) {
            monitors.append(local)
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        }
        // «Apagar pantalla» se pulsa dentro del notch: sin esto se quedaría abierto toda la noche.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.collapseAll() }
        }
        // Bloquear (⌃⌘Q) no siempre apaga la pantalla, y el Espejo dejaría la cámara encendida.
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.collapseAll() }
        }
    }

    private func collapseAll() {
        controllers.forEach { $0.collapse() }
    }

    /// En la pantalla donde está el ratón.
    func toggleWithKeyboard() {
        current?.toggleWithKeyboard()
    }

    private var current: NotchWindowController? {
        let mouse = NSEvent.mouseLocation
        return controllers.first { $0.model.geometry.screenFrame.containsMouse(mouse) } ?? controllers.first
    }

    func perform(_ command: MascotCommand) {
        switch command {
        case let .react(reaction): mascot.react(reaction)
        case let .experience(amount): mascot.addExperience(amount)
        case .parade: mascot.startParade()
        case .fight: mascot.startFight()
        }
    }

    func mascotMenu() -> NSMenu {
        mascot.menu()
    }

    /// Aviso en el notch de la pantalla donde está el ratón.
    func present(_ text: String, kind: Toast.Kind) -> Bool {
        guard let current else { return false }
        mascot.react(to: kind)
        return current.showNotice(text, kind: kind)
    }

    /// El ratón avisa más de 100 veces por segundo; con mirar la última
    /// posición 30 veces basta.
    private func mouseMoved() {
        guard !isMousePending, !controllers.isEmpty else { return }
        isMousePending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.033) { [weak self] in
            self?.isMousePending = false
            self?.followMouse()
        }
    }

    private func followMouse() {
        let point = NSEvent.mouseLocation
        controllers.forEach { $0.mouseMoved(to: point) }
        if !controllers.isEmpty { mascot.mouseMoved(to: point) }
    }

    /// Al conectar o quitar pantallas, o al encender/apagar el notch.
    private func rebuild() {
        controllers.forEach { $0.close() }
        controllers = isEnabled
            ? NSScreen.screens.map { NotchWindowController(geometry: NotchGeometry(screen: $0), services: services) }
            : []
        // Sin notch nadie ve la música ni la mascota.
        controllers.isEmpty ? services.music.stop() : services.music.start()
        mascot.setNotchHidden(controllers.isEmpty)
    }
}
