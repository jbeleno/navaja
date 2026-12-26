import AppKit

/// Panel de la bóveda (⌃⌥P). No se cierra al hacer clic fuera; Esc lo
/// cierra y lo que estés escribiendo sigue ahí al volver. Se bloquea sola a
/// los 5 minutos sin usarla y al dormir o bloquear el Mac. Si está bloqueada, al abrirla
/// pide Touch ID directamente.
@MainActor
final class VaultPanelController {
    private let session = VaultSession(store: .standard, keyKeeper: VaultKeychain())
    private let panel = FloatingPanel(size: NSSize(width: 820, height: 520), closesOnResignKey: false)
    private let selectionCopies: SelectionCopies

    init() {
        selectionCopies = SelectionCopies { [panel] in panel.isKeyWindow }
        panel.onUse = { [weak self] in self?.session.noteUse() }
    }

    func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else {
            session.refreshPresence()
            session.noteUse()
            panel.present(VaultView(session: session))
            if session.state == .locked && session.canUseBiometrics {
                Task { await session.unlockWithBiometrics() }
            }
        }
    }

    func lock() {
        session.lock()
    }
}
