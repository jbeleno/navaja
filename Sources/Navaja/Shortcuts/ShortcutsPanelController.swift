import AppKit

/// Muestra los atajos de la app que estaba delante. Dos modos, como KeyClu:
/// mientras mantienes ⌘ (sin quitar el foco a tu app) o fijo, con buscador.
@MainActor
final class ShortcutsPanelController {
    private let panel = FloatingPanel(size: NSSize(width: 520, height: 560))

    /// Al mantener ⌘: se ve pero no roba el teclado.
    func showWhileHolding() {
        open(focus: false)
    }

    func hide() {
        panel.orderOut(nil)
    }

    /// Triple ⌘ o el menú: abre fijo, o lo cierra si ya estaba.
    func toggle() {
        if panel.isVisible {
            hide()
        } else {
            open(focus: true)
        }
    }

    private func open(focus: Bool) {
        guard !panel.isVisible else { return }
        guard Permissions.isAccessibilityTrusted(prompt: true) else {
            Toast.show("Activa Navaja en Accesibilidad", kind: .warning)
            return
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let name = app.localizedName ?? "esta app"
        let pid = app.processIdentifier

        let list = ShortcutsList()
        panel.present(ShortcutsView(appName: name, appIcon: app.icon, list: list), focus: focus)
        // Leer menús grandes (Xcode, VS Code) tarda: fuera del hilo principal.
        Task {
            list.shortcuts = await Task.detached(priority: .userInitiated) {
                MenuShortcutReader.read(pid: pid)
            }.value
        }
    }
}
