import AppKit

/// Entrada «Mantener despierto» del menú del icono, con sus duraciones.
@MainActor
final class AwakeMenuItem: NSObject {
    let item = NSMenuItem(title: "Mantener despierto", action: nil, keyEquivalent: "")
    private let keepAwake: KeepAwake
    private let offItem = NSMenuItem(title: "Desactivado", action: #selector(turnOff), keyEquivalent: "")
    private let powerItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let lidItem = NSMenuItem(title: "También con la tapa cerrada…", action: #selector(toggleLid), keyEquivalent: "")
    private var durationItems: [(NSMenuItem, KeepAwake.Duration)] = []

    init(keepAwake: KeepAwake) {
        self.keepAwake = keepAwake
        super.init()
        let submenu = NSMenu()
        powerItem.isEnabled = false
        submenu.addItem(powerItem)
        submenu.addItem(.separator())
        offItem.target = self
        submenu.addItem(offItem)
        submenu.addItem(.separator())
        for duration in KeepAwake.Duration.allCases {
            let entry = NSMenuItem(title: duration.title, action: #selector(choose(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = durationItems.count
            submenu.addItem(entry)
            durationItems.append((entry, duration))
        }
        submenu.addItem(.separator())
        lidItem.target = self
        lidItem.image = NSImage(systemSymbolName: "laptopcomputer", accessibilityDescription: nil)
        lidItem.isHidden = LidSleep.isClosed == nil
        submenu.addItem(lidItem)
        let screenOff = NSMenuItem(title: "Apagar pantalla (el Mac sigue despierto)", action: #selector(turnOffScreen), keyEquivalent: "")
        screenOff.target = self
        screenOff.image = NSImage(systemSymbolName: "display", accessibilityDescription: nil)
        submenu.addItem(screenOff)
        submenu.addItem(.separator())
        let note = NSMenuItem(title: "Con batería se apaga solo al \(AwakeLimits.lowBatteryPercent) %", action: nil, keyEquivalent: "")
        note.isEnabled = false
        submenu.addItem(note)
        item.submenu = submenu
        item.image = NSImage(systemSymbolName: "cup.and.saucer", accessibilityDescription: nil)
    }

    /// Se llama al abrir el menú: título con el tiempo que queda y marcas.
    func refresh() {
        item.title = keepAwake.isActive ? "Despierto · \(keepAwake.remainingText)" : "Mantener despierto"
        keepAwake.power.refresh()
        powerItem.title = keepAwake.power.summary
        powerItem.image = NSImage(systemSymbolName: keepAwake.power.symbol, accessibilityDescription: nil)
        offItem.state = keepAwake.isActive ? .off : .on
        lidItem.state = keepAwake.isLidMode ? .on : .off
        durationItems.forEach { $0.0.state = keepAwake.mode == $0.1 ? .on : .off }
    }

    @objc private func turnOff() { keepAwake.stop() }
    @objc private func turnOffScreen() { keepAwake.turnOffScreen() }

    @objc private func toggleLid() {
        if keepAwake.isLidMode { return keepAwake.endLidMode() }
        let alert = NSAlert()
        alert.messageText = LidWarning.title
        alert.informativeText = LidWarning.text
        alert.addButton(withTitle: LidWarning.confirm)
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn { keepAwake.startLidMode() }
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard let index = sender.representedObject as? Int, durationItems.indices.contains(index) else { return }
        keepAwake.start(durationItems[index].1)
        if keepAwake.isActive { Toast.show("Mac despierto · \(keepAwake.remainingText)", kind: .awake) }
    }
}

/// Lo que se avisa antes de activar «tapa cerrada», en el notch y en el menú.
enum LidWarning {
    static let title = "¿Seguro? Seguirá encendido con la tapa cerrada"
    static let text = "Déjalo en la mesa, no en la mochila: cerrado se calienta. Se apaga solo al \(AwakeLimits.lidBatteryPercent) % de batería o si se calienta."
    static let confirm = "Sí, activar"
}
