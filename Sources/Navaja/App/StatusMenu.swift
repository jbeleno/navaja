import AppKit
import Combine
import ServiceManagement

/// Icono de la barra de menú con las acciones y los ajustes.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    struct Actions {
        let showClipboard: () -> Void
        let capture: (CaptureMode) -> Void
        let captureText: () -> Void
        let showShortcuts: () -> Void
        let showVault: () -> Void
        let lockVault: () -> Void
        let clearHistory: () -> Void
        let openNotch: () -> Void
        let isNotchEnabled: () -> Bool
        let setNotchEnabled: (Bool) -> Void
        let mascotMenu: () -> NSMenu
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let actions: Actions
    private let loginItem = NSMenuItem(title: "Abrir al iniciar sesión", action: #selector(toggleLogin), keyEquivalent: "")
    private lazy var accessibilityItem = entry("", key: "", #selector(openAccessibility))
    private let mascotItem = NSMenuItem(title: "Mascota del notch", action: nil, keyEquivalent: "")
    private lazy var notchItem = entry("Notch (música, estante, recordatorios)", key: "", #selector(toggleNotch))
    private lazy var openNotchItem = entry("Abrir el notch con el teclado", key: "n", #selector(openNotch))
    private let awakeItem: AwakeMenuItem
    private var awakeSubscription: AnyCancellable?

    init(actions: Actions, keepAwake: KeepAwake) {
        self.actions = actions
        awakeItem = AwakeMenuItem(keepAwake: keepAwake)
        super.init()
        item.menu = buildMenu()
        // Con el Mac despierto, el icono pasa a ser una taza.
        awakeSubscription = keepAwake.$isActive.sink { [weak self] awake in
            self?.item.button?.image = NSImage(
                systemSymbolName: awake ? "cup.and.saucer.fill" : "wrench.and.screwdriver",
                accessibilityDescription: awake ? "Navaja · Mac despierto" : "Navaja"
            )
        }
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(entry("Historial del portapapeles", key: "c", modifiers: [.command, .shift], #selector(showClipboard)))
        menu.addItem(entry("Capturar área", key: "2", modifiers: [.command, .shift], #selector(captureArea)))
        menu.addItem(entry("Capturar ventana", key: "", #selector(captureWindow)))
        menu.addItem(entry("Capturar pantalla", key: "1", modifiers: [.command, .shift], #selector(captureScreen)))
        menu.addItem(entry("Capturar texto (OCR)", key: "t", #selector(captureText)))
        menu.addItem(entry("Cuentagotas (color de la pantalla)", key: "c", #selector(pickColor)))
        menu.addItem(entry("Atajos de la app activa (⌘, ⌘ mantenida)", key: "", #selector(showShortcuts)))
        menu.addItem(entry("Bóveda", key: "p", #selector(showVault)))
        menu.addItem(entry("Bloquear bóveda", key: "", #selector(lockVault)))
        menu.addItem(.separator())
        menu.addItem(awakeItem.item)
        menu.addItem(openNotchItem)
        menu.addItem(notchItem)
        menu.addItem(mascotItem)
        menu.addItem(entry("Borrar historial…", key: "", #selector(clearHistory)))
        menu.addItem(accessibilityItem)
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Salir de Navaja", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.delegate = self
        return menu
    }

    private func entry(
        _ title: String,
        key: String,
        modifiers: NSEvent.ModifierFlags = [.control, .option],
        _ action: Selector
    ) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: key)
        menuItem.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        menuItem.target = self
        return menuItem
    }

    @objc private func showClipboard() { actions.showClipboard() }
    @objc private func captureArea() { actions.capture(.area) }
    @objc private func captureWindow() { actions.capture(.window) }
    @objc private func captureScreen() { actions.capture(.screen) }
    @objc private func captureText() { actions.captureText() }
    @objc private func pickColor() { Eyedropper.pick() }
    @objc private func showShortcuts() { actions.showShortcuts() }
    @objc private func showVault() { actions.showVault() }
    @objc private func lockVault() { actions.lockVault() }
    @objc private func clearHistory() { actions.clearHistory() }
    /// Lo que puede haber cambiado desde Ajustes o desde el notch se mira al abrirlo.
    func menuWillOpen(_ menu: NSMenu) {
        notchItem.state = actions.isNotchEnabled() ? .on : .off
        openNotchItem.isHidden = !actions.isNotchEnabled()
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        awakeItem.refresh()
        mascotItem.submenu = actions.isNotchEnabled() ? actions.mascotMenu() : nil
        mascotItem.isHidden = !actions.isNotchEnabled()
        let trusted = Permissions.isAccessibilityTrusted(prompt: false)
        accessibilityItem.title = trusted
            ? "Accesibilidad: activada ✓"
            : "Accesibilidad: falta (⌥⏎ y atajos con ⌘) — abrir ajustes…"
    }

    @objc private func openNotch() { actions.openNotch() }
    @objc private func toggleNotch() { actions.setNotchEnabled(!actions.isNotchEnabled()) }
    @objc private func openAccessibility() { Permissions.openSettings(.accessibility) }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            Toast.show("No se pudo cambiar el inicio de sesión", kind: .warning)
        }
        loginItem.state = service.status == .enabled ? .on : .off
    }
}
