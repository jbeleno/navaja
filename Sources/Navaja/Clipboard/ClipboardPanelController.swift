import AppKit

@MainActor
final class ClipboardPanelController {
    private let history: ClipboardHistory
    private let panel = FloatingPanel(size: NSSize(width: 780, height: 520))

    init(history: ClipboardHistory) {
        self.history = history
        panel.onClose = { history.forgetRemoved() }
    }

    func show() {
        if panel.isVisible {
            panel.orderOut(nil)
            return
        }
        history.refreshAccess()
        panel.present(ClipboardView(browser: ClipboardBrowser(history: history)) { [weak self] item, paste in
            self?.pick(item, paste: paste)
        })
    }

    /// Pregunta antes: esto no se puede deshacer.
    func confirmClear() {
        let count = history.items.count { !$0.isPinned }
        guard count > 0 else {
            Toast.show("No hay nada que borrar", kind: .done)
            return
        }
        let alert = NSAlert()
        alert.messageText = "¿Borrar el historial del portapapeles?"
        alert.informativeText = "Se \(count == 1 ? "va 1 elemento" : "van \(count) elementos"). Lo fijado se queda."
        alert.addButton(withTitle: "Borrar").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancelar")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { history.clear() }
    }

    /// Como en Maccy: elegir solo copia; con ⌥ además lo pega en la app de antes.
    private func pick(_ item: ClipItem, paste: Bool) {
        history.copyToPasteboard(item)
        panel.orderOut(nil)
        guard paste else {
            Toast.show("Copiado", kind: .copied)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            if !Paster.pasteIntoFrontApp() {
                Toast.show("Copiado · falta el permiso de Accesibilidad para pegar solo", kind: .warning)
                Permissions.openSettings(.accessibility)
            }
        }
    }
}
