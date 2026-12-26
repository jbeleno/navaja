import AppKit
@preconcurrency import ApplicationServices
import CoreGraphics

enum Permissions {
    /// Accesibilidad: para leer los menús de otras apps y para pegar con ⌘V.
    static func isAccessibilityTrusted(prompt: Bool) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Grabación de pantalla: sin ella la captura solo trae el fondo de escritorio.
    static func ensureScreenCapture() -> Bool {
        CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
    }

    /// Los apartados de Ajustes → Privacidad y seguridad.
    enum Settings: String {
        case accessibility = "Privacy_Accessibility"
        case automation = "Privacy_Automation"
        case camera = "Privacy_Camera"
        case pasteboard = "Privacy_Pasteboard"
        case reminders = "Privacy_Reminders"
    }

    static func openSettings(_ section: Settings) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(section.rawValue)") else { return }
        NSWorkspace.shared.open(url)
    }
}
