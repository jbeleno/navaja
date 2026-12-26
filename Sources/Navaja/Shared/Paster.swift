import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Simula ⌘V en la app activa. Sin permiso de Accesibilidad macOS descarta
/// el evento, así que se comprueba antes y se avisa.
enum Paster {
    @discardableResult
    static func pasteIntoFrontApp() -> Bool {
        guard Permissions.isAccessibilityTrusted(prompt: false) else { return false }
        let source = CGEventSource(stateID: .combinedSessionState)
        let key = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
        return true
    }
}
